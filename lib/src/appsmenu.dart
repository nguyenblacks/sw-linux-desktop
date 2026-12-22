import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'desktop_application.dart';
import 'error_isolation.dart';
import 'icon_locator.dart';
import 'panel_popover.dart';

class AppsMenu extends StatefulWidget {
  const AppsMenu({
    required this.applications,
    required this.iconLocator,
    required this.onLaunch,
    this.onAddToDesktop,
    this.onPinToPanel,
    this.onUnpinFromPanel,
    this.isPinned,
    super.key,
  });

  final Future<InstalledApplications> applications;
  final IconLocator iconLocator;
  final Future<void> Function(DesktopApplication) onLaunch;
  final void Function(DesktopApplication application, Offset position)?
      onAddToDesktop;
  final ValueChanged<DesktopApplication>? onPinToPanel;
  final ValueChanged<DesktopApplication>? onUnpinFromPanel;
  final bool Function(DesktopApplication)? isPinned;

  static VoidCallback? _activeCloser;

  static void closeActive() {
    _activeCloser?.call();
    _activeCloser = null;
  }

  @override
  State<AppsMenu> createState() => _AppsMenuState();
}

class _AppsMenuState extends State<AppsMenu> {
  final _searchController = TextEditingController();
  final _iconKey = GlobalKey();
  String _query = '';
  bool _sheetOpen = false;
  late final Future<_AppsMenuLoadedData> _dataFuture = _loadData();

