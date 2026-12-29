import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' hide Path;
import '../services/routing_service.dart';
import '../services/vanet_security_pipeline_service.dart';
import '../state/vanet_controller.dart';
import '../theme/vanet_theme.dart';

class SatelliteMapView extends StatefulWidget {
  const SatelliteMapView({
    super.key,
    required this.center,
    required this.vehicles,
    this.alertPin,
    this.destinationPin,
    this.routes = const [],
    this.peerRoadRoutes = const [],
    this.selectedRouteIndex = 0,
    this.primaryRoute = const [],
    this.secondaryRoute = const [],
    this.realRoads = const [],
    this.selectedRoadId,
    this.userGpsLocation,
    this.isSatellite = true,
    this.useGoogleMaps = false,
    this.trafficEnabled = true,
    this.zoom = 16.5,
    this.selectedVehicleIndex = 0,
    this.followSelected = false,
    this.showVehicles = true,
    this.showReportedCallout = false,
    this.showMapControls = true,
    this.showV2VLinks = true,
    this.interactive = true,
    this.controlsBottomOffset = 18.0,
    this.onVehicleTap,
    this.onRoadTap,
    this.onMapLongPress,
    this.onAlertTap,
    this.onToggleLayer,
    this.onLocatePressed,
  });

  final LatLng center;
  final List<RealVehicleNode> vehicles;
  final LatLng? alertPin;
  final LatLng? destinationPin;
  final List<RouteOption> routes;
  final List<RouteOption> peerRoadRoutes;
  final int selectedRouteIndex;
  final List<LatLng> primaryRoute;
  final List<LatLng> secondaryRoute;
  final List<RealRoadSegment> realRoads;
  final String? selectedRoadId;
  final LatLng? userGpsLocation;
  final bool isSatellite;
  final bool useGoogleMaps;
  final bool trafficEnabled;
  final double zoom;
  final int selectedVehicleIndex;
  final bool followSelected;
  final bool showVehicles;
  final bool showReportedCallout;
  final bool showMapControls;
  final bool showV2VLinks;
  final bool interactive;
  final double controlsBottomOffset;
  final ValueChanged<int>? onVehicleTap;
  final ValueChanged<RealRoadSegment>? onRoadTap;
  final ValueChanged<LatLng>? onMapLongPress;
  final VoidCallback? onAlertTap;
  final VoidCallback? onToggleLayer;
  final VoidCallback? onLocatePressed;

  @override
  State<SatelliteMapView> createState() => _SatelliteMapViewState();
}

