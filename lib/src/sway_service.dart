import 'dart:async';
import 'dart:convert';
import 'dart:io';

class SwayWorkspace {
  const SwayWorkspace({
    required this.id,
    required this.num,
    required this.name,
    this.visible = false,
    this.focused = false,
    this.urgent = false,
  });

  final int id;
  final int num;
  final String name;
  final bool visible;
  final bool focused;
  final bool urgent;

  factory SwayWorkspace.fromJson(Map<String, dynamic> json) {
    return SwayWorkspace(
      id: json['id'] as int? ?? (json['num'] as int? ?? 1),
      num: json['num'] as int? ?? 1,
      name: json['name']?.toString() ?? '1',
      visible: json['visible'] as bool? ?? false,
      focused: json['focused'] as bool? ?? false,
      urgent: json['urgent'] as bool? ?? false,
    );
  }

  static List<SwayWorkspace> parseList(String jsonString) {
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(SwayWorkspace.fromJson)
            .toList();
      }
    } catch (_) {}
    return const [];
  }
}

class SwayService {
  SwayService() {
    _init();
  }

  final _workspacesController = StreamController<List<SwayWorkspace>>.broadcast();
  Stream<List<SwayWorkspace>> get workspacesStream =>
      _workspacesController.stream;

  List<SwayWorkspace> _currentWorkspaces = _defaultWorkspaces;
  List<SwayWorkspace> get currentWorkspaces => _currentWorkspaces;

  bool _isSwayActive = false;
  bool get isSwayActive => _isSwayActive;

  Timer? _pollTimer;

  static const List<SwayWorkspace> _defaultWorkspaces = [
    SwayWorkspace(id: 1, num: 1, name: '1', focused: true, visible: true),
    SwayWorkspace(id: 2, num: 2, name: '2'),
    SwayWorkspace(id: 3, num: 3, name: '3'),
    SwayWorkspace(id: 4, num: 4, name: '4'),
  ];

  void _init() {
    _checkSway();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
  }

  void dispose() {
    _pollTimer?.cancel();
    _workspacesController.close();
  }

  Future<void> _checkSway() async {
    final swaysock = Platform.environment['SWAYSOCK'];
    if (swaysock != null && swaysock.isNotEmpty) {
      _isSwayActive = true;
      await _refresh();
      return;
    }

    try {
      final result = await Process.run('swaymsg', ['-t', 'get_version']);
      if (result.exitCode == 0) {
        _isSwayActive = true;
        await _refresh();
        return;
      }
    } catch (_) {}

    _isSwayActive = false;
    _emit(_currentWorkspaces);
  }

  Future<void> _refresh() async {
    if (!_isSwayActive) {
      return;
    }

    try {
      final result = await Process.run('swaymsg', ['-t', 'get_workspaces']);
      if (result.exitCode == 0) {
        final parsed = SwayWorkspace.parseList(result.stdout.toString().trim());
        if (parsed.isNotEmpty) {
          _currentWorkspaces = parsed;
          _emit(_currentWorkspaces);
        }
      }
    } catch (_) {}
  }

  Future<void> switchToWorkspace(dynamic workspaceNumOrName) async {
    final name = workspaceNumOrName.toString();
    if (_isSwayActive) {
      try {
        await Process.run('swaymsg', ['workspace', name]);
        await _refresh();
        return;
      } catch (_) {}
    }

    // In preview mode or when Sway is not running, update fallback focused workspace:
    _currentWorkspaces = _currentWorkspaces.map((ws) {
      final isSelected = ws.name == name || ws.num.toString() == name;
      return SwayWorkspace(
        id: ws.id,
        num: ws.num,
        name: ws.name,
        visible: isSelected,
        focused: isSelected,
        urgent: false,
      );
    }).toList();
    _emit(_currentWorkspaces);
  }

  void _emit(List<SwayWorkspace> workspaces) {
    if (!_workspacesController.isClosed) {
      _workspacesController.add(workspaces);
    }
  }
}

