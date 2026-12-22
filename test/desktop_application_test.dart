import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waypanel/src/battery_menu.dart';
import 'package:waypanel/src/desktop_application.dart';
import 'package:waypanel/src/icon_locator.dart';
import 'package:waypanel/src/linux_applets.dart';

void main() {
  group('DesktopApplication.parse', () {
    test('reads visible application metadata and unescapes its name', () {
      final application = DesktopApplication.parse(
        desktopId: 'editor.desktop',
        contents: r'''
[Desktop Entry]
Type=Application
Name=Code\sEditor
Icon=code-editor
Exec=code-editor %U
''',
      );

      expect(application, isNotNull);
      expect(application!.name, 'Code Editor');
      expect(application.icon, 'code-editor');
      expect(application.desktopId, 'editor.desktop');
    });

    test('ignores hidden, NoDisplay, and non-application entries', () {
      for (final contents in [
        '[Desktop Entry]\nType=Application\nName=Hidden\nHidden=true',
        '[Desktop Entry]\nType=Application\nName=Hidden\nNoDisplay=true',
        '[Desktop Entry]\nType=Link\nName=Website',
      ]) {
        expect(
          DesktopApplication.parse(
            desktopId: 'ignored.desktop',
            contents: contents,
          ),
          isNull,
        );
      }
    });
  });

  test('loads user and system applications with user overrides', () async {
    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'waypanel-apps-',
    );
    addTearDown(() => temporaryDirectory.delete(recursive: true));

    final userData = Directory('${temporaryDirectory.path}/user');
    final systemData = Directory('${temporaryDirectory.path}/system');
    await _writeDesktopEntry(
      userData,
      'applications/editor.desktop',
      '[Desktop Entry]\nType=Application\nName=User Editor\n',
    );
    await _writeDesktopEntry(
      userData,
      'applications/hidden.desktop',
      '[Desktop Entry]\nType=Application\nName=Hidden\nHidden=true\n',
    );
    await _writeDesktopEntry(
      systemData,
      'applications/editor.desktop',
      '[Desktop Entry]\nType=Application\nName=System Editor\n',
    );
    await _writeDesktopEntry(
      systemData,
      'applications/hidden.desktop',
      '[Desktop Entry]\nType=Application\nName=Should Stay Hidden\n',
    );
    await _writeDesktopEntry(
      systemData,
      'applications/utilities/calculator.desktop',
      '[Desktop Entry]\nType=Application\nName=Calculator\n',
    );

    final result = await DesktopApplication.loadInstalledApplications(
      dataHome: userData.path,
      dataDirectories: [systemData.path],
    );

    expect(result.applications.map((application) => application.name), [
      'Calculator',
      'User Editor',
    ]);
    expect(result.applications.map((application) => application.desktopId), [
      'utilities-calculator',
      'editor',
    ]);
  });

  test(
    'reads battery capacity and state from Linux power supply files',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'waypanel-battery-',
      );
      addTearDown(() => temporaryDirectory.delete(recursive: true));

      final battery = Directory('${temporaryDirectory.path}/BAT0');
      await battery.create();
      await File('${battery.path}/type').writeAsString('Battery\n');
      await File('${battery.path}/capacity').writeAsString('82\n');
      await File('${battery.path}/status').writeAsString('Charging\n');

      final status = await BatteryStatus.read(
        powerSupplyPath: temporaryDirectory.path,
      );

      expect(status, isNotNull);
      expect(status!.capacity, 82);
      expect(status.state, 'Charging');
      expect(status.description, '82% · Charging');
    },
  );

  test(
    'finds icons in installed themes beyond the standard theme names',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'waypanel-icons-',
      );
      addTearDown(() => temporaryDirectory.delete(recursive: true));

      final icon = File(
        '${temporaryDirectory.path}/Nordic/48x48/apps/example-editor.svg',
      );
      await icon.parent.create(recursive: true);
      await icon.writeAsString(
        '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"/>',
      );

      final found = await IconLocator(iconBases: [temporaryDirectory.path])
          .locate('example-editor');

      expect(found, icon.path);
    },
  );

  test('parses Wi-Fi radio state and connected device state', () {
    final status = WifiStatus.parse(
      radioOutput: 'enabled\n',
      deviceOutput: 'wifi:connected\nethernet:disconnected\n',
      allRadiosOutput: 'enabled:enabled\n',
      activeNetworkOutput:
          r'yes:Studio\: Network'
          '\n',
    );

    expect(status.enabled, isTrue);
    expect(status.connected, isTrue);
    expect(status.airplaneMode, isFalse);
    expect(status.connectedNetwork, 'Studio: Network');
    expect(status.description, 'Wi-Fi connected');
  });

  test('parses scanned Wi-Fi networks and sorts by signal', () {
    final networks = WifiNetwork.parseList(
      r'*:Studio\: Network:88:433 Mbit/s:WPA2'
      '\n'
      ':Guest:42:54 Mbit/s:--'
      '\n',
    );

    expect(networks, hasLength(2));
    expect(networks.first.ssid, 'Studio: Network');
    expect(networks.first.inUse, isTrue);
    expect(networks.first.rate, '433 Mbit/s');
    expect(networks.first.secured, isTrue);
    expect(networks.last.ssid, 'Guest');
    expect(networks.last.secured, isFalse);
  });
}

Future<void> _writeDesktopEntry(
  Directory dataDirectory,
  String relativePath,
  String contents,
) async {
  final file = File('${dataDirectory.path}/$relativePath');
  await file.parent.create(recursive: true);
  await file.writeAsString(contents);
}
