import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'appsmenu.dart';
import 'calendar.dart';
import 'desktop_application.dart';
import 'error_isolation.dart';
import 'icon_locator.dart';
import 'linux_applets.dart';
import 'power_menu.dart';
import 'quick_settings_menu.dart';

class PanelPreview extends StatefulWidget {
  const PanelPreview({
    super.key,
    this.applets = const LinuxApplets(),
    this.applications,
  });

  static const String wallpaperAsset =
      'assets/wallpapers/default-mountain-night.jpg';
  static const int maxPinnedApps = 6;

  static const List<DesktopApplication> defaultPinnedApps = [
    DesktopApplication(
      desktopId: 'firefox',
      name: 'Firefox',
      icon: 'firefox',
    ),
    DesktopApplication(
      desktopId: 'thunderbird',
      name: 'Thunderbird',
      icon: 'thunderbird',
    ),
    DesktopApplication(
      desktopId: 'libreoffice-writer',
      name: 'LibreOffice Writer',
      icon: 'libreoffice-writer',
    ),
    DesktopApplication(
      desktopId: 'libreoffice-calc',
      name: 'LibreOffice Calc',
      icon: 'libreoffice-calc',
    ),
    DesktopApplication(
      desktopId: 'com.system76.CosmicFiles',
      name: 'Files',
      icon: 'system-file-manager',
    ),
    DesktopApplication(
      desktopId: 'com.system76.CosmicTerm',
      name: 'Terminal',
      icon: 'utilities-terminal',
    ),
  ];

  final LinuxApplets applets;
  final Future<InstalledApplications>? applications;

  @override
  State<PanelPreview> createState() => _PanelPreviewState();
}

class DesktopShortcut {
  DesktopShortcut({
    required this.application,
    required this.position,
  });

  final DesktopApplication application;
  Offset position;
}

class _PanelPreviewState extends State<PanelPreview> {
  final _iconLocator = IconLocator();
  final List<DesktopShortcut> _desktopShortcuts = [];
  late final List<DesktopApplication> _pinnedApps = List.of(
    PanelPreview.defaultPinnedApps,
  );
  late final Future<InstalledApplications> _applications =
      widget.applications ?? DesktopApplication.loadInstalledApplications();

  @override
  void initState() {
    super.initState();
    installDesktopErrorIsolation();
  }

  bool _isPinned(DesktopApplication application) {
    return _pinnedApps.any((app) => app.desktopId == application.desktopId);
  }

  void _pinToPanel(DesktopApplication application) {
    if (_isPinned(application)) {
      _showMessage('${application.name} is already pinned to the panel.');
      return;
    }
    if (_pinnedApps.length >= PanelPreview.maxPinnedApps) {
      _showMessage(
        'Maximum of ${PanelPreview.maxPinnedApps} pinned apps reached. '
        'Unpin an app first.',
      );
      return;
    }
    setState(() {
      _pinnedApps.add(application);
    });
    _showMessage('Pinned ${application.name} to Panel');
  }

  void _unpinFromPanel(DesktopApplication application) {
    setState(() {
      _pinnedApps.removeWhere((app) => app.desktopId == application.desktopId);
    });
    _showMessage('Unpinned ${application.name} from Panel');
  }

  void _onAddToDesktop(DesktopApplication application, Offset position) {
    final media = MediaQuery.of(context);
    final clampedX = position.dx.clamp(16.0, media.size.width - 92.0);
    final clampedY = position.dy.clamp(16.0, media.size.height - 130.0);

    setState(() {
      _desktopShortcuts.add(
        DesktopShortcut(
          application: application,
          position: Offset(clampedX, clampedY),
        ),
      );
    });
    _showMessage('Added ${application.name} to Desktop');
  }

  void _removeDesktopShortcut(DesktopShortcut shortcut) {
    setState(() {
      _desktopShortcuts.remove(shortcut);
    });
  }

