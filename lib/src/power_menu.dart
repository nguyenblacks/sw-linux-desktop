import 'dart:async';

import 'package:flutter/material.dart';

import 'linux_applets.dart';
import 'panel_popover.dart';

class PowerMenu extends StatelessWidget {
  const PowerMenu({
    super.key,
    this.applets = const LinuxApplets(),
  });

  final LinuxApplets applets;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PanelPopover(
      alignRight: true,
      child: Tooltip(
        message: 'Power options',
        child: Semantics(
          button: true,
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.transparent,
            ),
            child: Icon(
              Icons.power_settings_new_rounded,
              size: 18,
              color: colors.onSurface,
            ),
          ),
        ),
      ),
      builder: (context, close) => _PowerMenuContent(
        applets: applets,
        close: close,
      ),
    );
  }
}

class _PowerMenuContent extends StatelessWidget {
  const _PowerMenuContent({
    required this.applets,
    required this.close,
  });

  final LinuxApplets applets;
  final VoidCallback close;

  Future<void> _confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    required IconData icon,
    required String confirmLabel,
    required VoidCallback onConfirm,
    bool isDestructive = false,
  }) async {
    close();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF202124),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white12),
        ),
        title: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isDestructive ? Colors.redAccent : Colors.white,
            ),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: Color(0xFFBDC1C6),
            fontSize: 14,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: isDestructive
                  ? Colors.redAccent.withValues(alpha: 0.85)
                  : Theme.of(dialogContext).colorScheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onConfirm();
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: const Color(0xFF202124),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 200,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PowerActionTile(
                icon: Icons.power_settings_new_rounded,
                title: 'Power Off',
                onTap: () {
                  _confirmAction(
                    context,
                    title: 'Power Off',
                    message: 'Are you sure you want to turn off the computer?',
                    icon: Icons.power_settings_new_rounded,
                    confirmLabel: 'Power Off',
                    isDestructive: true,
                    onConfirm: () => unawaited(applets.powerOff()),
                  );
                },
              ),
              _PowerActionTile(
                icon: Icons.restart_alt_rounded,
                title: 'Restart',
                onTap: () {
                  _confirmAction(
                    context,
                    title: 'Restart',
                    message: 'Are you sure you want to restart the computer?',
                    icon: Icons.restart_alt_rounded,
                    confirmLabel: 'Restart',
                    isDestructive: false,
                    onConfirm: () => unawaited(applets.reboot()),
                  );
                },
              ),
              _PowerActionTile(
                icon: Icons.bedtime_rounded,
                title: 'Suspend',
                onTap: () {
                  _confirmAction(
                    context,
                    title: 'Suspend',
                    message: 'Put the computer into sleep mode?',
                    icon: Icons.bedtime_rounded,
                    confirmLabel: 'Suspend',
                    isDestructive: false,
                    onConfirm: () => unawaited(applets.suspend()),
                  );
                },
              ),
              const Divider(height: 10, indent: 8, endIndent: 8),
              _PowerActionTile(
                icon: Icons.lock_outline_rounded,
                title: 'Lock Screen',
                onTap: () {
                  _confirmAction(
                    context,
                    title: 'Lock Screen',
                    message: 'Lock the current desktop session?',
                    icon: Icons.lock_outline_rounded,
                    confirmLabel: 'Lock',
                    isDestructive: false,
                    onConfirm: () => unawaited(applets.lockScreen()),
                  );
                },
              ),
              _PowerActionTile(
                icon: Icons.logout_rounded,
                title: 'Log Out',
                onTap: () {
                  _confirmAction(
                    context,
                    title: 'Log Out',
                    message: 'Are you sure you want to log out of your session?',
                    icon: Icons.logout_rounded,
                    confirmLabel: 'Log Out',
                    isDestructive: true,
                    onConfirm: () => unawaited(applets.logout()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PowerActionTile extends StatelessWidget {
  const _PowerActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: colors.onSurface,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
