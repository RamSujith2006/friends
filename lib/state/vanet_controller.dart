import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/vanet_data.dart';
import '../services/authentication_service.dart';
import '../services/background_runner_service.dart';
import '../services/data_collection_service.dart';
import '../services/firebase_sync_service.dart';
import '../services/key_generation_service.dart';
import '../services/key_retrieval_service.dart';
import '../services/message_service.dart';
import '../services/real_location_service.dart';
import '../services/routing_service.dart';
import '../services/vanet_security_pipeline_service.dart';
import '../theme/vanet_theme.dart';

enum VanetAlertSeverity { warning, failed, resolved }

class VehicleAvatarOption {
  final String key;
  final String label;
  final IconData icon;

  const VehicleAvatarOption({
    required this.key,
    required this.label,
    required this.icon,
  });
}

const List<VehicleAvatarOption> kVehicleAvatarOptions = [
  VehicleAvatarOption(
    key: 'car',
    label: 'Car',
    icon: Icons.directions_car_filled_rounded,
  ),
  VehicleAvatarOption(
    key: 'bike',
    label: 'Bike',
    icon: Icons.two_wheeler_rounded,
  ),
  VehicleAvatarOption(
    key: 'scooter',
    label: 'Scooter',
    icon: Icons.electric_scooter_rounded,
  ),
  VehicleAvatarOption(
    key: 'bus',
    label: 'Bus',
    icon: Icons.directions_bus_filled_rounded,
  ),
  VehicleAvatarOption(
    key: 'truck',
    label: 'Truck',
    icon: Icons.local_shipping_rounded,
  ),
  VehicleAvatarOption(
    key: 'taxi',
    label: 'Taxi',
    icon: Icons.local_taxi_rounded,
  ),
  VehicleAvatarOption(
    key: 'walk',
    label: 'Walk',
    icon: Icons.directions_walk_rounded,
  ),
  VehicleAvatarOption(
    key: 'person',
    label: 'Person',
    icon: Icons.person_rounded,
  ),
  VehicleAvatarOption(
    key: 'home',
    label: 'Home',
    icon: Icons.home_rounded,
  ),
  VehicleAvatarOption(
    key: 'star',
    label: 'Star',
    icon: Icons.star_rounded,
  ),
  VehicleAvatarOption(
    key: 'heart',
    label: 'Heart',
    icon: Icons.favorite_rounded,
  ),
  VehicleAvatarOption(
    key: 'pin',
    label: 'Pin',
    icon: Icons.location_on_rounded,
  ),
];

IconData iconForAvatarKey(String key) {
  for (final opt in kVehicleAvatarOptions) {
    if (opt.key == key) return opt.icon;
  }
  return Icons.directions_car_filled_rounded;
}

class RealVehicleNode {
  final String id;
  final String name;
  final String email;
  final bool isSelf;
  final LatLng position;
  final double headingRad;
  final int speedKmh;
  final Color bodyColor;
  final bool isTrusted;
  final double trustScore;
  final AuthMethod authMethod;
  final int packetsSent;
  final String roadName;
  final int stationarySeconds;
  final bool isInTraffic;
  final String avatarIcon;

  const RealVehicleNode({
    required this.id,
    required this.name,
    required this.email,
    required this.isSelf,
    required this.position,
    required this.headingRad,
    required this.speedKmh,
    required this.bodyColor,
    required this.isTrusted,
    required this.trustScore,
    required this.authMethod,
    required this.packetsSent,
    required this.roadName,
    this.stationarySeconds = 0,
    this.isInTraffic = false,
    this.avatarIcon = 'car',
  });
}

class VanetAlertItem {
  final String id;
  final String title;
  final String subtitle;
  final String bannerTitle;
  final String location;
  final DateTime createdAt;
  final String vehicleId;
  final String detailMessage;
  final LatLng pinLatLng;
  final VanetAlertSeverity severity;
  final bool showMapPreview;
  final bool isRead;

  const VanetAlertItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.bannerTitle,
    required this.location,
    required this.createdAt,
    required this.vehicleId,
    required this.detailMessage,
    required this.pinLatLng,
    required this.severity,
    this.showMapPreview = false,
    this.isRead = false,
  });

  VanetAlertItem copyWith({
    String? title,
    String? subtitle,
    String? bannerTitle,
    String? location,
    String? detailMessage,
    LatLng? pinLatLng,
    VanetAlertSeverity? severity,
    bool? isRead,
  }) {
    return VanetAlertItem(
      id: id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      bannerTitle: bannerTitle ?? this.bannerTitle,
      location: location ?? this.location,
      createdAt: createdAt,
      vehicleId: vehicleId,
      detailMessage: detailMessage ?? this.detailMessage,
      pinLatLng: pinLatLng ?? this.pinLatLng,
      severity: severity ?? this.severity,
      showMapPreview: showMapPreview,
      isRead: isRead ?? this.isRead,
    );
  }

  String get relativeTime {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    return '${diff.inHours} hr ago';
  }

  String get formattedClockTime {
    final hour24 = createdAt.hour;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final min = createdAt.minute.toString().padLeft(2, '0');
    return 'Today, $hour12:$min $period';
  }
}

class VanetController extends ChangeNotifier {
  VanetController({bool skipFirebaseInit = false})
      : _skipFirebaseInit = skipFirebaseInit {
    _keyService = KeyGenerationService();
    _authService = AuthenticationService(keyService: _keyService);
    _keyRetrievalService = KeyRetrievalService(keyService: _keyService);
    _runPipelineInternal(forceHighThreat: false);

    if (skipFirebaseInit) {
      _isCheckingSession = false;
    } else {
      _notificationPermission = BackgroundRunnerService.notificationPermission;
      _initFirebaseAndLocation();
    }
  }

  final bool _skipFirebaseInit;
  final DataCollectionService _dataService = DataCollectionService();
  final VanetSecurityPipelineService _pipelineService =
      VanetSecurityPipelineService();
  late final KeyGenerationService _keyService;
  late final AuthenticationService _authService;
  late final KeyRetrievalService _keyRetrievalService;
  final MessageService _messageService = MessageService();
  final FirebaseSyncService _firebaseSync = FirebaseSyncService();
  final RealLocationService _realLocationService = RealLocationService();
  final RoutingService _routingService = RoutingService();

  StreamSubscription<DatabaseEvent>? _reqSub;
  StreamSubscription<DatabaseEvent>? _respSub;
  StreamSubscription<DatabaseEvent>? _allLocSub;
  StreamSubscription<DatabaseEvent>? _friendsSub;
  StreamSubscription<DatabaseEvent>? _inFriendReqSub;
  StreamSubscription<DatabaseEvent>? _outFriendReqSub;
  StreamSubscription<DatabaseEvent>? _msgSub;
  StreamSubscription<dynamic>? _gpsSub;
  StreamSubscription<User?>? _authSub;
  Timer? _bgHeartbeatTimer;

  // User session (Gmail / Google) + Unique 6-digit Friend UID
  bool _isCheckingSession = true;
  bool _isLoggedIn = false;
  String _uid = '';
  String _myFriendUid = '';
  String _userName = '';
  String _userEmail = '';
  bool _locationSharingEnabled = false; // Global flag (true if sharing to all or >=1 friend)
  bool _shareWithAllFriends = false;
  final Set<String> _sharedFriendUids = {};
  int _sharingPrefsVersion = 0;
  String _userAvatarIcon = 'car';

  // Friends & UID Search State
  List<FriendProfile> _friends = const [];
  List<FriendRequestRecord> _incomingFriendRequests = const [];
  List<FriendRequestRecord> _outgoingFriendRequests = const [];
  FriendProfile? _searchedFriend;
  bool _isSearchingFriendUid = false;
  String? _friendSearchMessage;

  // Real Map & OpenStreetMap Road Data
  LatLng _mapCenter = const LatLng(13.0827, 80.2707);
  LatLng? _userGpsLocation;
  double _userHeadingRad = 0.0;
  int _userSpeedKmh = 0;
  double _prevSpeedKmh = 0.0;
  DateTime _prevSpeedAt = DateTime.now();
  double _accelerationMs2 = 0.0;
  bool _brakeActivated = false;
  String _emergencyMessage = 'None';
  int _userPacketsSent = 0;
  int _successfulMessages = 10;
  int _failedMessages = 0;
  int _anomalousPackets = 0;

  List<LatLng> _primaryRoute = const [];
  List<LatLng> _secondaryRoute = const [];
  List<RealRoadSegment> _realRoads = const [];
  String? _selectedRoadId;
  String _primaryRoadName = 'Locating road...';
  String _currentAreaLabel = 'Locating real road...';
  bool _locatingGps = false;
  bool _hasResolvedRealLocation = false;

  bool _satelliteView = true;
  bool _useGoogleMaps = false;
  bool _trafficLayerEnabled = true;
  bool _followSelectedVehicle = false;
  bool _showVehicleInspector = false;
  double _zoomLevel = 16.5;
  int _selectedVehicleIndex = 0;
  int _selectedAlertIndex = 0;

  // Traffic-Aware Routing & Live Rerouting State
  LatLng? _destination;
  String _destinationLabel = '';
  bool _isSearchingDestination = false;
  bool _hasSearchedDestination = false;
  int _searchRequestSeq = 0;
  List<DestinationSuggestion> _searchResults = const [];
  bool _isCalculatingRoutes = false;
  String? _routeError;
  List<RouteOption> _routeOptions = const [];
  int _selectedRouteIndex = 0;
  bool _liveRerouteEnabled = true;
  int _rerouteCount = 0;
  String? _lastRerouteReason;
  DateTime? _lastRerouteAt;

  // Real road routes connecting You -> each online peer vehicle (NO straight lines!)
  final Map<String, RouteOption> _peerRoadRoutes = {};
  final Map<String, DateTime> _peerRouteUpdatedAt = {};
  final Map<String, LatLng> _peerRouteOrigin = {};
  final Map<String, LatLng> _peerRouteTarget = {};
  final Set<String> _peerRouteFetching = {};

  // Background Execution State
  bool _backgroundMonitoringEnabled = true;
  bool _backgroundNotificationsEnabled = true;
  String _notificationPermission = 'default';
  bool _isAppInBackground = false;
  bool _wakeLockActive = false;
  int _backgroundCycleCount = 0;
  DateTime? _lastBackgroundTick;

  // VANET Security Pipeline State (matches uploaded architecture diagram)
  bool _isMonitoring = true;
  int _activeMessages = 0;
  late VanetPipelineSnapshot _pipeline;

  static const int _onlineFreshnessMs = 120 * 1000; // 2 minutes (background-safe)
  static const int autoTrafficSeconds = 60; // 1 minute stationary -> Traffic!
  static const double stationaryRadiusMeters = 30.0; // Within 30m = same spot!
  static const Distance _geoDistance = Distance();

  final Map<String, Map<String, dynamic>> _rawPeerLocations = {};
  Timer? _stationaryCheckTimer;
  List<ConnectionRecord> _connections = [];
  final List<TrafficCheckRequest> _outgoingTrafficRequests = [];
  final List<TrafficCheckRequest> _incomingTrafficRequests = [];
  List<VanetAlertItem> _alerts = [];
  final Set<String> _dismissedAlertIds = {};
  final Set<String> _notifiedSharingFriendKeys = {};
  final List<String> _logs = [];