  Future<void> _launch(DesktopApplication application) async {
    final candidates = <String>[
      application.desktopId,
      if (application.desktopId == 'firefox') 'org.mozilla.firefox',
      if (application.desktopId == 'com.system76.CosmicFiles') ...[
        'org.gnome.Nautilus',
        'thunar',
      ],
      if (application.desktopId == 'com.system76.CosmicTerm') ...[
        'org.gnome.Terminal',
        'org.codeberg.dnkl.foot',
      ],
    ];

    for (final desktopId in candidates) {
      try {
        final result = await Process.run('gtk-launch', [desktopId]);
        if (result.exitCode == 0) {
          return;
        }
      } catch (_) {}
    }

    final fallbackBinaries = switch (application.desktopId) {
      'firefox' => const ['firefox'],
      'thunderbird' => const ['thunderbird'],
      'libreoffice-writer' => const ['libreoffice'],
      'libreoffice-calc' => const ['libreoffice'],
      'com.system76.CosmicFiles' => const [
        'cosmic-files',
        'nautilus',
        'thunar',
      ],
      'com.system76.CosmicTerm' => const [
        'cosmic-term',
        'foot',
        'x-terminal-emulator',
        'gnome-terminal',
      ],
      _ => const <String>[],
    };

    for (final cmd in fallbackBinaries) {
      try {
        await Process.start(cmd, const [], mode: ProcessStartMode.detached);
        return;
      } catch (_) {}
    }

    _showMessage('Could not launch ${application.name}.');
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            PanelPreview.wallpaperAsset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                ColoredBox(color: colors.surface),
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.10)),
          for (final shortcut in _desktopShortcuts)
            Positioned(
              left: shortcut.position.dx,
              top: shortcut.position.dy,
              child: IsolatedApplet(
                name: 'DesktopShortcut:${shortcut.application.desktopId}',
                child: _DesktopAppIcon(
                  shortcut: shortcut,
                  iconLocator: _iconLocator,
                  onLaunch: () => unawaited(_launch(shortcut.application)),
                  onRemove: () => _removeDesktopShortcut(shortcut),
                  onPositionChanged: (newPos) {
                    final media = MediaQuery.of(context);
                    final clampedX =
                        newPos.dx.clamp(16.0, media.size.width - 92.0);
                    final clampedY =
                        newPos.dy.clamp(16.0, media.size.height - 130.0);
                    setState(() {
                      shortcut.position = Offset(clampedX, clampedY);
                    });
                  },
                ),
              ),
            ),
          SafeArea(
            child: Column(
              children: [
                const Expanded(child: SizedBox.expand()),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _buildPanel(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    const borderRadius = BorderRadius.vertical(top: Radius.circular(18));

    return DragTarget<DesktopApplication>(
      onWillAcceptWithDetails: (details) =>
          !_isPinned(details.data) &&
          _pinnedApps.length < PanelPreview.maxPinnedApps,
      onAcceptWithDetails: (details) => _pinToPanel(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHoveringDrop = candidateData.isNotEmpty;
        return IntrinsicWidth(
          child: Container(
            height: 48,
            constraints: const BoxConstraints(minWidth: 440, maxWidth: 740),
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 16,
                  sigmaY: 16,
                  tileMode: TileMode.clamp,
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 28,
                    sigmaY: 28,
                    tileMode: TileMode.clamp,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E2028).withValues(alpha: 0.72),
                      borderRadius: borderRadius,
                      border: Border.all(
                        color: isHoveringDrop
                            ? Colors.lightBlueAccent
                            : Colors.white.withValues(alpha: 0.08),
                        width: isHoveringDrop ? 1.5 : 1.0,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IsolatedApplet(
                            name: 'AppsMenu',
                            child: AppsMenu(
                              applications: _applications,
                              iconLocator: _iconLocator,
                              onLaunch: _launch,
                              onAddToDesktop: _onAddToDesktop,
                              onPinToPanel: _pinToPanel,
                              onUnpinFromPanel: _unpinFromPanel,
                              isPinned: _isPinned,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 1,
                            height: 22,
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          const SizedBox(width: 8),
                          for (var i = 0; i < _pinnedApps.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            IsolatedApplet(
                              key: ValueKey(
                                'Pinned:${_pinnedApps[i].desktopId}',
                              ),
                              name: 'Pinned:${_pinnedApps[i].desktopId}',
                              child: _PinnedPanelApp(
                                application: _pinnedApps[i],
                                iconLocator: _iconLocator,
                                onTap: () => unawaited(_launch(_pinnedApps[i])),
                                onUnpin: () => _unpinFromPanel(_pinnedApps[i]),
                              ),
                            ),
                          ],
                          const SizedBox(width: 16),
                          Container(
                            width: 1,
                            height: 22,
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          const SizedBox(width: 12),
                          IsolatedApplet(
                            name: 'QuickSettingsMenu',
                            child: QuickSettingsMenu(applets: widget.applets),
                          ),
                          const SizedBox(width: 10),
                          const IsolatedApplet(
                            name: 'CalendarMenu',
                            child: CalendarMenu(),
                          ),
                          const SizedBox(width: 8),
                          IsolatedApplet(
                            name: 'PowerMenu',
                            child: PowerMenu(applets: widget.applets),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PinnedPanelApp extends StatelessWidget {
  const _PinnedPanelApp({
    required this.application,
    required this.iconLocator,
    required this.onTap,
    required this.onUnpin,
  });

  final DesktopApplication application;
  final IconLocator iconLocator;
  final VoidCallback onTap;
  final VoidCallback onUnpin;

  IconData get _fallbackIcon {
    final id = application.desktopId.toLowerCase();
    if (id.contains('firefox') || id.contains('browser')) {
      return Icons.public_rounded;
    }
    if (id.contains('thunderbird') || id.contains('mail')) {
      return Icons.mail_rounded;
    }
    if (id.contains('writer') || id.contains('edit')) {
      return Icons.description_rounded;
    }
    if (id.contains('calc')) {
      return Icons.table_chart_rounded;
    }
    if (id.contains('file') || id.contains('nautilus')) {
      return Icons.folder_rounded;
    }
    if (id.contains('term') || id.contains('foot')) {
      return Icons.terminal_rounded;
    }
    return Icons.apps_rounded;
  }

  void _showContextMenu(BuildContext context, Offset position) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: const Color(0xFF202124),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white12),
      ),
      items: const [
        PopupMenuItem(
          value: 'open',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.launch_rounded, size: 17, color: Colors.white),
              SizedBox(width: 10),
              Text('Open', style: TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'unpin',
          height: 36,
          child: Row(
            children: [
              Icon(
                Icons.push_pin_outlined,
                size: 17,
                color: Colors.redAccent,
              ),
              SizedBox(width: 10),
              Text(
                'Unpin from Panel',
                style: TextStyle(color: Colors.redAccent, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    ).then((choice) {
      if (choice == 'open') {
        onTap();
      } else if (choice == 'unpin') {
        onUnpin();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: application.name,
      child: GestureDetector(
        onSecondaryTapUp: (details) =>
            _showContextMenu(context, details.globalPosition),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: FutureBuilder<String?>(
                    future: iconLocator.locate(application.icon),
                    builder: (context, snapshot) {
                      final path = snapshot.data;
                      if (path == null) {
                        return Icon(
                          _fallbackIcon,
                          size: 22,
                          color: Colors.white,
                        );
                      }
                      final file = File(path);
                      if (path.toLowerCase().endsWith('.svg')) {
                        return SvgPicture.file(
                          file,
                          width: 28,
                          height: 28,
                          fit: BoxFit.contain,
                          placeholderBuilder: (context) => Icon(
                            _fallbackIcon,
                            size: 22,
                            color: Colors.white,
                          ),
                        );
                      }
                      return Image.file(
                        file,
                        width: 28,
                        height: 28,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          _fallbackIcon,
                          size: 22,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopAppIcon extends StatelessWidget {
  const _DesktopAppIcon({
    required this.shortcut,
    required this.iconLocator,
    required this.onLaunch,
    required this.onRemove,
    required this.onPositionChanged,
  });

  final DesktopShortcut shortcut;
  final IconLocator iconLocator;
  final VoidCallback onLaunch;
  final VoidCallback onRemove;
  final ValueChanged<Offset> onPositionChanged;

  Widget _buildIcon(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: FutureBuilder<String?>(
        future: iconLocator.locate(shortcut.application.icon),
        builder: (context, snapshot) {
          final path = snapshot.data;
          if (path == null) {
            return const Icon(
              Icons.apps_rounded,
              size: 38,
              color: Colors.white,
            );
          }
          final file = File(path);
          if (path.toLowerCase().endsWith('.svg')) {
            return SvgPicture.file(
              file,
              fit: BoxFit.contain,
              placeholderBuilder: (context) => const Icon(
                Icons.apps_rounded,
                size: 38,
                color: Colors.white,
              ),
            );
          }
          return Image.file(
            file,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.apps_rounded,
              size: 38,
              color: Colors.white,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemContent = GestureDetector(
      onDoubleTap: onLaunch,
      onSecondaryTapUp: (details) {
        _showContextMenu(context, details.globalPosition);
      },
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: Colors.transparent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 42,
              height: 42,
              child: _buildIcon(context),
            ),
            const SizedBox(height: 5),
            Text(
              shortcut.application.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                decoration: TextDecoration.none,
                shadows: [
                  Shadow(
                    color: Colors.black87,
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                  Shadow(
                    color: Colors.black54,
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Draggable<DesktopShortcut>(
      data: shortcut,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragEnd: (details) {
        onPositionChanged(details.offset);
      },
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(
          opacity: 0.85,
          child: itemContent,
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.25,
        child: itemContent,
      ),
      child: itemContent,
    );
  }

  void _showContextMenu(BuildContext context, Offset position) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: const Color(0xFF202124),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white12),
      ),
      items: const [
        PopupMenuItem(
          value: 'open',
          height: 38,
          child: Row(
            children: [
              Icon(Icons.launch_rounded, size: 18, color: Colors.white),
              SizedBox(width: 10),
              Text(
                'Open',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'remove',
          height: 38,
          child: Row(
            children: [
              Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: Colors.redAccent,
              ),
              SizedBox(width: 10),
              Text(
                'Remove from Desktop',
                style: TextStyle(color: Colors.redAccent, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    ).then((choice) {
      if (choice == 'open') {
        onLaunch();
      } else if (choice == 'remove') {
        onRemove();
      }
    });
  }
}
