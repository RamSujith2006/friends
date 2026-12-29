import 'package:flutter/material.dart';
import '../state/vanet_controller.dart';
import '../theme/vanet_theme.dart';
import 'connections_screen.dart';
import 'login_screen.dart';
import 'map_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';

class VanetShell extends StatefulWidget {
  const VanetShell({super.key, required this.controller});

  final VanetController controller;

  @override
  State<VanetShell> createState() => _VanetShellState();
}

class _VanetShellState extends State<VanetShell> with WidgetsBindingObserver {
  int _currentTab = 0;
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.controller.onAppLifecycleChanged(state);
  }

  void _setTab(int index) {
    setState(() => _currentTab = index);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (widget.controller.isCheckingSession) {
          return Scaffold(
            backgroundColor: VanetColors.background,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 84,
                      height: 84,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Friends Live Sharing',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: VanetColors.navyBar,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ],
              ),
            ),
          );
        }

        if (!widget.controller.isLoggedIn) {
          _wasLoggedIn = false;
          _currentTab = 0;
          return LoginScreen(controller: widget.controller);
        }

        if (!_wasLoggedIn) {
          _wasLoggedIn = true;
          _currentTab = 0;
        }

        final unread = widget.controller.unreadAlertCount;
        final pendingPeers = widget.controller.pendingIncomingCount;

        return Scaffold(
          body: IndexedStack(
            index: _currentTab,
            children: [
              MapScreen(
                controller: widget.controller,
                onOpenAlertsTab: () => _setTab(2),
                onOpenConnectTab: () => _setTab(1),
                onNavigateTab: _setTab,
              ),
              ConnectionsScreen(
                controller: widget.controller,
                onOpenMap: () => _setTab(0),
                onOpenAlerts: () => _setTab(2),
                onOpenSettings: () => _setTab(3),
              ),
              NotificationsScreen(
                controller: widget.controller,
                onSelectTab: _setTab,
              ),
              ProfileScreen(controller: widget.controller),
            ],
          ),
          bottomNavigationBar: _ModernBottomNav(
            currentIndex: _currentTab,
            pendingPeers: pendingPeers,
            unreadAlerts: unread,
            onTap: _setTab,
          ),
        );
      },
    );
  }
}

class _ModernBottomNav extends StatelessWidget {
  const _ModernBottomNav({
    required this.currentIndex,
    required this.pendingPeers,
    required this.unreadAlerts,
    required this.onTap,
  });

  final int currentIndex;
  final int pendingPeers;
  final int unreadAlerts;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        icon: Icons.location_on_outlined,
        selectedIcon: Icons.location_on_rounded,
        label: 'Map',
        badge: 0,
      ),
      (
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups_rounded,
        label: 'Friends',
        badge: pendingPeers,
      ),
      (
        icon: Icons.notifications_none_rounded,
        selectedIcon: Icons.notifications_rounded,
        label: 'Alerts',
        badge: unreadAlerts,
      ),
      (
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: 'Settings',
        badge: 0,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final selected = i == currentIndex;
              final activeColor = const Color(0xFF0B43B8);
              final inactiveColor = const Color(0xFF0F172A);
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFFE3EFFF)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Badge(
                                isLabelVisible: item.badge > 0,
                                backgroundColor: const Color(0xFFEE1D23),
                                textColor: Colors.white,
                                label: Text(
                                  '${item.badge}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: Icon(
                                  selected ? item.selectedIcon : item.icon,
                                  size: 24,
                                  color: selected ? activeColor : inactiveColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected ? activeColor : inactiveColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          Positioned(
                            bottom: 0,
                            child: Container(
                              width: 52,
                              height: 3.5,
                              decoration: BoxDecoration(
                                color: activeColor,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
