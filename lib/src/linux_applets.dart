import 'dart:io';

class WifiStatus {
  const WifiStatus({
    required this.enabled,
    required this.connected,
    this.airplaneMode = false,
    this.connectedNetwork,
  });

  final bool enabled;
  final bool connected;
  final bool airplaneMode;
  final String? connectedNetwork;

  String get description {
    if (!enabled) {
      return 'Wi-Fi disabled';
    }
    return connected ? 'Wi-Fi connected' : 'Wi-Fi enabled, not connected';
  }

  static WifiStatus parse({
    required String radioOutput,
    required String deviceOutput,
    String? allRadiosOutput,
    String? activeNetworkOutput,
  }) {
    final enabled = radioOutput.trim().toLowerCase() == 'enabled';
    final connected = deviceOutput.split('\n').any((line) {
      final fields = line.split(':');
      return fields.length >= 2 &&
          fields[0] == 'wifi' &&
          fields[1] == 'connected';
    });
    final radios = allRadiosOutput?.trim().split(':') ?? const <String>[];
    final airplaneMode = _allRadiosDisabled(radios);
    String? connectedNetwork;
    for (final line in (activeNetworkOutput ?? '').split('\n')) {
      final fields = WifiNetwork.splitEscaped(line);
      if (fields.length >= 2 && fields.first == 'yes') {
        connectedNetwork = fields[1];
        break;
      }
    }
    return WifiStatus(
      enabled: enabled,
      connected: connected,
      airplaneMode: airplaneMode,
      connectedNetwork: connectedNetwork,
    );
  }

  static bool _allRadiosDisabled(List<String> radios) {
    return radios.length >= 2 &&
        radios.every(
          (radio) =>
              radio.toLowerCase() == 'disabled' ||
              radio.toLowerCase() == 'missing',
        );
  }
}

class BluetoothStatus {
  const BluetoothStatus({
    required this.enabled,
    this.connected = false,
    this.connectedDevice,
  });

  final bool enabled;
  final bool connected;
  final String? connectedDevice;

  String get description {
    if (!enabled) {
      return 'Bluetooth disabled';
    }
    return connected
        ? (connectedDevice != null
            ? 'Connected to $connectedDevice'
            : 'Bluetooth connected')
        : 'Bluetooth on';
  }
}

class BluetoothDevice {
  const BluetoothDevice({
    required this.address,
    required this.name,
    this.connected = false,
    this.paired = false,
  });

  final String address;
  final String name;
  final bool connected;
  final bool paired;
}

class LinuxApplets {
  const LinuxApplets();

  Future<WifiStatus> wifiStatus() async {
    _requireLinux();
    final radio = await _checkedRun('nmcli', ['-t', '-f', 'WIFI', 'radio']);
    final allRadios = await _checkedRun('nmcli', [
      '-t',
      '-f',
      'WIFI,WWAN',
      'radio',
    ]);
    final devices = await _checkedRun('nmcli', [
      '-t',
      '-f',
      'TYPE,STATE',
      'device',
      'status',
    ]);
    final activeNetwork = radio.trim().toLowerCase() == 'enabled'
        ? await _checkedRun('nmcli', [
            '-t',
            '-f',
            'ACTIVE,SSID',
            'device',
            'wifi',
          ])
        : '';
    return WifiStatus.parse(
      radioOutput: radio,
      deviceOutput: devices,
      allRadiosOutput: allRadios,
      activeNetworkOutput: activeNetwork,
    );
  }

  Future<void> setWifiEnabled(bool enabled) async {
    _requireLinux();
    await _checkedRun('nmcli', ['radio', 'wifi', enabled ? 'on' : 'off']);
  }

  Future<bool> airplaneModeEnabled() async {
    _requireLinux();
    final output = await _checkedRun('nmcli', [
      '-t',
      '-f',
      'WIFI,WWAN',
      'radio',
    ]);
    final radios = output.trim().split(':');
    return WifiStatus._allRadiosDisabled(radios);
  }

  Future<void> setAirplaneMode(bool enabled) async {
    _requireLinux();
    await _checkedRun('nmcli', ['radio', 'all', enabled ? 'off' : 'on']);
  }

  Future<List<WifiNetwork>> scanWifiNetworks() async {
    _requireLinux();
    final output = await _checkedRun('nmcli', [
      '-t',
      '--escape',
      'yes',
      '-f',
      'IN-USE,SSID,SIGNAL,RATE,SECURITY',
      'device',
      'wifi',
      'list',
      '--rescan',
      'yes',
    ]);
    return WifiNetwork.parseList(output);
  }

