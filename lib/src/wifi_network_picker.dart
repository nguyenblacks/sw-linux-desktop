import 'dart:io';

import 'package:flutter/material.dart';

import 'linux_applets.dart';

class WifiScanResult {
  const WifiScanResult({
    required this.networks,
    required this.wifiEnabled,
    required this.connectedSsid,
    this.error,
  });

  final List<WifiNetwork> networks;
  final bool wifiEnabled;
  final String? connectedSsid;
  final String? error;
}

class WifiNetworkPicker extends StatefulWidget {
  const WifiNetworkPicker({
    required this.networks,
    required this.connectedSsid,
    required this.wifiEnabled,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onToggleWifi,
    required this.onConnect,
    required this.onClose,
    super.key,
  });

  final List<WifiNetwork> networks;
  final String? connectedSsid;
  final bool wifiEnabled;
  final bool loading;
  final String? error;
  final Future<WifiScanResult> Function() onRefresh;
  final Future<bool> Function(bool enabled) onToggleWifi;
  final Future<bool> Function(WifiNetwork network, String? password) onConnect;
  final VoidCallback onClose;

  @override
  State<WifiNetworkPicker> createState() => _WifiNetworkPickerState();
}

class _WifiNetworkPickerState extends State<WifiNetworkPicker> {
  final _passwordController = TextEditingController();
  String? _selectedSsid;
  String? _error;
  bool _connecting = false;
  late bool _wifiEnabled = widget.wifiEnabled;
  late List<WifiNetwork> _networks = widget.networks;
  late bool _loading = widget.loading;
  late String? _networkError = widget.error;
  late String? _connectedSsid = widget.connectedSsid;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  WifiNetwork? _network(String? ssid) {
    for (final network in _networks) {
      if (network.ssid == ssid) {
        return network;
      }
    }
    return null;
  }

  Future<void> _select(WifiNetwork network) async {
    if (network.secured && _selectedSsid != network.ssid) {
      setState(() {
        _selectedSsid = network.ssid;
        _error = null;
      });
      return;
    }
    if (network.secured && _passwordController.text.isEmpty) {
      setState(() => _error = 'Enter the network password to connect.');
      return;
    }

    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final connected = await widget.onConnect(
        network,
        network.secured ? _passwordController.text : null,
      );
      if (connected && mounted) {
        widget.onClose();
      } else if (mounted) {
        setState(
          () => _error = 'Could not connect. Check the network and retry.',
        );
      }
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? 'Wi-Fi is unavailable.');
      }
    } finally {
      if (mounted) {
        setState(() => _connecting = false);
      }
    }
  }

  Future<void> _toggleWifi(bool enabled) async {
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final changed = await widget.onToggleWifi(enabled);
      if (mounted) {
        setState(() {
          if (changed) {
            _wifiEnabled = enabled;
          } else {
            _error = 'Could not change Wi-Fi state.';
          }
        });
        if (changed) {
          await _refreshNetworks();
        }
      }
    } on ProcessException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _connecting = false);
      }
    }
  }

  Future<void> _refreshNetworks() async {
    setState(() => _loading = true);
    final result = await widget.onRefresh();
    if (mounted) {
      setState(() {
        _networks = result.networks;
        _loading = false;
        _networkError = result.error;
        _wifiEnabled = result.wifiEnabled;
        _connectedSsid = result.connectedSsid;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selectedNetwork = _network(_selectedSsid);
    return SafeArea(
      child: SizedBox.expand(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.wifi_rounded, color: colors.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Wi-Fi networks',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Scan again',
                    onPressed: _connecting || _loading
                        ? null
                        : _refreshNetworks,
                    icon: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                  ),
                  IconButton(
                    tooltip: 'Close network picker',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Wi-Fi'),
                value: _wifiEnabled,
                onChanged: _connecting ? null : _toggleWifi,
              ),
              if (_connectedSsid != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Connected to $_connectedSsid',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              if (_networkError != null || _error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _error ?? _networkError!,
                    style: TextStyle(color: colors.error),
                  ),
                ),
              if (selectedNetwork != null) ...[
                TextField(
                  controller: _passwordController,
                  autofocus: true,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Password for ${selectedNetwork.ssid}',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: 'Connect',
                      onPressed: _connecting
                          ? null
                          : () => _select(selectedNetwork),
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                  ),
                  onSubmitted: (_) => _select(selectedNetwork),
                ),
                const SizedBox(height: 10),
              ],
              Expanded(
                child: _networks.isEmpty
                    ? Center(
                        child: Text(
                          _loading
                              ? 'Scanning nearby networks…'
                              : _error ?? _networkError ?? 'No networks found.',
                        ),
                      )
                    : ListView.separated(
                        itemCount: _networks.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final network = _networks[index];
                          final connected =
                              network.inUse || network.ssid == _connectedSsid;
                          return ListTile(
                            leading: Icon(
                              network.signal >= 70
                                  ? Icons.wifi_rounded
                                  : network.signal >= 35
                                  ? Icons.network_wifi_rounded
                                  : Icons.network_wifi_3_bar_rounded,
                            ),
                            title: Text(
                              network.ssid,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              [
                                '${network.signal}% signal',
                                if (network.rate != null) network.rate!,
                                network.secured ? 'Secured' : 'Open',
                              ].join(' · '),
                            ),
                            trailing: connected
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: colors.onSurfaceVariant,
                                  )
                                : network.secured
                                ? const Icon(Icons.lock_outline_rounded)
                                : null,
                            onTap: _connecting ? null : () => _select(network),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
