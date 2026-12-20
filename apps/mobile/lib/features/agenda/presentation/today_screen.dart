import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../../core/application/app_services.dart';
import '../../../core/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/harbour.dart';
import '../../../l10n/app_localizations.dart';
import '../../reminders/presentation/alarm_pause.dart';
import '../../reminders/presentation/offset_editor.dart';
import 'week_strip.dart';

// The Today tab can return to the current day from any week.
final agendaSelectionProvider =
    NotifierProvider.autoDispose<AgendaSelection, DateTime?>(
      AgendaSelection.new,
    );

class AgendaSelection extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void select(DateTime date) {
    state = DateUtils.isSameDay(date, DateTime.now()) ? null : date;
  }
}

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

bool _onDay(AgendaEntry entry, DateTime date) {
  if (entry is CalendarEvent && entry.allDay) {
    final start = DateTime.parse(entry.allDayDate!);
    final end = entry.endDate == null
        ? shiftDay(start, 1)
        : DateTime.parse(entry.endDate!);

    return !date.isBefore(start) && date.isBefore(end);
  }

  return entry.start.isBefore(shiftDay(date, 1)) && entry.end.isAfter(date);
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  late Timer minuteTick;

  @override
  void initState() {
    super.initState();
    scheduleNextMinute();
  }

  // Match the clock boundary even if the agenda opened partway through a minute.
  void scheduleNextMinute() {
    final now = DateTime.now();
    final elapsed = Duration(
      seconds: now.second,
      milliseconds: now.millisecond,
    );
    minuteTick = Timer(const Duration(minutes: 1) - elapsed, () {
      setState(() {});
      scheduleNextMinute();
    });
  }

  @override
  void dispose() {
    minuteTick.cancel();
    super.dispose();
  }

  void select(DateTime date) =>
      ref.read(agendaSelectionProvider.notifier).select(date);

  Future<void> pickDay(DateTime today, DateTime selected) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: shiftDay(today, WeekStrip.firstDay),
      lastDate: shiftDay(today, WeekStrip.lastDay),
    );

    if (chosen != null && mounted) select(chosen);
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(snapshotProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const EmptyState(
          title: 'Couldn’t open your calendar',
          message: 'Restart Nextbell to try again.',
        ),
        data: agenda,
      );

  Widget agenda(AppSnapshot state) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);

    final selection = ref.watch(agendaSelectionProvider);
    final offset = dayDistance(today, selection ?? today);
    final selected = offset < WeekStrip.firstDay || offset > WeekStrip.lastDay
        ? today
        : selection ?? today;
    final isToday = selected == today;

    final calendars = {
      for (final s in state.sources)
        if (s.available && s.mode != SourceMode.off) s.id,
    };

    final visible =
        state.entries.where((e) => calendars.contains(e.sourceId)).toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final entries = visible.where((e) => _onDay(e, selected)).toList();

    final next = visible
        .where(
          (e) =>
              e.start.isAfter(now) &&
              !(e is CalendarEvent && (e.allDay || e.declined)),
        )
        .firstOrNull;

    return RefreshIndicator(
      onRefresh: ref.read(servicesProvider).sync.run,
      child: ListView(
        key: const PageStorageKey('agenda'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  hint: 'Choose a date',
                  child: InkWell(
                    onTap: () => pickDay(today, selected),
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              DateFormat.yMMMM().format(selected),
                              style: theme.textTheme.headlineMedium,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(PhosphorIconsRegular.caretDown, size: 17),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Alarm settings',
                onPressed: () => context.push('/alarm-settings'),
                icon: Icon(
                  state.settings.allowsAlarmAt(now)
                      ? PhosphorIconsRegular.bell
                      : PhosphorIconsRegular.bellSlash,
                ),
              ),
              IconButton(
                tooltip: 'Accounts & calendars',
                padding: EdgeInsets.zero,
                onPressed: () => context.push('/calendars'),
                icon: AccountAvatar(state.accounts.firstOrNull?.name ?? ''),
              ),
            ],
          ),
          const SizedBox(height: 17),
          WeekStrip(
            today: today,
            selected: selected,
            hasEvents: (day) => visible.any((e) => _onDay(e, day)),
            onSelected: select,
          ),
          const SizedBox(height: 23),
          const AlarmPauseNotice(),
          for (final error in [state.alarmError, state.syncError])
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Notice(
                  error,
                  onTap: () => context.push(
                    error == state.alarmError
                        ? '/alarm-settings'
                        : '/calendars',
                  ),
                ),
              ),
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: Motion.duration(context, Motion.standard),
            curve: Motion.smooth,
            child: isToday && next != null
                ? _UpNext(entry: next, state: state, now: now)
                : const SizedBox(width: double.infinity),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  isToday
                      ? AppLocalizations.of(context).agendaHeadline
                      : DateFormat.MMMMEEEEd().format(selected),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (!isToday)
                TextButton(
                  onPressed: () => select(today),
                  child: const Text('Today'),
                ),
              IconButton(
                tooltip: 'Search events',
                icon: const Icon(
                  PhosphorIconsRegular.magnifyingGlass,
                  size: 21,
                ),
                onPressed: () async {
                  final id = await showModalBottomSheet<String>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    sheetAnimationStyle: Motion.sheet(context),
                    builder: (_) => _EventSearch(events: visible),
                  );

                  if (id != null && mounted) await context.push('/event/$id');
                },
              ),
            ],
          ),
          if (entries.isEmpty)
            EmptyState(
              title: 'No events',
              message: calendars.isEmpty
                  ? 'Choose a calendar to see your events here.'
                  : 'There’s nothing scheduled for this day.',
              action: TextButton(
                onPressed: () => context.push('/calendars'),
                child: Text(
                  calendars.isEmpty ? 'Choose calendars' : 'Manage calendars',
                ),
              ),
            )
          else
            for (final (i, entry) in entries.indexed)
              _TimelineRow(
                key: ValueKey((selected, entry.id)),
                entry: entry,
                state: state,
                index: i,
                last: i == entries.length - 1,
                highlight: next == entry,
              ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                state.syncing
                    ? PhosphorIconsRegular.arrowsClockwise
                    : PhosphorIconsRegular.cloudCheck,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  state.syncing
                      ? 'Refreshing…'
                      : state.lastSync == null
                      ? 'Pull down to refresh'
                      : 'Synced at ${DateFormat.jm().format(state.lastSync!.toLocal())}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

List<int> _enabledOffsets(WidgetRef ref, AgendaEntry entry, AppSnapshot state) {
  if (entry is CalendarEvent && (entry.allDay || entry.declined)) return [];

  return ref.read(servicesProvider).offsetsFor(entry, state).where((minutes) {
    final time = entry.start.subtract(Duration(minutes: minutes));
    return state.settings.allowsAlarmAt(time);
  }).toList();
}

String _countdown(DateTime start, DateTime now) {
  final minutes = (start.difference(now).inSeconds / 60).ceil();
  final days = dayDistance(now, start);

  if (days > 1) return DateFormat.MMMEd().format(start);
  if (days == 1) return 'Tomorrow';
  if (minutes < 1) return 'Starting now';
  if (minutes < 60) return 'In $minutes min';

  return 'In ${minutes ~/ 60}h${minutes % 60 == 0 ? '' : ' ${minutes % 60}m'}';
}

class _UpNext extends ConsumerWidget {
  const _UpNext({required this.entry, required this.state, required this.now});

  final AgendaEntry entry;
  final AppSnapshot state;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = entry.start.toLocal();
    final end = entry.end.toLocal();
    final offsets = _enabledOffsets(ref, entry, state);
    final time = DateFormat.jm();

    final endTime = DateUtils.isSameDay(start, end)
        ? time.format(end)
        : DateFormat.MMMd().add_jm().format(end);
    final countdown = _countdown(start, now);
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: PressFeedback(
        child: Material(
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned.fill(child: Harbour(time: start)),
              if (large)
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xb824235f)),
                ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => context.push('/event/${entry.id}'),
                  child: Padding(
                    padding: const EdgeInsets.all(21),
                    child: FractionallySizedBox(
                      widthFactor: large ? 1 : .65,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 7,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Up next',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Icon(
                                PhosphorIconsFill.circle,
                                color: AppColors.apricot,
                                size: 4,
                              ),
                              AnimatedSwitcher(
                                duration: Motion.duration(
                                  context,
                                  Motion.quick,
                                ),
                                child: Text(
                                  countdown,
                                  key: ValueKey(countdown),
                                  style: const TextStyle(
                                    color: AppColors.apricot,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            entry.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineMedium!
                                .copyWith(color: Colors.white),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${time.format(start)} – $endTime',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Icon(
                                offsets.isEmpty
                                    ? PhosphorIconsRegular.bellSlash
                                    : PhosphorIconsRegular.bellRinging,
                                color: Colors.white,
                                size: 17,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  formatOffsets(offsets),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineRow extends ConsumerWidget {
  const _TimelineRow({
    super.key,
    required this.entry,
    required this.state,
    required this.index,
    required this.last,
    required this.highlight,
  });

  final AgendaEntry entry;
  final AppSnapshot state;
  final int index;
  final bool last, highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final first = index == 0;
    final source = state.source(entry.sourceId)!;
    final color = Color(source.color);
    final start = entry.start.toLocal();

    final allDay = entry is CalendarEvent && (entry as CalendarEvent).allDay;
    final duration = entry.end.difference(entry.start).inMinutes;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final hasAlarm = _enabledOffsets(ref, entry, state).isNotEmpty;

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (large)
          Text(
            allDay ? 'All day' : DateFormat.jm().format(start),
            style: theme.textTheme.bodySmall,
          ),
        Text(entry.title, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          [
            if (entry is BusyBlock) 'Availability only' else source.name,
            if (!allDay && duration > 0)
              duration % 60 == 0 ? '${duration ~/ 60} hr' : '$duration min',
            if (entry is CalendarEvent && (entry as CalendarEvent).declined)
              'Declined',
          ].join('  ·  '),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );

    final row = InkWell(
      onTap: () => context.push('/event/${entry.id}'),
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Positioned(
            left: large ? 7 : 67,
            top: first ? 28 : 0,
            bottom: last ? null : 0,
            height: last ? (first ? 0 : 28) : null,
            width: 1.5,
            child: ColoredBox(color: theme.colorScheme.outlineVariant),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!large)
                  SizedBox(
                    width: 60,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          allDay ? 'All day' : DateFormat('h:mm').format(start),
                          style: theme.textTheme.titleMedium!.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!allDay)
                          Text(
                            DateFormat('a').format(start),
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.only(top: 4, right: 15),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    shape: BoxShape.circle,
                    border: highlight
                        ? Border.all(color: color, width: 1.5)
                        : null,
                  ),
                  child: Center(
                    child: Icon(
                      PhosphorIconsFill.circle,
                      color: color,
                      size: 10,
                    ),
                  ),
                ),
                Expanded(child: details),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(top: 9, right: 8),
                  child: Icon(
                    hasAlarm
                        ? PhosphorIconsRegular.bellRinging
                        : PhosphorIconsRegular.bellSlash,
                    semanticLabel: hasAlarm
                        ? 'Reminders enabled'
                        : 'No reminders',
                    size: 20,
                    color: hasAlarm
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (index >= 5 || Motion.reduced(context)) return row;

    return row
        .animate()
        .fadeIn(duration: Motion.standard)
        .moveX(begin: 8, duration: Motion.standard, curve: Motion.smooth);
  }
}

class _EventSearch extends StatefulWidget {
  const _EventSearch({required this.events});

  final List<AgendaEntry> events;

  @override
  State<_EventSearch> createState() => _EventSearchState();
}

class _EventSearchState extends State<_EventSearch> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.events
        .where(
          (e) =>
              e.title.toLowerCase().contains(query) ||
              (e is CalendarEvent &&
                  (e.location?.toLowerCase().contains(query) ?? false)),
        )
        .toList();

    return FractionallySizedBox(
      heightFactor: .9,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Event or location',
                prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass),
                suffixIcon: IconButton(
                  tooltip: 'Close search',
                  icon: const Icon(PhosphorIconsRegular.x),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              onChanged: (value) =>
                  setState(() => query = value.trim().toLowerCase()),
            ),
            Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('No matching events'))
                  : ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: matches.length,
                      itemBuilder: (_, index) {
                        final event = matches[index];
                        final allDay = event is CalendarEvent && event.allDay;
                        return ListTile(
                          title: Text(event.title),
                          subtitle: Text(
                            allDay
                                ? '${event.allDayDate} · All day'
                                : DateFormat.MMMEd().add_jm().format(
                                    event.start.toLocal(),
                                  ),
                          ),
                          onTap: () => Navigator.pop(context, event.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