  Future<_AppsMenuLoadedData> _loadData() async {
    final installed = await widget.applications;
    final iconPaths = await widget.iconLocator.preloadIcons(
      installed.applications.map((app) => app.icon),
    );
    return _AppsMenuLoadedData(
      installed: installed,
      iconPaths: iconPaths,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Open applications',
      child: Semantics(
        button: true,
        child: InkWell(
          key: _iconKey,
          onTap: () {
            if (_sheetOpen) {
              AppsMenu.closeActive();
            } else {
              _openSheet();
            }
          },
          child: const SizedBox(
            width: 36,
            height: 36,
            child: Icon(Icons.apps_rounded, size: 22),
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet() async {
    if (_sheetOpen) {
      return;
    }
    PanelPopover.closeActive();
    setState(() => _sheetOpen = true);

    final renderBox = _iconKey.currentContext?.findRenderObject() as RenderBox?;
    Offset iconCenter = Offset.zero;
    if (renderBox != null && renderBox.hasSize) {
      iconCenter = renderBox.localToGlobal(
        Offset(renderBox.size.width / 2, renderBox.size.height / 2),
      );
    }

    BuildContext? dialogContext;
    AppsMenu._activeCloser = () {
      if (dialogContext != null && dialogContext!.mounted) {
        Navigator.of(dialogContext!).maybePop();
      }
    };

    try {
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Dismiss applications',
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (ctx, anim1, anim2) {
          dialogContext = ctx;
          return const SizedBox.shrink();
        },
        transitionBuilder: (ctx, animation, secondaryAnimation, child) {
          dialogContext = ctx;
          return _AppsMenuSuctionView(
            animation: animation,
            iconCenter: iconCenter,
            sheetBuilder: (c) => _buildSheet(ctx),
            onClose: () => Navigator.of(ctx).pop(),
            onAddToDesktop: widget.onAddToDesktop,
          );
        },
      );
    } finally {
      AppsMenu._activeCloser = null;
      if (mounted) {
        setState(() => _sheetOpen = false);
      }
    }
  }

  Widget _buildSheet(BuildContext context, [ScrollController? scrollController]) {
    final borderRadius = BorderRadius.circular(28);
    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 8),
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
                color: const Color(0xFF1E2028).withValues(alpha: 0.74),
                borderRadius: borderRadius,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 4),
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                      ),
                      onChanged: (value) =>
                          setState(() => _query = value.trim()),
                      decoration: InputDecoration(
                        hintText: 'Search apps',
                        hintStyle: const TextStyle(
                          color: Colors.white60,
                          fontSize: 14,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: Colors.white70,
                        ),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.clear_rounded,
                                  size: 18,
                                  color: Colors.white70,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        border: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24),
                        ),
                        enabledBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: Colors.white70,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: FutureBuilder<_AppsMenuLoadedData>(
              future: _dataFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox.shrink();
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Could not load applications:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                final data = snapshot.requireData;
                final result = data.installed;
                final query = _query.toLowerCase();
                final applications = result.applications
                    .where(
                      (application) =>
                          application.name.toLowerCase().contains(query),
                    )
                    .toList();
                if (applications.isEmpty) {
                  return Center(
                    child: Text(
                      result.applications.isEmpty
                          ? 'No installed applications'
                          : 'No matching applications',
                    ),
                  );
                }
                return StatefulBuilder(
                  builder: (context, setGridState) => GridView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: applications.length,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 96,
                          mainAxisExtent: 84,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                        ),
                    itemBuilder: (context, index) {
                      final application = applications[index];
                      return IsolatedApplet(
                        name: 'AppTile:${application.desktopId}',
                        child: _ApplicationTile(
                          application: application,
                          iconLocator: widget.iconLocator,
                          preloadedIconPath: data.iconPaths[application.icon],
                          isPinned:
                              widget.isPinned?.call(application) ?? false,
                          onTap: () {
                            Navigator.of(context).pop();
                            unawaited(widget.onLaunch(application));
                          },
                          onPinToggle: () {
                            final pinned =
                                widget.isPinned?.call(application) ?? false;
                            if (pinned) {
                              widget.onUnpinFromPanel?.call(application);
                            } else {
                              widget.onPinToPanel?.call(application);
                            }
                            setGridState(() {});
                          },
                          onAddToDesktop: widget.onAddToDesktop != null
                              ? () {
                                  Navigator.of(context).pop();
                                  widget.onAddToDesktop!(
                                    application,
                                    const Offset(48, 48),
                                  );
                                }
                              : null,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
                  ),
                ],
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppsMenuLoadedData {
  const _AppsMenuLoadedData({
    required this.installed,
    required this.iconPaths,
  });

  final InstalledApplications installed;
  final Map<String, String?> iconPaths;
}

class _ApplicationTile extends StatelessWidget {
  const _ApplicationTile({
    required this.application,
    required this.iconLocator,
    required this.onTap,
    this.preloadedIconPath,
    this.isPinned = false,
    this.onPinToggle,
    this.onAddToDesktop,
  });

  final DesktopApplication application;
  final IconLocator iconLocator;
  final VoidCallback onTap;
  final String? preloadedIconPath;
  final bool isPinned;
  final VoidCallback? onPinToggle;
  final VoidCallback? onAddToDesktop;

  Widget _buildIcon(BuildContext context, {double size = 38}) {
    final colors = Theme.of(context).colorScheme;
    final path = preloadedIconPath;
    final Widget inner = path == null
        ? FutureBuilder<String?>(
            future: iconLocator.locate(application.icon),
            builder: (context, snapshot) {
              final resolvedPath = snapshot.data;
              if (resolvedPath == null) {
                return Icon(
                  Icons.apps_rounded,
                  size: size * 0.75,
                  color: colors.onSurfaceVariant,
                );
              }
              return _renderIconFile(resolvedPath, colors, size);
            },
          )
        : _renderIconFile(path, colors, size);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: inner,
      ),
    );
  }

  Widget _renderIconFile(String path, ColorScheme colors, double size) {
    final file = File(path);
    if (path.toLowerCase().endsWith('.svg')) {
      return SvgPicture.file(
        file,
        width: size,
        height: size,
        fit: BoxFit.contain,
        placeholderBuilder: (context) => Icon(
          Icons.apps_rounded,
          size: size * 0.75,
          color: colors.onSurfaceVariant,
        ),
      );
    }
    return Image.file(
      file,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => Icon(
        Icons.apps_rounded,
        size: size * 0.75,
        color: colors.onSurfaceVariant,
      ),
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
      items: [
        const PopupMenuItem(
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
        if (onPinToggle != null)
          PopupMenuItem(
            value: 'pin',
            height: 36,
            child: Row(
              children: [
                Icon(
                  isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                  size: 17,
                  color: Colors.white,
                ),
                const SizedBox(width: 10),
                Text(
                  isPinned ? 'Unpin from Panel' : 'Pin to Panel',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        if (onAddToDesktop != null)
          const PopupMenuItem(
            value: 'desktop',
            height: 36,
            child: Row(
              children: [
                Icon(
                  Icons.add_to_home_screen_rounded,
                  size: 17,
                  color: Colors.white,
                ),
                SizedBox(width: 10),
                Text(
                  'Add to Desktop',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
      ],
    ).then((choice) {
      if (choice == 'open') {
        onTap();
      } else if (choice == 'pin') {
        onPinToggle?.call();
      } else if (choice == 'desktop') {
        onAddToDesktop?.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tileContent = Tooltip(
      message: application.name,
      child: GestureDetector(
        onSecondaryTapUp: (details) =>
            _showContextMenu(context, details.globalPosition),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildIcon(context, size: 38),
                const SizedBox(height: 6),
                Text(
                  application.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Draggable<DesktopApplication>(
      data: application,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          width: 82,
          height: 82,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF202124),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white24,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildIcon(context, size: 36),
              const SizedBox(height: 4),
              Text(
                application.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: tileContent,
      ),
      child: tileContent,
    );
  }
}

class _AppsMenuSuctionView extends StatelessWidget {
  const _AppsMenuSuctionView({
    required this.animation,
    required this.iconCenter,
    required this.sheetBuilder,
    required this.onClose,
    this.onAddToDesktop,
  });

  final Animation<double> animation;
  final Offset iconCenter;
  final WidgetBuilder sheetBuilder;
  final VoidCallback onClose;
  final void Function(DesktopApplication application, Offset position)?
      onAddToDesktop;

  static const int _chunkCount = 6;

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  double _getChunkProgress(double p, int k, int total, bool isReversing) {
    const span = 0.65;
    const maxStart = 1.0 - span;
    final start = isReversing
        ? (1.0 - (k / (total - 1)) * maxStart)
        : ((k / (total - 1)) * maxStart);
    final chunkP = ((p - (start - span)) / span).clamp(0.0, 1.0);
    return chunkP;
  }

  Widget _buildBackdrop(BuildContext context) {
    return Positioned.fill(
      child: DragTarget<DesktopApplication>(
        onWillAcceptWithDetails: (details) => true,
        onAcceptWithDetails: (details) {
          onAddToDesktop?.call(details.data, details.offset);
          onClose();
        },
        builder: (context, candidateData, rejectedData) {
          final isHovering = candidateData.isNotEmpty;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: Container(
              color: isHovering
                  ? Colors.black.withValues(alpha: 0.35)
                  : Colors.transparent,
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 48),
              child: isHovering
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF202124),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 1.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 14,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_to_home_screen_rounded,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Drop to add to Desktop',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final screenHeight = media.size.height;

    final drawerWidth = (screenWidth - 40).clamp(320.0, 640.0);
    final drawerBottom = screenHeight - 50;
    final drawerHeight = (drawerBottom - 20).clamp(420.0, 960.0);
    final drawerLeft = (screenWidth - drawerWidth) / 2;
    final drawerTop = drawerBottom - drawerHeight;

    final targetX = iconCenter.dx == 0 ? 40.0 : iconCenter.dx;
    final targetY = iconCenter.dy == 0 ? (screenHeight - 24.0) : iconCenter.dy;

    final sheetWidget = sheetBuilder(context);

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final p = animation.value;
        final isReversing = animation.status == AnimationStatus.reverse;

        if (p >= 1.0) {
          return Stack(
            children: [
              _buildBackdrop(context),
              Positioned(
                left: drawerLeft,
                top: drawerTop,
                width: drawerWidth,
                height: drawerHeight,
                child: sheetWidget,
              ),
            ],
          );
        }

        final sliceHeight = drawerHeight / _chunkCount;
        final chunks = <Widget>[];

        for (var k = 0; k < _chunkCount; k++) {
          final chunkProgress = _getChunkProgress(p, k, _chunkCount, isReversing);
          final t = isReversing
              ? Curves.easeInCubic.transform(chunkProgress)
              : Curves.easeOutCubic.transform(chunkProgress);

          final sliceTopResting = drawerBottom - (k + 1) * sliceHeight;
          final startX = drawerLeft + drawerWidth / 2;
          final startY = sliceTopResting + sliceHeight / 2;

          final curX = _lerp(targetX, startX, t);
          final curY = _lerp(targetY, startY, t);

          final arc = math.sin((1.0 - t) * math.pi) * 45.0 * ((k + 1) / _chunkCount);
          final posX = curX - (isReversing ? arc : -arc);
          final posY = curY;

          final scaleX = _lerp(0.04, 1.0, Curves.easeInQuad.transform(t));
          final scaleY = _lerp(0.04, 1.0, t);
          final tilt = (1.0 - t) * (-0.18) * ((k + 1) / _chunkCount);
          final opacity =
              const Interval(0.0, 0.28, curve: Curves.easeIn).transform(chunkProgress);

          chunks.add(
            Positioned(
              left: posX - drawerWidth / 2,
              top: posY - sliceHeight / 2,
              width: drawerWidth,
              height: sliceHeight,
              child: Transform.rotate(
                angle: tilt,
                child: Transform.scale(
                  scaleX: scaleX,
                  scaleY: scaleY,
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        _lerp(28.0, 6.0, (1.0 - t)),
                      ),
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: drawerWidth,
                        maxWidth: drawerWidth,
                        minHeight: drawerHeight,
                        maxHeight: drawerHeight,
                        child: Transform.translate(
                          offset: Offset(0, -(drawerHeight - (k + 1) * sliceHeight)),
                          child: sheetWidget,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final suctionGlow = (1.0 - p).clamp(0.0, 1.0);
        final glowRadius = 24.0 + suctionGlow * 20.0;
        final glowOpacity = (math.sin(suctionGlow * math.pi) * 0.75).clamp(0.0, 1.0);

        return Stack(
          children: [
            _buildBackdrop(context),
            ...chunks,
            CustomPaint(
              size: Size(screenWidth, screenHeight),
              painter: _SuctionStreamPainter(
                progress: p,
                isReversing: isReversing,
                iconCenter: Offset(targetX, targetY),
                drawerBottomCenter: Offset(drawerLeft + drawerWidth / 2, drawerBottom),
                themeColor: Theme.of(context).colorScheme.primary,
              ),
            ),
            Positioned(
              left: targetX - glowRadius,
              top: targetY - glowRadius,
              width: glowRadius * 2,
              height: glowRadius * 2,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Theme.of(context).colorScheme.primary.withValues(
                              alpha: glowOpacity * 0.5,
                            ),
                        Theme.of(context).colorScheme.primary.withValues(
                              alpha: 0.0,
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SuctionStreamPainter extends CustomPainter {
  _SuctionStreamPainter({
    required this.progress,
    required this.isReversing,
    required this.iconCenter,
    required this.drawerBottomCenter,
    required this.themeColor,
  });

  final double progress;
  final bool isReversing;
  final Offset iconCenter;
  final Offset drawerBottomCenter;
  final Color themeColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) {
      return;
    }

    final suction = 1.0 - progress;
    final paint = Paint()
      ..color = themeColor.withValues(alpha: (suction * 0.6).clamp(0.0, 0.6))
      ..style = PaintingStyle.fill;

    for (var i = 0; i < 12; i++) {
      final particleT = ((suction * 1.6 + (i * 0.08)) % 1.0);
      final curveT = Curves.easeInQuad.transform(particleT);

      final cp = Offset(
        iconCenter.dx + (drawerBottomCenter.dx - iconCenter.dx) * 0.25,
        iconCenter.dy - 70,
      );

      final p0 = drawerBottomCenter;
      final p1 = cp;
      final p2 = iconCenter;

      final u = 1.0 - curveT;
      final x = u * u * p0.dx + 2 * u * curveT * p1.dx + curveT * curveT * p2.dx;
      final y = u * u * p0.dy + 2 * u * curveT * p1.dy + curveT * curveT * p2.dy;

      final radius = (2.0 + (1.0 - curveT) * 4.0) * suction;
      final particleAlpha =
          (math.sin(particleT * math.pi) * suction * 0.85).clamp(0.0, 1.0);
      paint.color = themeColor.withValues(alpha: particleAlpha);

      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SuctionStreamPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
