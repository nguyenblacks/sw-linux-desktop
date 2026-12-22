import 'dart:async';
import 'package:flutter/material.dart';
import 'linux_applets.dart';

class BluetoothDevicesMenu extends StatefulWidget {
  const BluetoothDevicesMenu({
    super.key,
    this.applets = const LinuxApplets(),
    this.onClose,
  });

  final LinuxApplets applets;
  final VoidCallback? onClose;

  static Future<void> show(
    BuildContext context, {
    LinuxApplets applets = const LinuxApplets(),
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF202124),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 380,
          height: 440,
          child: BluetoothDevicesMenu(
            applets: applets,
            onClose: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
    );
  }

  @override
  State<BluetoothDevicesMenu> createState() => _BluetoothDevicesMenuState();
}

class _BluetoothDevicesMenuState extends State<BluetoothDevicesMenu> {
  bool _loading = false;
  bool _busy = false;
  BluetoothStatus? _status;
  List<BluetoothDevice> _devices = const [];
  String? _error;
  String? _operatingAddress;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.applets.bluetoothStatus();
      List<BluetoothDevice> devices = const [];
      if (status.enabled) {
        devices = await widget.applets.scanBluetoothDevices();
      }
      if (mounted) {
        setState(() {
          _status = status;
          _devices = devices;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Failed to load Bluetooth devices';
        });
      }
    }
  }

  Future<void> _togglePower(bool enabled) async {
    setState(() => _busy = true);
    try {
      await widget.applets.setBluetoothEnabled(enabled);
      await _refresh();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not toggle Bluetooth');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _toggleConnect(BluetoothDevice device) async {
    setState(() {
      _operatingAddress = device.address;
      _error = null;
    });
    try {
      if (device.connected) {
        await widget.applets.disconnectBluetoothDevice(device.address);
      } else {
        final success =
            await widget.applets.connectBluetoothDevice(device.address);
        if (!success && mounted) {
          setState(() => _error = 'Could not connect to ${device.name}');
        }
      }
      await _refresh();
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Error connecting to ${device.name}');
      }
    } finally {
      if (mounted) {
        setState(() => _operatingAddress = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = _status?.enabled ?? false;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.bluetooth_rounded,
                size: 22,
                color: enabled ? const Color(0xFF8AB4F8) : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bluetooth',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              Switch(
                value: enabled,
                onChanged: _busy ? null : _togglePower,
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Scan devices',
                icon: const Icon(Icons.refresh_rounded, size: 20),
                onPressed: (!enabled || _loading || _busy) ? null : _refresh,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: widget.onClose,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: !enabled
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bluetooth_disabled_rounded,
                          size: 48,
                          color: colors.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Bluetooth is turned off',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          onPressed: _busy ? null : () => _togglePower(true),
                          child: const Text('Turn on'),
                        ),
                      ],
                    ),
                  )
                : _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _devices.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.devices_other_rounded,
                                  size: 40,
                                  color: colors.onSurfaceVariant
                                      .withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'No paired devices found',
                                  style:
                                      TextStyle(color: colors.onSurfaceVariant),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Put your device into pairing mode',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: colors.onSurfaceVariant
                                            .withValues(alpha: 0.7),
                                      ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: _devices.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final device = _devices[index];
                              final isOperating =
                                  _operatingAddress == device.address;
                              return Material(
                                color: device.connected
                                    ? const Color(0xFF303134)
                                    : const Color(0xFF28292A),
                                borderRadius: BorderRadius.circular(10),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: isOperating
                                      ? null
                                      : () => _toggleConnect(device),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          device.connected
                                              ? Icons.bluetooth_connected_rounded
                                              : Icons.bluetooth_rounded,
                                          size: 20,
                                          color: device.connected
                                              ? const Color(0xFF8AB4F8)
                                              : colors.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                device.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                device.connected
                                                    ? 'Connected'
                                                    : device.address,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: device.connected
                                                      ? const Color(0xFF8AB4F8)
                                                      : colors.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isOperating)
                                          const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        else
                                          TextButton(
                                            onPressed: () =>
                                                _toggleConnect(device),
                                            child: Text(
                                              device.connected
                                                  ? 'Disconnect'
                                                  : 'Connect',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: device.connected
                                                    ? Colors.redAccent
                                                    : const Color(0xFF8AB4F8),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
