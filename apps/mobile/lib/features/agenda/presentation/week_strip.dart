import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';

/// Date arithmetic here is in local calendar days, including 23/25-hour days.
DateTime shiftDay(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

int dayDistance(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

class WeekStrip extends StatefulWidget {
  const WeekStrip({
    super.key,
    required this.today,
    required this.selected,
    required this.onSelected,
    required this.hasEvents,
  });

  final DateTime today, selected;
  final ValueChanged<DateTime> onSelected;
  final bool Function(DateTime) hasEvents;

  static const firstDay = -7;
  static const lastDay = 89;

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  late final PageController controller;
  late DateTime start;

  int indexOf(DateTime date) => dayDistance(start, date);

  @override
  void initState() {
    super.initState();
    // Keep two past days visible and four future days within one tap.
    start = shiftDay(widget.today, -9);
    controller = PageController(initialPage: indexOf(widget.selected) ~/ 7);
  }

  @override
  void didUpdateWidget(WeekStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    start = shiftDay(widget.today, -9);
    final page = indexOf(widget.selected) ~/ 7;

    if (controller.hasClients && controller.page?.round() != page) {
      controller.jumpToPage(page);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final last = shiftDay(widget.today, WeekStrip.lastDay);

    return SizedBox(
      height: 78,
      child: PageView.builder(
        controller: controller,
        itemCount: indexOf(last) ~/ 7 + 1,
        onPageChanged: (page) {
          final current = indexOf(widget.selected);
          if (current ~/ 7 == page) return;

          final target = (page * 7 + current % 7).clamp(2, indexOf(last));
          widget.onSelected(shiftDay(start, target));
        },
        itemBuilder: (_, page) {
          final selected = indexOf(widget.selected) - page * 7;

          return Stack(
            children: [
              if (selected >= 0 && selected < 7)
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: Motion.duration(context, Motion.standard),
                    curve: Motion.smooth,
                    alignment: AlignmentDirectional(selected / 3 - 1, 0),
                    child: FractionallySizedBox(
                      widthFactor: 1 / 7,
                      heightFactor: 1,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _day(
                        context,
                        shiftDay(start, page * 7 + i),
                        selected == i,
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _day(BuildContext context, DateTime date, bool selected) {
    final colors = Theme.of(context).colorScheme;
    final distance = dayDistance(widget.today, date);
    final enabled =
        distance >= WeekStrip.firstDay && distance <= WeekStrip.lastDay;
    final events = enabled && widget.hasEvents(date);

    final ink = !enabled
        ? Theme.of(context).disabledColor
        : selected
        ? colors.onPrimary
        : distance == 0
        ? colors.primary
        : colors.onSurface;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: [
        if (distance == 0) 'Today',
        DateFormat.yMMMMEEEEd().format(date),
        if (events) 'Has events',
      ].join(', '),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: !enabled ? null : () => widget.onSelected(date),
        child: ExcludeSemantics(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat.E().format(date),
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: selected || !enabled ? ink : colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.15,
                    color: ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: !events
                        ? Colors.transparent
                        : selected
                        ? ink
                        : colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