  Future<void> _initFirebaseAndLocation() async {
    try {
      final ready = await _firebaseSync.initialize();
      if (ready) {
        _addLog('Connected to Firebase Cloud (vehicle-25ed0)');
        final current = await _firebaseSync.waitForInitialUser();
        if (current != null && (current.email?.isNotEmpty ?? false)) {
          _activateAuthenticatedUser(current);
        }

        _authSub?.cancel();
        _authSub = _firebaseSync.authStateChanges().listen((user) {
          if (user != null &&
              (user.email?.isNotEmpty ?? false) &&
              !_isLoggedIn) {
            _activateAuthenticatedUser(user);
            notifyListeners();
          }
        });
      }
    } finally {
      _isCheckingSession = false;
      notifyListeners();
    }
    await refreshRealLocation();
    _syncBackgroundRunner();
  }

  void _activateAuthenticatedUser(User user) {
    final email = user.email!.trim().toLowerCase();
    final fallbackName = (user.displayName?.trim().isNotEmpty ?? false)
        ? user.displayName!.trim()
        : email.split('@').first;
    _isLoggedIn = true;
    _uid = user.uid;
    _userEmail = email;
    _userName = fallbackName;
    _myFriendUid = FirebaseSyncService.deterministicSixDigitUid(email);
    _restoreSharingPrefsLocal(email);
    _restoreAvatarIconLocal(email);
    _addLog('Restored session: $_userEmail (UID $_myFriendUid)');
    _bindFirebaseListeners();
    _syncBackgroundRunner();

    unawaited(_ensureOutsideNotificationsEnabled());
    unawaited(_syncNativeAndroidMonitor());
    unawaited(_restoreSharingPrefsRemote(user.uid));
    unawaited(_restoreAvatarIconRemote(user.uid));
    unawaited(_initSixDigitFriendUid(user.uid, email, fallbackName));

    unawaited(
      _firebaseSync.fetchUserProfile(user.uid).then((profile) {
        final storedName = profile?['displayName']?.toString().trim();
        if (storedName != null &&
            storedName.isNotEmpty &&
            storedName != _userName &&
            _uid == user.uid) {
          _userName = storedName;
          _publishSelfLocation();
          notifyListeners();
        }
      }),
    );
  }

  Future<void> _initSixDigitFriendUid(
    String uid,
    String email,
    String name,
  ) async {
    final code = await _firebaseSync.ensureUniqueSixDigitUid(
      uid: uid,
      email: email,
      name: name,
    );
    if (_uid != uid && uid.isNotEmpty) return;
    _myFriendUid = code;
    _bindFriendListeners();
    _publishSelfLocation();
    unawaited(_syncNativeAndroidMonitor());
    _rebuildOnlinePeers();
    notifyListeners();
  }

  void _bindFriendListeners() {
    _friendsSub?.cancel();
    _inFriendReqSub?.cancel();
    _outFriendReqSub?.cancel();

    if (!_firebaseSync.firebaseReady || _myFriendUid.isEmpty) return;

    _friendsSub = _firebaseSync.watchFriends(_myFriendUid)?.listen((event) {
      final raw = event.snapshot.value;
      final list = <FriendProfile>[];
      if (raw is Map) {
        raw.forEach((key, val) {
          if (val is! Map) return;
          final fUid = val['friendUid']?.toString() ?? key.toString();
          final email = (val['email']?.toString() ?? '').trim().toLowerCase();
          if (email.isEmpty) return;
          list.add(
            FriendProfile(
              friendUid: fUid,
              name: val['name']?.toString() ?? 'Vehicle',
              email: email,
              emailKey: val['emailKey']?.toString() ??
                  FirebaseSyncService.emailKey(email),
            ),
          );
        });
      }
      list.sort((a, b) => a.friendUid.compareTo(b.friendUid));
      _friends = list;
      _rebuildOnlinePeers();
      notifyListeners();
    });

    _inFriendReqSub = _firebaseSync
        .watchIncomingFriendRequests(_myFriendUid)
        ?.listen((event) {
      final raw = event.snapshot.value;
      final list = <FriendRequestRecord>[];
      if (raw is Map) {
        raw.forEach((key, val) {
          if (val is! Map) return;
          if (val['status']?.toString() != 'pending') return;
          list.add(
            FriendRequestRecord(
              fromFriendUid:
                  val['fromFriendUid']?.toString() ?? key.toString(),
              toFriendUid: val['toFriendUid']?.toString() ?? _myFriendUid,
              fromName: val['fromName']?.toString() ?? 'User',
              fromEmail: val['fromEmail']?.toString() ?? '',
              toName: val['toName']?.toString() ?? _userName,
              toEmail: val['toEmail']?.toString() ?? _userEmail,
              status: 'pending',
            ),
          );
        });
      }
      if (list.length > _incomingFriendRequests.length) {
        _emitBackgroundNotification(
          title: 'New Friend Request',
          body: 'UID ${list.first.fromFriendUid} wants to share live location',
          tag: 'friend-req-${list.first.fromFriendUid}',
        );
      }
      _incomingFriendRequests = list;
      notifyListeners();
    });

    _outFriendReqSub = _firebaseSync
        .watchOutgoingFriendRequests(_myFriendUid)
        ?.listen((event) {
      final raw = event.snapshot.value;
      final list = <FriendRequestRecord>[];
      if (raw is Map) {
        raw.forEach((key, val) {
          if (val is! Map) return;
          if (val['status']?.toString() != 'pending') return;
          list.add(
            FriendRequestRecord(
              fromFriendUid: val['fromFriendUid']?.toString() ?? _myFriendUid,
              toFriendUid: val['toFriendUid']?.toString() ?? key.toString(),
              fromName: val['fromName']?.toString() ?? _userName,
              fromEmail: val['fromEmail']?.toString() ?? _userEmail,
              toName: val['toName']?.toString() ?? 'User',
              toEmail: val['toEmail']?.toString() ?? '',
              status: 'pending',
            ),
          );
        });
      }
      _outgoingFriendRequests = list;
      notifyListeners();
    });
  }

  void _runPipelineInternal({
    bool forceHighThreat = false,
  }) {
    final pos = _userGpsLocation ?? _mapCenter;
    final hasCongestionAlert = _alerts.any(
      (a) => a.severity == VanetAlertSeverity.warning,
    );
    final trafficInfo = hasCongestionAlert
        ? 'Congestion ahead'
        : (_userSpeedKmh > 0 && _userSpeedKmh < 15
            ? 'Slow moving'
            : 'Clear road');

    final telemetry = VehicleTelemetryRecord(
      vehicleId: _userEmail.isEmpty ? 'VEH001' : _userEmail.split('@').first.toUpperCase(),
      speedKmh: _userSpeedKmh.toDouble(),
      accelerationMs2: _accelerationMs2,
      brakeActivated: _brakeActivated,
      trafficInfo: trafficInfo,
      emergencyMessage: _emergencyMessage,
      timestamp: DateTime.now(),
      latitude: pos.latitude,
      longitude: pos.longitude,
      roadName: _primaryRoadName,
    );

    _pipeline = _pipelineService.executePipeline(
      telemetry: telemetry,
      totalPackets: math.max(10, _dataService.totalPackets + _userPacketsSent + 10),
      successfulMessages: _successfulMessages,
      failedMessages: _failedMessages,
      anomalousPackets: _anomalousPackets,
      emergencyActive: _emergencyMessage != 'None',
      forceHighThreatTest: forceHighThreat,
    );
  }

  // ==================== Background Execution ====================

  String _sharingStorageKey(String email) =>
      'vanet_sharing_${FirebaseSyncService.emailKey(email)}';

  void _persistSharingPrefs() {
    if (_userEmail.isEmpty) return;
    final payload = jsonEncode({
      'sharingEnabled': _locationSharingEnabled,
      'shareToAll': _shareWithAllFriends,
      'sharedToUids': _sharedFriendUids.toList(),
    });
    BackgroundRunnerService.saveLocal(_sharingStorageKey(_userEmail), payload);
    if (_uid.isNotEmpty) {
      unawaited(
        _firebaseSync.saveSharingPreference(
          uid: _uid,
          sharingEnabled: _locationSharingEnabled,
          shareToAll: _shareWithAllFriends,
          sharedToUids: _sharedFriendUids.toList(),
        ),
      );
    }
  }