  Future<void> connectWifi(String ssid, {String? password}) async {
    _requireLinux();
    final arguments = ['device', 'wifi', 'connect', ssid];
    if (password != null && password.isNotEmpty) {
      arguments.addAll(['password', password]);
    }
    await _checkedRun('nmcli', arguments);
  }

  Future<String> currentPowerProfile() async {
    _requireLinux();
    return (await _checkedRun('powerprofilesctl', ['get'])).trim();
  }

  Future<List<String>> availablePowerProfiles() async {
    _requireLinux();
    final output = await _checkedRun('powerprofilesctl', ['list']);
    final profiles = <String>[];
    for (final line in output.split('\n')) {
      final match = RegExp(
        r'^\s*[*-]?\s*(power-saver|balanced|performance)\s*:?\s*$',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && !profiles.contains(match[1])) {
        profiles.add(match[1]!.toLowerCase());
      }
    }
    if (profiles.isEmpty) {
      throw const FormatException('No power profiles were reported.');
    }
    return profiles;
  }

  Future<void> setPowerProfile(String profile) async {
    _requireLinux();
    await _checkedRun('powerprofilesctl', ['set', profile]);
  }

  Future<BrightnessStatus> brightnessStatus() async {
    _requireLinux();
    try {
      return await _readSysfsBacklightBrightness();
    } catch (_) {
      try {
        final resultGet = await Process.run('brightnessctl', [
          '--device=backlight',
          'get',
        ]);
        final resultMax = await Process.run('brightnessctl', [
          '--device=backlight',
          'max',
        ]);
        if (resultGet.exitCode == 0 && resultMax.exitCode == 0) {
          final current = int.tryParse(resultGet.stdout.toString().trim());
          final maximum = int.tryParse(resultMax.stdout.toString().trim());
          if (current != null && maximum != null && maximum > 0) {
            return BrightnessStatus(current: current, maximum: maximum);
          }
        }
      } catch (_) {}
    }
    throw const FormatException('No display brightness device is available.');
  }

  Future<void> setBrightness(int percent) async {
    _requireLinux();
    if (percent < 0 || percent > 100) {
      throw RangeError.range(percent, 0, 100, 'percent');
    }
    final device = await _findBacklightDevice();
    final deviceName = device?.path.split(Platform.pathSeparator).last;

    if (device != null && deviceName != null) {
      try {
        final maxStr =
            (await File('${device.path}/max_brightness').readAsString()).trim();
        final maximum = int.tryParse(maxStr);
        if (maximum != null && maximum > 0) {
          final targetValue = (maximum * percent / 100).round();
          final result = await Process.run('busctl', [
            'call',
            'org.freedesktop.login1',
            '/org/freedesktop/login1/session/auto',
            'org.freedesktop.login1.Session',
            'SetBrightness',
            'ssu',
            'backlight',
            deviceName,
            '$targetValue',
          ]);
          if (result.exitCode == 0) {
            return;
          }
        }
      } catch (_) {}
    }

    try {
      final result = await Process.run('brightnessctl', [
        if (deviceName != null) '--device=$deviceName' else '--device=backlight',
        'set',
        '$percent%',
      ]);
      if (result.exitCode == 0) {
        return;
      }
    } catch (_) {}

    if (device != null) {
      try {
        await _writeSysfsBrightness(percent, device.path);
        return;
      } catch (_) {}
    }

    throw const FormatException('Could not adjust display brightness.');
  }

  Future<Directory?> _findBacklightDevice({
    String backlightPath = '/sys/class/backlight',
  }) async {
    final devices = Directory(backlightPath);
    if (!await devices.exists()) {
      return null;
    }
    await for (final entity in devices.list(followLinks: true)) {
      if (entity is Directory &&
          await File('${entity.path}/brightness').exists() &&
          await File('${entity.path}/max_brightness').exists()) {
        return entity;
      }
    }
    return null;
  }

  Future<BrightnessStatus> _readSysfsBacklightBrightness({
    String backlightPath = '/sys/class/backlight',
  }) async {
    final device = await _findBacklightDevice(backlightPath: backlightPath);
    if (device == null) {
      throw const FormatException('No display brightness device is available.');
    }
    final current = int.tryParse(
      (await File('${device.path}/brightness').readAsString()).trim(),
    );
    final maximum = int.tryParse(
      (await File('${device.path}/max_brightness').readAsString()).trim(),
    );
    if (current != null && maximum != null && maximum > 0) {
      return BrightnessStatus(
        current: current,
        maximum: maximum,
        devicePath: device.path,
      );
    }
    throw FormatException('Invalid display brightness data in ${device.path}.');
  }

