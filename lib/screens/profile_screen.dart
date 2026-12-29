import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_download_service.dart';
import '../state/vanet_controller.dart';
import '../theme/vanet_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.controller,
    this.showWebDownloadCardsForTest,
  });

  final VanetController controller;
  final bool? showWebDownloadCardsForTest;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _confirmAndLogout(BuildContext context, VanetController c) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out'),
        content: Text(
          'Sign out of ${c.userEmail.isEmpty ? "your account" : c.userEmail} and pause live location sharing?',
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
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await c.signOut();
    }
  }

  Future<void> _showDownloadAppDialog(BuildContext context) async {
    String? statusText;
    bool statusIsError = false;
    String? copyLabel;
    String? copyValue;
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> runApkDownload() async {
              if (busy) return;
              const path = '/downloads/vanet-livetrack.apk';
              const filename = 'vanet-livetrack.apk';
              const buildCommand = 'flutter build apk --release';

              setDialogState(() {
                busy = true;
                statusIsError = false;
                statusText = 'Checking $filename package...';
                copyLabel = null;
                copyValue = null;
              });

              final started = AppDownloadService.isWeb
                  ? await AppDownloadService.downloadArtifact(path, filename)
                  : false;
              if (!ctx.mounted) return;

              setDialogState(() {
                busy = false;
                if (started) {
                  statusIsError = false;
                  statusText = 'Downloading $filename for Android Phone...';
                } else if (!AppDownloadService.isWeb) {
                  statusIsError = false;
                  statusText =
                      'This device is already running the installed app. To build an Android APK, run: $buildCommand';
                  copyLabel = 'Copy Build Command';
                  copyValue = buildCommand;
                } else {
                  statusIsError = true;
                  statusText =
                      'Unable to start $filename download right now. Please refresh and try again.';
                }
              });
            }

            final shareUrl = AppDownloadService.shareableAppUrl;

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Download Friends Live Sharing',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: VanetColors.textDark,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Android APK package',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: VanetColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Close',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: const Icon(
                                    Icons.android_rounded,
                                    color: Color(0xFF15803D),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Android APK',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: VanetColors.textDark,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Install the native app with 24/7 background GPS sharing.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: VanetColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: busy ? null : runApkDownload,
                              icon: const Icon(Icons.download_rounded, size: 19),
                              label: const Text('Download Android APK'),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF1456C6),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 42),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (statusText != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: statusIsError
                                ? const Color(0xFFFFF7ED)
                                : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: statusIsError
                                  ? const Color(0xFFFED7AA)
                                  : const Color(0xFFBFDBFE),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                statusText!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: statusIsError
                                      ? const Color(0xFF9A3412)
                                      : const Color(0xFF1E3A8A),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (copyValue != null && copyLabel != null) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: copyValue!),
                                    );
                                    setDialogState(() {
                                      statusText = 'Copied: $copyValue';
                                      statusIsError = false;
                                    });
                                  },
                                  icon: const Icon(Icons.copy_rounded, size: 15),
                                  label: Text(copyLabel!),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 34),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (shareUrl.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: VanetColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.link_rounded,
                                size: 18,
                                color: VanetColors.textMuted,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  shareUrl,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: VanetColors.textMuted,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: shareUrl),
                                  );
                                  setDialogState(() {
                                    statusIsError = false;
                                    statusText =
                                        'App link copied — open it on your phone or desktop to install.';
                                    copyLabel = null;
                                    copyValue = null;
                                  });
                                },
                                icon: const Icon(Icons.copy_rounded, size: 15),
                                label: const Text('Copy Link'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showEditNameDialog(
    BuildContext context,
    VanetController c,
  ) async {
    final ctrl = TextEditingController(text: c.userName);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'Enter your name',
            prefixIcon: Icon(Icons.person_outline_rounded),
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null && saved.trim().isNotEmpty) {
      await c.updateUserName(saved);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Name updated to ${saved.trim()}'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _showAvatarPickerSheet(
    BuildContext context,
    VanetController c,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return AnimatedBuilder(
          animation: c,
          builder: (ctx, _) {
            final currentKey = c.userAvatarIcon;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF1D4ED8),
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            iconForAvatarKey(currentKey),
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Choose Your Map Logo',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: VanetColors.textDark,
                                ),
                              ),
                              SizedBox(height: 1),
                              Text(
                                'Shown on your pin and to friends on the map',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: VanetColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: kVehicleAvatarOptions.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.0,
                      ),
                      itemBuilder: (_, idx) {
                        final opt = kVehicleAvatarOptions[idx];
                        final selected = opt.key == currentKey;
                        return InkWell(
                          onTap: () {
                            c.setUserAvatarIcon(opt.key);
                            Navigator.of(sheetCtx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Map logo changed to ${opt.label}',
                                ),
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFFE0EEFF)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? const Color(0xFF1D4ED8)
                                    : const Color(0xFFE2E8F0),
                                width: selected ? 2.0 : 1.0,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  opt.icon,
                                  size: 26,
                                  color: selected
                                      ? const Color(0xFF0B43B8)
                                      : const Color(0xFF334155),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  opt.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: selected
                                        ? const Color(0xFF0B43B8)
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDownloadAppCard(BuildContext context) {
    return _buildCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 460;
          final headerRow = Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.download_for_offline_rounded,
                  color: Color(0xFF1456C6),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Download App',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: VanetColors.textDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Download the Friends Live Sharing Android APK',
                      style: TextStyle(
                        fontSize: 12,
                        color: VanetColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final downloadButton = FilledButton.icon(
            onPressed: () => _showDownloadAppDialog(context),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download App'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1456C6),
              foregroundColor: Colors.white,
              minimumSize: Size(isCompact ? double.infinity : 0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerRow,
                const SizedBox(height: 12),
                downloadButton,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: headerRow),
              const SizedBox(width: 12),
              downloadButton,
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;

        return Scaffold(
          backgroundColor: const Color(0xFFF1F5FA),
          body: Column(
            children: [
              // Rich Blue Gradient Header matching reference
              _buildGradientHeader(context, c),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                  children: [
                    // Driver & Vehicle Card
                    _buildCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () => _showAvatarPickerSheet(context, c),
                            borderRadius: BorderRadius.circular(12),
                            child: Tooltip(
                              message: 'Tap to change map logo',
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F0FE),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFBFDBFE),
                                        ),
                                      ),
                                      child: Icon(
                                        iconForAvatarKey(c.userAvatarIcon),
                                        color: const Color(0xFF0E3A75),
                                        size: 25,
                                      ),
                                    ),
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 19,
                                        height: 19,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0B43B8),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 1.8,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.edit_rounded,
                                          size: 10,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        c.userName.isEmpty
                                            ? 'User'
                                            : c.userName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: VanetColors.textDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    InkWell(
                                      onTap: () =>
                                          _showEditNameDialog(context, c),
                                      borderRadius: BorderRadius.circular(12),
                                      child: const Padding(
                                        padding: EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.edit_rounded,
                                          size: 16,
                                          color: VanetColors.primaryBlue,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${c.userEmail}  •  ${c.currentAreaLabel}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: VanetColors.textMuted,
                                  ),
                                ),
                                if (c.myFriendUid.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(text: c.myFriendUid),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Copied your UID: ${c.myFriendUid}',
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: VanetColors.softBlueBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'UID: ${c.myFriendUid}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: VanetColors.navyBar,
                                              fontFamily: 'monospace',
                                              letterSpacing: 1.5,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const Icon(
                                            Icons.copy_rounded,
                                            size: 13,
                                            color: VanetColors.primaryBlue,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: VanetColors.textMuted,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Toggles Card with colored rounded icons
                    _buildCard(
                      padding: EdgeInsets.zero,
                      child: Material(
                        color: Colors.transparent,
                        child: Column(
                          children: [
                            _buildIconSwitchTile(
                              icon: Icons.sync_rounded,
                              iconBg: const Color(0xFFDCFCE7),
                              iconColor: const Color(0xFF15803D),
                              title: 'Run Monitoring in Background',
                              subtitle: c.backgroundMonitoringEnabled
                                  ? 'Active (${c.backgroundCycleCount} bg cycles • Android FG service & Web Worker)'
                                  : 'Paused when minimized',
                              value: c.backgroundMonitoringEnabled,
                              onChanged: (_) => c.toggleBackgroundMonitoring(),
                            ),
                            const Divider(height: 1, color: VanetColors.border),
                            _buildIconSwitchTile(
                              icon: Icons.notifications_active_rounded,
                              iconBg: const Color(0xFFFEF3C7),
                              iconColor: const Color(0xFFD97706),
                              title: 'Background Alerts & Notifications',
                              subtitle: c.backgroundNotificationsEnabled
                                  ? 'Alert permission: ${c.notificationPermission} • Fires while minimized'
                                  : 'Background OS notifications disabled',
                              value: c.backgroundNotificationsEnabled,
                              onChanged: (_) =>
                                  c.toggleBackgroundNotifications(),
                            ),
                            const Divider(height: 1, color: VanetColors.border),
                            _buildIconSwitchTile(
                              icon: Icons.location_on_rounded,
                              iconBg: const Color(0xFFEDE9FE),
                              iconColor: const Color(0xFF6D28D9),
                              title: 'Two-Way GPS Location Sharing',
                              subtitle:
                                  'Share your real GPS with all live app users',
                              value: c.locationSharingEnabled,
                              onChanged: (_) => c.toggleLocationSharing(),
                            ),
                            const Divider(height: 1, color: VanetColors.border),
                            _buildIconSwitchTile(
                              icon: Icons.add_road_rounded,
                              iconBg: const Color(0xFFFFEDD5),
                              iconColor: const Color(0xFFEA580C),
                              title: 'Road Corridor Overlay',
                              subtitle: 'Show local street routes',
                              value: c.trafficLayerEnabled,
                              onChanged: (_) => c.toggleTrafficLayer(),
                            ),
                            const Divider(height: 1, color: VanetColors.border),
                            _buildIconSwitchTile(
                              icon: Icons.map_rounded,
                              iconBg: const Color(0xFFDCFCE7),
                              iconColor: const Color(0xFF16A34A),
                              title: 'Satellite Map View',
                              subtitle: 'Aerial satellite imagery vs street map',
                              value: c.satelliteView,
                              onChanged: (_) => c.toggleMapStyle(),
                            ),
                            const Divider(height: 1, color: VanetColors.border),
                            _buildIconSwitchTile(
                              icon: Icons.gps_fixed_rounded,
                              iconBg: const Color(0xFFDBEAFE),
                              iconColor: const Color(0xFF2563EB),
                              title: 'Follow Selected Vehicle',
                              subtitle: 'Auto-track selected car on map',
                              value: c.followSelectedVehicle,
                              onChanged: (_) => c.toggleFollowVehicle(),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Web-only: Browser limitation notice + Download App button (hidden in APK!)
                    if (widget.showWebDownloadCardsForTest ??
                        AppDownloadService.isWeb) ...[
                      _buildCard(
                        padding: const EdgeInsets.all(14),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: VanetColors.warningOrange,
                              size: 22,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Running Outside the App Requires APK',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: VanetColors.textDark,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Browsers (Chrome/Safari) freeze web tabs when you press Home or lock your phone. Install the native Android APK below so the foreground GPS service keeps running 24/7.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: VanetColors.textMuted,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildDownloadAppCard(context),
                      const SizedBox(height: 12),
                    ] else ...[
                      _buildCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.battery_saver_rounded,
                                  color: VanetColors.successGreen,
                                  size: 22,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Keep Running Outside the App',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: VanetColors.textDark,
                                        ),
                                      ),
                                      SizedBox(height: 3),
                                      Text(
                                        'In Android App Settings, set Location → "Allow all the time" and Battery → "Unrestricted" so the foreground service stays alive when you exit the app.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: VanetColors.textMuted,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () => c.openDeviceAppSettings(),
                              icon: const Icon(
                                Icons.settings_applications_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'Open Location & Battery Settings',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Log Out Button
                    OutlinedButton.icon(
                      onPressed: () => _confirmAndLogout(context, c),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Log Out'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: VanetColors.alertRed,
                        side: const BorderSide(
                          color: VanetColors.alertRed,
                        ),
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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

  Widget _buildGradientHeader(BuildContext context, VanetController c) {
    final topPad = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, topPad + 10, 12, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0A3984),
            Color(0xFF1456C6),
            Color(0xFF1C6AE6),
          ],
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.menu_rounded, color: Colors.white, size: 22),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Settings & Profile',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => _confirmAndLogout(context, c),
            icon: const Icon(
              Icons.logout_rounded,
              color: Colors.white,
              size: 18,
            ),
            label: const Text(
              'Log Out',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required Widget child,
    required EdgeInsetsGeometry padding,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3EAF4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      padding: padding,
      child: child,
    );
  }

  Widget _buildIconSwitchTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: VanetColors.textDark,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: VanetColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF2563EB),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFD1D5DB),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
