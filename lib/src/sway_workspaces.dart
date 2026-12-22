import 'package:flutter/material.dart';

import 'sway_service.dart';

class SwayWorkspaces extends StatefulWidget {
  const SwayWorkspaces({
    super.key,
    required this.swayService,
  });

  final SwayService swayService;

  @override
  State<SwayWorkspaces> createState() => _SwayWorkspacesState();
}

class _SwayWorkspacesState extends State<SwayWorkspaces> {
  late final List<SwayWorkspace> _workspaces = widget.swayService.currentWorkspaces;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return StreamBuilder<List<SwayWorkspace>>(
      stream: widget.swayService.workspacesStream,
      initialData: _workspaces,
      builder: (context, snapshot) {
        final list = snapshot.data ?? _workspaces;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final ws in list)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Tooltip(
                  message: 'Workspace ${ws.name}',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => widget.swayService.switchToWorkspace(ws.num),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ws.focused
                            ? colors.primary.withValues(alpha: 0.28)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: ws.focused
                            ? Border.all(
                                color: colors.primary.withValues(alpha: 0.6),
                                width: 1.2,
                              )
                            : ws.urgent
                                ? Border.all(color: Colors.amberAccent)
                                : null,
                      ),
                      child: Text(
                        ws.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              ws.focused ? FontWeight.bold : FontWeight.normal,
                          color: ws.focused
                              ? Colors.white
                              : ws.urgent
                                  ? Colors.amberAccent
                                  : colors.onSurfaceVariant,
                        ),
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

