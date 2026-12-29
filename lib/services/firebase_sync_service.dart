import 'dart:async';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class FriendProfile {
  final String friendUid; // 6-digit unique ID (e.g. '482917')
  final String name;
  final String email;
  final String emailKey;

  const FriendProfile({
    required this.friendUid,
    required this.name,
    required this.email,
    required this.emailKey,
  });
}

class FriendRequestRecord {
  final String fromFriendUid;
  final String toFriendUid;
  final String fromName;
  final String fromEmail;
  final String toName;
  final String toEmail;
  final String status; // 'pending' | 'accepted' | 'declined'

  const FriendRequestRecord({
    required this.fromFriendUid,
    required this.toFriendUid,
    required this.fromName,
    required this.fromEmail,
    required this.toName,
    required this.toEmail,
    required this.status,
  });
}

class ConnectionRecord {
  final String id;
  final String peerName;
  final String peerEmail;
  final String peerFriendUid;
  final String status; // 'pending_incoming', 'pending_outgoing', 'accepted'
  final bool peerSharingEnabled;
  final LatLng? peerLocation;
  final double peerHeadingDeg;
  final int peerSpeedKmh;
  final String avatarIcon;

  const ConnectionRecord({
    required this.id,
    required this.peerName,
    required this.peerEmail,
    this.peerFriendUid = '',
    required this.status,
    this.peerSharingEnabled = false,
    this.peerLocation,
    this.peerHeadingDeg = 0,
    this.peerSpeedKmh = 0,
    this.avatarIcon = 'car',
  });

  ConnectionRecord copyWith({
    String? peerName,
    String? peerFriendUid,
    String? status,
    bool? peerSharingEnabled,
    LatLng? peerLocation,
    bool clearPeerLocation = false,
    double? peerHeadingDeg,
    int? peerSpeedKmh,
    String? avatarIcon,
  }) {
    return ConnectionRecord(
      id: id,
      peerName: peerName ?? this.peerName,
      peerEmail: peerEmail,
      peerFriendUid: peerFriendUid ?? this.peerFriendUid,
      status: status ?? this.status,
      peerSharingEnabled: peerSharingEnabled ?? this.peerSharingEnabled,
      peerLocation:
          clearPeerLocation ? null : (peerLocation ?? this.peerLocation),
      peerHeadingDeg: peerHeadingDeg ?? this.peerHeadingDeg,
      peerSpeedKmh: peerSpeedKmh ?? this.peerSpeedKmh,
      avatarIcon: avatarIcon ?? this.avatarIcon,
    );
  }
}

class TrafficCheckRequest {
  final String id;
  final String fromName;
  final String fromEmail;
  final String toEmail;
  final String roadName;
  final LatLng location;
  final String status; // 'pending', 'yes_traffic', 'no_clear'
  final DateTime createdAt;

  const TrafficCheckRequest({
    required this.id,
    required this.fromName,
    required this.fromEmail,
    required this.toEmail,
    required this.roadName,
    required this.location,
    required this.status,
    required this.createdAt,
  });

