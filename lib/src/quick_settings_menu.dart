import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'battery_menu.dart';
import 'bluetooth_devices_menu.dart';
import 'linux_applets.dart';
import 'panel_popover.dart';
import 'wifi_network_picker.dart';

class QuickSettingsMenu extends StatefulWidget {
  const QuickSettingsMenu({super.key, this.applets = const LinuxApplets()});

  final LinuxApplets applets;

  @override
  State<QuickSettingsMenu> createState() => _QuickSettingsMenuState();
}

class _QuickSettingsMenuState extends State<QuickSettingsMenu> {
  WifiStatus? _wifi;
  BluetoothStatus? _bluetooth;
  BatteryStatus? _battery;
  BrightnessStatus? _brightness;
  int? _brightnessValue;
  int? _volumeValue;
  bool? _muted;
  List<WifiNetwork> _networks = const [];
  List<String> _profiles = const [];
  String? _profile;
  String? _wifiError;
  String? _bluetoothError;
  String? _networkError;
  String? _batteryError;
  String? _profileError;
  String? _brightnessError;
  String? _audioError;
  Timer? _timer;
  Timer? _realtimeTimer;
  bool _scanning = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _realtimeTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _refreshWifi(),
      _refreshBluetooth(),
      _refreshBattery(),
      _refreshPowerControls(),
      _refreshAudio(),
    ]);
  }

  Future<void> _refreshBluetooth() async {
    try {
      final status = await widget.applets.bluetoothStatus();
      if (mounted) {
        setState(() {
          _bluetooth = status;
          _bluetoothError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _bluetoothError = 'Bluetooth unavailable');
      }
    }
  }

  Future<void> _toggleBluetooth() async {
    final current = _bluetooth?.enabled ?? false;
    setState(() => _busy = true);
    try {
      await widget.applets.setBluetoothEnabled(!current);
      await _refreshBluetooth();
    } catch (_) {
      if (mounted) {
        setState(() => _bluetoothError = 'Could not toggle Bluetooth');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<WifiScanResult> _refreshWifi() async {
    if (mounted) {
      setState(() {
        _scanning = true;
        _wifiError = null;
        _networkError = null;
      });
    }
    try {
      final wifi = await widget.applets.wifiStatus();
      if (!mounted) {
        return const WifiScanResult(
          networks: [],
          wifiEnabled: false,
          connectedSsid: null,
        );
      }
      setState(() => _wifi = wifi);
      if (!wifi.enabled) {
        setState(() {
          _networks = const [];
          _scanning = false;
        });
        return WifiScanResult(
          networks: const [],
          wifiEnabled: false,
          connectedSsid: null,
        );
      }
      final networks = await widget.applets.scanWifiNetworks();
      if (mounted) {
        setState(() {
          _networks = networks;
          _scanning = false;
        });
      }
      return WifiScanResult(
        networks: networks,
        wifiEnabled: wifi.enabled,
        connectedSsid: wifi.connectedNetwork,
      );
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() {
          _wifiError = error.message;
          _networks = const [];
          _scanning = false;
        });
      }
      return WifiScanResult(
        networks: const [],
        wifiEnabled: _wifi?.enabled ?? false,
        connectedSsid: _wifi?.connectedNetwork,
        error: error.message,
      );
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(() {
          _wifiError = error.message ?? 'NetworkManager is unavailable.';
          _networks = const [];
          _scanning = false;
        });
      }
      return WifiScanResult(
        networks: const [],
        wifiEnabled: _wifi?.enabled ?? false,
        connectedSsid: _wifi?.connectedNetwork,
        error: error.message ?? 'NetworkManager is unavailable.',
      );
    }
  }

  Future<void> _refreshBattery() async {
    try {
      final battery = await BatteryStatus.read();
      if (mounted) {
        setState(() {
          _battery = battery;
          _batteryError = null;
        });
      }
    } on FileSystemException catch (error) {
      if (mounted) {
        setState(() => _batteryError = error.message);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _batteryError = error.message);
      }
    }
  }

  Future<void> _refreshPowerControls() async {
    try {
      final profiles = await widget.applets.availablePowerProfiles();
      final profile = await widget.applets.currentPowerProfile();
      if (mounted) {
        setState(() {
          _profiles = profiles;
          _profile = profile;
          _profileError = null;
        });
      }
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _profileError = error.message);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _profileError = error.message);
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => _profileError =
              error.message ?? 'Power profiles are unavailable.',
        );
      }
    }

    await _refreshBrightness();
  }

  Future<void> _refreshBrightness() async {
    try {
      final brightness = await widget.applets.brightnessStatus();
      if (mounted) {
        setState(() {
          _brightness = brightness;
          _brightnessValue = brightness.percent;
          _brightnessError = null;
        });
      }
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _brightnessError = error.message);
      }
    } on FileSystemException catch (error) {
      if (mounted) {
        setState(() => _brightnessError = error.message);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _brightnessError = error.message);
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => _brightnessError =
              error.message ?? 'Brightness control is unavailable.',
        );
      }
    }
  }

  Future<void> _refreshAudio() async {
    try {
      final volume = await widget.applets.volumePercent();
      final muted = await widget.applets.isMuted();
      if (mounted) {
        setState(() {
          _volumeValue = volume;
          _muted = muted;
          _audioError = null;
        });
      }
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _audioError = error.message);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _audioError = error.message);
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => _audioError = error.message ?? 'Audio controls unavailable.',
        );
      }
    }
  }

  Future<bool> _setWifi(bool enabled) async {
    try {
      await widget.applets.setWifiEnabled(enabled);
      await _refreshWifi();
      return _wifi?.enabled == enabled;
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _wifiError = error.message);
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => _wifiError = error.message ?? 'Wi-Fi control is unavailable.',
        );
      }
    }
    return false;
  }

  Future<void> _setAirplaneMode(bool enabled) async {
    await _runControl(
      () => widget.applets.setAirplaneMode(enabled),
      _refreshWifi,
      (error) => _wifiError = error,
    );
  }

  Future<void> _setProfile(String? profile) async {
    if (profile == null) {
      return;
    }
    await _runControl(() => widget.applets.setPowerProfile(profile), () async {
      _profile = await widget.applets.currentPowerProfile();
    }, (error) => _profileError = error);
  }

  Future<void> _setBrightness(double value) async {
    final percent = value.round();
    setState(() {
      _brightnessValue = percent;
      _busy = true;
    });
    try {
      await widget.applets.setBrightness(percent);
      final brightness = await widget.applets.brightnessStatus();
      if (mounted) {
        setState(() {
          _brightness = brightness;
          _brightnessValue = brightness.percent;
          _brightnessError = null;
        });
      }
    } on ProcessException catch (error) {
      _setBrightnessError(error.message);
    } on FileSystemException catch (error) {
      _setBrightnessError(error.message);
    } on FormatException catch (error) {
      _setBrightnessError(error.message);
    } on UnsupportedError catch (error) {
      _setBrightnessError(error.message ?? 'Brightness control unavailable.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _setVolume(double value) async {
    final percent = value.round();
    setState(() {
      _volumeValue = percent;
      _busy = true;
    });
    try {
      await widget.applets.setVolumePercent(percent);
      await _refreshAudio();
    } on ProcessException catch (error) {
      _setAudioError(error.message);
    } on RangeError catch (error) {
      _setAudioError(error.message);
    } on UnsupportedError catch (error) {
      _setAudioError(error.message ?? 'Audio controls unavailable.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _toggleMute() async {
    setState(() => _busy = true);
    try {
      await widget.applets.setMuted(!(_muted ?? false));
      await _refreshAudio();
    } on ProcessException catch (error) {
      _setAudioError(error.message);
    } on UnsupportedError catch (error) {
      _setAudioError(error.message ?? 'Audio controls unavailable.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _runControl(
    Future<void> Function() action,
    Future<void> Function() refresh,
    void Function(String) setError,
  ) async {
    setState(() => _busy = true);
    try {
      await action();
      await refresh();
      if (mounted) {
        setState(() {});
      }
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => setError(error.message));
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => setError(error.message ?? 'System control is unavailable.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _setBrightnessError(String message) {
    if (mounted) {
      setState(() => _brightnessError = message);
    }
  }

  void _setAudioError(String message) {
    if (mounted) {
      setState(() => _audioError = message);
    }
  }

  Future<bool> _connect(WifiNetwork network, String? password) async {
    setState(() => _busy = true);
    try {
      await widget.applets.connectWifi(network.ssid, password: password);
      await _refreshWifi();
      return true;
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _networkError = error.message);
      }
      return false;
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => _networkError =
              error.message ?? 'Connecting to Wi-Fi is unavailable.',
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openNetworkPicker() async {
    PanelPopover.closeActive();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF202124),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 380,
          height: 420,
          child: StatefulBuilder(
            builder: (context, setDialogState) => WifiNetworkPicker(
              networks: _networks,
              connectedSsid: _wifi?.connectedNetwork,
              wifiEnabled: _wifi?.enabled == true,
              loading: _scanning,
              error: _networkError ?? _wifiError,
              onRefresh: () async {
                final result = await _refreshWifi();
                if (dialogContext.mounted) {
                  setDialogState(() {});
                }
                return result;
              },
              onToggleWifi: (enabled) async {
                final result = await _setWifi(enabled);
                if (dialogContext.mounted) {
                  setDialogState(() {});
                }
                return result;
              },
              onConnect: (network, password) async {
                final result = await _connect(network, password);
                if (dialogContext.mounted) {
                  setDialogState(() {});
                }
                return result;
              },
              onClose: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openBluetoothMenu() async {
    PanelPopover.closeActive();
    await BluetoothDevicesMenu.show(context, applets: widget.applets);
    if (mounted) {
      unawaited(_refreshBluetooth());
    }
  }

  void _onPopoverVisibilityChanged(bool visible) {
    if (visible) {
      unawaited(_refreshRealtimeControls());
      _realtimeTimer?.cancel();
      _realtimeTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_refreshRealtimeControls()),
      );
    } else {
      _realtimeTimer?.cancel();
      _realtimeTimer = null;
    }
  }

  Future<void> _refreshRealtimeControls() async {
    await Future.wait([_refreshBrightness(), _refreshAudio()]);
  }

  @override
  Widget build(BuildContext context) {
    return PanelPopover(
      alignRight: true,
      onVisibilityChanged: _onPopoverVisibilityChanged,
      child: Tooltip(
        message: 'Quick settings',
        child: Semantics(
          button: true,
          child: SizedBox(
            height: 32,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _wifi?.connected == true
                      ? Icons.wifi_rounded
                      : Icons.wifi_off_rounded,
                  size: 18,
                ),
                const SizedBox(width: 10),
                if (_bluetooth?.enabled == true) ...[
                  Tooltip(
                    message: _bluetooth?.connected == true
                        ? 'Bluetooth: ${_bluetooth?.connectedDevice ?? 'Connected'}'
                        : 'Bluetooth',
                    child: Icon(
                      _bluetooth?.connected == true
                          ? Icons.bluetooth_connected_rounded
                          : Icons.bluetooth_rounded,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                _HorizontalBattery(status: _battery),
              ],
            ),
          ),
        ),
      ),
      builder: (context, close) => _buildQuickSettingsContent(context, close),
    );
  }

  Widget _buildQuickSettingsContent(BuildContext context, VoidCallback close) {
    final colors = Theme.of(context).colorScheme;
    final brightnessValue = _brightnessValue;
    final canAdjustBrightness = _brightness != null && brightnessValue != null;
    return Material(
      color: const Color(0xFF202124),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 340,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick settings',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh settings',
                    onPressed: _busy ? null : () => unawaited(_refresh()),
                    icon: const Icon(Icons.refresh_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _QuickSettingTile(
                      icon: _wifi?.connected == true
                          ? Icons.wifi_rounded
                          : Icons.wifi_off_rounded,
                      label: _wifi?.connected == true
                          ? (_wifi?.connectedNetwork ?? 'Wi-Fi')
                          : 'Wi-Fi',
                      status: _wifi?.connected == true
                          ? 'Connected'
                          : _wifi?.enabled == true
                          ? 'Available'
                          : 'Off',
                      selected: _wifi?.connected == true,
                      onTap: _openNetworkPicker,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickSettingTile(
                      icon: _bluetooth?.enabled == true
                          ? (_bluetooth?.connected == true
                              ? Icons.bluetooth_connected_rounded
                              : Icons.bluetooth_rounded)
                          : Icons.bluetooth_disabled_rounded,
                      label: 'Bluetooth',
                      status: _bluetooth?.enabled == true
                          ? (_bluetooth?.connected == true
                              ? (_bluetooth?.connectedDevice ?? 'Connected')
                              : 'On')
                          : 'Off',
                      selected: _bluetooth?.enabled == true,
                      onTap: _busy
                          ? null
                          : () {
                              if (_bluetooth?.enabled == true) {
                                _openBluetoothMenu();
                              } else {
                                _toggleBluetooth();
                              }
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _QuickSettingTile(
                      icon: Icons.airplanemode_active_rounded,
                      label: 'Airplane mode',
                      status: _wifi?.airplaneMode == true ? 'On' : 'Off',
                      selected: _wifi?.airplaneMode == true,
                      onTap: _wifi == null || _busy
                          ? null
                          : () => _setAirplaneMode(!_wifi!.airplaneMode),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickSettingTile(
                      icon: _muted == true
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      label: 'Volume',
                      status: _muted == true ? 'Muted' : 'On',
                      selected: _muted == true,
                      onTap: _busy ? null : _toggleMute,
                    ),
                  ),
                ],
              ),
              if (_wifiError != null) _InlineError(_wifiError!),
              if (_bluetoothError != null) _InlineError(_bluetoothError!),
              if (_battery != null)
                Row(
                  children: [
                    Icon(
                      Icons.battery_std_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _battery!.description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (_profiles.isNotEmpty)
                      DropdownButton<String>(
                        value: _profiles.contains(_profile) ? _profile : null,
                        underline: const SizedBox.shrink(),
                        isDense: true,
                        items: [
                          for (final profile in _profiles)
                            DropdownMenuItem(
                              value: profile,
                              child: Text(_profileName(profile)),
                            ),
                        ],
                        onChanged: _busy ? null : _setProfile,
                      ),
                  ],
                )
              else if (_batteryError != null)
                _InlineError(_batteryError!),
              const SizedBox(height: 14),
              _SliderRow(
                icon: _muted == true
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                label: 'Volume',
                value: _volumeValue,
                max: 100,
                enabled: _volumeValue != null && !_busy,
                onIconPressed: _busy ? null : _toggleMute,
                onChanged: (value) =>
                    setState(() => _volumeValue = value.round()),
                onChangeEnd: _setVolume,
              ),
              if (_audioError != null) _InlineError(_audioError!),
              _SliderRow(
                icon: Icons.brightness_6_outlined,
                label: 'Brightness',
                value: brightnessValue,
                max: 100,
                enabled: canAdjustBrightness && !_busy,
                onChanged: (value) =>
                    setState(() => _brightnessValue = value.round()),
                onChangeEnd: _setBrightness,
              ),
              if (!canAdjustBrightness || _brightnessError != null)
                _InlineError(
                  _brightnessError ?? 'Brightness control unavailable',
                ),
              if (_profileError != null) _InlineError(_profileError!),
              const SizedBox(height: 14),
              Text(
                MaterialLocalizations.of(context)
                    .formatFullDate(DateTime.now()),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: close, child: const Text('Done')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HorizontalBattery extends StatelessWidget {
  const _HorizontalBattery({required this.status});

  final BatteryStatus? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fg = colors.onSurface;
    final percentage = (status?.capacity ?? 100).clamp(0, 100);
    const totalWidth = 22.0;
    const totalHeight = 11.5;
    const bodyWidth = totalWidth - 2.5;

    return SizedBox(
      width: totalWidth,
      height: totalHeight,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(
            width: bodyWidth,
            height: totalHeight,
            decoration: BoxDecoration(
              border: Border.all(color: fg, width: 1.1),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Positioned(
            left: 2,
            top: 2,
            bottom: 2,
            child: Container(
              width: ((bodyWidth - 4) * (percentage / 100)).clamp(0.0, bodyWidth - 4),
              decoration: BoxDecoration(
                color: fg,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
          Positioned(
            right: 0,
            child: Container(
              width: 1.8,
              height: 5,
              decoration: BoxDecoration(
                color: fg,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSettingTile extends StatelessWidget {
  const _QuickSettingTile({
    required this.icon,
    required this.label,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String status;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: selected
                  ? const Color(0xFF8AB4F8)
                  : const Color(0xFF303134),
              child: Icon(
                icon,
                size: 21,
                color: selected ? const Color(0xFF202124) : colors.onSurface,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 2),
            Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.max,
    required this.enabled,
    required this.onChanged,
    required this.onChangeEnd,
    this.onIconPressed,
  });

  final IconData icon;
  final String label;
  final int? value;
  final int max;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final VoidCallback? onIconPressed;

  @override
  Widget build(BuildContext context) {
    final currentValue = value?.clamp(0, max).toDouble() ?? 0;
    return Row(
      children: [
        IconButton(
          tooltip: label,
          onPressed: onIconPressed,
          icon: Icon(icon),
          visualDensity: VisualDensity.compact,
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 8),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF8AB4F8),
              inactiveTrackColor: const Color(0xFF5F6368),
              thumbColor: const Color(0xFF8AB4F8),
              overlayColor: const Color(0x338AB4F8),
            ),
            child: Slider(
              value: currentValue,
              min: 0,
              max: max.toDouble(),
              divisions: max,
              onChanged: enabled ? onChanged : null,
              onChangeEnd: enabled ? onChangeEnd : null,
            ),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            value == null ? '—' : '$value%',
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        message,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontSize: 11,
        ),
      ),
    );
  }
}

String _profileName(String profile) {
  return switch (profile) {
    'power-saver' => 'Saver',
    'balanced' => 'Balanced',
    'performance' => 'Performance',
    _ => profile,
  };
}