  Future<void> _writeSysfsBrightness(int percent, String devicePath) async {
    final current = int.tryParse(
      (await File('$devicePath/brightness').readAsString()).trim(),
    );
    final maximum = int.tryParse(
      (await File('$devicePath/max_brightness').readAsString()).trim(),
    );
    if (current == null || maximum == null || maximum <= 0) {
      throw FormatException('Invalid display brightness data in $devicePath.');
    }
    final value = (maximum * percent / 100).round();
    await File('$devicePath/brightness').writeAsString('$value\n');
  }

  Future<bool> isMuted() async {
    _requireLinux();
    final output = await _checkedRun('pactl', [
      'get-sink-mute',
      '@DEFAULT_SINK@',
    ]);
    final match = RegExp(
      r'Mute:\s*(yes|no)',
      caseSensitive: false,
    ).firstMatch(output);
    if (match == null) {
      throw const FormatException('Could not read the audio mute status.');
    }
    return match[1]!.toLowerCase() == 'yes';
  }

  Future<int> volumePercent() async {
    _requireLinux();
    final output = await _checkedRun('pactl', [
      'get-sink-volume',
      '@DEFAULT_SINK@',
    ]);
    final match = RegExp(r'(\d+)%').firstMatch(output);
    if (match == null) {
      throw const FormatException('Could not read the audio volume.');
    }
    return int.parse(match[1]!).clamp(0, 150);
  }

  Future<void> setVolumePercent(int percent) async {
    _requireLinux();
    if (percent < 0 || percent > 150) {
      throw RangeError.range(percent, 0, 150, 'percent');
    }
    await _checkedRun('pactl', [
      'set-sink-volume',
      '@DEFAULT_SINK@',
      '$percent%',
    ]);
  }

  Future<void> setMuted(bool muted) async {
    _requireLinux();
    await _checkedRun('pactl', [
      'set-sink-mute',
      '@DEFAULT_SINK@',
      muted ? '1' : '0',
    ]);
  }

  Future<void> toggleMute() async {
    _requireLinux();
    await _checkedRun('pactl', ['set-sink-mute', '@DEFAULT_SINK@', 'toggle']);
  }

  Future<BluetoothStatus> bluetoothStatus() async {
    if (!Platform.isLinux) {
      return const BluetoothStatus(enabled: false);
    }
    try {
      final showResult = await Process.run('bluetoothctl', ['show']);
      if (showResult.exitCode == 0) {
        final output = showResult.stdout.toString();
        final enabled = RegExp(r'Powered:\s*yes', caseSensitive: false).hasMatch(output);
        var connected = false;
        String? connectedDevice;
        if (enabled) {
          final devicesResult =
              await Process.run('bluetoothctl', ['devices', 'Connected']);
          if (devicesResult.exitCode == 0) {
            final lines = devicesResult.stdout.toString().trim().split('\n');
            for (final line in lines) {
              final match = RegExp(r'^Device\s+[0-9A-Fa-f:]+\s+(.+)$')
                  .firstMatch(line.trim());
              if (match != null) {
                connected = true;
                connectedDevice = match.group(1);
                break;
              }
            }
          }
        }
        return BluetoothStatus(
          enabled: enabled,
          connected: connected,
          connectedDevice: connectedDevice,
        );
      }
    } catch (_) {}

    try {
      final rfkillResult = await Process.run('rfkill', ['list', 'bluetooth']);
      if (rfkillResult.exitCode == 0) {
        final out = rfkillResult.stdout.toString().toLowerCase();
        final blocked =
            out.contains('soft blocked: yes') || out.contains('hard blocked: yes');
        return BluetoothStatus(enabled: !blocked);
      }
    } catch (_) {}

    return const BluetoothStatus(enabled: false);
  }

  Future<void> setBluetoothEnabled(bool enabled) async {
    _requireLinux();
    try {
      final result =
          await Process.run('bluetoothctl', ['power', enabled ? 'on' : 'off']);
      if (result.exitCode == 0) {
        return;
      }
    } catch (_) {}
    try {
      await Process.run('rfkill', [enabled ? 'unblock' : 'block', 'bluetooth']);
    } catch (_) {}
  }

