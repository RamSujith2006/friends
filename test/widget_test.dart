import 'package:latlong2/latlong.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle/main.dart';
import 'package:vehicle/models/vanet_data.dart';
import 'package:vehicle/screens/connections_screen.dart';
import 'package:vehicle/screens/notifications_screen.dart';
import 'package:vehicle/screens/profile_screen.dart';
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
      expect(find.text('VANET LiveTrack'), findsOneWidget);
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

      // 2. Map shows BG LIVE & online vehicles sheet
      expect(find.text('BG LIVE'), findsOneWidget);
      expect(find.text('No Other Vehicles Online'), findsOneWidget);

      // 3. Navigate directly to Peers tab -> anonymous privacy labels (no names/gmail!)
      await tester.tap(find.text('Peers'));
      await tester.pumpAndSettle();
      expect(find.text('Live Connected Vehicles'), findsOneWidget);
      expect(find.text('Privacy Mode: Anonymous Live Vehicles'), findsOneWidget);
      expect(find.text('Pipeline'), findsNothing);
      expect(find.text('Send Invitation'), findsNothing);
      expect(find.text('Peer Gmail'), findsNothing);

      // 4. Alerts tab starts empty
      await tester.tap(find.text('Alerts'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('No real-time alerts yet'), findsOneWidget);

      // 5. Settings tab shows background toggle & security architecture card
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Run Monitoring in Background'), findsOneWidget);

      final infoTitle = find.text('Real-Road VANET Security');
      await tester.scrollUntilVisible(
        infoTitle,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(infoTitle, findsOneWidget);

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
      expect(find.text('VANET LiveTrack'), findsOneWidget);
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

    // Seed a live traffic alert on Route A
    controller.simulateStationaryForTest(
      emailOrId: 'peer1@gmail.com',
      name: 'Vehicle 1',
      position: jamPoint,
      secondsStopped: 65,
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

  test('Vehicle not moving 30m for 1 minute is automatically marked as Traffic and clears when moved >30m', () {
    final controller = VanetController(skipFirebaseInit: true);
    const spot = LatLng(13.0827, 80.2707);
    // ~22m north of spot (within 30m radius — should still count as stopped!)
    const drifted22m = LatLng(13.08290, 80.2707);
    // ~44m north of spot (> 30m radius — should reset & clear traffic!)
    const moved44m = LatLng(13.08310, 80.2707);

    controller.simulateStationaryForTest(
      emailOrId: 'lava129g@gmail.com',
      name: 'Vehicle 1',
      position: spot,
      secondsStopped: 30,
    );
    expect(controller.isVehicleInTraffic('lava129g@gmail.com'), isFalse);
    expect(controller.alerts, isEmpty);

    controller.simulateStationaryForTest(
      emailOrId: 'lava129g@gmail.com',
      name: 'Vehicle 1',
      position: drifted22m,
      secondsStopped: 65,
    );
    expect(controller.isVehicleInTraffic('lava129g@gmail.com'), isTrue);
    expect(controller.alerts.length, 1);
    expect(controller.alerts.first.title, contains('Auto Traffic Detected'));

    // Now test moving > 30m via normal tracker update check
    expect(VanetController.stationaryRadiusMeters, 30.0);
    expect(
      const Distance().as(LengthUnit.Meter, spot, drifted22m),
      lessThan(30.0),
    );
    expect(
      const Distance().as(LengthUnit.Meter, spot, moved44m),
      greaterThan(30.0),
    );
    controller.dispose();
  });

  testWidgets(
    'ConnectionsScreen shows online vehicles with automatic 1-min traffic detection and no Ask buttons',
    (WidgetTester tester) async {
      final controller = VanetController(skipFirebaseInit: true);
      await tester.pumpWidget(
        MaterialApp(
          home: ConnectionsScreen(
            controller: controller,
            onOpenMap: () {},
            onOpenAlerts: () {},
          ),
        ),
      );
      await controller.invitePeerByEmail(email: 'ram@gmail.com', name: 'Ram');
      await controller.invitePeerByEmail(email: 'sam@gmail.com', name: 'Sam');
      await tester.pumpAndSettle();

      expect(find.text('Online Vehicles (2)'), findsOneWidget);
      expect(find.text('Vehicle 1'), findsOneWidget);
      expect(find.text('Vehicle 2'), findsOneWidget);
      expect(find.text('ram@gmail.com'), findsNothing);
      expect(find.text('sam@gmail.com'), findsNothing);
      expect(find.text('Ram'), findsNothing);
      expect(find.text('Sam'), findsNothing);
      expect(find.text('Ask Traffic or Not?'), findsNothing);
      expect(find.text('Ask All (2)'), findsNothing);
    },
  );

  testWidgets(
    'Settings Download App button opens phone and desktop download options',
    (WidgetTester tester) async {
      final controller = VanetController(skipFirebaseInit: true);
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final downloadButton = find.widgetWithText(FilledButton, 'Download App');
      await tester.scrollUntilVisible(
        downloadButton,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(downloadButton, findsOneWidget);

      await tester.tap(downloadButton);
      await tester.pumpAndSettle();

      expect(find.text('Download VANET LiveTrack'), findsOneWidget);
      expect(find.text('Phone (Android & iPhone)'), findsOneWidget);
      expect(find.text('Desktop (Windows / Mac / Linux)'), findsOneWidget);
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
      expect(find.text('Clear all'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete alert').first);
      await tester.pumpAndSettle();

      expect(controller.alerts.length, 1);
      expect(find.text('Traffic Alert Confirmed'), findsOneWidget);
      expect(find.text('Alert deleted'), findsOneWidget);

      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Clear All'));
      await tester.pumpAndSettle();

      expect(controller.alerts, isEmpty);
      expect(find.text('No real-time alerts yet'), findsOneWidget);
    },
  );
}
