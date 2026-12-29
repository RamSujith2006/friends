import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Place suggestion returned by Photon (OpenStreetMap) geocoding.
class DestinationSuggestion {
  final String label;
  final String subtitle;
  final LatLng location;

  const DestinationSuggestion({
    required this.label,
    required this.subtitle,
    required this.location,
  });
}

/// A real road route option evaluated against live traffic congestion points.
class RouteOption {
  final String id;
  final String label; // 'Fastest', 'Alternative 1', 'Alternative 2'
  final String summary; // e.g. 'via Court Road'
  final List<LatLng> points;
  final double distanceMeters;
  final double baseDurationSeconds;
  final double trafficPenaltySeconds;
  final int trafficHits;
  final bool isRecommended;

  const RouteOption({
    required this.id,
    required this.label,
    required this.summary,
    required this.points,
    required this.distanceMeters,
    required this.baseDurationSeconds,
    required this.trafficPenaltySeconds,
    required this.trafficHits,
    required this.isRecommended,
  });

  double get adjustedDurationSeconds =>
      baseDurationSeconds + trafficPenaltySeconds;

  bool get hasTraffic => trafficHits > 0;

  String get distanceText {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000.0).toStringAsFixed(1)} km';
  }

  String get etaText {
    final totalMin = math.max(1, (adjustedDurationSeconds / 60.0).round());
    if (totalMin < 60) return '$totalMin min';
    final hrs = totalMin ~/ 60;
    final rem = totalMin % 60;
    return rem == 0 ? '${hrs}h' : '${hrs}h ${rem}m';
  }

  String get arrivalClockText {
    final eta = DateTime.now().add(
      Duration(seconds: adjustedDurationSeconds.round()),
    );
    final h24 = eta.hour;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final m = eta.minute.toString().padLeft(2, '0');
    return '$h12:$m $period';
  }

  RouteOption copyWith({
    String? label,
    double? trafficPenaltySeconds,
    int? trafficHits,
    bool? isRecommended,
  }) {
    return RouteOption(
      id: id,
      label: label ?? this.label,
      summary: summary,
      points: points,
      distanceMeters: distanceMeters,
      baseDurationSeconds: baseDurationSeconds,
      trafficPenaltySeconds:
          trafficPenaltySeconds ?? this.trafficPenaltySeconds,
      trafficHits: trafficHits ?? this.trafficHits,
      isRecommended: isRecommended ?? this.isRecommended,
    );
  }
}

/// Real road routing engine powered by OSRM + Photon Geocoding
/// with live traffic penalty evaluation and automatic fastest-route selection.
class RoutingService {
  static const Distance _geo = Distance();
  static const double trafficImpactRadiusMeters = 120.0;
  static const double penaltySecondsPerTrafficSpot = 240.0; // +4 min per jam

