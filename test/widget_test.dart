import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waypanel/src/desktop_application.dart';
import 'package:waypanel/src/linux_applets.dart';
import 'package:waypanel/src/panel_preview.dart';

void main() {
  const fakeApplications = InstalledApplications(
    applications: [
      DesktopApplication(
        desktopId: 'test-app',
        name: 'Test App',
        icon: null,
      ),
    ],
    errors: [],
  );

  testWidgets('shows a bottom app launcher and opens the app grid', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PanelPreview(
          applets: const _FakeLinuxApplets(),
          applications: Future.value(fakeApplications),
        ),
      ),
    );

    final launcher = find.byTooltip('Open applications');
    expect(launcher, findsOneWidget);
    expect(tester.getTopLeft(launcher).dy, greaterThan(500));

    await tester.tap(launcher);
    await tester.pumpAndSettle();
    expect(find.text('Applications'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('opens the network picker as a centered modal', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PanelPreview(
          applets: const _FakeLinuxApplets(),
          applications: Future.value(fakeApplications),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Quick settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wi-Fi').first);
    await tester.pumpAndSettle();

    expect(find.text('Wi-Fi networks'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('shows power menu with restart and power off options', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PanelPreview(
          applets: const _FakeLinuxApplets(),
          applications: Future.value(fakeApplications),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final powerButton = find.byTooltip('Power options');
    expect(powerButton, findsOneWidget);

    await tester.tap(powerButton);
    await tester.pumpAndSettle();

    expect(find.text('Power Off'), findsOneWidget);
    expect(find.text('Restart'), findsOneWidget);
    expect(find.text('Suspend'), findsOneWidget);

    await tester.tap(find.text('Power Off'));
    await tester.pumpAndSettle();

    expect(find.text('Are you sure you want to turn off the computer?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('shows pinned apps in panel', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PanelPreview(
          applets: const _FakeLinuxApplets(),
          applications: Future.value(fakeApplications),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Firefox'), findsOneWidget);
    expect(find.byTooltip('Thunderbird'), findsOneWidget);
    expect(find.byTooltip('LibreOffice Writer'), findsOneWidget);
    expect(find.byTooltip('LibreOffice Calc'), findsOneWidget);
    expect(find.byTooltip('Files'), findsOneWidget);
    expect(find.byTooltip('Terminal'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _FakeLinuxApplets extends LinuxApplets {
  const _FakeLinuxApplets();

  @override
  Future<BluetoothStatus> bluetoothStatus() async =>
      const BluetoothStatus(enabled: true, connected: false);

  @override
  Future<WifiStatus> wifiStatus() async =>
      const WifiStatus(enabled: true, connected: true);

  @override
  Future<List<WifiNetwork>> scanWifiNetworks() async => const [];

  @override
  Future<List<String>> availablePowerProfiles() async => const ['balanced'];

  @override
  Future<String> currentPowerProfile() async => 'balanced';

  @override
  Future<BrightnessStatus> brightnessStatus() async =>
      const BrightnessStatus(current: 50, maximum: 100);

  @override
  Future<int> volumePercent() async => 40;

  @override
  Future<bool> isMuted() async => false;
}