  Future<List<BluetoothDevice>> scanBluetoothDevices() async {
    if (!Platform.isLinux) {
      return const [];
    }
    final devices = <BluetoothDevice>[];
    try {
      final devicesResult = await Process.run('bluetoothctl', ['devices']);
      final connectedResult =
          await Process.run('bluetoothctl', ['devices', 'Connected']);
      final connectedAddresses = <String>{};
      if (connectedResult.exitCode == 0) {
        for (final line in connectedResult.stdout.toString().split('\n')) {
          final trimmed = line.trim();
          final parts = trimmed.split(RegExp(r'\s+'));
          if (parts.length >= 2 && parts[0] == 'Device') {
            connectedAddresses.add(parts[1]);
          }
        }
      }
      if (devicesResult.exitCode == 0) {
        for (final line in devicesResult.stdout.toString().split('\n')) {
          final trimmed = line.trim();
          final match = RegExp(r'^Device\s+([0-9A-Fa-f:]+)\s+(.+)$')
              .firstMatch(trimmed);
          if (match != null) {
            final address = match.group(1)!;
            final name = match.group(2)!;
            devices.add(
              BluetoothDevice(
                address: address,
                name: name,
                connected: connectedAddresses.contains(address),
              ),
            );
          }
        }
      }
    } catch (_) {}
    return devices;
  }

  Future<bool> connectBluetoothDevice(String address) async {
    _requireLinux();
    try {
      final result = await Process.run('bluetoothctl', ['connect', address]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> disconnectBluetoothDevice(String address) async {
    _requireLinux();
    try {
      final result = await Process.run('bluetoothctl', ['disconnect', address]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> powerOff() async {
    _requireLinux();
    await Process.run('systemctl', ['poweroff']);
  }

  Future<void> reboot() async {
    _requireLinux();
    await Process.run('systemctl', ['reboot']);
  }

  Future<void> suspend() async {
    _requireLinux();
    await Process.run('systemctl', ['suspend']);
  }

  Future<void> lockScreen() async {
    _requireLinux();
    try {
      final res = await Process.run('loginctl', ['lock-session']);
      if (res.exitCode == 0) {
        return;
      }
    } catch (_) {}
    try {
      await Process.run('xdg-screensaver', ['lock']);
    } catch (_) {}
  }

  Future<void> logout() async {
    _requireLinux();
    try {
      final res = await Process.run('loginctl', ['terminate-session', '']);
      if (res.exitCode == 0) {
        return;
      }
    } catch (_) {}
    final user = Platform.environment['USER'];
    if (user != null && user.isNotEmpty) {
      await Process.run('loginctl', ['terminate-user', user]);
    }
  }

  Future<String> _checkedRun(String executable, List<String> arguments) async {
    final result = await Process.run(executable, arguments);
    if (result.exitCode != 0) {
      final detail = result.stderr.toString().trim();
      throw ProcessException(
        executable,
        arguments,
        detail.isEmpty ? 'Command failed.' : detail,
        result.exitCode,
      );
    }
    return result.stdout.toString();
  }

  void _requireLinux() {
    if (!Platform.isLinux) {
      throw UnsupportedError('These applets are available on Linux only.');
    }
  }
}

class WifiNetwork {
  const WifiNetwork({
    required this.ssid,
    required this.signal,
    required this.security,
    this.rate,
    this.inUse = false,
  });

  final String ssid;
  final int signal;
  final String security;
  final String? rate;
  final bool inUse;

  bool get secured => security.isNotEmpty && security != '--';

  static List<WifiNetwork> parseList(String output) {
    final networks = <WifiNetwork>[];
    for (final line in output.split('\n')) {
      if (line.trim().isEmpty) {
        continue;
      }
      final fields = splitEscaped(line);
      if (fields.length < 4 || fields[1].isEmpty) {
        continue;
      }
      final signal = int.tryParse(fields[2]);
      if (signal == null) {
        continue;
      }
      final hasRate = fields.length >= 5;
      networks.add(
        WifiNetwork(
          inUse: fields[0] == '*',
          ssid: fields[1],
          signal: signal.clamp(0, 100),
          rate: hasRate && fields[3].isNotEmpty ? fields[3] : null,
          security: fields[hasRate ? 4 : 3],
        ),
      );
    }
    networks.sort((a, b) => b.signal.compareTo(a.signal));
    return networks;
  }

  static List<String> splitEscaped(String line) {
    final fields = <String>[];
    final field = StringBuffer();
    var escaped = false;
    for (final character in line.runes) {
      final char = String.fromCharCode(character);
      if (escaped) {
        field.write(char);
        escaped = false;
      } else if (char == r'\') {
        escaped = true;
      } else if (char == ':') {
        fields.add(field.toString());
        field.clear();
      } else {
        field.write(char);
      }
    }
    if (escaped) {
      field.write(r'\');
    }
    fields.add(field.toString());
    return fields;
  }
}

class BrightnessStatus {
  const BrightnessStatus({
    required this.current,
    required this.maximum,
    this.devicePath,
  });

  final int current;
  final int maximum;
  final String? devicePath;

  int get percent => ((current / maximum) * 100).round().clamp(0, 100);
}