class _SatelliteMapViewState extends State<SatelliteMapView> {
  final MapController _mapController = MapController();
  gmaps.GoogleMapController? _googleController;
  late final TileProvider _tileProvider = NetworkTileProvider(
    cachingProvider: const DisabledMapCachingProvider(),
    silenceExceptions: true,
  );
  late double _currentZoom;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.zoom;
  }

  @override
  void didUpdateWidget(covariant SatelliteMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zoom != widget.zoom) {
      _currentZoom = widget.zoom;
      if (!widget.useGoogleMaps) {
        _mapController.move(widget.center, _currentZoom);
      }
    } else if (widget.followSelected &&
        widget.vehicles.isNotEmpty &&
        widget.selectedVehicleIndex < widget.vehicles.length) {
      final target = widget.vehicles[widget.selectedVehicleIndex].position;
      if (widget.useGoogleMaps) {
        _googleController?.animateCamera(
          gmaps.CameraUpdate.newLatLng(
            gmaps.LatLng(target.latitude, target.longitude),
          ),
        );
      } else {
        _mapController.move(target, _currentZoom);
      }
    } else if (oldWidget.center != widget.center) {
      if (widget.useGoogleMaps) {
        _googleController?.animateCamera(
          gmaps.CameraUpdate.newLatLng(
            gmaps.LatLng(widget.center.latitude, widget.center.longitude),
          ),
        );
      } else {
        _mapController.move(widget.center, _currentZoom);
      }
    }
  }

  void _zoomIn() {
    setState(() {
      _currentZoom = (_currentZoom + 0.6).clamp(11.0, 19.0);
    });
    if (widget.useGoogleMaps) {
      _googleController?.animateCamera(gmaps.CameraUpdate.zoomIn());
    } else {
      _mapController.move(_mapController.camera.center, _currentZoom);
    }
  }

  void _zoomOut() {
    setState(() {
      _currentZoom = (_currentZoom - 0.6).clamp(11.0, 19.0);
    });
    if (widget.useGoogleMaps) {
      _googleController?.animateCamera(gmaps.CameraUpdate.zoomOut());
    } else {
      _mapController.move(_mapController.camera.center, _currentZoom);
    }
  }

  void _recenter() {
    widget.onLocatePressed?.call();
    setState(() {
      _currentZoom = widget.zoom;
    });
    final target = widget.followSelected &&
            widget.selectedVehicleIndex < widget.vehicles.length
        ? widget.vehicles[widget.selectedVehicleIndex].position
        : (widget.userGpsLocation ?? widget.center);
    if (widget.useGoogleMaps) {
      _googleController?.animateCamera(
        gmaps.CameraUpdate.newLatLngZoom(
          gmaps.LatLng(target.latitude, target.longitude),
          _currentZoom,
        ),
      );
    } else {
      _mapController.move(target, _currentZoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.useGoogleMaps) {
      return _buildGoogleMap();
    }

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: widget.center,
            initialZoom: _currentZoom,
            minZoom: 5.0,
            maxZoom: 19.0,
            onLongPress: widget.onMapLongPress != null
                ? (_, point) => widget.onMapLongPress!(point)
                : null,
            interactionOptions: InteractionOptions(
              flags: widget.interactive
                  ? InteractiveFlag.all
                  : InteractiveFlag.none,
            ),
          ),
          children: [
            // Base Real Map Layer: Esri World Imagery (Satellite) or CartoDB Voyager (Street)
            TileLayer(
              urlTemplate: widget.isSatellite
                  ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                  : 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.vehicle',
              tileProvider: _tileProvider,
              maxZoom: 19,
            ),

            // Road Name & Transportation Overlay on top of Satellite imagery
            if (widget.isSatellite)
              TileLayer(
                urlTemplate:
                    'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.example.vehicle',
                tileProvider: _tileProvider,
                maxZoom: 19,
              ),

            // Calculated alternative routes (unselected underneath, selected on top)
            if (widget.routes.isNotEmpty)
              PolylineLayer(
                polylines: [
                  // Draw alternative (unselected) routes first
                  for (var i = 0; i < widget.routes.length; i++)
                    if (i != widget.selectedRouteIndex &&
                        widget.routes[i].points.length >= 2)
                      Polyline(
                        points: widget.routes[i].points,
                        color: widget.routes[i].hasTraffic
                            ? VanetColors.warningOrange.withValues(alpha: 0.72)
                            : const Color(0xFF64748B).withValues(alpha: 0.76),
                        strokeWidth: 4.5,
                        pattern: const StrokePattern.dotted(),
                      ),
                  // Draw selected route with crisp white casing + vivid fill
                  if (widget.selectedRouteIndex < widget.routes.length &&
                      widget.routes[widget.selectedRouteIndex].points.length >=
                          2) ...[
                    Polyline(
                      points: widget.routes[widget.selectedRouteIndex].points,
                      color: Colors.white.withValues(alpha: 0.92),
                      strokeWidth: 9.0,
                    ),
                    Polyline(
                      points: widget.routes[widget.selectedRouteIndex].points,
                      color: widget.routes[widget.selectedRouteIndex].hasTraffic
                          ? VanetColors.warningOrange
                          : VanetColors.primaryBlue,
                      strokeWidth: 5.5,
                    ),
                  ],
                ],
              ),

            // Real road-snapped routes from You -> online peer vehicles
            // (replaces straight crow-flies dotted lines across buildings!)
            if (widget.routes.isEmpty && widget.peerRoadRoutes.isNotEmpty)
              PolylineLayer(
                polylines: [
                  for (final pr in widget.peerRoadRoutes)
                    if (pr.points.length >= 2) ...[
                      Polyline(
                        points: pr.points,
                        color: Colors.white.withValues(alpha: 0.88),
                        strokeWidth: 7.0,
                      ),
                      Polyline(
                        points: pr.points,
                        color: pr.hasTraffic
                            ? VanetColors.alertRed
                            : const Color(0xFF16A34A),
                        strokeWidth: 4.2,
                      ),
                    ],
                ],
              ),

            // 30-meter red Traffic Zone ring around any vehicle stopped 1+ min
            if (widget.showVehicles &&
                widget.vehicles.any((v) => v.isInTraffic))
              CircleLayer(
                circles: widget.vehicles
                    .where((v) => v.isInTraffic)
                    .map(
                      (v) => CircleMarker(
                        point: v.position,
                        radius: 30,
                        useRadiusInMeter: true,
                        color: VanetColors.alertRed.withValues(alpha: 0.24),
                        borderColor: VanetColors.alertRed,
                        borderStrokeWidth: 2.5,
                      ),
                    )
                    .toList(),
              ),

            // Real Vehicles (Your GPS + Live Connected Peers) & Optional Active Alert Pin
            // Sort so vehicles in TRAFFIC always render ON TOP of normal markers.
            MarkerLayer(
              markers: [
                if (widget.showVehicles)
                  ...(() {
                    final indices = List<int>.generate(
                      widget.vehicles.length,
                      (i) => i,
                    )..sort((a, b) {
                        final ta = widget.vehicles[a].isInTraffic ? 1 : 0;
                        final tb = widget.vehicles[b].isInTraffic ? 1 : 0;
                        if (ta != tb) return ta.compareTo(tb);
                        final sa = widget.vehicles[a].isSelf ? 0 : 1;
                        final sb = widget.vehicles[b].isSelf ? 0 : 1;
                        return sa.compareTo(sb);
                      });
                    return indices;
                  }()).map((i) {
                    final v = widget.vehicles[i];
                    final isSelected = i == widget.selectedVehicleIndex;

                    return Marker(
                      point: v.position,
                      width: 156,
                      height: 82,
                      child: GestureDetector(
                        onTap: widget.onVehicleTap != null
                            ? () => widget.onVehicleTap!(i)
                            : null,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: isSelected ? 46 : 40,
                                  height: isSelected ? 46 : 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: (v.isInTraffic
                                            ? VanetColors.alertRed
                                            : v.bodyColor)
                                        .withValues(alpha: 0.24),
                                    border: Border.all(
                                      color: v.isInTraffic
                                          ? VanetColors.alertRed
                                          : Colors.white,
                                      width: v.isInTraffic ? 2.5 : 2,
                                    ),
                                  ),
                                ),
                                Transform.rotate(
                                  angle: v.headingRad,
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: v.isInTraffic
                                          ? VanetColors.alertRed
                                          : v.bodyColor,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.35),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.directions_car_rounded,
                                      color: Colors.white,
                                      size: 17,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: v.isInTraffic
                                    ? VanetColors.alertRed
                                    : Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.22),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              child: Text(
                                v.isSelf ? 'You' : v.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: v.isInTraffic
                                      ? Colors.white
                                      : VanetColors.textDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                // Destination Pin Marker
                if (widget.destinationPin != null)
                  Marker(
                    point: widget.destinationPin!,
                    width: 44,
                    height: 50,
                    alignment: Alignment.topCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: VanetColors.navyBar,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.flag_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        CustomPaint(
                          size: const Size(12, 8),
                          painter: _PinTipPainter(color: VanetColors.navyBar),
                        ),
                      ],
                    ),
                  ),

                // Active Alert Pin Marker
                if (widget.alertPin != null)
                  Marker(
                    point: widget.alertPin!,
                    width: 44,
                    height: 48,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: widget.onAlertTap,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: VanetColors.alertRed,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 6,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                '!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),
                          CustomPaint(
                            size: const Size(12, 8),
                            painter: _PinTipPainter(),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (widget.showReportedCallout && widget.alertPin != null)
                  Marker(
                    point: LatLng(
                      widget.alertPin!.latitude + 0.00014,
                      widget.alertPin!.longitude + 0.00014,
                    ),
                    width: 148,
                    height: 38,
                    alignment: Alignment.topRight,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Text(
                        'Reported location',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: VanetColors.textDark,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (widget.showMapControls) _buildMapControlsOverlay(),
      ],
    );
  }

  Widget _buildGoogleMap() {
    final circles = <gmaps.Circle>{
      if (widget.showVehicles)
        ...widget.vehicles.where((v) => v.isInTraffic).map(
              (v) => gmaps.Circle(
                circleId: gmaps.CircleId('traffic_${v.id}'),
                center: gmaps.LatLng(v.position.latitude, v.position.longitude),
                radius: 30,
                fillColor: VanetColors.alertRed.withValues(alpha: 0.24),
                strokeColor: VanetColors.alertRed,
                strokeWidth: 2,
              ),
            ),
    };

    final polylines = <gmaps.Polyline>{
      if (widget.routes.isEmpty)
        for (final pr in widget.peerRoadRoutes)
          if (pr.points.length >= 2)
            gmaps.Polyline(
              polylineId: gmaps.PolylineId('peer_${pr.id}'),
              points: pr.points
                  .map((p) => gmaps.LatLng(p.latitude, p.longitude))
                  .toList(),
              color: pr.hasTraffic
                  ? VanetColors.alertRed
                  : const Color(0xFF16A34A),
              width: 5,
            ),
      for (var i = 0; i < widget.routes.length; i++)
        gmaps.Polyline(
          polylineId: gmaps.PolylineId('route_$i'),
          points: widget.routes[i].points
              .map((p) => gmaps.LatLng(p.latitude, p.longitude))
              .toList(),
          color: i == widget.selectedRouteIndex
              ? (widget.routes[i].hasTraffic
                  ? VanetColors.warningOrange
                  : VanetColors.primaryBlue)
              : const Color(0xFF64748B),
          width: i == widget.selectedRouteIndex ? 6 : 4,
          zIndex: i == widget.selectedRouteIndex ? 2 : 1,
        ),
    };

    final markers = <gmaps.Marker>{
      if (widget.showVehicles)
        ...List.generate(widget.vehicles.length, (i) {
          final v = widget.vehicles[i];
          return gmaps.Marker(
            markerId: gmaps.MarkerId(v.id),
            position: gmaps.LatLng(v.position.latitude, v.position.longitude),
            rotation: v.headingRad * 180 / 3.14159265,
            infoWindow: gmaps.InfoWindow(
              title: v.isInTraffic ? '${v.name} • TRAFFIC' : v.name,
              snippet: '${v.speedKmh} km/h • ${v.roadName}',
            ),
            icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
              v.isInTraffic
                  ? gmaps.BitmapDescriptor.hueRed
                  : (v.isSelf
                      ? gmaps.BitmapDescriptor.hueAzure
                      : gmaps.BitmapDescriptor.hueGreen),
            ),
            onTap: widget.onVehicleTap != null
                ? () => widget.onVehicleTap!(i)
                : null,
          );
        }),
      if (widget.destinationPin != null)
        gmaps.Marker(
          markerId: const gmaps.MarkerId('destination_pin'),
          position: gmaps.LatLng(
            widget.destinationPin!.latitude,
            widget.destinationPin!.longitude,
          ),
          infoWindow: const gmaps.InfoWindow(title: 'Destination'),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueBlue,
          ),
        ),
      if (widget.alertPin != null)
        gmaps.Marker(
          markerId: const gmaps.MarkerId('alert_pin'),
          position: gmaps.LatLng(
            widget.alertPin!.latitude,
            widget.alertPin!.longitude,
          ),
          infoWindow: const gmaps.InfoWindow(title: 'Reported location'),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueRed,
          ),
          onTap: widget.onAlertTap,
        ),
    };

    return Stack(
      children: [
        gmaps.GoogleMap(
          initialCameraPosition: gmaps.CameraPosition(
            target: gmaps.LatLng(
              widget.center.latitude,
              widget.center.longitude,
            ),
            zoom: _currentZoom,
          ),
          mapType: widget.isSatellite
              ? gmaps.MapType.hybrid
              : gmaps.MapType.normal,
          trafficEnabled: widget.trafficEnabled,
          myLocationEnabled: false,
          zoomControlsEnabled: false,
          circles: circles,
          polylines: polylines,
          markers: markers,
          onLongPress: widget.onMapLongPress != null
              ? (pt) => widget.onMapLongPress!(LatLng(pt.latitude, pt.longitude))
              : null,
          onMapCreated: (c) => _googleController = c,
        ),
        if (widget.showMapControls) _buildMapControlsOverlay(),
      ],
    );
  }

  Widget _buildMapControlsOverlay() {
    return Positioned(
      right: 12,
      bottom: widget.controlsBottomOffset,
      child: Column(
        children: [
          if (widget.onToggleLayer != null) ...[
            _MapControlButton(
              icon: widget.isSatellite
                  ? Icons.map_outlined
                  : Icons.satellite_alt_rounded,
              tooltip: widget.isSatellite ? 'Street map' : 'Satellite view',
              onTap: widget.onToggleLayer!,
            ),
            const SizedBox(height: 8),
          ],
          _MapControlButton(
            icon: Icons.my_location_rounded,
            tooltip: 'Center map',
            onTap: _recenter,
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: _zoomIn,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                  child: const SizedBox(
                    width: 38,
                    height: 36,
                    child: Icon(
                      Icons.add,
                      size: 20,
                      color: VanetColors.textDark,
                    ),
                  ),
                ),
                const Divider(height: 1, color: VanetColors.border),
                InkWell(
                  onTap: _zoomOut,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(8),
                  ),
                  child: const SizedBox(
                    width: 38,
                    height: 36,
                    child: Icon(
                      Icons.remove,
                      size: 20,
                      color: VanetColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 20, color: VanetColors.textDark),
          ),
        ),
      ),
    );
  }
}

class _PinTipPainter extends CustomPainter {
  const _PinTipPainter({this.color = VanetColors.alertRed});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PinTipPainter oldDelegate) =>
      oldDelegate.color != color;
}
