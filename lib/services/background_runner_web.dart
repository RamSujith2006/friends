import 'dart:js_interop';

@JS('vanetStartBackgroundWorker')
external void _startWorker(JSNumber intervalMs, JSFunction onTick);

@JS('vanetStopBackgroundWorker')
external void _stopWorker();

@JS('vanetRequestWakeLock')
external JSPromise<JSBoolean>? _requestWakeLock();

@JS('vanetReleaseWakeLock')
external void _releaseWakeLock();

@JS('vanetIsDocumentHidden')
external JSBoolean? _isDocumentHidden();

@JS('vanetNotificationPermission')
external JSString? _notificationPermission();

@JS('vanetRequestNotificationPermission')
external JSPromise<JSString>? _requestNotificationPermission();

@JS('vanetShowBackgroundNotification')
external JSPromise<JSBoolean>? _showBackgroundNotification(
  JSString title,
  JSString body,
  JSString tag,
);

@JS('vanetSaveLocal')
external void _saveLocal(JSString key, JSString value);

@JS('vanetLoadLocal')
external JSString? _loadLocal(JSString key);

@JS('vanetRemoveLocal')
external void _removeLocal(JSString key);

class BackgroundRunnerService {
  BackgroundRunnerService._();

  static void start({int intervalMs = 10000, void Function()? onTick}) {
    try {
      final cb = (JSAny? _) {
        onTick?.call();
      }.toJS;
      _startWorker(intervalMs.toJS, cb);
    } catch (_) {}
  }

  static void stop() {
    try {
      _stopWorker();
    } catch (_) {}
  }

  static Future<bool> requestWakeLock() async {
    try {
      final p = _requestWakeLock();
      if (p == null) return false;
      return (await p.toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  static Future<void> releaseWakeLock() async {
    try {
      _releaseWakeLock();
    } catch (_) {}
  }

  static bool get isDocumentHidden {
    try {
      return _isDocumentHidden()?.toDart ?? false;
    } catch (_) {
      return false;
    }
  }

  static String get notificationPermission {
    try {
      return _notificationPermission()?.toDart ?? 'default';
    } catch (_) {
      return 'default';
    }
  }

  static Future<String> refreshNotificationPermission() async =>
      notificationPermission;

  static Future<String> requestNotificationPermission() async {
    try {
      final p = _requestNotificationPermission();
      if (p == null) return 'unsupported';
      return (await p.toDart).toDart;
    } catch (_) {
      return 'denied';
    }
  }

  static Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
  }) async {
    try {
      final p = _showBackgroundNotification(
        title.toJS,
        body.toJS,
        (tag ?? 'vanet-alert').toJS,
      );
      if (p == null) return false;
      return (await p.toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  static Future<void> syncNativeMonitor({
    required String dbUrl,
    required String idToken,
    required String emailKey,
    required String friendUid,
  }) async {}

  static Future<void> stopNativeMonitor() async {}

  static void saveLocal(String key, String value) {
    try {
      _saveLocal(key.toJS, value.toJS);
    } catch (_) {}
  }

  static String loadLocal(String key) {
    try {
      return _loadLocal(key.toJS)?.toDart ?? '';
    } catch (_) {
      return '';
    }
  }

  static void removeLocal(String key) {
    try {
      _removeLocal(key.toJS);
    } catch (_) {}
  }
}
