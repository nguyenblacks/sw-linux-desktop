import 'dart:io';

class BatteryStatus {
  const BatteryStatus({
    required this.capacity,
    required this.state,
    this.estimate,
    this.isPluggedIn = false,
  });

  final int capacity;
  final String state;
  final String? estimate;
  final bool isPluggedIn;

  /// True when the battery reports a charging state (discharging and fully
  /// charged states are excluded).
  bool get isCharging {
    final normalized = state.toLowerCase();
    if (normalized.contains('discharg')) {
      return false;
    }
    if (normalized.contains('fully')) {
      return false;
    }
    return normalized.contains('charg');
  }

  String get description {
    final effectiveState = (capacity >= 100 && isPluggedIn)
        ? 'Fully charged'
        : (capacity >= 100 && !isPluggedIn && state.toLowerCase() != 'charging')
            ? 'Discharging'
            : state;
    if (estimate != null && estimate!.isNotEmpty) {
      return '$capacity% · $effectiveState · $estimate';
    }
    return '$capacity% · $effectiveState';
  }

  static Future<BatteryStatus?> read({
    String powerSupplyPath = '/sys/class/power_supply',
  }) async {
    final supplies = Directory(powerSupplyPath);
    if (!await supplies.exists()) {
      return null;
    }

    final isPluggedIn = await _checkAcPlugged(supplies);

    await for (final entity in supplies.list(followLinks: true)) {
      if (entity is! Directory) {
        continue;
      }
      final typeFile = File('${entity.path}/type');
      if (!await typeFile.exists()) {
        continue;
      }
      try {
        if ((await typeFile.readAsString()).trim().toLowerCase() != 'battery') {
          continue;
        }
      } catch (_) {
        continue;
      }

      final capacityFile = File('${entity.path}/capacity');
      if (!await capacityFile.exists()) {
        continue;
      }
      final capacity = int.tryParse((await capacityFile.readAsString()).trim());
      if (capacity == null || capacity < 0 || capacity > 100) {
        throw FormatException('Invalid battery capacity at ${entity.path}.');
      }

      final stateFile = File('${entity.path}/status');
      var state = await stateFile.exists()
          ? (await stateFile.readAsString()).trim()
          : 'Unknown';

      if (capacity >= 100 && isPluggedIn) {
        state = 'Fully charged';
      }

      final estimate = await _readEstimate(entity.path, state);

      return BatteryStatus(
        capacity: capacity,
        state: state,
        estimate: estimate,
        isPluggedIn: isPluggedIn,
      );
    }
    return null;
  }

  static Future<bool> _checkAcPlugged(Directory supplies) async {
    try { 
      final acFile = File('${supplies.path}/AC/online');
      if (await acFile.exists()) {
        final val = (await acFile.readAsString()).trim();
        return val == '1';
      }
    } catch (_) {}

    try {
      await for (final entity in supplies.list(followLinks: true)) {
        if (entity is Directory) {
          final typeFile = File('${entity.path}/type');
          if (await typeFile.exists()) {
            final type = (await typeFile.readAsString()).trim().toLowerCase();
            if (type == 'mains' || type == 'ac') {
              final onlineFile = File('${entity.path}/online');
              if (await onlineFile.exists()) {
                return (await onlineFile.readAsString()).trim() == '1';
              }
            }
          }
        }
      }
    } catch (_) {}
    return false;
  }

  static Future<String?> _readEstimate(String devicePath, String state) async {
    if (!devicePath.startsWith('/sys/class/power_supply')) {
      return null;
    }
    // 1. Try upower
    try {
      final result = await Process.run('upower', ['-e']);
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\n');
        final batPath = lines.firstWhere(
          (l) => l.toLowerCase().contains('battery'),
          orElse: () => '',
        ).trim();
        if (batPath.isNotEmpty) {
          final infoResult = await Process.run('upower', ['-i', batPath]);
          if (infoResult.exitCode == 0) {
            for (final line in infoResult.stdout.toString().split('\n')) {
              final trimmed = line.trim();
              if (trimmed.startsWith('time to empty:')) {
                final val = trimmed.substring('time to empty:'.length).trim();
                return '$val left';
              } else if (trimmed.startsWith('time to full:')) {
                final val = trimmed.substring('time to full:'.length).trim();
                return '$val until full';
              }
            }
          }
        }
      }
    } catch (_) {}

    // 2. Sysfs calculation
    try {
      final chargeNowFile = File('$devicePath/charge_now');
      final currentNowFile = File('$devicePath/current_now');
      final chargeFullFile = File('$devicePath/charge_full');
      if (await chargeNowFile.exists() && await currentNowFile.exists()) {
        final chargeNow = int.tryParse((await chargeNowFile.readAsString()).trim());
        final currentNow = int.tryParse((await currentNowFile.readAsString()).trim());
        if (chargeNow != null && currentNow != null && currentNow > 0) {
          if (state.toLowerCase().contains('discharg')) {
            final hours = chargeNow / currentNow;
            return _formatHours(hours, isDischarging: true);
          } else if (state.toLowerCase().contains('charg') && await chargeFullFile.exists()) {
            final chargeFull = int.tryParse((await chargeFullFile.readAsString()).trim());
            if (chargeFull != null && chargeFull > chargeNow) {
              final hours = (chargeFull - chargeNow) / currentNow;
              return _formatHours(hours, isDischarging: false);
            }
          }
        }
      }

      final energyNowFile = File('$devicePath/energy_now');
      final powerNowFile = File('$devicePath/power_now');
      final energyFullFile = File('$devicePath/energy_full');
      if (await energyNowFile.exists() && await powerNowFile.exists()) {
        final energyNow = int.tryParse((await energyNowFile.readAsString()).trim());
        final powerNow = int.tryParse((await powerNowFile.readAsString()).trim());
        if (energyNow != null && powerNow != null && powerNow > 0) {
          if (state.toLowerCase().contains('discharg')) {
            final hours = energyNow / powerNow;
            return _formatHours(hours, isDischarging: true);
          } else if (state.toLowerCase().contains('charg') && await energyFullFile.exists()) {
            final energyFull = int.tryParse((await energyFullFile.readAsString()).trim());
            if (energyFull != null && energyFull > energyNow) {
              final hours = (energyFull - energyNow) / powerNow;
              return _formatHours(hours, isDischarging: false);
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static String _formatHours(double hours, {required bool isDischarging}) {
    final totalMinutes = (hours * 60).round();
    if (totalMinutes < 1) {
      return isDischarging ? '< 1m left' : 'nearly full';
    }
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    final timeStr = h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';
    return isDischarging ? '$timeStr left' : '$timeStr until full';
  }
}
