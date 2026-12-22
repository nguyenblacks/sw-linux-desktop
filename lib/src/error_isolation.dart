import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Installs global fault isolation so that an uncaught widget, rendering, or
/// async exception in one applet never crashes the desktop or displays
/// Flutter's red/grey error screen of death.
void installDesktopErrorIsolation() {
  ErrorWidget.builder = buildSafeErrorWidget;

  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint(
      '[Waypanel Isolation] Caught Flutter error in ${details.library ?? 'unknown'}: '
      '${details.exceptionAsString()}',
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('[Waypanel Isolation] Caught async error: $error');
    return true;
  };
}

/// Replaces Flutter's red/grey "Screen of Death" with a silent, compact
/// non-crashing widget so a broken component never ruins the desktop UI.
Widget buildSafeErrorWidget(FlutterErrorDetails details) {
  debugPrint(
    '[Waypanel Isolation] Suppressed ErrorWidget: ${details.exceptionAsString()}',
  );
  return const SizedBox.shrink();
}

/// Runs [app] inside a guarded zone with desktop error isolation enabled.
void runIsolatedDesktopApp(Widget app) {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      installDesktopErrorIsolation();
      runApp(app);
    },
    (Object error, StackTrace stack) {
      debugPrint('[Waypanel Isolation] Unhandled zone error: $error');
    },
  );
}

/// Wraps an individual desktop component or panel applet so that synchronous
/// build or lifecycle exceptions are isolated to this subtree and recover
/// gracefully without taking down sibling applets or the panel.
class IsolatedApplet extends StatefulWidget {
  const IsolatedApplet({
    super.key,
    required this.name,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  });

  final String name;
  final Widget child;
  final Widget fallback;

  @override
  State<IsolatedApplet> createState() => _IsolatedAppletState();
}

class _IsolatedAppletState extends State<IsolatedApplet> {
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    ErrorWidget.builder = buildSafeErrorWidget;
  }

  @override
  void didUpdateWidget(covariant IsolatedApplet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child != widget.child && _hasError) {
      _hasError = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return widget.fallback;
    }
    return _IsolatedBuildBoundary(
      name: widget.name,
      fallback: widget.fallback,
      onError: () {
        if (mounted && !_hasError) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _hasError = true);
            }
          });
        }
      },
      child: widget.child,
    );
  }
}

class _IsolatedBuildBoundary extends ProxyWidget {
  const _IsolatedBuildBoundary({
    required this.name,
    required this.fallback,
    required this.onError,
    required super.child,
  });

  final String name;
  final Widget fallback;
  final VoidCallback onError;

  @override
  Element createElement() => _IsolatedBuildElement(this);
}

class _IsolatedBuildElement extends ProxyElement {
  _IsolatedBuildElement(_IsolatedBuildBoundary super.widget);

  _IsolatedBuildBoundary get _boundary => widget as _IsolatedBuildBoundary;

  @override
  Element? updateChild(Element? child, Widget? newWidget, Object? newSlot) {
    try {
      return super.updateChild(child, newWidget, newSlot);
    } catch (error) {
      debugPrint(
        '[Waypanel Isolation] Applet "${_boundary.name}" failed: $error',
      );
      _boundary.onError();
      return super.updateChild(null, _boundary.fallback, newSlot);
    }
  }

  @override
  void notifyClients(ProxyWidget oldWidget) {}
}