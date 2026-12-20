import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/application/app_services.dart';
import '../../../core/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../reminders/presentation/alarm_pause.dart';
import '../../reminders/presentation/offset_editor.dart';

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(snapshotProvider).value;
    final entry = state?.entries.where((e) => e.id == id).firstOrNull;
    final source = entry == null ? null : state?.source(entry.sourceId);
    if (entry == null || state == null || source == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Event unavailable',
          message:
              'It may have been changed, removed, or its calendar turned off.',
        ),
      );
    }
    final event = entry is CalendarEvent ? entry : null;
    final service = ref.read(servicesProvider);
    Future<void> edit(String ruleId, {bool series = false}) async {
      final rule = state.overrides.where((r) => r.id == ruleId).firstOrNull;
      final seriesRule = state.overrides
          .where((r) => r.id == event?.seriesKey)
          .firstOrNull;
      final inherited =
          (!series ? seriesRule?.minutes : null) ??
          source.reminderMinutes ??
          state.settings.minutes;
      final result = await showOffsetEditor(
        context,
        title: series ? 'Entire series' : 'Event reminders',
        current: rule?.minutes,
        inherited: inherited,
      );
      if (result != null && context.mounted) {
        await perform(
          context,
          () => service.setOverride(ruleId, source.id, result.minutes),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Event details')),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsFill.circle,
                color: Color(source.color),
                size: 13,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '${source.name}  ·  ${source.accessLabel}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(entry.title, style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 22),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(PhosphorIconsRegular.clock),
                  title: Text(
                    event?.allDay == true
                        ? DateFormat.yMMMEd().format(
                            DateTime.parse(event!.allDayDate!),
                          )
                        : DateFormat.yMMMEd().format(entry.start.toLocal()),
                  ),
                  subtitle: Text(
                    event?.allDay == true ? 'All day' : _localTimeRange(entry),
                  ),
                ),
                if (event?.location?.isNotEmpty ?? false) ...[
                  const Divider(indent: 55),
                  ListTile(
                    leading: const Icon(PhosphorIconsRegular.mapPin),
                    title: Text(event!.location!),
                  ),
                ],
              ],
            ),
          ),
          if (event?.description?.isNotEmpty ?? false)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: SelectableText(
                event!.description!
                    .replaceAll(RegExp('<[^>]*>'), '')
                    .replaceAll('&nbsp;', ' ')
                    .replaceAll('&amp;', '&'),
              ),
            ),
          if (event?.joinUrl != null) ...[
            const SizedBox(height: 24),
            AsyncButton(
              label: 'Join meeting',
              icon: PhosphorIconsRegular.videoCamera,
              onPressed: () => openExternal(event!.joinUrl!),
            ),
          ],
          const SectionHeading('Reminders'),
          const AlarmPauseNotice(),
          if (entry is BusyBlock)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Notice(
                'This is a shared busy period, which may contain multiple meetings. It follows the calendar’s reminder defaults.',
              ),
            ),
          if (source.mode != SourceMode.alarm)
            Notice(
              'Alarms are paused for this calendar. Change its mode in Accounts & Calendars.',
              onTap: () => context.push('/calendars'),
            )
          else if (event?.allDay == true)
            const Notice(
              'All-day events appear in your agenda without automatic alarms.',
            )
          else if (event?.declined == true)
            const Notice(
              'You declined this invitation, so Nextbell won’t ring for it.',
            )
          else ...[
            _ReminderTimes(
              entry: entry,
              offsets: service.offsetsFor(entry, state),
              settings: state.settings,
            ),
            if (event != null) ...[
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        event.seriesId == null
                            ? 'This event'
                            : 'This occurrence',
                      ),
                      subtitle: Text(
                        state.overrides.any((r) => r.id == event.id)
                            ? 'Custom reminders'
                            : 'Using default reminders',
                      ),
                      trailing: const Icon(
                        PhosphorIconsRegular.slidersHorizontal,
                      ),
                      onTap: () => edit(event.id),
                    ),
                    if (event.seriesKey != null) ...[
                      const Divider(),
                      ListTile(
                        title: const Text('Entire series'),
                        subtitle: const Text(
                          'Change reminders for every occurrence',
                        ),
                        trailing: const Icon(PhosphorIconsRegular.repeat),
                        onTap: () => edit(event.seriesKey!, series: true),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => context.push('/calendars'),
            icon: const Icon(PhosphorIconsRegular.calendarDots),
            label: const Text('Calendar settings'),
          ),
          if (event?.webUrl != null)
            TextButton(
              onPressed: () =>
                  perform(context, () => openExternal(event!.webUrl!)),
              child: const Text('Open in Google Calendar'),
            ),
        ],
      ),
    );
  }
}

String _localTimeRange(AgendaEntry entry) {
  final start = entry.start.toLocal();
  final end = entry.end.toLocal();
  final endFormat = DateUtils.isSameDay(start, end)
      ? DateFormat.jm()
      : DateFormat.MMMd().add_jm();

  return '${DateFormat.jm().format(start)} – ${endFormat.format(end)} ${end.timeZoneName}';
}

/// These are the configured times, not a guarantee of OS delivery.
class _ReminderTimes extends StatelessWidget {
  const _ReminderTimes({
    required this.entry,
    required this.offsets,
    required this.settings,
  });

  final AgendaEntry entry;
  final List<int> offsets;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = entry.start.toLocal();

    if (offsets.isEmpty) return const Text('No reminders for this event.');

    return AnimatedSize(
      duration: Motion.duration(context, Motion.standard),
      alignment: Alignment.topLeft,
      curve: Motion.smooth,
      child: Column(
        children: [
          for (final minutes in offsets)
            Builder(
              builder: (_) {
                final at = start.subtract(Duration(minutes: minutes));
                final format = DateUtils.isSameDay(start, at)
                    ? DateFormat.jm()
                    : DateFormat.MMMd().add_jm();
                final enabled = settings.allowsAlarmAt(at);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      Icon(
                        enabled
                            ? PhosphorIconsRegular.bellRinging
                            : PhosphorIconsRegular.bellSlash,
                        size: 21,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          format.format(at),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          minutes == 0
                              ? 'At start'
                              : '${offsetLabel(minutes)} before',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

Future<void> openExternal(String value) async {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !const ['https', 'http'].contains(uri.scheme) ||
      uri.host.isEmpty) {
    throw StateError('This link cannot be opened safely.');
  }
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    throw StateError('No app could open this link.');
  }
}
