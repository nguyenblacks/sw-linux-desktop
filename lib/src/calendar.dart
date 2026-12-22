import 'dart:async';

import 'package:flutter/material.dart';

import 'panel_popover.dart';

class CalendarMenu extends StatefulWidget {
  const CalendarMenu({super.key});

  @override
  State<CalendarMenu> createState() => _CalendarMenuState();
}

class _CalendarMenuState extends State<CalendarMenu> {
  late DateTime _now = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time =
        '${_now.hour.toString().padLeft(2, '0')}:'
        '${_now.minute.toString().padLeft(2, '0')}';
    final date = MaterialLocalizations.of(context).formatFullDate(_now);
    return PanelPopover(
      alignRight: true,
      child: TextButton(
        onPressed: null,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(48, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        child: Tooltip(
          message: date,
          child: Text(
            time,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontFeatures: [FontFeature.tabularFigures()],
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      builder: (context, close) => _CalendarPopup(now: _now),
    );
  }
}

class _CalendarPopup extends StatefulWidget {
  const _CalendarPopup({required this.now});

  final DateTime now;

  @override
  State<_CalendarPopup> createState() => _CalendarPopupState();
}

class _CalendarPopupState extends State<_CalendarPopup> {
  late DateTime _month = DateTime(widget.now.year, widget.now.month);
  late DateTime _selectedDate = widget.now;

  void _moveMonth(int offset) {
    setState(() => _month = DateTime(_month.year, _month.month + offset));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final firstOfMonth = DateTime(_month.year, _month.month);
    final firstGridDate = firstOfMonth.subtract(
      Duration(days: (firstOfMonth.weekday - 1) % 7),
    );
    final monthTitle = localizations.formatMonthYear(_month);
    return Material(
      elevation: 12,
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 300,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      monthTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => _moveMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => _moveMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Row(
                children: [
                  for (var weekday = 1; weekday <= 7; weekday++)
                    Expanded(
                      child: Center(
                        child: Text(
                          localizations.narrowWeekdays[weekday % 7],
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              for (var week = 0; week < 6; week++)
                Row(
                  children: [
                    for (var weekday = 0; weekday < 7; weekday++)
                      Expanded(
                        child: _dateCell(
                          context,
                          firstGridDate.add(
                            Duration(days: week * 7 + weekday),
                          ),
                          _month.month,
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  localizations.formatFullDate(_selectedDate),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateCell(BuildContext context, DateTime date, int month) {
    final colors = Theme.of(context).colorScheme;
    final isSelected =
        date.year == _selectedDate.year &&
        date.month == _selectedDate.month &&
        date.day == _selectedDate.day;
    final isToday =
        date.year == widget.now.year &&
        date.month == widget.now.month &&
        date.day == widget.now.day;
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: isSelected
            ? colors.primary
            : isToday
            ? colors.primaryContainer
            : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => setState(() => _selectedDate = date),
          child: SizedBox(
            height: 32,
            child: Center(
              child: Text(
                '${date.day}',
                style: TextStyle(
                  color: isSelected
                      ? colors.onPrimary
                      : date.month == month
                      ? colors.onSurface
                      : colors.onSurfaceVariant.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
