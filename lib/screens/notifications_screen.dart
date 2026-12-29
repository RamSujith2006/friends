import 'package:flutter/material.dart';
import '../state/vanet_controller.dart';
import '../theme/vanet_theme.dart';
import '../widgets/satellite_map_view.dart';
import 'alert_details_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.controller,
    required this.onSelectTab,
  });

  final VanetController controller;
  final ValueChanged<int> onSelectTab;

  Future<void> _deleteAlert(BuildContext context, String alertId) async {
    await controller.deleteAlert(alertId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notification deleted'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Notifications'),
        content: const Text(
          'Delete all notifications from your list?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: VanetColors.alertRed,
              minimumSize: const Size(100, 40),
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.clearAllAlerts();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All notifications cleared'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _openAlert(BuildContext context, int index) {
    final alert = controller.alerts[index];
    controller.selectAlert(index);
    if (alert.id.startsWith('SHR-')) {
      onSelectTab(0);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlertDetailsScreen(
          controller: controller,
          onSelectTab: onSelectTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final allAlerts = controller.alerts;
        final notifGranted = controller.notificationPermission == 'granted';

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Row(
              children: [
                Icon(Icons.notifications_none_rounded, size: 22),
                SizedBox(width: 10),
                Text('Notifications'),
              ],
            ),
            actions: [
              if (controller.unreadAlertCount > 0)
                TextButton(
                  onPressed: controller.markAllAlertsRead,
                  child: const Text(
                    'Mark read',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (allAlerts.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _confirmClearAll(context),
                  icon: const Icon(
                    Icons.delete_sweep_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  
                  label: const Text(
                    'Clear all',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              Container(
                width: double.infinity,
                color: notifGranted
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFEFF6FF),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Icon(
                      notifGranted
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_paused_rounded,
                      size: 18,
                      color: notifGranted
                          ? VanetColors.successGreen
                          : VanetColors.primaryBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        notifGranted
                            ? 'Outside-app notifications active for friend location sharing'
                            : 'Enable notifications to get alerts outside the app when a friend shares location',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: VanetColors.textDark,
                        ),
                      ),
                    ),
                    if (!notifGranted)
                      TextButton(
                        onPressed: () async {
                          final perm = await controller
                              .requestBackgroundNotificationPermission();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                perm == 'granted'
                                    ? 'Outside-app notifications enabled!'
                                    : 'Notification permission: $perm',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: const Text('Enable'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: allAlerts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                Icons.notifications_off_outlined,
                                size: 46,
                                color: VanetColors.textMuted,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No notifications yet',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: VanetColors.textDark,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'You will get a notification here and outside the app when a friend starts sharing their live location.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: VanetColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: allAlerts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final alert = allAlerts[index];
                          final isShare = alert.id.startsWith('SHR-');
                          final isResolved =
                              alert.severity == VanetAlertSeverity.resolved;
                          final isHighlighted = alert.showMapPreview || !alert.isRead;

                          return Material(
                            color: isHighlighted
                                ? VanetColors.highlightCardBg
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              onTap: () => _openAlert(context, index),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isHighlighted
                                        ? const Color(0xFFBFDBFE)
                                        : VanetColors.border,
                                  ),
                                ),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _NotificationIcon(
                                          isShare: isShare,
                                          isResolved: isResolved,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      alert.title,
                                                      style: const TextStyle(
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: VanetColors
                                                            .textDark,
                                                      ),
                                                    ),
                                                  ),
                                                  if (!alert.isRead)
                                                    Container(
                                                      width: 8,
                                                      height: 8,
                                                      margin:
                                                          const EdgeInsets.only(
                                                        left: 6,
                                                      ),
                                                      decoration:
                                                          const BoxDecoration(
                                                        color: VanetColors
                                                            .primaryBlue,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 5),
                                              Row(
                                                children: [
                                                  const Icon(
                                                    Icons.location_on_outlined,
                                                    size: 15,
                                                    color:
                                                        VanetColors.textMuted,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Expanded(
                                                    child: Text(
                                                      alert.location,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        color: VanetColors
                                                            .textMuted,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  const Icon(
                                                    Icons.access_time_rounded,
                                                    size: 14,
                                                    color:
                                                        VanetColors.textMuted,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    alert.relativeTime,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                      color:
                                                          VanetColors.textMuted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              _deleteAlert(context, alert.id),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: VanetColors.alertRed,
                                            size: 20,
                                          ),
                                          tooltip: 'Delete notification',
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: VanetColors.textMuted,
                                        ),
                                      ],
                                    ),
                                    if (alert.showMapPreview) ...[
                                      const SizedBox(height: 12),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: SizedBox(
                                          height: 125,
                                          child: SatelliteMapView(
                                            center: alert.pinLatLng,
                                            primaryRoute:
                                                controller.primaryRoute,
                                            secondaryRoute:
                                                controller.secondaryRoute,
                                            vehicles: controller.vehicles,
                                            alertPin: alert.pinLatLng,
                                            isSatellite:
                                                controller.satelliteView,
                                            zoom: 17.2,
                                            showVehicles: true,
                                            showV2VLinks: false,
                                            showMapControls: false,
                                            interactive: false,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationIcon extends StatelessWidget {
  const _NotificationIcon({
    required this.isShare,
    required this.isResolved,
  });

  final bool isShare;
  final bool isResolved;

  @override
  Widget build(BuildContext context) {
    if (isShare) {
      return Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          color: Color(0xFFDBEAFE),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.share_location_rounded,
          color: Color(0xFF1D4ED8),
          size: 19,
        ),
      );
    }

    if (isResolved) {
      return Container(
        width: 30,
        height: 30,
        decoration: const BoxDecoration(
          color: VanetColors.successGreen,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check, color: Colors.white, size: 18),
      );
    }

    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: VanetColors.warningOrange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(
        Icons.notifications_rounded,
        color: VanetColors.warningOrange,
        size: 19,
      ),
    );
  }
}