  TrafficCheckRequest copyWith({String? status}) {
    return TrafficCheckRequest(
      id: id,
      fromName: fromName,
      fromEmail: fromEmail,
      toEmail: toEmail,
      roadName: roadName,
      location: location,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}

class FirebaseSyncService {
  static const String _databaseUrl =
      'https://vehicle-25ed0-default-rtdb.asia-southeast1.firebasedatabase.app';

  static String get databaseUrl => _databaseUrl;

  Future<String> getIdToken() async {
    try {
      return await _auth?.currentUser?.getIdToken() ?? '';
    } catch (_) {
      return '';
    }
  }

  static const FirebaseOptions _webAndDefaultOptions = FirebaseOptions(
    apiKey: 'AIzaSyDJCjgrMKkqS1k4VT32JQNwFDrmD6PY2eY',
    appId: '1:794870210869:android:502e1dca03a6e562ecac7c',
    messagingSenderId: '794870210869',
    projectId: 'vehicle-25ed0',
    databaseURL: _databaseUrl,
    storageBucket: 'vehicle-25ed0.firebasestorage.app',
  );

  bool _firebaseReady = false;
  bool get firebaseReady => _firebaseReady;

  FirebaseAuth? get _auth => _firebaseReady ? FirebaseAuth.instance : null;
  FirebaseDatabase? get _db {
    if (!_firebaseReady) return null;
    try {
      return FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _databaseUrl,
      );
    } catch (_) {
      return null;
    }
  }

  /// Converts a Gmail/email address into a safe Firebase RTDB key.
  static String emailKey(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return 'unknown';
    return normalized
        .replaceAll('@', '_at_')
        .replaceAll('.', '_dot_')
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
  }

  Future<bool> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        if (kIsWeb) {
          await Firebase.initializeApp(options: _webAndDefaultOptions);
        } else {
          await Firebase.initializeApp();
        }
      }
      _firebaseReady = Firebase.apps.isNotEmpty;
      if (_firebaseReady && kIsWeb && _auth != null) {
        try {
          await _auth!.setPersistence(Persistence.LOCAL);
        } catch (e) {
          debugPrint('Firebase auth persistence note: $e');
        }
        try {
          await _auth!.getRedirectResult();
        } catch (e) {
          debugPrint('Firebase redirect result note: $e');
        }
      }
    } catch (e) {
      debugPrint('Firebase init error: $e');
      _firebaseReady = false;
    }
    return _firebaseReady;
  }

  User? get currentUser => _auth?.currentUser;
  String? get currentUid => _auth?.currentUser?.uid;
  String? get currentEmail => _auth?.currentUser?.email;

  Stream<User?> authStateChanges() {
    if (!_firebaseReady || _auth == null) return const Stream<User?>.empty();
    return _auth!.authStateChanges();
  }

  Future<User?> waitForInitialUser() async {
    if (!_firebaseReady || _auth == null) return null;
    if (_auth!.currentUser != null) return _auth!.currentUser;
    try {
      return await _auth!.authStateChanges().first.timeout(
            const Duration(seconds: 3),
            onTimeout: () => _auth?.currentUser,
          );
    } catch (_) {
      return _auth?.currentUser;
    }
  }

  Future<Map<String, dynamic>?> fetchUserProfile(String uid) async {
    if (!_firebaseReady || _db == null) return null;
    try {
      final snap = await _db!.ref('users/$uid').get();
      if (snap.value is Map) {
        return Map<String, dynamic>.from(snap.value as Map);
      }
    } catch (_) {}
    return null;
  }

  /// Persists the user's explicit Start/Stop/per-friend sharing choice in Firebase
  /// so it survives page refreshes, app restarts, and going outside/returning.
  Future<void> saveSharingPreference({
    required String uid,
    required bool sharingEnabled,
    required bool shareToAll,
    required List<String> sharedToUids,
  }) async {
    if (!_firebaseReady || _db == null || uid.isEmpty) return;
    try {
      await _db!.ref('users/$uid/sharingPrefs').set({
        'sharingEnabled': sharingEnabled,
        'shareToAll': shareToAll,
        'sharedToUids': {
          for (final id in sharedToUids) id: true,
        },
        'updatedAt': ServerValue.timestamp,
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> fetchSharingPreference(String uid) async {
    if (!_firebaseReady || _db == null || uid.isEmpty) return null;
    try {
      final snap = await _db!.ref('users/$uid/sharingPrefs').get();
      if (snap.value is Map) {
        return Map<String, dynamic>.from(snap.value as Map);
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveAvatarIcon({
    required String uid,
    required String iconKey,
  }) async {
    if (!_firebaseReady || _db == null || uid.isEmpty) return;
    try {
      await _db!.ref('users/$uid/avatarIcon').set(iconKey);
    } catch (_) {}
  }

  Future<String?> fetchAvatarIcon(String uid) async {
    if (!_firebaseReady || _db == null || uid.isEmpty) return null;
    try {
      final snap = await _db!.ref('users/$uid/avatarIcon').get();
      final val = snap.value?.toString().trim();
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {}
    return null;
  }

  Future<({bool success, String? uid, String? name, String message})>
      signInOrRegister({
    required String email,
    required String password,
    required String displayName,
    required bool isRegister,
  }) async {
    if (!_firebaseReady || _auth == null) {
      return (
        success: true,
        uid: 'local_${emailKey(email)}',
        name: displayName,
        message: 'Signed in locally (Firebase offline)',
      );
    }

    try {
      UserCredential cred;
      if (isRegister) {
        cred = await _auth!.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await cred.user?.updateDisplayName(displayName);
      } else {
        cred = await _auth!.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      final uid = cred.user?.uid;
      String resolvedName = displayName;
      if (!isRegister) {
        // Preserve the user's real saved Name instead of overwriting with email prefix!
        final authName = cred.user?.displayName?.trim() ?? '';
        String storedName = '';
        if (uid != null && _db != null) {
          try {
            final snap = await _db!.ref('users/$uid/displayName').get();
            storedName = snap.value?.toString().trim() ?? '';
          } catch (_) {}
        }
        if (storedName.isNotEmpty) {
          resolvedName = storedName;
        } else if (authName.isNotEmpty) {
          resolvedName = authName;
        }
      }

      if (uid != null && _db != null) {
        final updates = <String, Object?>{
          'email': email.trim().toLowerCase(),
          'emailKey': emailKey(email),
          'updatedAt': ServerValue.timestamp,
        };
        if (isRegister || resolvedName.isNotEmpty) {
          updates['displayName'] = resolvedName;
        }
        await _db!.ref('users/$uid').update(updates);
      }

      return (
        success: true,
        uid: uid,
        name: resolvedName,
        message: 'Connected to Firebase',
      );
    } on FirebaseAuthException catch (e) {
      return (
        success: false,
        uid: null,
        name: null,
        message: e.message ?? 'Authentication failed',
      );
    } catch (e) {
      return (
        success: false,
        uid: null,
        name: null,
        message: e.toString(),
      );
    }
  }

  Future<void> updateUserDisplayName({
    required String uid,
    required String friendUid,
    required String newName,
  }) async {
    final clean = newName.trim();
    if (!_firebaseReady || clean.isEmpty) return;
    try {
      await _auth?.currentUser?.updateDisplayName(clean);
    } catch (_) {}
    if (_db != null && uid.isNotEmpty) {
      try {
        await _db!.ref('users/$uid').update({
          'displayName': clean,
          'updatedAt': ServerValue.timestamp,
        });
      } catch (_) {}
    }
    if (_db != null && friendUid.isNotEmpty) {
      try {
        await _db!.ref('uid_directory/$friendUid').update({
          'name': clean,
        });
      } catch (_) {}
    }
  }

  Future<({bool success, String? uid, String? email, String? name, String message})>
      signInWithGoogle() async {
    if (!_firebaseReady || _auth == null) {
      return (
        success: true,
        uid: 'google_local_${DateTime.now().millisecondsSinceEpoch}',
        email: 'driver@gmail.com',
        name: 'Google Driver',
        message: 'Signed in locally',
      );
    }

    try {
      final provider = GoogleAuthProvider();
      provider.addScope('email');
      provider.addScope('profile');

      final UserCredential cred;
      if (kIsWeb) {
        try {
          cred = await _auth!.signInWithPopup(provider);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'popup-blocked' ||
              e.code == 'operation-not-supported-in-this-environment') {
            await _auth!.signInWithRedirect(provider);
            return (
              success: false,
              uid: null,
              email: null,
              name: null,
              message: 'Redirecting to Google sign-in...',
            );
          }
          rethrow;
        }
      } else {
        cred = await _auth!.signInWithProvider(provider);
      }

      final user = cred.user;
      final uid = user?.uid;
      final email = (user?.email ?? '').trim().toLowerCase();
      final name = (user?.displayName?.trim().isNotEmpty ?? false)
          ? user!.displayName!.trim()
          : (email.isNotEmpty ? email.split('@').first : 'Google Driver');

      if (uid != null && _db != null && email.isNotEmpty) {
        await _db!.ref('users/$uid').update({
          'displayName': name,
          'email': email,
          'emailKey': emailKey(email),
          'provider': 'google',
          'updatedAt': ServerValue.timestamp,
        });
      }

      return (
        success: true,
        uid: uid,
        email: email,
        name: name,
        message: 'Signed in with Google',
      );
    } on FirebaseAuthException catch (e) {
      return (
        success: false,
        uid: null,
        email: null,
        name: null,
        message: e.message ?? 'Google sign-in failed',
      );
    } catch (e) {
      return (
        success: false,
        uid: null,
        email: null,
        name: null,
        message: e.toString(),
      );
    }
  }

  Future<void> signOut() async {
    if (_firebaseReady && _auth != null) {
      await _auth!.signOut();
    }
  }

  Future<void> publishLocation({
    required String uid,
    required String email,
    required String name,
    required LatLng position,
    required double headingDeg,
    required int speedKmh,
    required bool sharingEnabled,
    bool isOnline = true,
    int? stationarySinceMs,
    double? stationaryAnchorLat,
    double? stationaryAnchorLng,
    bool inTraffic = false,
    String? friendUid,
    bool shareToAll = false,
    List<String> sharedToUids = const [],
    String avatarIcon = 'car',
  }) async {
    if (!_firebaseReady || _db == null || email.trim().isEmpty) return;
    final key = emailKey(email);
    final ref = _db!.ref('locations/$key');

    if (isOnline && sharingEnabled) {
      // Mark only isOnline=false on abrupt disconnect — keep sharingEnabled intact
      // so refreshing or briefly leaving the app never turns off the user's Start choice!
      try {
        await ref.onDisconnect().update({
          'isOnline': false,
          'updatedAt': ServerValue.timestamp,
        });
      } catch (_) {}
    } else {
      try {
        await ref.onDisconnect().cancel();
      } catch (_) {}
    }

    await ref.set({
      'uid': uid,
      'email': email.trim().toLowerCase(),
      'name': name,
      'lat': position.latitude,
      'lng': position.longitude,
      'heading': headingDeg,
      'speed': speedKmh,
      'sharingEnabled': sharingEnabled,
      'shareToAll': sharingEnabled && shareToAll,
      'sharedToUids': {
        for (final uid in sharedToUids) uid: true,
      },
      'isOnline': isOnline,
      'inTraffic': inTraffic,
      'avatarIcon': avatarIcon,
      'friendUid': ?friendUid,
      'stationarySinceMs': ?stationarySinceMs,
      'stationaryAnchorLat': ?stationaryAnchorLat,
      'stationaryAnchorLng': ?stationaryAnchorLng,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Stream<DatabaseEvent>? watchPeerLocation(String peerEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('locations/${emailKey(peerEmail)}').onValue;
  }

  /// Generates a stable 6-digit UID (100000–999999) from any string seed.
  static String deterministicSixDigitUid(String seed) {
    final clean = seed.trim().toLowerCase();
    if (clean.isEmpty) return '100000';
    var hash = 2166136261;
    for (final code in clean.codeUnits) {
      hash ^= code;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    final num6 = 100000 + (hash % 900000);
    return num6.toString();
  }

  /// Ensures this user has a unique, persistent 6-digit friend UID registered
  /// in Firebase RTDB (`users/$uid/friendUid` and `uid_directory/$code`).
  Future<String> ensureUniqueSixDigitUid({
    required String uid,
    required String email,
    required String name,
  }) async {
    final fallback = deterministicSixDigitUid(email.isNotEmpty ? email : uid);
    if (!_firebaseReady || _db == null || uid.isEmpty) {
      return fallback;
    }

    try {
      final userRef = _db!.ref('users/$uid');
      final existingSnap = await userRef.child('friendUid').get();
      final existing = existingSnap.value?.toString().trim() ?? '';
      if (RegExp(r'^\d{6}$').hasMatch(existing)) {
        // Keep uid_directory in sync
        await _db!.ref('uid_directory/$existing').set({
          'friendUid': existing,
          'uid': uid,
          'name': name,
          'email': email.trim().toLowerCase(),
          'emailKey': emailKey(email),
          'updatedAt': ServerValue.timestamp,
        });
        return existing;
      }

      final rng = math.Random.secure();
      String chosen = fallback;
      for (var attempt = 0; attempt < 8; attempt++) {
        final candidate = attempt == 0
            ? fallback
            : (100000 + rng.nextInt(900000)).toString();
        final dirSnap = await _db!.ref('uid_directory/$candidate').get();
        if (!dirSnap.exists) {
          chosen = candidate;
          break;
        }
        final data = dirSnap.value;
        if (data is Map &&
            data['email']?.toString().toLowerCase() ==
                email.trim().toLowerCase()) {
          chosen = candidate;
          break;
        }
      }

      await userRef.update({'friendUid': chosen});
      await _db!.ref('uid_directory/$chosen').set({
        'friendUid': chosen,
        'uid': uid,
        'name': name,
        'email': email.trim().toLowerCase(),
        'emailKey': emailKey(email),
        'updatedAt': ServerValue.timestamp,
      });
      return chosen;
    } catch (_) {
      return fallback;
    }
  }

  /// Looks up a user in the directory by their exact 6-digit friend UID.
  Future<FriendProfile?> searchUserByFriendUid(String friendUid) async {
    final code = friendUid.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) return null;
    if (!_firebaseReady || _db == null) return null;

    try {
      final snap = await _db!.ref('uid_directory/$code').get();
      if (snap.value is! Map) return null;
      final map = Map<String, dynamic>.from(snap.value as Map);
      final email = (map['email']?.toString() ?? '').trim().toLowerCase();
      if (email.isEmpty) return null;
      return FriendProfile(
        friendUid: code,
        name: (map['name']?.toString().trim().isNotEmpty ?? false)
            ? map['name'].toString().trim()
            : 'Vehicle $code',
        email: email,
        emailKey: map['emailKey']?.toString() ?? emailKey(email),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> sendFriendRequest({
    required String myFriendUid,
    required String myName,
    required String myEmail,
    required FriendProfile target,
  }) async {
    if (!_firebaseReady || _db == null) return;
    final payload = {
      'fromFriendUid': myFriendUid,
      'toFriendUid': target.friendUid,
      'fromName': myName,
      'fromEmail': myEmail.trim().toLowerCase(),
      'toName': target.name,
      'toEmail': target.email.trim().toLowerCase(),
      'status': 'pending',
      'createdAt': ServerValue.timestamp,
    };
    await _db!
        .ref('friend_requests/${target.friendUid}/$myFriendUid')
        .set(payload);
    await _db!
        .ref('outgoing_friend_requests/$myFriendUid/${target.friendUid}')
        .set(payload);
  }

  Future<void> respondToFriendRequest({
    required String myFriendUid,
    required String myName,
    required String myEmail,
    required FriendRequestRecord request,
    required bool accept,
  }) async {
    if (!_firebaseReady || _db == null) return;
    final senderUid = request.fromFriendUid;
    final status = accept ? 'accepted' : 'declined';

    await _db!
        .ref('friend_requests/$myFriendUid/$senderUid')
        .update({'status': status, 'respondedAt': ServerValue.timestamp});
    await _db!
        .ref('outgoing_friend_requests/$senderUid/$myFriendUid')
        .update({'status': status});

    if (accept) {
      await _db!.ref('friends/$myFriendUid/$senderUid').set({
        'friendUid': senderUid,
        'name': request.fromName,
        'email': request.fromEmail.trim().toLowerCase(),
        'emailKey': emailKey(request.fromEmail),
        'addedAt': ServerValue.timestamp,
      });
      await _db!.ref('friends/$senderUid/$myFriendUid').set({
        'friendUid': myFriendUid,
        'name': myName,
        'email': myEmail.trim().toLowerCase(),
        'emailKey': emailKey(myEmail),
        'addedAt': ServerValue.timestamp,
      });
    } else {
      await _db!.ref('friend_requests/$myFriendUid/$senderUid').remove();
      await _db!.ref('outgoing_friend_requests/$senderUid/$myFriendUid').remove();
    }
  }

  Future<void> cancelOutgoingFriendRequest({
    required String myFriendUid,
    required String targetFriendUid,
  }) async {
    if (!_firebaseReady || _db == null) return;
    await _db!
        .ref('friend_requests/$targetFriendUid/$myFriendUid')
        .remove();
    await _db!
        .ref('outgoing_friend_requests/$myFriendUid/$targetFriendUid')
        .remove();
  }

  Future<void> removeFriend({
    required String myFriendUid,
    required String peerFriendUid,
  }) async {
    if (!_firebaseReady || _db == null) return;
    await _db!.ref('friends/$myFriendUid/$peerFriendUid').remove();
    await _db!.ref('friends/$peerFriendUid/$myFriendUid').remove();
    await _db!.ref('friend_requests/$myFriendUid/$peerFriendUid').remove();
    await _db!.ref('friend_requests/$peerFriendUid/$myFriendUid').remove();
    await _db!
        .ref('outgoing_friend_requests/$myFriendUid/$peerFriendUid')
        .remove();
    await _db!
        .ref('outgoing_friend_requests/$peerFriendUid/$myFriendUid')
        .remove();
  }

  Stream<DatabaseEvent>? watchFriends(String myFriendUid) {
    if (!_firebaseReady || _db == null || myFriendUid.isEmpty) return null;
    return _db!.ref('friends/$myFriendUid').onValue;
  }

  Stream<DatabaseEvent>? watchIncomingFriendRequests(String myFriendUid) {
    if (!_firebaseReady || _db == null || myFriendUid.isEmpty) return null;
    return _db!.ref('friend_requests/$myFriendUid').onValue;
  }

  Stream<DatabaseEvent>? watchOutgoingFriendRequests(String myFriendUid) {
    if (!_firebaseReady || _db == null || myFriendUid.isEmpty) return null;
    return _db!.ref('outgoing_friend_requests/$myFriendUid').onValue;
  }

  /// Watches all active app users so everyone using the app is automatically connected.
  Stream<DatabaseEvent>? watchAllLocations() {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('locations').onValue;
  }

  Future<void> sendConnectionInvitation({
    required String fromEmail,
    required String fromName,
    required String toEmail,
    required String toName,
  }) async {
    if (!_firebaseReady || _db == null) return;
    final toKey = emailKey(toEmail);
    final fromKey = emailKey(fromEmail);
    await _db!.ref('invitations/$toKey/$fromKey').set({
      'fromEmail': fromEmail.trim().toLowerCase(),
      'fromName': fromName,
      'status': 'pending',
      'createdAt': ServerValue.timestamp,
    });
    await _db!.ref('outgoing_invitations/$fromKey/$toKey').set({
      'toEmail': toEmail.trim().toLowerCase(),
      'toName': toName,
      'status': 'pending',
      'createdAt': ServerValue.timestamp,
    });
  }

  Stream<DatabaseEvent>? watchIncomingInvitations(String myEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('invitations/${emailKey(myEmail)}').onValue;
  }

  Stream<DatabaseEvent>? watchOutgoingInvitations(String myEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('outgoing_invitations/${emailKey(myEmail)}').onValue;
  }

  Stream<DatabaseEvent>? watchConnections(String myEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('connections/${emailKey(myEmail)}').onValue;
  }

  Future<void> respondToInvitation({
    required String myEmail,
    required String myName,
    required String peerEmail,
    required String peerName,
    required bool accept,
  }) async {
    if (!_firebaseReady || _db == null) return;
    final meKey = emailKey(myEmail);
    final peerKey = emailKey(peerEmail);
    await _db!.ref('invitations/$meKey/$peerKey').update({
      'status': accept ? 'accepted' : 'declined',
      'respondedAt': ServerValue.timestamp,
    });
    await _db!.ref('outgoing_invitations/$peerKey/$meKey').update({
      'status': accept ? 'accepted' : 'declined',
    });

    if (accept) {
      await _db!.ref('connections/$meKey/$peerKey').set({
        'peerEmail': peerEmail.trim().toLowerCase(),
        'peerName': peerName,
        'acceptedAt': ServerValue.timestamp,
      });
      await _db!.ref('connections/$peerKey/$meKey').set({
        'peerEmail': myEmail.trim().toLowerCase(),
        'peerName': myName,
        'acceptedAt': ServerValue.timestamp,
      });
    }
  }

  Future<void> removeConnection({
    required String myEmail,
    required String peerEmail,
  }) async {
    if (!_firebaseReady || _db == null) return;
    final meKey = emailKey(myEmail);
    final peerKey = emailKey(peerEmail);
    await _db!.ref('connections/$meKey/$peerKey').remove();
    await _db!.ref('connections/$peerKey/$meKey').remove();
    await _db!.ref('invitations/$meKey/$peerKey').remove();
    await _db!.ref('outgoing_invitations/$meKey/$peerKey').remove();
  }

  Future<void> sendTrafficCheckRequest(TrafficCheckRequest req) async {
    if (!_firebaseReady || _db == null) return;
    final toKey = emailKey(req.toEmail);
    await _db!.ref('traffic_requests/$toKey/${req.id}').set({
      'id': req.id,
      'fromName': req.fromName,
      'fromEmail': req.fromEmail.trim().toLowerCase(),
      'toEmail': req.toEmail.trim().toLowerCase(),
      'roadName': req.roadName,
      'lat': req.location.latitude,
      'lng': req.location.longitude,
      'status': req.status,
      'createdAt': ServerValue.timestamp,
    });
  }

  Future<void> answerTrafficCheckRequest({
    required String myEmail,
    required String myName,
    required String fromEmail,
    required String requestId,
    required String roadName,
    required LatLng location,
    required bool hasTraffic,
  }) async {
    if (!_firebaseReady || _db == null) return;
    final meKey = emailKey(myEmail);
    final fromKey = emailKey(fromEmail);
    final status = hasTraffic ? 'yes_traffic' : 'no_clear';
    await _db!.ref('traffic_requests/$meKey/$requestId').update({
      'status': status,
    });
    await _db!.ref('traffic_responses/$fromKey/$requestId').set({
      'requestId': requestId,
      'fromEmail': myEmail.trim().toLowerCase(),
      'fromName': myName,
      'roadName': roadName,
      'lat': location.latitude,
      'lng': location.longitude,
      'status': status,
      'respondedAt': ServerValue.timestamp,
    });
  }

  Future<void> sendEncryptedMessage({
    required String toEmail,
    required String fromEmail,
    required String fromName,
    required String messageId,
    required String encryptedPayload,
    required String keyId,
  }) async {
    if (!_firebaseReady || _db == null) return;
    await _db!.ref('messages/${emailKey(toEmail)}/$messageId').set({
      'messageId': messageId,
      'fromEmail': fromEmail.trim().toLowerCase(),
      'fromName': fromName,
      'encryptedPayload': encryptedPayload,
      'keyId': keyId,
      'sentAt': ServerValue.timestamp,
    });
  }

  Stream<DatabaseEvent>? watchTrafficRequests(String myEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('traffic_requests/${emailKey(myEmail)}').onValue;
  }

  Stream<DatabaseEvent>? watchTrafficResponses(String myEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('traffic_responses/${emailKey(myEmail)}').onValue;
  }

  Stream<DatabaseEvent>? watchIncomingMessages(String myEmail) {
    if (!_firebaseReady || _db == null) return null;
    return _db!.ref('messages/${emailKey(myEmail)}').onValue;
  }

  Future<void> deleteTrafficResponse({
    required String myEmail,
    required String requestId,
  }) async {
    if (!_firebaseReady || _db == null || myEmail.trim().isEmpty) return;
    await _db!
        .ref('traffic_responses/${emailKey(myEmail)}/$requestId')
        .remove();
  }

  Future<void> clearTrafficResponses(String myEmail) async {
    if (!_firebaseReady || _db == null || myEmail.trim().isEmpty) return;
    await _db!.ref('traffic_responses/${emailKey(myEmail)}').remove();
  }

  Future<void> deleteIncomingMessage({
    required String myEmail,
    required String messageId,
  }) async {
    if (!_firebaseReady || _db == null || myEmail.trim().isEmpty) return;
    await _db!.ref('messages/${emailKey(myEmail)}/$messageId').remove();
  }

  Future<void> clearIncomingMessages(String myEmail) async {
    if (!_firebaseReady || _db == null || myEmail.trim().isEmpty) return;
    await _db!.ref('messages/${emailKey(myEmail)}').remove();
  }

  /// Checks/requests background location permission on native mobile platforms.
  Future<LocationPermission> ensureLocationPermission() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      return perm;
    } catch (_) {
      return LocationPermission.unableToDetermine;
    }
  }

  Future<bool> openAppLocationSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  Stream<Position>? getDeviceGpsStream() {
    try {
      LocationSettings settings;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        settings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 5),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Friends Live Sharing Active',
            notificationText:
                'Live location sharing active in background',
            enableWakeLock: true,
            setOngoing: true,
          ),
        );
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        settings = AppleSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          allowBackgroundLocationUpdates: true,
          showBackgroundLocationIndicator: true,
          pauseLocationUpdatesAutomatically: false,
        );
      } else {
        settings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        );
      }

      return Geolocator.getPositionStream(locationSettings: settings);
    } catch (_) {
      return null;
    }
  }
}