  void _restoreSharingPrefsLocal(String email) {
    if (email.isEmpty) return;
    final raw = BackgroundRunnerService.loadLocal(_sharingStorageKey(email));
    if (raw.isEmpty) return;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return;
      _locationSharingEnabled = map['sharingEnabled'] == true;
      _shareWithAllFriends = map['shareToAll'] == true;
      _sharedFriendUids.clear();
      final uids = map['sharedToUids'];
      if (uids is List) {
        for (final id in uids) {
          final s = id.toString().trim();
          if (s.isNotEmpty) _sharedFriendUids.add(s);
        }
      }
      if (_shareWithAllFriends || _sharedFriendUids.isNotEmpty) {
        _locationSharingEnabled = true;
      }
    } catch (_) {}
  }

  Future<void> _restoreSharingPrefsRemote(String uid) async {
    if (uid.isEmpty || !_firebaseSync.firebaseReady) return;
    final versionAtStart = _sharingPrefsVersion;
    final prefs = await _firebaseSync.fetchSharingPreference(uid);
    if (prefs == null ||
        _uid != uid ||
        _sharingPrefsVersion != versionAtStart) {
      return;
    }
    final enabled = prefs['sharingEnabled'] == true;
    final toAll = prefs['shareToAll'] == true;
    final uids = <String>[];
    final rawMap = prefs['sharedToUids'];
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        if (v == true) uids.add(k.toString());
      });
    }
    _locationSharingEnabled = enabled || toAll || uids.isNotEmpty;
    _shareWithAllFriends = toAll;
    _sharedFriendUids
      ..clear()
      ..addAll(uids);
    _persistSharingPrefs();
    if (_locationSharingEnabled) {
      _publishSelfLocation();
    }
    notifyListeners();
  }

  void onAppLifecycleChanged(AppLifecycleState state) {
    final inBg = state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden;
    if (_isAppInBackground != inBg) {
      _isAppInBackground = inBg;
      _addLog(
        inBg
            ? 'App moved to background — keeping GPS & sharing active'
            : 'App returned to foreground — resuming live GPS sharing',
      );
      if (inBg && _backgroundMonitoringEnabled && _isMonitoring) {
        _performBackgroundTick();
        unawaited(_syncNativeAndroidMonitor());
        if (_locationSharingEnabled && _gpsSub == null && _isLoggedIn) {
          unawaited(_startDeviceGpsStream());
        }
      } else if (!inBg && _isLoggedIn) {
        // Never stop sharing when returning from outside — re-publish immediately!
        if (_locationSharingEnabled) {
          _publishSelfLocation();
        }
        if (_gpsSub == null) {
          unawaited(_startDeviceGpsStream());
        }
        unawaited(_syncNativeAndroidMonitor());
        _syncBackgroundRunner();
        unawaited(refreshRealLocation());
      }
      notifyListeners();
    }
  }

  void toggleBackgroundMonitoring() {
    _backgroundMonitoringEnabled = !_backgroundMonitoringEnabled;
    _addLog(
      _backgroundMonitoringEnabled
          ? 'Background monitoring ENABLED (GPS + V2V + Pipeline)'
          : 'Background monitoring paused',
    );
    _syncBackgroundRunner();
    notifyListeners();
  }

  void toggleBackgroundNotifications() {
    _backgroundNotificationsEnabled = !_backgroundNotificationsEnabled;
    if (_backgroundNotificationsEnabled) {
      unawaited(requestBackgroundNotificationPermission());
    }
    notifyListeners();
  }

  Future<void> _syncNativeAndroidMonitor() async {
    if (_skipFirebaseInit ||
        !_isLoggedIn ||
        !_firebaseSync.firebaseReady ||
        _userEmail.isEmpty ||
        _myFriendUid.isEmpty) {
      return;
    }
    final token = await _firebaseSync.getIdToken();
    await BackgroundRunnerService.syncNativeMonitor(
      dbUrl: FirebaseSyncService.databaseUrl,
      idToken: token,
      emailKey: FirebaseSyncService.emailKey(_userEmail),
      friendUid: _myFriendUid,
    );
  }

  Future<void> _ensureOutsideNotificationsEnabled() async {
    if (_skipFirebaseInit) return;
    final current =
        await BackgroundRunnerService.refreshNotificationPermission();
    _notificationPermission = current;
    if (current != 'granted') {
      final asked =
          await BackgroundRunnerService.requestNotificationPermission();
      _notificationPermission = asked;
    }
    notifyListeners();
  }

  Future<String> requestBackgroundNotificationPermission() async {
    final perm = await BackgroundRunnerService.requestNotificationPermission();
    _notificationPermission = perm;
    _addLog('Background notification permission: $perm');
    notifyListeners();
    return perm;
  }

  Future<bool> openDeviceAppSettings() {
    return _firebaseSync.openAppLocationSettings();
  }

  void _emitBackgroundNotification({
    required String title,
    required String body,
    String? tag,
  }) {
    if (!_backgroundNotificationsEnabled) return;
    if (_skipFirebaseInit) return;
    unawaited(
      BackgroundRunnerService.showNotification(
        title: title,
        body: body,
        tag: tag,
      ),
    );
  }

  void _syncBackgroundRunner() {
    _bgHeartbeatTimer?.cancel();
    _stationaryCheckTimer?.cancel();
    BackgroundRunnerService.stop();

    if (_skipFirebaseInit || !_backgroundMonitoringEnabled || !_isMonitoring) {
      if (_wakeLockActive) {
        _wakeLockActive = false;
        unawaited(BackgroundRunnerService.releaseWakeLock());
      }
      return;
    }

    // Start dedicated Web Worker on web so ticks stay active when tab is minimized
    BackgroundRunnerService.start(
      intervalMs: 12000,
      onTick: _performBackgroundTick,
    );

    // Request Screen Wake Lock where supported (helps mobile & PWA keep tracking)
    unawaited(
      BackgroundRunnerService.requestWakeLock().then((granted) {
        if (_wakeLockActive != granted) {
          _wakeLockActive = granted;
          notifyListeners();
        }
      }),
    );

    // Native / fallback periodic heartbeat (keeps Android/iOS/Desktop alive)
    _bgHeartbeatTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _performBackgroundTick(),
    );
  }

  /// Auto traffic detection is disabled per user request.
  void _evaluateStationaryTraffic() {}

  int stationarySecondsFor(String emailOrId) => 0;

  bool isVehicleInTraffic(String emailOrId) => false;

  void _performBackgroundTick() {
    if (!_backgroundMonitoringEnabled || !_isMonitoring) return;
    _backgroundCycleCount++;
    _lastBackgroundTick = DateTime.now();

    if (_isLoggedIn) {
      _publishSelfLocation();
    }
    _rebuildOnlinePeers();
    _runPipelineInternal();
    _addLog(
      'Background sync #$_backgroundCycleCount • ${_pipeline.authAlgorithmLabel} (${_pipeline.telemetry.roadName})',
    );
    notifyListeners();
  }

  /// Keeps only ONLINE ACCEPTED FRIENDS whose heartbeat is fresh (< 60s old).
  /// Assigns anonymous sequential labels (`Vehicle 1`, `Vehicle 2`, ...) for privacy.
  void _rebuildOnlinePeers() {
    if (_rawPeerLocations.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final myKey = FirebaseSyncService.emailKey(_userEmail);
    final friendEmailKeys = _friends.map((f) => f.emailKey).toSet();
    final freshKeys = <String>[];

    _rawPeerLocations.forEach((normKey, val) {
      if (normKey == myKey) return;
      // Show ONLY accepted friends on the live map!
      if (!friendEmailKeys.contains(normKey)) return;
      final sharing = val['sharingEnabled'] == true;
      final isOnline = val['isOnline'] != false;
      final updatedAtMs = (val['updatedAt'] as num?)?.toInt() ?? 0;
      final isFresh =
          updatedAtMs > 0 && (nowMs - updatedAtMs).abs() <= _onlineFreshnessMs;
      final lat = (val['lat'] as num?)?.toDouble();
      final lng = (val['lng'] as num?)?.toDouble();

      // Check per-friend sharing permission (shareToAll OR my 6-digit UID listed)
      final hasExplicitShareFields =
          val.containsKey('shareToAll') || val.containsKey('sharedToUids');
      bool allowedForMe = !hasExplicitShareFields;
      if (hasExplicitShareFields) {
        final shareToAll = val['shareToAll'] == true;
        final sharedMap = val['sharedToUids'];
        final sharedToMe = sharedMap is Map &&
            _myFriendUid.isNotEmpty &&
            sharedMap[_myFriendUid] == true;
        allowedForMe = shareToAll || sharedToMe;
      }

      if (!sharing ||
          !allowedForMe ||
          !isOnline ||
          !isFresh ||
          lat == null ||
          lng == null) {
        return; // Hide offline, stale, or unshared friends from the map!
      }
      freshKeys.add(normKey);
    });

    // Sort deterministically so Vehicle 1, Vehicle 2, ... labels stay stable
    freshKeys.sort();

    final onlinePeers = <ConnectionRecord>[];
    for (var i = 0; i < freshKeys.length; i++) {
      final normKey = freshKeys[i];
      final val = _rawPeerLocations[normKey]!;
      final peerEmail = (val['email']?.toString() ?? '').trim().toLowerCase();
      final peerFriendUid = val['friendUid']?.toString() ??
          _friends
              .firstWhere(
                (f) => f.emailKey == normKey,
                orElse: () => FriendProfile(
                  friendUid: '',
                  name: '',
                  email: peerEmail,
                  emailKey: normKey,
                ),
              )
              .friendUid;
      final lat = (val['lat'] as num).toDouble();
      final lng = (val['lng'] as num).toDouble();
      final heading = (val['heading'] as num?)?.toDouble() ?? 0.0;
      final speed = (val['speed'] as num?)?.toInt() ?? 0;
      final friendEntry = _friends.firstWhere(
        (f) => f.emailKey == normKey,
        orElse: () => FriendProfile(
          friendUid: peerFriendUid,
          name: '',
          email: peerEmail,
          emailKey: normKey,
        ),
      );
      final rawName = val['name']?.toString().trim() ?? '';
      final displayName = rawName.isNotEmpty
          ? rawName
          : (friendEntry.name.trim().isNotEmpty
              ? friendEntry.name.trim()
              : (peerEmail.isNotEmpty
                  ? peerEmail.split('@').first
                  : 'Vehicle ${i + 1}'));

      final rawAvatar = val['avatarIcon']?.toString().trim() ?? '';
      final avatarKey = rawAvatar.isNotEmpty ? rawAvatar : 'car';

      onlinePeers.add(
        ConnectionRecord(
          id: 'FRD-$normKey',
          peerName: displayName,
          peerEmail: peerEmail,
          peerFriendUid: peerFriendUid,
          status: 'accepted',
          peerSharingEnabled: true,
          peerLocation: LatLng(lat, lng),
          peerHeadingDeg: heading,
          peerSpeedKmh: speed,
          avatarIcon: avatarKey,
        ),
      );
    }

    _connections = onlinePeers;
    _notifyNewlySharingFriends(freshKeys, onlinePeers);
    _pruneAndRefreshPeerRoadRoutes();
  }

  /// Creates an inside-app notification AND fires an outside-app OS/browser
  /// notification whenever a friend starts sharing their live location with you.
  void _notifyNewlySharingFriends(
    List<String> activeKeys,
    List<ConnectionRecord> onlinePeers,
  ) {
    final activeSet = activeKeys.toSet();
    // Reset notification latch when a friend stops sharing or goes offline
    _notifiedSharingFriendKeys.removeWhere((k) => !activeSet.contains(k));

    for (var i = 0; i < activeKeys.length; i++) {
      final normKey = activeKeys[i];
      if (_notifiedSharingFriendKeys.contains(normKey)) continue;
      _notifiedSharingFriendKeys.add(normKey);

      final peer = onlinePeers[i];
      final peerLabel = peer.peerName.trim().isNotEmpty
          ? peer.peerName.trim()
          : 'Friend';
      final uidLabel =
          peer.peerFriendUid.isNotEmpty ? 'UID: ${peer.peerFriendUid}' : '';
      final alertId = 'SHR-$normKey-${DateTime.now().millisecondsSinceEpoch}';
      if (_dismissedAlertIds.contains(alertId)) continue;

      final title = '$peerLabel started sharing location';
      final body = uidLabel.isNotEmpty
          ? '$uidLabel is now sharing live location with you.'
          : 'Your friend is now sharing live location with you.';

      final item = VanetAlertItem(
        id: alertId,
        title: title,
        subtitle: 'Tap to view live location on map',
        bannerTitle: title,
        location: uidLabel.isNotEmpty
            ? '$uidLabel • Live Friend GPS'
            : 'Live Friend GPS',
        createdAt: DateTime.now(),
        vehicleId: peer.peerFriendUid.isNotEmpty ? peer.peerFriendUid : peer.id,
        detailMessage: body,
        pinLatLng: peer.peerLocation ?? _mapCenter,
        severity: VanetAlertSeverity.resolved,
        showMapPreview: false,
        isRead: false,
      );
      _alerts = [item, ..._alerts];
      _addLog('Notification: $title');
      _emitBackgroundNotification(
        title: title,
        body: body,
        tag: 'share-$normKey',
      );
    }
  }

  /// Checks whether a friend (by emailKey) is currently online & sharing live GPS.
  ConnectionRecord? onlineRecordForFriend(String friendEmailKey) {
    for (final c in _connections) {
      if (FirebaseSyncService.emailKey(c.peerEmail) == friendEmailKey) {
        return c;
      }
    }
    return null;
  }

  /// Fetches real OSRM driving routes from You -> each online peer vehicle
  /// so the map shows real streets instead of straight crow-flies lines.
  void _pruneAndRefreshPeerRoadRoutes() {
    if (_skipFirebaseInit || !_isLoggedIn) return;
    final activeKeys = _connections
        .where((c) => c.peerSharingEnabled && c.peerLocation != null)
        .map((c) => FirebaseSyncService.emailKey(c.peerEmail))
        .toSet();

    _peerRoadRoutes.removeWhere((k, _) => !activeKeys.contains(k));
    _peerRouteUpdatedAt.removeWhere((k, _) => !activeKeys.contains(k));
    _peerRouteOrigin.removeWhere((k, _) => !activeKeys.contains(k));
    _peerRouteTarget.removeWhere((k, _) => !activeKeys.contains(k));

    final origin = _userGpsLocation ?? _mapCenter;
    final now = DateTime.now();

    for (var i = 0; i < _connections.length; i++) {
      final conn = _connections[i];
      if (!conn.peerSharingEnabled || conn.peerLocation == null) continue;
      final peerKey = FirebaseSyncService.emailKey(conn.peerEmail);
      final target = conn.peerLocation!;

      // Skip if practically same location (< 25m apart — no route needed)
      final distApart = _geoDistance.as(LengthUnit.Meter, origin, target);
      if (distApart < 25) {
        _peerRoadRoutes.remove(peerKey);
        continue;
      }

      if (_peerRouteFetching.contains(peerKey)) continue;

      final lastAt = _peerRouteUpdatedAt[peerKey];
      final lastOrigin = _peerRouteOrigin[peerKey];
      final lastTarget = _peerRouteTarget[peerKey];
      final originMoved = lastOrigin == null ||
          _geoDistance.as(LengthUnit.Meter, lastOrigin, origin) > 40;
      final targetMoved = lastTarget == null ||
          _geoDistance.as(LengthUnit.Meter, lastTarget, target) > 40;
      final stale =
          lastAt == null || now.difference(lastAt).inSeconds >= 20;

      if (!originMoved && !targetMoved && !stale && _peerRoadRoutes.containsKey(peerKey)) {
        continue;
      }

      _peerRouteFetching.add(peerKey);
      final anonLabel = 'Vehicle ${i + 1}';
      final peerInTraffic = isVehicleInTraffic(conn.peerEmail);

      unawaited(
        _routingService
            .calculateRoutes(
              origin: origin,
              destination: target,
              trafficPoints: _collectActiveTrafficSpots(),
            )
            .then((routes) {
          if (routes.isNotEmpty) {
            final best = routes.first;
            _peerRoadRoutes[peerKey] = best.copyWith(
              label: anonLabel,
              trafficHits: peerInTraffic ? 1 : best.trafficHits,
            );
            _peerRouteUpdatedAt[peerKey] = DateTime.now();
            _peerRouteOrigin[peerKey] = origin;
            _peerRouteTarget[peerKey] = target;
            notifyListeners();
          }
        }).whenComplete(() {
          _peerRouteFetching.remove(peerKey);
        }),
      );
    }
  }

  /// Calculates full Fastest + Alternative real road routes to reach a live peer vehicle.
  Future<void> routeToVehicle(int index) async {
    final list = vehicles;
    if (index < 0 || index >= list.length) return;
    final v = list[index];
    if (v.isSelf) return;
    await setDestination(v.position, label: v.name);
  }

  Future<void> routeToPeerByEmail(String peerEmail, {String? label}) async {
    final idx = _connections.indexWhere(
      (c) =>
          FirebaseSyncService.emailKey(c.peerEmail) ==
          FirebaseSyncService.emailKey(peerEmail),
    );
    if (idx == -1) return;
    final peer = _connections[idx];
    if (peer.peerLocation == null) return;
    await setDestination(
      peer.peerLocation!,
      label: label ?? 'Vehicle ${idx + 1}',
    );
  }

  // ==================== Getters ====================

  List<RealVehicleNode> get vehicles {
    final selfPos = _userGpsLocation ?? _mapCenter;
    final selfId = _userEmail.isEmpty ? 'VEH001' : _userEmail;
    final selfStoppedSec = stationarySecondsFor(selfId);
    final selfTraffic = isVehicleInTraffic(selfId);
    final list = <RealVehicleNode>[
      RealVehicleNode(
        id: selfId,
        name: _userName.isEmpty ? 'You' : _userName,
        email: _userEmail,
        isSelf: true,
        position: selfPos,
        headingRad: _userHeadingRad,
        speedKmh: _userSpeedKmh,
        bodyColor: selfTraffic ? VanetColors.alertRed : const Color(0xFF1D4ED8),
        isTrusted: true,
        trustScore: _pipeline.trust.overallScore,
        authMethod: _pipeline.authMethod,
        packetsSent: _userPacketsSent,
        roadName: _currentAreaLabel,
        stationarySeconds: selfStoppedSec,
        isInTraffic: selfTraffic,
        avatarIcon: _userAvatarIcon,
      ),
    ];

    for (var i = 0; i < _connections.length; i++) {
      final conn = _connections[i];
      if (conn.status == 'accepted' &&
          conn.peerSharingEnabled &&
          conn.peerLocation != null) {
        final peerStoppedSec = stationarySecondsFor(conn.peerEmail);
        final peerTraffic = isVehicleInTraffic(conn.peerEmail);
        final displayLabel = conn.peerName.trim().isNotEmpty
            ? conn.peerName.trim()
            : 'Vehicle ${i + 1}';
        list.add(
          RealVehicleNode(
            id: conn.peerFriendUid.isNotEmpty
                ? conn.peerFriendUid
                : displayLabel,
            name: displayLabel,
            email: '',
            isSelf: false,
            position: conn.peerLocation!,
            headingRad: conn.peerHeadingDeg * math.pi / 180.0,
            speedKmh: conn.peerSpeedKmh,
            bodyColor:
                peerTraffic ? VanetColors.alertRed : const Color(0xFF059669),
            isTrusted: true,
            trustScore: 0.94,
            authMethod: AuthMethod.lightweight,
            packetsSent: 0,
            roadName: peerTraffic ? 'TRAFFIC (Stopped 1m+)' : 'Live Friend GPS',
            stationarySeconds: peerStoppedSec,
            isInTraffic: peerTraffic,
            avatarIcon: conn.avatarIcon,
          ),
        );
      }
    }

    return list;
  }

  bool get firebaseReady => _firebaseSync.firebaseReady;
  bool get isCheckingSession => _isCheckingSession;
  bool get isLoggedIn => _isLoggedIn;
  String get userName => _userName;
  String get userEmail => _userEmail;
  String get myFriendUid => _myFriendUid;
  List<FriendProfile> get friends => _friends;
  List<FriendRequestRecord> get incomingFriendRequests =>
      _incomingFriendRequests;
  List<FriendRequestRecord> get outgoingFriendRequests =>
      _outgoingFriendRequests;
  FriendProfile? get searchedFriend => _searchedFriend;
  bool get isSearchingFriendUid => _isSearchingFriendUid;
  String? get friendSearchMessage => _friendSearchMessage;
  bool get shareWithAllFriends => _shareWithAllFriends;
  int get sharedFriendCount =>
      _shareWithAllFriends ? _friends.length : _sharedFriendUids.length;
  bool isSharingWithFriend(String friendUid) =>
      _shareWithAllFriends || _sharedFriendUids.contains(friendUid);
  bool get useGoogleMaps => _useGoogleMaps;
  bool get trafficLayerEnabled => _trafficLayerEnabled;

  LatLng get mapCenter => _mapCenter;
  LatLng? get userGpsLocation => _userGpsLocation;
  List<LatLng> get primaryRoute => _primaryRoute;
  List<LatLng> get secondaryRoute => _secondaryRoute;
  List<RealRoadSegment> get realRoads => _realRoads;
  String? get selectedRoadId => _selectedRoadId;
  RealRoadSegment? get selectedRoad {
    if (_selectedRoadId == null) return null;
    for (final r in _realRoads) {
      if (r.id == _selectedRoadId) return r;
    }
    return null;
  }

  String get currentAreaLabel => _currentAreaLabel;
  String get primaryRoadName => _primaryRoadName;
  bool get locatingGps => _locatingGps;
  bool get hasResolvedRealLocation => _hasResolvedRealLocation;

  bool get backgroundMonitoringEnabled => _backgroundMonitoringEnabled;
  bool get backgroundNotificationsEnabled => _backgroundNotificationsEnabled;
  String get notificationPermission => _notificationPermission;
  bool get isAppInBackground => _isAppInBackground;
  bool get wakeLockActive => _wakeLockActive;
  int get backgroundCycleCount => _backgroundCycleCount;
  DateTime? get lastBackgroundTick => _lastBackgroundTick;

  VanetPipelineSnapshot get pipeline => _pipeline;
  double get trustScore => _pipeline.trust.overallScore;
  ThreatLevel get threatLevel => _pipeline.threatLevel;
  AuthMethod get authMethod => _pipeline.authMethod;
  String get sessionKeyPreview =>
      '${_pipeline.selectedSessionKey.substring(0, 8).toLowerCase()}******';
  String get fullSessionKey => _pipeline.selectedSessionKey;

  List<VanetAlertItem> get alerts => _alerts;
  List<ConnectionRecord> get connections => List.unmodifiable(_connections);
  List<TrafficCheckRequest> get outgoingTrafficRequests =>
      List.unmodifiable(_outgoingTrafficRequests);
  List<TrafficCheckRequest> get incomingTrafficRequests =>
      List.unmodifiable(_incomingTrafficRequests);
  List<String> get logs => List.unmodifiable(_logs);

  bool get satelliteView => _satelliteView;
  bool get followSelectedVehicle => _followSelectedVehicle;
  bool get showVehicleInspector => _showVehicleInspector;
  double get zoomLevel => _zoomLevel;

  // Routing & ETA Getters
  LatLng? get destination => _destination;
  String get destinationLabel => _destinationLabel;
  bool get isSearchingDestination => _isSearchingDestination;
  bool get hasSearchedDestination => _hasSearchedDestination;
  List<DestinationSuggestion> get searchResults => _searchResults;
  bool get isCalculatingRoutes => _isCalculatingRoutes;
  String? get routeError => _routeError;
  List<RouteOption> get routeOptions => _routeOptions;
  int get selectedRouteIndex {
    if (_routeOptions.isEmpty) return 0;
    return _selectedRouteIndex.clamp(0, _routeOptions.length - 1);
  }

  RouteOption? get selectedRoute =>
      _routeOptions.isEmpty ? null : _routeOptions[selectedRouteIndex];
  RouteOption? get bestRoute =>
      _routeOptions.isEmpty ? null : _routeOptions.first;
  bool get liveRerouteEnabled => _liveRerouteEnabled;
  int get rerouteCount => _rerouteCount;
  String? get lastRerouteReason => _lastRerouteReason;
  List<LatLng> get activeTrafficSpots => _collectActiveTrafficSpots();
  List<RouteOption> get peerRoadRoutes => _peerRoadRoutes.values.toList();

  int get selectedVehicleIndex {
    final v = vehicles;
    if (_selectedVehicleIndex >= v.length) return 0;
    return _selectedVehicleIndex;
  }

  RealVehicleNode get selectedVehicle => vehicles[selectedVehicleIndex];

  int get selectedAlertIndex {
    if (_alerts.isEmpty) return 0;
    if (_selectedAlertIndex >= _alerts.length) return 0;
    return _selectedAlertIndex;
  }

  VanetAlertItem? get activeAlert =>
      _alerts.isEmpty ? null : _alerts[selectedAlertIndex];

  bool get isMonitoring => _isMonitoring;
  int get activeMessages => _activeMessages;
  int get totalPackets => _dataService.totalPackets;
  int get unreadAlertCount => _alerts.where((a) => !a.isRead).length;
  int get pendingIncomingCount =>
      _incomingFriendRequests.length +
      _incomingTrafficRequests.where((r) => r.status == 'pending').length;

  void _addLog(String entry) {
    final ts = DateTime.now().toString().substring(11, 19);
    _logs.insert(0, '[$ts] $entry');
    if (_logs.length > 40) {
      _logs.removeLast();
    }
  }

  Future<({bool success, String message})> signInOrRegister({
    required String name,
    required String email,
    required String password,
    required bool isRegister,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || password.isEmpty) {
      return (
        success: false,
        message: 'Enter your Gmail address and password.',
      );
    }

    final displayName = name.trim().isNotEmpty
        ? name.trim()
        : cleanEmail.split('@').first;

    final res = await _firebaseSync.signInOrRegister(
      email: cleanEmail,
      password: password,
      displayName: displayName,
      isRegister: isRegister,
    );

    if (res.success) {
      final resolvedName = (res.name?.trim().isNotEmpty ?? false)
          ? res.name!.trim()
          : displayName;
      _isLoggedIn = true;
      _uid = res.uid ?? 'local_user';
      _userName = resolvedName;
      _userEmail = cleanEmail;
      _myFriendUid = FirebaseSyncService.deterministicSixDigitUid(cleanEmail);
      _restoreSharingPrefsLocal(cleanEmail);
      _restoreAvatarIconLocal(cleanEmail);
      _addLog('Signed in: $_userName (UID $_myFriendUid)');
      _bindFirebaseListeners();
      _bindFriendListeners();
      _runPipelineInternal();
      _syncBackgroundRunner();
      notifyListeners();
      unawaited(_ensureOutsideNotificationsEnabled());
      unawaited(_syncNativeAndroidMonitor());
      unawaited(_restoreSharingPrefsRemote(_uid));
      unawaited(_restoreAvatarIconRemote(_uid));
      unawaited(_initSixDigitFriendUid(_uid, cleanEmail, resolvedName));
      if (!_hasResolvedRealLocation) {
        unawaited(refreshRealLocation());
      } else {
        _publishSelfLocation();
      }
    }

    return (success: res.success, message: res.message);
  }

  void _publishSelfLocation({bool isOnline = true}) {
    if (!_isLoggedIn || !_firebaseSync.firebaseReady || _userEmail.isEmpty) {
      return;
    }
    final pos = _userGpsLocation ?? _mapCenter;

    _firebaseSync.publishLocation(
      uid: _uid,
      email: _userEmail,
      name: _userName,
      position: pos,
      headingDeg: _userHeadingRad * 180.0 / math.pi,
      speedKmh: _userSpeedKmh,
      sharingEnabled: _locationSharingEnabled && isOnline,
      isOnline: isOnline,
      inTraffic: false,
      friendUid: _myFriendUid,
      shareToAll: isOnline && _shareWithAllFriends,
      sharedToUids: isOnline ? _sharedFriendUids.toList() : const [],
      avatarIcon: _userAvatarIcon,
    );
  }

  Future<void> updateUserName(String newName) async {
    final clean = newName.trim();
    if (clean.isEmpty) return;
    _userName = clean;
    _publishSelfLocation();
    notifyListeners();
    if (_uid.isNotEmpty) {
      await _firebaseSync.updateUserDisplayName(
        uid: _uid,
        friendUid: _myFriendUid,
        newName: clean,
      );
    }
  }

  String get userAvatarIcon => _userAvatarIcon;

  String _avatarStorageKey(String email) =>
      'vanet_avatar_${FirebaseSyncService.emailKey(email)}';

  void setUserAvatarIcon(String iconKey) {
    final valid = kVehicleAvatarOptions.any((o) => o.key == iconKey);
    final chosen = valid ? iconKey : 'car';
    _userAvatarIcon = chosen;
    if (_userEmail.isNotEmpty) {
      BackgroundRunnerService.saveLocal(_avatarStorageKey(_userEmail), chosen);
    }
    if (_uid.isNotEmpty) {
      unawaited(_firebaseSync.saveAvatarIcon(uid: _uid, iconKey: chosen));
    }
    _publishSelfLocation();
    _addLog('Updated map logo to: $chosen');
    notifyListeners();
  }

  void _restoreAvatarIconLocal(String email) {
    if (email.isEmpty) return;
    final raw = BackgroundRunnerService.loadLocal(_avatarStorageKey(email));
    if (raw.isNotEmpty && kVehicleAvatarOptions.any((o) => o.key == raw)) {
      _userAvatarIcon = raw;
    }
  }

  Future<void> _restoreAvatarIconRemote(String uid) async {
    if (uid.isEmpty || !_firebaseSync.firebaseReady) return;
    final iconKey = await _firebaseSync.fetchAvatarIcon(uid);
    if (iconKey == null || _uid != uid) return;
    if (kVehicleAvatarOptions.any((o) => o.key == iconKey) &&
        iconKey != _userAvatarIcon) {
      _userAvatarIcon = iconKey;
      if (_userEmail.isNotEmpty) {
        BackgroundRunnerService.saveLocal(
          _avatarStorageKey(_userEmail),
          iconKey,
        );
      }
      _publishSelfLocation();
      notifyListeners();
    }
  }

  void _bindFirebaseListeners() {
    _reqSub?.cancel();
    _respSub?.cancel();
    _allLocSub?.cancel();
    _msgSub?.cancel();
    _gpsSub?.cancel();

    if (!_firebaseSync.firebaseReady || _userEmail.isEmpty) return;

    final myKey = FirebaseSyncService.emailKey(_userEmail);

    // 1. AUTO-CONNECT ONLY ONLINE active app users directly from `locations/`
    _allLocSub = _firebaseSync.watchAllLocations()?.listen((event) {
      final raw = event.snapshot.value;
      _rawPeerLocations.clear();

      if (raw is Map) {
        raw.forEach((key, val) {
          if (val is! Map) return;
          final peerEmail = (val['email']?.toString() ?? '').trim().toLowerCase();
          if (peerEmail.isEmpty) return;
          final normKey = FirebaseSyncService.emailKey(peerEmail);
          if (normKey == myKey) return;
          _rawPeerLocations[normKey] = Map<String, dynamic>.from(val);
        });
      }

      _rebuildOnlinePeers();
      _evaluateStationaryTraffic();
      notifyListeners();
    });

    // 2. Stream REAL device GPS continuously (foreground + Android foreground service!)
    _publishSelfLocation();
    unawaited(_startDeviceGpsStream());

    // 5. Watch incoming "Traffic or not?" requests
    _reqSub = _firebaseSync.watchTrafficRequests(_userEmail)?.listen((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return;
      raw.forEach((key, val) {
        if (val is Map && val['status'] == 'pending') {
          final id = key.toString();
          final exists = _incomingTrafficRequests.any((r) => r.id == id);
          if (!exists) {
            _incomingTrafficRequests.insert(
              0,
              TrafficCheckRequest(
                id: id,
                fromName: val['fromName']?.toString() ?? 'Friend',
                fromEmail: val['fromEmail']?.toString() ?? '',
                toEmail: _userEmail,
                roadName: val['roadName']?.toString() ?? _currentAreaLabel,
                location: LatLng(
                  (val['lat'] as num?)?.toDouble() ?? _mapCenter.latitude,
                  (val['lng'] as num?)?.toDouble() ?? _mapCenter.longitude,
                ),
                status: 'pending',
                createdAt: DateTime.now(),
              ),
            );
            _addLog(
              'Question from ${val['fromName'] ?? val['fromEmail']}: "Traffic or not?"',
            );
            _emitBackgroundNotification(
              title: 'VANET Traffic Check',
              body:
                  '${val['fromName'] ?? 'Nearby driver'} asks: "Traffic or not?" on ${val['roadName'] ?? _primaryRoadName}',
              tag: 'req-$id',
            );
          }
        }
      });
      notifyListeners();
    });

    // 6. Watch YES / NO answers from peers
    _respSub =
        _firebaseSync.watchTrafficResponses(_userEmail)?.listen((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return;
      raw.forEach((key, val) {
        if (val is Map) {
          final reqId = val['requestId']?.toString() ?? key.toString();
          final status = val['status']?.toString();
          if (status != 'yes_traffic' && status != 'no_clear') return;

          final fromEmail = val['fromEmail']?.toString() ?? 'Peer';
          final fromName = val['fromName']?.toString() ?? fromEmail;
          final roadName = val['roadName']?.toString() ?? _currentAreaLabel;
          final lat = (val['lat'] as num?)?.toDouble();
          final lng = (val['lng'] as num?)?.toDouble();

          final idx =
              _outgoingTrafficRequests.indexWhere((r) => r.id == reqId);
          if (idx != -1 &&
              _outgoingTrafficRequests[idx].status == 'pending') {
            _applyPeerTrafficAnswer(
              idx,
              hasTraffic: status == 'yes_traffic',
              overrideRoad: roadName,
              overrideLocation:
                  (lat != null && lng != null) ? LatLng(lat, lng) : null,
            );
          } else if (status == 'yes_traffic' &&
              !_dismissedAlertIds.contains('ALT-$reqId') &&
              !_alerts.any((a) => a.id == 'ALT-$reqId')) {
            _createRealTrafficAlert(
              alertId: 'ALT-$reqId',
              peerLabel: '$fromName ($fromEmail)',
              roadName: roadName,
              location: (lat != null && lng != null)
                  ? LatLng(lat, lng)
                  : _mapCenter,
            );
          }
        }
      });
    });

    // 7. Watch incoming encrypted V2V messages
    _msgSub = _firebaseSync.watchIncomingMessages(_userEmail)?.listen((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return;
      raw.forEach((key, val) {
        if (val is Map) {
          final msgId = val['messageId']?.toString() ?? key.toString();
          final alertId = 'V2V-$msgId';
          if (_dismissedAlertIds.contains(alertId) ||
              _alerts.any((a) => a.id == alertId)) {
            return;
          }

          final fromName = val['fromName']?.toString() ?? 'Peer';
          final fromEmail = val['fromEmail']?.toString() ?? '';
          final keyId = val['keyId']?.toString() ?? '';
          final encPayload = val['encryptedPayload']?.toString() ?? '';

          final msg = SecureMessage(
            messageId: msgId,
            senderId: fromEmail,
            recipientId: _userEmail,
            encryptedContent: encPayload,
            encryptionKeyId: keyId,
            timestamp: DateTime.now(),
            isEncrypted: true,
          );
          final dec = _messageService.decryptMessage(
            message: msg,
            decryptionKey: keyId,
          );
          _activeMessages++;
          _successfulMessages++;
          _runPipelineInternal();
          _addLog(
            'Decrypted V2V message from $fromName: ${dec.decryptedContent ?? "Encrypted"}',
          );
          _emitBackgroundNotification(
            title: 'Verified V2V Message',
            body: '$fromName: ${dec.decryptedContent ?? "Encrypted update"}',
            tag: alertId,
          );
        }
      });
      notifyListeners();
    });
  }

  Future<void> signOut() async {
    _bgHeartbeatTimer?.cancel();
    _stationaryCheckTimer?.cancel();
    BackgroundRunnerService.stop();
    unawaited(BackgroundRunnerService.stopNativeMonitor());
    unawaited(BackgroundRunnerService.releaseWakeLock());
    _wakeLockActive = false;

    _sharingPrefsVersion++;
    if (_userEmail.isNotEmpty) {
      BackgroundRunnerService.removeLocal(_sharingStorageKey(_userEmail));
    }
    _shareWithAllFriends = false;
    _sharedFriendUids.clear();
    _locationSharingEnabled = false;
    if (_uid.isNotEmpty) {
      unawaited(
        _firebaseSync.saveSharingPreference(
          uid: _uid,
          sharingEnabled: false,
          shareToAll: false,
          sharedToUids: const [],
        ),
      );
    }
    _publishSelfLocation(isOnline: false);
    await _firebaseSync.signOut();
    _reqSub?.cancel();
    _respSub?.cancel();
    _allLocSub?.cancel();
    _friendsSub?.cancel();
    _inFriendReqSub?.cancel();
    _outFriendReqSub?.cancel();
    _msgSub?.cancel();
    _gpsSub?.cancel();
    _rawPeerLocations.clear();
    _connections = [];
    _friends = const [];
    _incomingFriendRequests = const [];
    _outgoingFriendRequests = const [];
    _searchedFriend = null;
    _friendSearchMessage = null;
    _myFriendUid = '';
    _alerts = [];
    _dismissedAlertIds.clear();
    _notifiedSharingFriendKeys.clear();
    _outgoingTrafficRequests.clear();
    _incomingTrafficRequests.clear();
    _selectedVehicleIndex = 0;
    _selectedAlertIndex = 0;
    _selectedRoadId = null;
    _showVehicleInspector = false;
    _destination = null;
    _destinationLabel = '';
    _searchResults = const [];
    _routeOptions = const [];
    _selectedRouteIndex = 0;
    _routeError = null;
    _lastRerouteReason = null;
    _peerRoadRoutes.clear();
    _peerRouteUpdatedAt.clear();
    _peerRouteOrigin.clear();
    _peerRouteTarget.clear();
    _peerRouteFetching.clear();
    _userName = '';
    _userEmail = '';
    _uid = '';
    _userAvatarIcon = 'car';
    _isLoggedIn = false;
    notifyListeners();
  }

  bool get locationSharingEnabled => _locationSharingEnabled;
  void startLocationSharing() {
    _sharingPrefsVersion++;
    _shareWithAllFriends = true;
    _sharedFriendUids
      ..clear()
      ..addAll(_friends.map((f) => f.friendUid));
    _locationSharingEnabled = true;
    _persistSharingPrefs();
    _publishSelfLocation();
    if (_gpsSub == null) {
      unawaited(_startDeviceGpsStream());
    }
    _addLog('Started live location sharing to all ${_friends.length} friend(s)');
    notifyListeners();
  }

  Future<void> _startDeviceGpsStream() async {
    if (_skipFirebaseInit || !_isLoggedIn || !_firebaseSync.firebaseReady) {
      return;
    }
    try {
      await _firebaseSync.ensureLocationPermission();
    } catch (_) {}
    unawaited(_syncNativeAndroidMonitor());
    await _gpsSub?.cancel();
    _gpsSub = null;
    final stream = _firebaseSync.getDeviceGpsStream();
    if (stream == null) return;
    _gpsSub = stream.listen(
      (pos) {
        final now = DateTime.now();
        final speedKmh = (pos.speed * 3.6).clamp(0.0, 180.0);
        final dtSec =
            math.max(0.5, now.difference(_prevSpeedAt).inMilliseconds / 1000.0);
        _accelerationMs2 = ((speedKmh - _prevSpeedKmh) / 3.6) / dtSec;
        _brakeActivated = _accelerationMs2 <= -1.8;
        if (_brakeActivated) {
          _emergencyMessage = 'Hard braking detected';
        } else if (_emergencyMessage == 'Hard braking detected') {
          _emergencyMessage = 'None';
        }
        _prevSpeedKmh = speedKmh;
        _prevSpeedAt = now;

        _userGpsLocation = LatLng(pos.latitude, pos.longitude);
        _userSpeedKmh = speedKmh.round();
        _userHeadingRad = pos.heading * math.pi / 180.0;
        _evaluateStationaryTraffic();
        _checkOffRouteLiveReroute();
        _pruneAndRefreshPeerRoadRoutes();
        _runPipelineInternal();
        _publishSelfLocation();
        notifyListeners();
      },
      onError: (_) {
        // Don't leave a dead subscription; allow retry on next resume/start
        _gpsSub = null;
      },
      cancelOnError: false,
    );
  }

  void stopLocationSharing() {
    _sharingPrefsVersion++;
    _shareWithAllFriends = false;
    _sharedFriendUids.clear();
    _locationSharingEnabled = false;
    _persistSharingPrefs();
    _publishSelfLocation();
    _addLog('Stopped live location sharing — hidden from all friends');
    notifyListeners();
  }

  void toggleFriendLocationSharing(String friendUid) {
    if (friendUid.isEmpty) return;
    _sharingPrefsVersion++;
    if (_shareWithAllFriends) {
      // Transition from sharing-to-all -> sharing to everyone EXCEPT this friend
      _shareWithAllFriends = false;
      _sharedFriendUids
        ..clear()
        ..addAll(
          _friends
              .map((f) => f.friendUid)
              .where((id) => id != friendUid),
        );
      _addLog('Stopped sharing with UID $friendUid');
    } else if (_sharedFriendUids.contains(friendUid)) {
      _sharedFriendUids.remove(friendUid);
      _addLog('Stopped sharing with UID $friendUid');
    } else {
      _sharedFriendUids.add(friendUid);
      _addLog('Started sharing live location ONLY with UID $friendUid');
    }
    _locationSharingEnabled =
        _shareWithAllFriends || _sharedFriendUids.isNotEmpty;
    _persistSharingPrefs();
    _publishSelfLocation();
    if (_locationSharingEnabled && _gpsSub == null) {
      unawaited(_startDeviceGpsStream());
    }
    notifyListeners();
  }

  void toggleLocationSharing() {
    if (_locationSharingEnabled) {
      stopLocationSharing();
    } else {
      startLocationSharing();
    }
  }

  void toggleMapEngine() {
    _useGoogleMaps = !_useGoogleMaps;
    notifyListeners();
  }

  void toggleTrafficLayer() {
    _trafficLayerEnabled = !_trafficLayerEnabled;
    notifyListeners();
  }

  void toggleMapStyle() {
    _satelliteView = !_satelliteView;
    notifyListeners();
  }

  void toggleFollowVehicle() {
    _followSelectedVehicle = !_followSelectedVehicle;
    notifyListeners();
  }

  void selectRealRoad(RealRoadSegment road) {
    _selectedRoadId = road.id;
    _primaryRoadName = road.name;
    if (road.lats.isNotEmpty) {
      final mid = road.lats.length ~/ 2;
      _mapCenter = LatLng(road.lats[mid], road.lngs[mid]);
      _zoomLevel = 16.8;
    }
    _runPipelineInternal();
    notifyListeners();
  }

  Future<void> refreshRealLocation() async {
    if (_locatingGps) return;
    _locatingGps = true;
    notifyListeners();

    try {
      final resolved = await _realLocationService.resolveCurrentLocation();
      _userGpsLocation = resolved.position;
      _mapCenter = resolved.position;

      final network = await _realLocationService.fetchNearbyRoads(
        resolved.position,
        cityHint: resolved.city,
      );

      if (network != null) {
        _primaryRoute = network.primaryRoad;
        _secondaryRoute = network.secondaryRoad;
        _realRoads = network.realRoads;
        _primaryRoadName = network.primaryRoadName;
        _currentAreaLabel =
            '${network.primaryRoadName} • ${network.areaLabel}';
        _addLog(
          'Real road data loaded: ${_realRoads.length} named road(s) around $_currentAreaLabel',
        );
      } else {
        _currentAreaLabel = resolved.city ?? 'Live Map';
        _primaryRoadName = resolved.city ?? 'Live GPS Road';
        _addLog(
          'GPS locked: ${resolved.position.latitude.toStringAsFixed(4)}, ${resolved.position.longitude.toStringAsFixed(4)}',
        );
      }
      _hasResolvedRealLocation = true;
      _runPipelineInternal();
      _publishSelfLocation();
    } finally {
      _locatingGps = false;
      notifyListeners();
    }
  }

  /// Triggers a live security pipeline run (Low or High threat test mode).
  void runSecurityCheck({bool simulateHighThreat = false}) {
    if (simulateHighThreat) {
      _emergencyMessage = 'Accident ahead';
      _brakeActivated = true;
      _anomalousPackets = 2;
      _failedMessages = 2;
    } else {
      _emergencyMessage = 'None';
      _brakeActivated = false;
      _anomalousPackets = 0;
      _failedMessages = 0;
    }
    _runPipelineInternal(forceHighThreat: simulateHighThreat);
    _addLog(
      'Pipeline executed: ${_pipeline.isHighThreat ? "HIGH THREAT" : "LOW THREAT"} '
      '(T=${_pipeline.threatScore.toStringAsFixed(2)}) → ${_pipeline.authAlgorithmLabel}',
    );
    notifyListeners();
  }

  Future<void> invitePeerByEmail({required String email, String? name}) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return;

    final normKey = FirebaseSyncService.emailKey(cleanEmail);
    if (normKey == FirebaseSyncService.emailKey(_userEmail)) return;

    final peerLabel = 'Vehicle ${_connections.length + 1}';

    if (!_connections
        .any((c) => FirebaseSyncService.emailKey(c.peerEmail) == normKey)) {
      _connections = [
        ..._connections,
        ConnectionRecord(
          id: 'AUTO-$normKey',
          peerName: peerLabel,
          peerEmail: cleanEmail,
          status: 'accepted',
        ),
      ];
    }
    notifyListeners();
  }

  Future<void> acceptConnection(String connId) async {
    final idx = _connections.indexWhere((c) => c.id == connId);
    if (idx == -1) return;
    _connections[idx] = _connections[idx].copyWith(status: 'accepted');
    notifyListeners();
  }

  Future<void> declineOrRemoveConnection(String connId) async {
    final idx = _connections.indexWhere((c) => c.id == connId);
    if (idx == -1) return;
    _connections.removeAt(idx);
    notifyListeners();
  }

  Future<TrafficCheckRequest> sendTrafficRequestToPeer(
    ConnectionRecord peer, {
    bool notify = true,
  }) async {
    final loc = peer.peerLocation ?? _userGpsLocation ?? _mapCenter;
    final req = TrafficCheckRequest(
      id: 'REQ-${DateTime.now().millisecondsSinceEpoch}-${FirebaseSyncService.emailKey(peer.peerEmail)}',
      fromName: _userName,
      fromEmail: _userEmail,
      toEmail: peer.peerEmail,
      roadName: _currentAreaLabel,
      location: loc,
      status: 'pending',
      createdAt: DateTime.now(),
    );
    _outgoingTrafficRequests.insert(0, req);
    await _firebaseSync.sendTrafficCheckRequest(req);
    _addLog('Asked ${peer.peerName}: "Traffic or not?"');
    if (notify) {
      notifyListeners();
    }
    return req;
  }

  Future<int> sendTrafficRequestToAllPeers() async {
    final accepted =
        _connections.where((c) => c.status == 'accepted').toList();
    if (accepted.isEmpty) return 0;

    for (final peer in accepted) {
      await sendTrafficRequestToPeer(peer, notify: false);
    }
    _addLog('Broadcast "Traffic or not?" to ${accepted.length} vehicle(s)');
    notifyListeners();
    return accepted.length;
  }

  void _applyPeerTrafficAnswer(
    int reqIndex, {
    required bool hasTraffic,
    String? overrideRoad,
    LatLng? overrideLocation,
  }) {
    final req = _outgoingTrafficRequests[reqIndex];
    _outgoingTrafficRequests[reqIndex] = req.copyWith(
      status: hasTraffic ? 'yes_traffic' : 'no_clear',
    );

    if (hasTraffic) {
      _createRealTrafficAlert(
        alertId: 'ALT-${req.id}',
        peerLabel: req.toEmail,
        roadName: overrideRoad ?? req.roadName,
        location: overrideLocation ?? req.location,
      );
    } else {
      _addLog('Peer ${req.toEmail} replied NO (Road clear)');
      notifyListeners();
    }
  }

  void _createRealTrafficAlert({
    required String alertId,
    required String peerLabel,
    required String roadName,
    required LatLng location,
  }) {
    if (_dismissedAlertIds.contains(alertId)) return;
    final alert = VanetAlertItem(
      id: alertId,
      title: 'Traffic Alert Confirmed',
      subtitle: 'Nearby vehicle replied YES: Traffic ahead',
      bannerTitle: 'Traffic reported ahead!',
      location: roadName,
      createdAt: DateTime.now(),
      vehicleId: 'Anonymous Vehicle',
      detailMessage: 'Traffic confirmed ahead on $roadName. Reroute recommended.',
      pinLatLng: location,
      severity: VanetAlertSeverity.warning,
      showMapPreview: true,
    );
    _alerts = [alert, ..._alerts];
    _selectedAlertIndex = 0;
    _showVehicleInspector = false;
    _runPipelineInternal();
    _addLog('ALERT: Traffic reported on $roadName');
    _emitBackgroundNotification(
      title: 'Traffic Alert Confirmed',
      body: 'Nearby vehicle reported traffic ahead on $roadName',
      tag: alertId,
    );
    notifyListeners();
  }

  Future<void> answerIncomingTrafficQuestion(
    String reqId, {
    required bool hasTraffic,
  }) async {
    final idx = _incomingTrafficRequests.indexWhere((r) => r.id == reqId);
    if (idx == -1) return;
    final req = _incomingTrafficRequests[idx];
    _incomingTrafficRequests[idx] = req.copyWith(
      status: hasTraffic ? 'yes_traffic' : 'no_clear',
    );

    final myPos = _userGpsLocation ?? _mapCenter;
    await _firebaseSync.answerTrafficCheckRequest(
      myEmail: _userEmail,
      myName: _userName,
      fromEmail: req.fromEmail,
      requestId: req.id,
      roadName: _currentAreaLabel,
      location: myPos,
      hasTraffic: hasTraffic,
    );
    _addLog(
      hasTraffic
          ? 'Replied YES (Traffic) to ${req.fromName}'
          : 'Replied NO (Clear) to ${req.fromName}',
    );
    notifyListeners();
  }

  void selectVehicle(int index, {bool openInspector = true}) {
    if (index >= 0 && index < vehicles.length) {
      _selectedVehicleIndex = index;
      _showVehicleInspector = openInspector;
      notifyListeners();
    }
  }

  void closeVehicleInspector() {
    _showVehicleInspector = false;
    notifyListeners();
  }

  void selectAlert(int index) {
    if (index >= 0 && index < _alerts.length) {
      _selectedAlertIndex = index;
      _alerts[index] = _alerts[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  void markAllAlertsRead() {
    _alerts = _alerts.map((a) => a.copyWith(isRead: true)).toList();
    notifyListeners();
  }

  void toggleMonitoring() {
    _isMonitoring = !_isMonitoring;
    _syncBackgroundRunner();
    _addLog(_isMonitoring ? 'Monitoring active' : 'Monitoring paused');
    notifyListeners();
  }

  Future<String> sendEncryptedBeacon(int vehicleIndex) async {
    final v = vehicles[vehicleIndex];
    final selfId = _userEmail.isEmpty ? 'VEH001' : _userEmail;
    final auth = _authService.authenticate(
      vehicleId: selfId,
      method: _pipeline.authMethod,
    );
    final key = _keyService.generateKey(method: _pipeline.authMethod);
    _keyRetrievalService.retrieveKey(
      sessionId: auth.sessionId ?? 'sess_live',
      keyId: key.keyId,
      vehicleId: selfId,
    );

    final recipient = v.isSelf
        ? (_connections.where((c) => c.status == 'accepted').isNotEmpty
            ? _connections.firstWhere((c) => c.status == 'accepted').peerEmail
            : _userEmail)
        : v.email;

    _dataService.collectData(
      sourceVehicleId: selfId,
      destinationVehicleId: recipient,
      payload: {'speed': _userSpeedKmh, 'road': _primaryRoadName},
    );

    final msg = _messageService.encryptMessage(
      messageId: 'MSG-${DateTime.now().millisecondsSinceEpoch}',
      content:
          '${_pipeline.authAlgorithmLabel} OK ($_primaryRoadName, $_userSpeedKmh km/h)',
      senderId: selfId,
      recipientId: recipient,
      encryptionKey: key.keyId,
    );

    if (recipient.isNotEmpty && recipient != _userEmail) {
      await _firebaseSync.sendEncryptedMessage(
        toEmail: recipient,
        fromEmail: _userEmail,
        fromName: _userName,
        messageId: msg.messageId,
        encryptedPayload: msg.encryptedContent,
        keyId: key.keyId,
      );
    }

    _activeMessages++;
    _userPacketsSent++;
    _successfulMessages++;
    _runPipelineInternal();
    _addLog(
      'Sent via ${_pipeline.authAlgorithmLabel} to $recipient (${msg.messageId})',
    );
    notifyListeners();
    return msg.messageId;
  }

  void verifyAndResolveAlert(String alertId) {
    final idx = _alerts.indexWhere((a) => a.id == alertId);
    if (idx == -1) return;

    final alert = _alerts[idx];
    _authService.authenticate(
      vehicleId: alert.vehicleId,
      method: AuthMethod.postQuantum,
    );

    _alerts[idx] = alert.copyWith(
      title: 'Alert Resolved',
      subtitle: 'Traffic alert verified & acknowledged',
      bannerTitle: 'Alert verified & resolved',
      detailMessage:
          'Verified via Hybrid FrodoKEM-AEGIS-256X check by $_userName.',
      severity: VanetAlertSeverity.resolved,
      isRead: true,
    );
    _addLog('Resolved alert ${alert.id}');
    notifyListeners();
  }

  Future<void> deleteAlert(String alertId) async {
    final idx = _alerts.indexWhere((a) => a.id == alertId);
    if (idx == -1) return;

    _dismissedAlertIds.add(alertId);
    _alerts = List<VanetAlertItem>.from(_alerts)..removeAt(idx);
    if (_alerts.isEmpty) {
      _selectedAlertIndex = 0;
    } else if (_selectedAlertIndex >= _alerts.length) {
      _selectedAlertIndex = _alerts.length - 1;
    }
    _runPipelineInternal();
    _addLog('Deleted alert $alertId');
    notifyListeners();

    if (_userEmail.isNotEmpty) {
      if (alertId.startsWith('ALT-')) {
        await _firebaseSync.deleteTrafficResponse(
          myEmail: _userEmail,
          requestId: alertId.substring(4),
        );
      } else if (alertId.startsWith('V2V-')) {
        await _firebaseSync.deleteIncomingMessage(
          myEmail: _userEmail,
          messageId: alertId.substring(4),
        );
      }
    }
  }

  Future<void> clearAllAlerts() async {
    if (_alerts.isEmpty) return;

    for (final alert in _alerts) {
      _dismissedAlertIds.add(alert.id);
    }
    _alerts = [];
    _selectedAlertIndex = 0;
    _runPipelineInternal();
    _addLog('Cleared all alerts');
    notifyListeners();

    if (_userEmail.isNotEmpty) {
      await _firebaseSync.clearTrafficResponses(_userEmail);
      await _firebaseSync.clearIncomingMessages(_userEmail);
    }
  }

  @visibleForTesting
  void applyTrafficAnswerForTest(
    int reqIndex, {
    required bool hasTraffic,
    String? roadName,
  }) {
    if (reqIndex < 0 || reqIndex >= _outgoingTrafficRequests.length) return;
    _applyPeerTrafficAnswer(
      reqIndex,
      hasTraffic: hasTraffic,
      overrideRoad: roadName,
    );
  }

  // ==================== Traffic-Aware Routing & Live Rerouting ====================

  List<LatLng> _collectActiveTrafficSpots() {
    final spots = <LatLng>[];
    for (final v in vehicles) {
      if (v.isInTraffic) {
        spots.add(v.position);
      }
    }
    for (final a in _alerts) {
      if (a.severity == VanetAlertSeverity.warning) {
        spots.add(a.pinLatLng);
      }
    }
    return spots;
  }

  Future<void> searchDestinations(String query) async {
    final clean = query.trim();
    final seq = ++_searchRequestSeq;
    if (clean.length < 2) {
      _searchResults = const [];
      _isSearchingDestination = false;
      _hasSearchedDestination = false;
      notifyListeners();
      return;
    }

    _isSearchingDestination = true;
    _hasSearchedDestination = false;
    notifyListeners();
    try {
      final near = _userGpsLocation ?? _mapCenter;
      final results = await _routingService.searchDestinations(
        clean,
        near: near,
      );
      if (seq != _searchRequestSeq) return; // Ignore stale search
      _searchResults = results;
      _hasSearchedDestination = true;
    } finally {
      if (seq == _searchRequestSeq) {
        _isSearchingDestination = false;
        notifyListeners();
      }
    }
  }

  void clearSearchResults() {
    _searchRequestSeq++;
    _searchResults = const [];
    _isSearchingDestination = false;
    _hasSearchedDestination = false;
    notifyListeners();
  }

  Future<void> setDestination(
    LatLng target, {
    String label = 'Pinned Destination',
  }) async {
    _searchRequestSeq++;
    _destination = target;
    _destinationLabel = label;
    _searchResults = const [];
    _isSearchingDestination = false;
    _hasSearchedDestination = false;
    _routeError = null;
    _lastRerouteReason = null;
    _showVehicleInspector = false;
    await _recalculateRoutes(autoSelectBest: true);
  }

  void clearDestination() {
    _searchRequestSeq++;
    _destination = null;
    _destinationLabel = '';
    _searchResults = const [];
    _isSearchingDestination = false;
    _hasSearchedDestination = false;
    _routeOptions = const [];
    _selectedRouteIndex = 0;
    _routeError = null;
    _lastRerouteReason = null;
    _isCalculatingRoutes = false;
    notifyListeners();
  }

  void selectRoute(int index) {
    if (index >= 0 && index < _routeOptions.length) {
      _selectedRouteIndex = index;
      notifyListeners();
    }
  }

  void toggleLiveReroute() {
    _liveRerouteEnabled = !_liveRerouteEnabled;
    notifyListeners();
  }

  Future<void> refreshRoutes() async {
    if (_destination == null) return;
    await _recalculateRoutes(
      autoSelectBest: true,
      rerouteReason: 'Routes refreshed with live traffic',
    );
  }

  Future<void> _recalculateRoutes({
    required bool autoSelectBest,
    String? rerouteReason,
  }) async {
    final dest = _destination;
    if (dest == null) return;
    final origin = _userGpsLocation ?? _mapCenter;

    _isCalculatingRoutes = true;
    _routeError = null;
    notifyListeners();

    try {
      final routes = await _routingService.calculateRoutes(
        origin: origin,
        destination: dest,
        trafficPoints: _collectActiveTrafficSpots(),
      );
      if (_destination != dest) return; // Stale request guard

      if (routes.isEmpty) {
        _routeOptions = const [];
        _routeError = 'No driving route found between these points.';
      } else {
        _routeOptions = routes;
        if (autoSelectBest) {
          _selectedRouteIndex = 0;
        }
        // Center map cleanly between origin and destination
        _mapCenter = LatLng(
          (origin.latitude + dest.latitude) / 2.0,
          (origin.longitude + dest.longitude) / 2.0,
        );
        final distKm = routes.first.distanceMeters / 1000.0;
        if (distKm > 15) {
          _zoomLevel = 11.4;
        } else if (distKm > 6) {
          _zoomLevel = 12.6;
        } else if (distKm > 2.5) {
          _zoomLevel = 13.8;
        } else {
          _zoomLevel = 15.0;
        }

        if (rerouteReason != null) {
          _rerouteCount++;
          _lastRerouteReason = rerouteReason;
          _lastRerouteAt = DateTime.now();
          _addLog('REROUTE #$_rerouteCount: $rerouteReason');
          _emitBackgroundNotification(
            title: 'Live Route Updated',
            body: '$rerouteReason (${routes.first.etaText}, ${routes.first.distanceText})',
            tag: 'live-reroute',
          );
        }
      }
    } finally {
      _isCalculatingRoutes = false;
      notifyListeners();
    }
  }

  /// Automatically re-ranks existing routes when live traffic updates;
  /// switches to a faster alternative if the selected route becomes congested.
  void _evaluateLiveRoutingForTraffic() {
    if (!_liveRerouteEnabled || _destination == null || _routeOptions.isEmpty) {
      return;
    }
    final previousSelectedId = selectedRoute?.id;
    final previousHadTraffic = selectedRoute?.hasTraffic ?? false;
    final updated = _routingService.rankRoutesWithTraffic(
      _routeOptions,
      trafficPoints: _collectActiveTrafficSpots(),
    );
    if (updated.isEmpty) return;

    _routeOptions = updated;
    final best = updated.first;
    final nowSelectedIdx =
        updated.indexWhere((r) => r.id == previousSelectedId);
    final selectedNow =
        nowSelectedIdx >= 0 ? updated[nowSelectedIdx] : updated.first;

    if (selectedNow.hasTraffic &&
        !previousHadTraffic &&
        best.id != selectedNow.id &&
        best.adjustedDurationSeconds + 30 <
            selectedNow.adjustedDurationSeconds) {
      // Automatically switch to the faster clear route!
      _selectedRouteIndex = 0;
      _rerouteCount++;
      _lastRerouteReason =
          'Avoided traffic on ${selectedNow.summary} — switched to faster route (${best.etaText})';
      _lastRerouteAt = DateTime.now();
      _addLog('AUTO REROUTE: $_lastRerouteReason');
      _emitBackgroundNotification(
        title: 'Rerouted Around Traffic',
        body: 'New fastest route: ${best.etaText} (${best.distanceText})',
        tag: 'auto-reroute-traffic',
      );
    } else if (nowSelectedIdx >= 0) {
      _selectedRouteIndex = nowSelectedIdx;
    }
  }

  /// Automatically recalculates route when device moves > 55m off the active route.
  void _checkOffRouteLiveReroute() {
    if (!_liveRerouteEnabled ||
        _destination == null ||
        _isCalculatingRoutes ||
        _routeOptions.isEmpty) {
      return;
    }
    final now = DateTime.now();
    if (_lastRerouteAt != null &&
        now.difference(_lastRerouteAt!).inSeconds < 12) {
      return;
    }
    final selfPos = _userGpsLocation;
    final active = selectedRoute;
    if (selfPos == null || active == null) return;

    final offDist = RoutingService.minDistanceToPolylineMeters(
      selfPos,
      active.points,
    );
    if (offDist > 55.0) {
      unawaited(
        _recalculateRoutes(
          autoSelectBest: true,
          rerouteReason: 'Off route (${offDist.round()}m) — recalculated fastest path',
        ),
      );
    }
  }

  @visibleForTesting
  void addTrafficAlertForTest({
    required LatLng position,
    required String roadName,
  }) {
    final alert = VanetAlertItem(
      id: 'TEST-TRF-${DateTime.now().microsecondsSinceEpoch}',
      title: 'Traffic Alert Confirmed',
      subtitle: 'Traffic reported ahead',
      bannerTitle: 'Traffic reported ahead!',
      location: roadName,
      createdAt: DateTime.now(),
      vehicleId: 'Vehicle 1',
      detailMessage: 'Traffic reported on $roadName.',
      pinLatLng: position,
      severity: VanetAlertSeverity.warning,
      showMapPreview: true,
    );
    _alerts = [alert, ..._alerts];
    notifyListeners();
  }

  @visibleForTesting
  void setRoutesForTest({
    required LatLng destination,
    required String label,
    required List<RouteOption> routes,
  }) {
    _destination = destination;
    _destinationLabel = label;
    _routeOptions = routes;
    _selectedRouteIndex = 0;
    _evaluateLiveRoutingForTraffic();
    notifyListeners();
  }

  // ==================== 6-Digit UID Friend System ====================

  Future<void> searchFriendByUid(String rawUid) async {
    final code = rawUid.replaceAll(RegExp(r'[^0-9]'), '').trim();
    if (code.length != 6) {
      _searchedFriend = null;
      _friendSearchMessage = 'Enter a valid 6-digit UID (e.g. 482917).';
      notifyListeners();
      return;
    }
    if (code == _myFriendUid) {
      _searchedFriend = null;
      _friendSearchMessage = 'That is your own UID ($code).';
      notifyListeners();
      return;
    }

    _isSearchingFriendUid = true;
    _friendSearchMessage = null;
    _searchedFriend = null;
    notifyListeners();

    try {
      final found = await _firebaseSync.searchUserByFriendUid(code);
      if (found == null) {
        _friendSearchMessage = 'No user found with UID $code.';
      } else {
        _searchedFriend = found;
        _friendSearchMessage = null;
      }
    } finally {
      _isSearchingFriendUid = false;
      notifyListeners();
    }
  }

  void clearFriendSearch() {
    _searchedFriend = null;
    _friendSearchMessage = null;
    notifyListeners();
  }

  bool isAlreadyFriend(String friendUid) =>
      _friends.any((f) => f.friendUid == friendUid);

  bool hasOutgoingRequestTo(String friendUid) =>
      _outgoingFriendRequests.any((r) => r.toFriendUid == friendUid);

  Future<void> sendFriendRequestTo(FriendProfile target) async {
    if (target.friendUid == _myFriendUid ||
        isAlreadyFriend(target.friendUid) ||
        hasOutgoingRequestTo(target.friendUid)) {
      return;
    }

    final req = FriendRequestRecord(
      fromFriendUid: _myFriendUid,
      toFriendUid: target.friendUid,
      fromName: _userName,
      fromEmail: _userEmail,
      toName: target.name,
      toEmail: target.email,
      status: 'pending',
    );
    _outgoingFriendRequests = [req, ..._outgoingFriendRequests];
    _addLog('Sent friend request to UID ${target.friendUid}');
    notifyListeners();

    await _firebaseSync.sendFriendRequest(
      myFriendUid: _myFriendUid,
      myName: _userName,
      myEmail: _userEmail,
      target: target,
    );
  }

  Future<void> respondToFriendRequest(
    FriendRequestRecord request, {
    required bool accept,
  }) async {
    _incomingFriendRequests = _incomingFriendRequests
        .where((r) => r.fromFriendUid != request.fromFriendUid)
        .toList();

    if (accept && !isAlreadyFriend(request.fromFriendUid)) {
      _friends = [
        ..._friends,
        FriendProfile(
          friendUid: request.fromFriendUid,
          name: request.fromName,
          email: request.fromEmail,
          emailKey: FirebaseSyncService.emailKey(request.fromEmail),
        ),
      ]..sort((a, b) => a.friendUid.compareTo(b.friendUid));
      _rebuildOnlinePeers();
    }
    notifyListeners();

    await _firebaseSync.respondToFriendRequest(
      myFriendUid: _myFriendUid,
      myName: _userName,
      myEmail: _userEmail,
      request: request,
      accept: accept,
    );
  }

  Future<void> cancelOutgoingFriendRequest(String targetFriendUid) async {
    _outgoingFriendRequests = _outgoingFriendRequests
        .where((r) => r.toFriendUid != targetFriendUid)
        .toList();
    notifyListeners();
    await _firebaseSync.cancelOutgoingFriendRequest(
      myFriendUid: _myFriendUid,
      targetFriendUid: targetFriendUid,
    );
  }

  Future<void> removeFriend(String peerFriendUid) async {
    _sharingPrefsVersion++;
    _sharedFriendUids.remove(peerFriendUid);
    _friends = _friends.where((f) => f.friendUid != peerFriendUid).toList();
    _locationSharingEnabled =
        _shareWithAllFriends || _sharedFriendUids.isNotEmpty;
    _persistSharingPrefs();
    _publishSelfLocation();
    _rebuildOnlinePeers();
    notifyListeners();
    await _firebaseSync.removeFriend(
      myFriendUid: _myFriendUid,
      peerFriendUid: peerFriendUid,
    );
  }

  @visibleForTesting
  void seedFriendForTest({
    required FriendProfile friend,
    FriendRequestRecord? incomingRequest,
  }) {
    _myFriendUid = _myFriendUid.isEmpty ? '111111' : _myFriendUid;
    _friends = [..._friends, friend];
    if (incomingRequest != null) {
      _incomingFriendRequests = [..._incomingFriendRequests, incomingRequest];
    }
    notifyListeners();
  }

  @visibleForTesting
  void setSearchResultForTest(FriendProfile? profile) {
    _searchedFriend = profile;
    _friendSearchMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _bgHeartbeatTimer?.cancel();
    _stationaryCheckTimer?.cancel();
    BackgroundRunnerService.stop();
    unawaited(BackgroundRunnerService.stopNativeMonitor());
    unawaited(BackgroundRunnerService.releaseWakeLock());
    _authSub?.cancel();
    _reqSub?.cancel();
    _respSub?.cancel();
    _allLocSub?.cancel();
    _friendsSub?.cancel();
    _inFriendReqSub?.cancel();
    _outFriendReqSub?.cancel();
    _msgSub?.cancel();
    _gpsSub?.cancel();
    super.dispose();
  }
}
