import 'package:latlong2/latlong.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle/main.dart';
import 'package:vehicle/models/vanet_data.dart';
import 'package:vehicle/screens/connections_screen.dart';
import 'package:vehicle/screens/notifications_screen.dart';
import 'package:vehicle/screens/profile_screen.dart';
import 'package:vehicle/services/firebase_sync_service.dart';
import 'package:vehicle/services/routing_service.dart';
import 'package:vehicle/services/vanet_security_pipeline_service.dart';
import 'package:vehicle/state/vanet_controller.dart';

void main() {
  test('SHA-256 and HSOA pipeline routes Low vs High threat accurately', () {
    // Known FIPS 180-4 SHA-256 vector for "abc"
    expect(
      VanetSecurityPipelineService.sha256Hex('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );

    final service = VanetSecurityPipelineService();
    final telemetry = VehicleTelemetryRecord(
      vehicleId: 'VEH001',
      speedKmh: 65,
      accelerationMs2: 2.5,
      brakeActivated: false,
      trafficInfo: 'Clear road',
      emergencyMessage: 'None',
      timestamp: DateTime.now(),
      latitude: 13.0827,
      longitude: 80.2707,
      roadName: 'Anna Salai',
    );

    final lowRes = service.executePipeline(
      telemetry: telemetry,
      totalPackets: 20,
      successfulMessages: 20,
      failedMessages: 0,
      anomalousPackets: 0,
      emergencyActive: false,
    );
    expect(lowRes.isHighThreat, isFalse);
    expect(lowRes.threatLevel, ThreatLevel.low);
    expect(lowRes.authAlgorithmLabel, 'ASCON-AEAD 128');
    expect(lowRes.selectedSessionKey.length, 32);

    final highRes = service.executePipeline(
      telemetry: telemetry,
      totalPackets: 20,
      successfulMessages: 12,
      failedMessages: 6,
      anomalousPackets: 4,
      emergencyActive: true,
    );
    expect(highRes.isHighThreat, isTrue);
    expect(highRes.threatLevel, ThreatLevel.high);
    expect(highRes.authAlgorithmLabel, 'Hybrid FrodoKEM-AEGIS-256X');
    expect(highRes.serverVerified, isTrue);
    expect(highRes.keyRetrieved, isTrue);
    expect(highRes.decryptionSuccess, isTrue);
    expect(highRes.messageDelivered, isTrue);
  });

  test('Controller tracks background lifecycle state cleanly', () {
    final controller = VanetController(skipFirebaseInit: true);
    expect(controller.backgroundMonitoringEnabled, isTrue);
    expect(controller.isAppInBackground, isFalse);

    controller.onAppLifecycleChanged(AppLifecycleState.paused);
    expect(controller.isAppInBackground, isTrue);

    controller.onAppLifecycleChanged(AppLifecycleState.resumed);
    expect(controller.isAppInBackground, isFalse);

    controller.toggleBackgroundMonitoring();
    expect(controller.backgroundMonitoringEnabled, isFalse);
    controller.dispose();
  });

  testWidgets(
    'VANET LiveTrack real-road flow: Login, Map, Pipeline/Roads/Peers, Alerts, Settings',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const VanetApp(skipFirebaseInit: true),
      );
      await tester.pump();

      // 1. Login screen shows real-road, background, and SHA-256 + HSOA highlights
      expect(find.text('Friends Live Sharing'), findsOneWidget);
      expect(find.text('Real OSM Roads'), findsOneWidget);
      expect(find.text('Background Active'), findsOneWidget);
      expect(find.text('SHA-256 + HSOA'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Gmail'),
        'driver.a@gmail.com',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'secret123',
      );
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Sign In'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
      await tester.pumpAndSettle();

      // 2. Map shows BG LIVE & sharing stopped by default (Start button ready!)
      expect(find.text('BG LIVE'), findsOneWidget);
      expect(find.text('No Friends Sharing Now'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);

      // 3. Navigate directly to Friends tab -> 6-digit UID, Start/Stop sharing, search, friend list
      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      expect(find.text('Friends &\nLive Sharing'), findsOneWidget);
      expect(find.text('Your UID'), findsOneWidget);
      expect(find.text('Sharing Stopped'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Stop'), findsOneWidget);

      // Tap Start -> broadcasts live to all friends
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('Sharing Ready'), findsOneWidget);

      // Tap Stop -> hides location from all friends
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('Sharing Stopped'), findsOneWidget);

      expect(find.text('Add Friend by 6-Digit UID'), findsOneWidget);
      expect(find.text('Friends List (0)'), findsOneWidget);

      // 4. Alerts tab starts empty (no filter chips)
      await tester.tap(find.text('Alerts'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('No notifications yet'), findsOneWidget);
      expect(find.text('Warnings'), findsNothing);
      expect(find.text('Resolved'), findsNothing);

      // 5. Settings tab shows background toggle & Log Out button (no security info card)
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Run Monitoring in Background'), findsOneWidget);
      expect(find.text('Real-Road VANET Security'), findsNothing);

      final logoutButton = find.widgetWithText(OutlinedButton, 'Log Out');
      await tester.scrollUntilVisible(
        logoutButton,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(logoutButton);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(logoutButton);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Log Out'));
      await tester.pumpAndSettle();
      expect(find.text('Friends Live Sharing'), findsOneWidget);
    },
  );

  test('RoutingService ranks alternatives using live traffic penalties and selects fastest route', () {
    final service = RoutingService();
    const trafficSpot = LatLng(13.0830, 80.2710);

    final congestedShort = RouteOption(
      id: 'r_short',
      label: 'Route A',
      summary: 'via Court Road',
      points: const [
        LatLng(13.0820, 80.2700),
        LatLng(13.0830, 80.2710), // hits traffic!
        LatLng(13.0850, 80.2730),
      ],
      distanceMeters: 1800,
      baseDurationSeconds: 300, // 5 min base, +4 min jam = 9 min
      trafficPenaltySeconds: 0,
      trafficHits: 0,
      isRecommended: false,
    );
    final clearAlt = RouteOption(
      id: 'r_clear',
      label: 'Route B',
      summary: 'via Bypass Road',
      points: const [
        LatLng(13.0820, 80.2700),
        LatLng(13.0880, 80.2780), // far from traffic spot
        LatLng(13.0850, 80.2730),
      ],
      distanceMeters: 2400,
      baseDurationSeconds: 360, // 6 min clear
      trafficPenaltySeconds: 0,
      trafficHits: 0,
      isRecommended: false,
    );

    final ranked = service.rankRoutesWithTraffic(
      [congestedShort, clearAlt],
      trafficPoints: const [trafficSpot],
    );

    expect(ranked.length, 2);
    expect(ranked.first.id, 'r_clear');
    expect(ranked.first.label, 'Fastest');
    expect(ranked.first.isRecommended, isTrue);
    expect(ranked.first.hasTraffic, isFalse);
    expect(ranked.first.distanceText, '2.4 km');
    expect(ranked.first.etaText, '6 min');

    expect(ranked.last.id, 'r_short');
    expect(ranked.last.hasTraffic, isTrue);
    expect(ranked.last.trafficHits, 1);
    expect(ranked.last.etaText, '9 min');
  });

  test('Controller automatically reroutes when live traffic blocks selected route', () {
    final controller = VanetController(skipFirebaseInit: true);
    const jamPoint = LatLng(13.0830, 80.2710);

    // Seed a traffic alert on Route A
    controller.addTrafficAlertForTest(
      position: jamPoint,
      roadName: 'Court Road',
    );

    controller.setRoutesForTest(
      destination: const LatLng(13.0850, 80.2730),
      label: 'Town Hall',
      routes: const [
        RouteOption(
          id: 'route_a',
          label: 'Fastest',
          summary: 'via Court Road',
          points: [
            LatLng(13.0820, 80.2700),
            jamPoint,
            LatLng(13.0850, 80.2730),
          ],
          distanceMeters: 1500,
          baseDurationSeconds: 240, // +4 min = 8 min
          trafficPenaltySeconds: 0,
          trafficHits: 0,
          isRecommended: true,
        ),
        RouteOption(
          id: 'route_b',
          label: 'Alt 1',
          summary: 'via Ring Road',
          points: [
            LatLng(13.0820, 80.2700),
            LatLng(13.0890, 80.2810),
            LatLng(13.0850, 80.2730),
          ],
          distanceMeters: 2100,
          baseDurationSeconds: 300, // 5 min clear
          trafficPenaltySeconds: 0,
          trafficHits: 0,
          isRecommended: false,
        ),
      ],
    );

    expect(controller.selectedRoute?.id, 'route_b');
    expect(controller.selectedRoute?.isRecommended, isTrue);
    expect(controller.rerouteCount, 1);
    expect(controller.lastRerouteReason, contains('Avoided traffic'));
    controller.dispose();
  });

  test('Auto traffic detection is disabled for stationary vehicles', () {
    final controller = VanetController(skipFirebaseInit: true);
    expect(controller.isVehicleInTraffic('lava129g@gmail.com'), isFalse);
    expect(controller.stationarySecondsFor('lava129g@gmail.com'), 0);
    expect(controller.alerts, isEmpty);
    controller.dispose();
  });

  test('6-digit friend UID generation is always 6 digits and unique per email', () {
    final uidA = FirebaseSyncService.deterministicSixDigitUid('alice@gmail.com');
    final uidB = FirebaseSyncService.deterministicSixDigitUid('bob@gmail.com');
    expect(RegExp(r'^\d{6}$').hasMatch(uidA), isTrue);
    expect(RegExp(r'^\d{6}$').hasMatch(uidB), isTrue);
    expect(uidA, isNot(uidB));
  });

  testWidgets(
    'ConnectionsScreen displays 6-digit UID, search result, friend request accept, and Friends List',
    (WidgetTester tester) async {
      final controller = VanetController(skipFirebaseInit: true);
      controller.seedFriendForTest(
        friend: const FriendProfile(
          friendUid: '482917',
          name: 'Hidden Name',
          email: 'hidden@gmail.com',
          emailKey: 'hidden_at_gmail_dot_com',
        ),
        incomingRequest: const FriendRequestRecord(
          fromFriendUid: '739204',
          toFriendUid: '111111',
          fromName: 'Secret Sender',
          fromEmail: 'sender@gmail.com',
          toName: 'Me',
          toEmail: 'me@gmail.com',
          status: 'pending',
        ),
      );
      controller.setSearchResultForTest(
        const FriendProfile(
          friendUid: '551234',
          name: 'Found User',
          email: 'found@gmail.com',
          emailKey: 'found_at_gmail_dot_com',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ConnectionsScreen(
            controller: controller,
            onOpenMap: () {},
            onOpenAlerts: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your UID'), findsOneWidget);
      expect(find.text('111111'), findsOneWidget);
      expect(find.text('Found User'), findsOneWidget);
      expect(find.text('UID: 551234'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Add Friend'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Add Friend'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Secret Sender • UID: 739204'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Secret Sender • UID: 739204'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('hidden@gmail.com'), findsNothing);
      expect(find.text('sender@gmail.com'), findsNothing);

      // Accept incoming request -> moves into Friends List (2)
      await tester.ensureVisible(find.text('Accept'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(controller.friends.length, 2);
      expect(controller.incomingFriendRequests, isEmpty);

      await tester.scrollUntilVisible(
        find.text('Hidden Name'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Hidden Name'), findsOneWidget);
      expect(find.text('UID: 482917'), findsOneWidget);

      // Single-friend sharing enables ONLY the targeted friend UID
      controller.toggleFriendLocationSharing('482917');
      expect(controller.locationSharingEnabled, isTrue);
      expect(controller.shareWithAllFriends, isFalse);
      expect(controller.isSharingWithFriend('482917'), isTrue);
      expect(controller.isSharingWithFriend('739204'), isFalse);

      // Stopping single-friend sharing disables sharing when none remain
      controller.toggleFriendLocationSharing('482917');
      expect(controller.locationSharingEnabled, isFalse);
      expect(controller.isSharingWithFriend('482917'), isFalse);
    },
  );

  testWidgets(
    'Settings Download App button shows on web only and opens Android APK dialog',
    (WidgetTester tester) async {
      final controller = VanetController(skipFirebaseInit: true);

      // APK mode: hides both web-only cards
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            controller: controller,
            showWebDownloadCardsForTest: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Running Outside the App Requires APK'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Download App'), findsNothing);

      // Web mode: shows both cards & opens APK-only dialog
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            controller: controller,
            showWebDownloadCardsForTest: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final downloadButton = find.widgetWithText(FilledButton, 'Download App');
      await tester.scrollUntilVisible(
        downloadButton,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Running Outside the App Requires APK'), findsOneWidget);
      expect(downloadButton, findsOneWidget);

      await tester.tap(downloadButton);
      await tester.pumpAndSettle();

      expect(find.text('Download Friends Live Sharing'), findsOneWidget);
      expect(find.text('Android APK'), findsOneWidget);
      expect(find.text('Download Android APK'), findsOneWidget);
      expect(find.text('Install on Phone'), findsNothing);
      expect(find.text('Desktop (Windows / Mac / Linux)'), findsNothing);
    },
  );

  testWidgets(
    'NotificationsScreen supports deleting single alerts and clearing all alerts',
    (WidgetTester tester) async {
      final controller = VanetController(skipFirebaseInit: true);
      await controller.invitePeerByEmail(email: 'ram@gmail.com', name: 'Ram');
      await controller.invitePeerByEmail(email: 'sam@gmail.com', name: 'Sam');
      for (final conn in List.of(controller.connections)) {
        await controller.acceptConnection(conn.id);
      }
      await controller.sendTrafficRequestToAllPeers();
      controller.applyTrafficAnswerForTest(
        0,
        hasTraffic: true,
        roadName: 'Court Road',
      );
      controller.applyTrafficAnswerForTest(
        1,
        hasTraffic: true,
        roadName: 'Main Street',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationsScreen(
            controller: controller,
            onSelectTab: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.alerts.length, 2);
      expect(find.text('Traffic Alert Confirmed'), findsNWidgets(2));
      expect(find.text('Warnings'), findsNothing);
      expect(find.text('Resolved'), findsNothing);
      expect(find.text('Clear all'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete notification').first);
      await tester.pumpAndSettle();

      expect(controller.alerts.length, 1);
      expect(find.text('Traffic Alert Confirmed'), findsOneWidget);
      expect(find.text('Notification deleted'), findsOneWidget);

      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Clear All'));
      await tester.pumpAndSettle();

      expect(controller.alerts, isEmpty);
      expect(find.text('No notifications yet'), findsOneWidget);
    },
  );
}
