import 'dart:async';
import 'package:flutter/material.dart';
import '../services/routing_service.dart';
import '../state/vanet_controller.dart';
import '../theme/vanet_theme.dart';
import '../widgets/satellite_map_view.dart';
import 'alert_details_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.controller,
    required this.onOpenAlertsTab,
    required this.onOpenConnectTab,
    required this.onNavigateTab,
  });

  final VanetController controller;
  final VoidCallback onOpenAlertsTab;
  final VoidCallback onOpenConnectTab;
  final ValueChanged<int> onNavigateTab;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      widget.controller.clearSearchResults();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 380), () {
      widget.controller.searchDestinations(value);
    });
  }

  void _pickSuggestion(DestinationSuggestion item) {
    _searchFocus.unfocus();
    _searchCtrl.text = item.label;
    widget.controller.setDestination(item.location, label: item.label);
  }

  void _clearNavigation() {
    _searchFocus.unfocus();
    _searchCtrl.clear();
    widget.controller.clearDestination();
  }

  void _openAlertDetails(BuildContext context) {
    if (widget.controller.activeAlert == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlertDetailsScreen(
          controller: widget.controller,
          onSelectTab: widget.onNavigateTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final alert = c.activeAlert;
        final vehicle = c.selectedVehicle;
        final unread = c.unreadAlertCount;
        final peerCount = c.vehicles.length - 1;
        final selectedRoute = c.selectedRoute;
        final hasRouteSheet =
            c.destination != null || c.isCalculatingRoutes || c.routeError != null;
        final controlsOffset = hasRouteSheet
            ? 250.0
            : ((c.showVehicleInspector || alert != null) ? 200.0 : 114.0);

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Friends Live Sharing',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.backgroundMonitoringEnabled
                        ? VanetColors.successGreen.withValues(alpha: 0.28)
                        : Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    c.backgroundMonitoringEnabled ? 'BG LIVE' : 'LOCAL',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF86EFAC),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: widget.onOpenAlertsTab,
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.notifications_none_rounded),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // Monitoring status + Satellite/Street toggle strip
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: c.toggleMonitoring,
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: c.isMonitoring
                                  ? VanetColors.successGreen
                                  : VanetColors.warningAmber,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            c.isMonitoring
                                ? 'Monitoring active'
                                : 'Monitoring paused',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.isMonitoring
                                  ? VanetColors.successGreen
                                  : VanetColors.warningOrange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: c.toggleMapStyle,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: VanetColors.softBlueBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              c.satelliteView
                                  ? Icons.satellite_alt_rounded
                                  : Icons.map_rounded,
                              size: 13,
                              color: VanetColors.navyBar,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              c.satelliteView
                                  ? 'Satellite • ${peerCount == 0 ? "Only You" : "$peerCount sharing"}'
                                  : 'Street • ${peerCount == 0 ? "Only You" : "$peerCount sharing"}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: VanetColors.navyBar,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main Map + Floating Search Bar + Route Sheet / Summary Sheet
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: SatelliteMapView(
                        center: c.mapCenter,
                        destinationPin: c.destination,
                        routes: c.routeOptions,
                        peerRoadRoutes:
                            c.destination == null ? c.peerRoadRoutes : const [],
                        selectedRouteIndex: c.selectedRouteIndex,
                        primaryRoute: c.primaryRoute,
                        secondaryRoute: c.secondaryRoute,
                        realRoads: c.realRoads,
                        selectedRoadId: c.selectedRoadId,
                        userGpsLocation: c.userGpsLocation,
                        vehicles: c.vehicles,
                        alertPin: null,
                        isSatellite: c.satelliteView,
                        useGoogleMaps: c.useGoogleMaps,
                        trafficEnabled: c.trafficLayerEnabled,
                        zoom: c.zoomLevel,
                        selectedVehicleIndex: c.selectedVehicleIndex,
                        followSelected: c.followSelectedVehicle,
                        showVehicles: true,
                        showV2VLinks: true,
                        showMapControls: true,
                        controlsBottomOffset: controlsOffset,
                        onVehicleTap: (i) =>
                            c.selectVehicle(i, openInspector: true),
                        onMapLongPress: (pt) {
                          _searchFocus.unfocus();
                          _searchCtrl.text =
                              '${pt.latitude.toStringAsFixed(4)}, ${pt.longitude.toStringAsFixed(4)}';
                          c.setDestination(pt, label: 'Pinned Location');
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Calculating fastest & alternative routes...',
                              ),
                              behavior: SnackBarBehavior.floating,
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        onAlertTap: () => _openAlertDetails(context),
                        onToggleLayer: c.toggleMapStyle,
                        onLocatePressed: c.refreshRealLocation,
                      ),
                    ),

                    // Top Floating Destination Search Bar + Autocomplete Results
                    Positioned(
                      left: 12,
                      right: 12,
                      top: 10,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const SizedBox(width: 12),
                                const Icon(
                                  Icons.search_rounded,
                                  color: VanetColors.primaryBlue,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _searchCtrl,
                                    focusNode: _searchFocus,
                                    onChanged: _onSearchChanged,
                                    onSubmitted: (val) =>
                                        c.searchDestinations(val),
                                    textInputAction: TextInputAction.search,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Search destination or long-press map',
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding:
                                          EdgeInsets.symmetric(vertical: 12),
                                    ),
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                                if (c.isSearchingDestination)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 10),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                else if (_searchCtrl.text.isNotEmpty ||
                                    c.destination != null)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 19,
                                      color: VanetColors.textMuted,
                                    ),
                                    tooltip: 'Clear destination',
                                    onPressed: _clearNavigation,
                                  ),
                              ],
                            ),
                          ),
                          if (c.searchResults.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 6),
                              constraints: const BoxConstraints(maxHeight: 220),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: ListView.separated(
                                shrinkWrap: true,
                                padding: EdgeInsets.zero,
                                itemCount: c.searchResults.length,
                                separatorBuilder: (_, _) => const Divider(
                                  height: 1,
                                  color: VanetColors.border,
                                ),
                                itemBuilder: (_, i) {
                                  final item = c.searchResults[i];
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(
                                      Icons.location_on_rounded,
                                      color: VanetColors.primaryBlue,
                                      size: 20,
                                    ),
                                    title: Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    subtitle: Text(
                                      item.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    onTap: () => _pickSuggestion(item),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Bottom Sheet: Route Navigation / Vehicle Inspector / Alert / Ready
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: hasRouteSheet
                          ? _buildNavigationSheet(context, c, selectedRoute)
                          : (c.showVehicleInspector
                              ? _buildVehicleInspectorSheet(context, vehicle)
                              : (alert != null
                                  ? _buildAlertSheet(context, alert)
                                  : _buildOnlineSummarySheet(context, c))),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavigationSheet(
    BuildContext context,
    VanetController c,
    RouteOption? selected,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _handleBar(),
          const SizedBox(height: 8),
          if (c.isCalculatingRoutes) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Finding fastest & alternative routes...',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: VanetColors.textDark,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (c.routeError != null) ...[
            Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: VanetColors.alertRed),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    c.routeError!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: VanetColors.textDark,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _clearNavigation,
                  child: const Text('Clear'),
                ),
              ],
            ),
          ] else if (selected != null) ...[
            // Top ETA + Distance + Arrival Clock Time Row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            selected.etaText,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: selected.hasTraffic
                                  ? VanetColors.warningOrange
                                  : VanetColors.successGreen,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '(${selected.distanceText})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: VanetColors.textDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Arrive ~${selected.arrivalClockText} • To ${c.destinationLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: VanetColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh routes',
                  onPressed: c.refreshRoutes,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: VanetColors.primaryBlue,
                  ),
                ),
                IconButton(
                  tooltip: 'End route',
                  onPressed: _clearNavigation,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: VanetColors.textMuted,
                  ),
                ),
              ],
            ),

            if (c.lastRerouteReason != null) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: VanetColors.softBlueBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.alt_route_rounded,
                      size: 15,
                      color: VanetColors.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        c.lastRerouteReason!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: VanetColors.navyBar,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 10),

            // 2-3 Alternative Route Selector Cards
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(c.routeOptions.length, (i) {
                  final r = c.routeOptions[i];
                  final isSel = i == c.selectedRouteIndex;
                  final accent = r.hasTraffic
                      ? VanetColors.warningOrange
                      : VanetColors.primaryBlue;

                  return GestureDetector(
                    onTap: () => c.selectRoute(i),
                    child: Container(
                      width: 146,
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isSel
                            ? accent.withValues(alpha: 0.10)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSel ? accent : VanetColors.border,
                          width: isSel ? 1.8 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (r.isRecommended)
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 14,
                                  color: VanetColors.successGreen,
                                ),
                              Expanded(
                                child: Text(
                                  r.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isSel ? accent : VanetColors.textDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${r.etaText} • ${r.distanceText}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: VanetColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            r.hasTraffic
                                ? '${r.trafficHits} traffic spot(s)'
                                : r.summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: r.hasTraffic
                                  ? VanetColors.warningOrange
                                  : VanetColors.textMuted,
                              fontWeight: r.hasTraffic
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                GestureDetector(
                  onTap: c.toggleLiveReroute,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: c.liveRerouteEnabled
                          ? VanetColors.successGreenSoft
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.autorenew_rounded,
                          size: 13,
                          color: c.liveRerouteEnabled
                              ? VanetColors.successGreen
                              : VanetColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          c.liveRerouteEnabled
                              ? 'Live rerouting ON'
                              : 'Live rerouting OFF',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.liveRerouteEnabled
                                ? VanetColors.successGreen
                                : VanetColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${c.activeTrafficSpots.length} live traffic spot(s)',
                  style: const TextStyle(
                    fontSize: 11,
                    color: VanetColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOnlineSummarySheet(BuildContext context, VanetController c) {
    final acceptedPeers =
        c.connections.where((e) => e.status == 'accepted').toList();

    return GestureDetector(
      onTap: widget.onOpenConnectTab,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _handleBar(),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: VanetColors.softBlueBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.navigation_rounded,
                    color: VanetColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        acceptedPeers.isEmpty
                            ? 'No Friends Sharing Now'
                            : '${acceptedPeers.length} Friend(s) Sharing Live',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: VanetColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        c.shareWithAllFriends
                            ? 'You are sharing live to all friends'
                            : (c.locationSharingEnabled
                                ? 'Sharing with ${c.sharedFriendCount} selected friend(s)'
                                : 'Sharing stopped • Tap Start to share'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.locationSharingEnabled
                              ? VanetColors.successGreen
                              : VanetColors.textMuted,
                          fontWeight: c.locationSharingEnabled
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: c.toggleLocationSharing,
                  icon: Icon(
                    c.locationSharingEnabled
                        ? Icons.stop_rounded
                        : Icons.play_arrow_rounded,
                    size: 16,
                  ),
                  label: Text(c.locationSharingEnabled ? 'Stop' : 'Start'),
                  style: FilledButton.styleFrom(
                    backgroundColor: c.locationSharingEnabled
                        ? VanetColors.alertRed
                        : VanetColors.successGreen,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertSheet(BuildContext context, VanetAlertItem alert) {
    final isResolved = alert.severity == VanetAlertSeverity.resolved;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _handleBar(),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (isResolved
                          ? VanetColors.successGreen
                          : VanetColors.warningOrange)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isResolved
                      ? Icons.check_circle_rounded
                      : Icons.warning_rounded,
                  color: isResolved
                      ? VanetColors.successGreen
                      : VanetColors.warningOrange,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: VanetColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      alert.subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: VanetColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: VanetColors.primaryBlue,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  alert.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: VanetColors.textDark,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                alert.relativeTime,
                style: const TextStyle(
                  fontSize: 12,
                  color: VanetColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => _openAlertDetails(context),
            child: const Text('View alert'),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleInspectorSheet(
    BuildContext context,
    RealVehicleNode vehicle,
  ) {
    final trustPct = (vehicle.trustScore * 100).toStringAsFixed(0);
    final algo = widget.controller.pipeline.isHighThreat
        ? 'FrodoKEM PQ'
        : 'ASCON-AEAD 128';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _handleBar(),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: VanetColors.softBlueBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.directions_car_filled_rounded,
                  color: vehicle.isSelf
                      ? VanetColors.primaryBlue
                      : VanetColors.successGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vehicle.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: VanetColors.textDark,
                      ),
                    ),
                    Text(
                      '${vehicle.roadName} • ${vehicle.speedKmh} km/h',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: VanetColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: widget.controller.closeVehicleInspector,
                tooltip: 'Close',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _telemetryPill('Trust $trustPct%', VanetColors.successGreen),
              _telemetryPill(algo, VanetColors.primaryBlue),
              _telemetryPill('${vehicle.packetsSent} sent', VanetColors.navyBar),
            ],
          ),
          const SizedBox(height: 12),
          if (!vehicle.isSelf)
            ElevatedButton.icon(
              onPressed: () {
                _searchCtrl.text = vehicle.name;
                widget.controller
                    .routeToVehicle(widget.controller.selectedVehicleIndex);
              },
              icon: const Icon(Icons.directions_rounded, size: 18),
              label: Text('Real Road Route to ${vehicle.name}'),
            )
          else
            ElevatedButton.icon(
              onPressed: () async {
                final msgId = await widget.controller.sendEncryptedBeacon(
                  widget.controller.selectedVehicleIndex,
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Verified V2V message $msgId sent'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              icon: const Icon(Icons.lock_rounded, size: 18),
              label: const Text('Send Encrypted V2V Message'),
            ),
        ],
      ),
    );
  }

  Widget _handleBar() {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: const Color(0xFFCBD5E1),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _telemetryPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
