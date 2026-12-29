import 'package:flutter/services.dart';

class BackgroundRunnerService {
  BackgroundRunnerService._();

  static const MethodChannel _notifChannel =
      MethodChannel('vanet_livetrack/notifications');
  static String _cachedPermission = 'default';

  static void start({int intervalMs = 10000, void Function()? onTick}) {}
  static void stop() {}
  static Future<bool> requestWakeLock() async => false;
  static Future<void> releaseWakeLock() async {}
  static bool get isDocumentHidden => false;
  static String get notificationPermission => _cachedPermission;

  static Future<String> refreshNotificationPermission() async {
    try {
      final res = await _notifChannel.invokeMethod<String>('getPermission');
      _cachedPermission = res ?? 'default';
    } catch (_) {
      _cachedPermission = 'default';
    }
    return _cachedPermission;
  }

  static Future<String> requestNotificationPermission() async {
    try {
      final res = await _notifChannel.invokeMethod<String>('requestPermission');
      _cachedPermission = res ?? 'default';
    } catch (_) {
      _cachedPermission = 'default';
    }
    return _cachedPermission;
  }

  static Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async {
    try {
      final res = await _notifChannel.invokeMethod<bool>(
        'showNotification',
        {
          'title': title,
          'body': body,
          'tag': tag ?? 'vanet-share',
        },
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> syncNativeMonitor({
    required String dbUrl,
    required String idToken,
    required String emailKey,
    required String friendUid,
  }) async {
    try {
      await _notifChannel.invokeMethod<bool>(
        'startBackgroundMonitor',
        {
          'dbUrl': dbUrl,
          'idToken': idToken,
          'emailKey': emailKey,
          'friendUid': friendUid,
        },
      );
    } catch (_) {}
  }

  static Future<void> stopNativeMonitor() async {
    try {
      await _notifChannel.invokeMethod<bool>('stopBackgroundMonitor');
    } catch (_) {}
  }

  static void saveLocal(String key, String value) {}
  static String loadLocal(String key) => '';
  static void removeLocal(String key) {}
}