  /// Searches real destinations/streets near [near] via OpenStreetMap Photon API.
  Future<List<DestinationSuggestion>> searchDestinations(
    String query, {
    LatLng? near,
  }) async {
    final clean = query.trim();
    if (clean.length < 2) return const [];

    try {
      final params = <String, String>{
        'q': clean,
        'limit': '6',
        if (near != null) 'lat': near.latitude.toStringAsFixed(5),
        if (near != null) 'lon': near.longitude.toStringAsFixed(5),
      };
      final uri = Uri.https('photon.komoot.io', '/api/', params);
      final resp = await http.get(uri).timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200 || resp.body.isEmpty) return const [];

      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>?;
      if (features == null) return const [];

      final out = <DestinationSuggestion>[];
      for (final f in features) {
        if (f is! Map) continue;
        final geom = f['geometry'] as Map<String, dynamic>?;
        final props = f['properties'] as Map<String, dynamic>?;
        final coords = geom?['coordinates'] as List<dynamic>?;
        if (coords == null || coords.length < 2 || props == null) continue;

        final lon = (coords[0] as num).toDouble();
        final lat = (coords[1] as num).toDouble();
        final name = props['name']?.toString().trim() ??
            props['street']?.toString().trim() ??
            clean;
        final parts = <String>[
          if ((props['street']?.toString().trim() ?? '').isNotEmpty &&
              props['street']?.toString().trim() != name)
            props['street'].toString().trim(),
          if ((props['locality']?.toString().trim() ?? '').isNotEmpty)
            props['locality'].toString().trim(),
          if ((props['city']?.toString().trim() ?? '').isNotEmpty)
            props['city'].toString().trim(),
          if ((props['state']?.toString().trim() ?? '').isNotEmpty)
            props['state'].toString().trim(),
        ];

        out.add(
          DestinationSuggestion(
            label: name,
            subtitle: parts.isEmpty
                ? '${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}'
                : parts.join(', '),
            location: LatLng(lat, lon),
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Fetches up to 3 real road routes between [origin] and [destination],
  /// applies live traffic delay penalties from [trafficPoints], and sorts
  /// the fastest available route first.
  Future<List<RouteOption>> calculateRoutes({
    required LatLng origin,
    required LatLng destination,
    List<LatLng> trafficPoints = const [],
  }) async {
    final rawRoutes = <RouteOption>[];

    // 1. Primary OSRM call requesting up to 3 alternative routes
    final mainRoutes = await _fetchOsrmRoutes(
      '${origin.longitude},${origin.latitude};'
      '${destination.longitude},${destination.latitude}',
      alternatives: true,
    );
    rawRoutes.addAll(mainRoutes);

    // 2. If OSRM returned fewer than 2 distinct routes, request detour alternatives
    if (rawRoutes.length < 2) {
      final detours = _buildDetourWaypoints(origin, destination);
      final futures = detours.map(
        (wp) => _fetchOsrmRoutes(
          '${origin.longitude},${origin.latitude};'
          '${wp.longitude},${wp.latitude};'
          '${destination.longitude},${destination.latitude}',
          alternatives: false,
        ),
      );
      final results = await Future.wait(futures);
      for (final list in results) {
        for (final r in list) {
          if (_isDistinctRoute(r, rawRoutes)) {
            rawRoutes.add(r);
          }
          if (rawRoutes.length >= 3) break;
        }
        if (rawRoutes.length >= 3) break;
      }
    }

    if (rawRoutes.isEmpty) return const [];

    return rankRoutesWithTraffic(
      rawRoutes.take(3).toList(),
      trafficPoints: trafficPoints,
    );
  }

  /// Re-evaluates already-fetched routes against updated live traffic positions,
  /// sorting by fastest traffic-adjusted travel time.
  List<RouteOption> rankRoutesWithTraffic(
    List<RouteOption> routes, {
    required List<LatLng> trafficPoints,
  }) {
    if (routes.isEmpty) return const [];

    final evaluated = routes.map((r) {
      var hits = 0;
      for (final tp in trafficPoints) {
        final dist = minDistanceToPolylineMeters(tp, r.points);
        if (dist <= trafficImpactRadiusMeters) {
          hits++;
        }
      }
      final penalty = hits * penaltySecondsPerTrafficSpot;
      return r.copyWith(
        trafficPenaltySeconds: penalty,
        trafficHits: hits,
        isRecommended: false,
      );
    }).toList();

    evaluated.sort(
      (a, b) => a.adjustedDurationSeconds.compareTo(b.adjustedDurationSeconds),
    );

    final labeled = <RouteOption>[];
    for (var i = 0; i < evaluated.length; i++) {
      labeled.add(
        evaluated[i].copyWith(
          label: i == 0 ? 'Fastest' : 'Alt $i',
          isRecommended: i == 0,
        ),
      );
    }
    return labeled;
  }

  /// Minimum distance (meters) from a point to a polyline (vertex-sampled safely).
  static double minDistanceToPolylineMeters(
    LatLng point,
    List<LatLng> polyline,
  ) {
    if (polyline.isEmpty) return double.infinity;
    if (polyline.length == 1) {
      return _geo.as(LengthUnit.Meter, point, polyline.first);
    }
    var minDist = double.infinity;
    // Sample every point for short routes, step slightly for ultra-long paths
    final step = polyline.length > 260 ? (polyline.length ~/ 180) : 1;
    for (var i = 0; i < polyline.length; i += step) {
      final d = _geo.as(LengthUnit.Meter, point, polyline[i]);
      if (d < minDist) minDist = d;
    }
    // Always include last point
    final lastD = _geo.as(LengthUnit.Meter, point, polyline.last);
    if (lastD < minDist) minDist = lastD;
    return minDist;
  }

  List<LatLng> _buildDetourWaypoints(LatLng origin, LatLng dest) {
    final midLat = (origin.latitude + dest.latitude) / 2.0;
    final midLng = (origin.longitude + dest.longitude) / 2.0;
    final dLat = dest.latitude - origin.latitude;
    final dLng = dest.longitude - origin.longitude;
    final span = math.sqrt(dLat * dLat + dLng * dLng);
    if (span < 0.001) return const [];

    // Perpendicular unit vector scaled by ~28% of route span
    final offset = (span * 0.28).clamp(0.0018, 0.025);
    final perpLat = (-dLng / span) * offset;
    final perpLng = (dLat / span) * offset;

    return [
      LatLng(midLat + perpLat, midLng + perpLng),
      LatLng(midLat - perpLat, midLng - perpLng),
    ];
  }

  bool _isDistinctRoute(RouteOption candidate, List<RouteOption> existing) {
    if (existing.isEmpty) return true;
    final cMid = candidate.points[candidate.points.length ~/ 2];
    for (final ex in existing) {
      final eMid = ex.points[ex.points.length ~/ 2];
      final midDiff = _geo.as(LengthUnit.Meter, cMid, eMid);
      final distDiff = (candidate.distanceMeters - ex.distanceMeters).abs();
      if (midDiff < 85 && distDiff < 120) {
        return false;
      }
    }
    return true;
  }

  Future<List<RouteOption>> _fetchOsrmRoutes(
    String coordPair, {
    required bool alternatives,
  }) async {
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/$coordPair'
        '?alternatives=${alternatives ? "3" : "false"}'
        '&overview=full&geometries=geojson&steps=true',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 9));
      if (resp.statusCode != 200 || resp.body.isEmpty) return const [];

      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final routes = json['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) return const [];

      final parsed = <RouteOption>[];
      for (var i = 0; i < routes.length && i < 3; i++) {
        final r = routes[i] as Map<String, dynamic>;
        final geom = r['geometry'] as Map<String, dynamic>?;
        final coords = geom?['coordinates'] as List<dynamic>?;
        if (coords == null || coords.length < 2) continue;

        final points = coords.map((c) {
          final pair = c as List<dynamic>;
          return LatLng(
            (pair[1] as num).toDouble(),
            (pair[0] as num).toDouble(),
          );
        }).toList();

        final dist = (r['distance'] as num?)?.toDouble() ?? 0.0;
        final dur = (r['duration'] as num?)?.toDouble() ?? 0.0;
        final summary = _extractSummary(r);

        parsed.add(
          RouteOption(
            id: 'rt_${DateTime.now().microsecondsSinceEpoch}_$i',
            label: i == 0 ? 'Fastest' : 'Alt $i',
            summary: summary,
            points: points,
            distanceMeters: dist,
            baseDurationSeconds: dur,
            trafficPenaltySeconds: 0.0,
            trafficHits: 0,
            isRecommended: i == 0,
          ),
        );
      }
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  String _extractSummary(Map<String, dynamic> route) {
    final legs = route['legs'] as List<dynamic>?;
    if (legs == null || legs.isEmpty) return 'Main corridor';
    final leg0 = legs.first as Map<String, dynamic>;
    final rawSummary = leg0['summary']?.toString().trim() ?? '';
    if (rawSummary.isNotEmpty) return 'via $rawSummary';

    final steps = leg0['steps'] as List<dynamic>?;
    if (steps != null) {
      for (final s in steps) {
        final name = (s as Map<String, dynamic>)['name']?.toString().trim();
        if (name != null && name.isNotEmpty) return 'via $name';
      }
    }
    return 'Direct route';
  }
}
