import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../../core/application/app_services.dart';
import '../../../core/config/public_links.dart';
import '../../../core/widgets/common.dart';
import '../../../l10n/app_localizations.dart';
import '../../agenda/presentation/event_detail_screen.dart';
import '../../reminders/presentation/alarm_pause.dart';
import '../../reminders/presentation/offset_editor.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(snapshotProvider).value;
    if (state == null) return const Center(child: CircularProgressIndicator());

    final theme = Theme.of(context);
    final account = state.accounts.firstOrNull;
    final count = state.sources.length;
    final labels = AppLocalizations.of(context);
    const arrow = Icon(PhosphorIconsRegular.caretRight, size: 18);

    return ListView(
      key: const PageStorageKey('settings'),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      children: [
        Text(labels.settingsHeadline, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              if (account != null) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  leading: AccountAvatar(account.name, radius: 23),
                  title: Text(account.name, style: theme.textTheme.titleLarge),
                  subtitle: Text(account.email),
                  onTap: () => context.push('/calendars'),
                ),
                const Divider(indent: 18, endIndent: 18),
              ],
              ListTile(
                leading: const Icon(PhosphorIconsRegular.calendarDots),
                title: Text(labels.accountsAndCalendars),
                subtitle: Text(
                  [
                    if (state.accounts.length > 1)
                      '${state.accounts.length} accounts',
                    '$count ${count == 1 ? 'calendar' : 'calendars'}',
                  ].join(' · '),
                ),
                trailing: arrow,
                onTap: () => context.push('/calendars'),
              ),
              const Divider(indent: 56),
              ListTile(
                leading: const Icon(PhosphorIconsRegular.bellRinging),
                title: Text(labels.alarmsAndReminders),
                subtitle: Text(
                  ref.watch(alarmPauseLabelProvider) ??
                      formatOffsets(state.settings.minutes),
                ),
                trailing: arrow,
                onTap: () => context.push('/alarm-settings'),
              ),
            ],
          ),
        ),
        const SectionHeading('Appearance'),
        ChoiceStrip(
          value: state.settings.theme,
          items: const {'system': 'System', 'light': 'Light', 'dark': 'Dark'},
          onChanged: (theme) => perform(
            context,
            () => ref
                .read(servicesProvider)
                .saveSettings(state.settings.copyWith(theme: theme)),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Animations follow your device’s Reduce Motion setting.',
          style: theme.textTheme.bodySmall,
        ),
        const SectionHeading('About Nextbell'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(PhosphorIconsRegular.shieldCheck),
                title: const Text('Privacy & how it works'),
                trailing: arrow,
                onTap: () => context.push('/about'),
              ),
              const Divider(indent: 56),
              ListTile(
                leading: Icon(
                  state.demo
                      ? PhosphorIconsRegular.signOut
                      : PhosphorIconsRegular.compass,
                ),
                title: Text(state.demo ? 'Leave demo' : 'Explore the demo'),
                subtitle: const Text('Sample data, no real alarms'),
                trailing: arrow,
                onTap: () {
                  ref.read(demoModeProvider.notifier).set(!state.demo);
                  context.go('/today');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        const Center(child: BrandMark(size: 30)),
        const SizedBox(height: 8),
        Center(child: Text('Version 1.0.0', style: theme.textTheme.bodySmall)),
      ],
    );
  }
}

class AlarmSettingsScreen extends ConsumerStatefulWidget {
  const AlarmSettingsScreen({super.key});
  @override
  ConsumerState<AlarmSettingsScreen> createState() =>
      _AlarmSettingsScreenState();
}

class _AlarmSettingsScreenState extends ConsumerState<AlarmSettingsScreen> {
  int delight = 0;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(snapshotProvider).value;
    if (state == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final service = ref.read(servicesProvider);
    final pause = ref.watch(alarmPauseLabelProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).alarmsAndReminders),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Alarm controls',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              if (pause == null)
                BellDelight(trigger: delight, size: 30)
              else
                const Icon(PhosphorIconsRegular.bellSlash, size: 30),
            ],
          ),
          const SizedBox(height: 18),
          AlarmControls(
            settings: state.settings,
            onChanged: service.saveSettings,
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  title: const Text('Default reminders'),
                  subtitle: Text(formatOffsets(state.settings.minutes)),
                  trailing: const Icon(PhosphorIconsRegular.slidersHorizontal),
                  onTap: () async {
                    final result = await showOffsetEditor(
                      context,
                      title: 'Your default reminders',
                      current: state.settings.minutes,
                      inherited: const [10, 5],
                      allowInherit: false,
                    );
                    if (result != null && context.mounted) {
                      await perform(
                        context,
                        () => service.saveSettings(
                          state.settings.copyWith(minutes: result.minutes),
                        ),
                      );
                    }
                  },
                ),
                const Divider(indent: 20, endIndent: 20),
                ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  title: const Text('Snooze for'),
                  trailing: DropdownButton<int>(
                    value: state.settings.snoozeMinutes,
                    underline: const SizedBox(),
                    items: [
                      for (final m in [1, 3, 5, 10, 15])
                        DropdownMenuItem(value: m, child: Text('$m min')),
                    ],
                    onChanged: (m) {
                      if (m != null) {
                        perform(
                          context,
                          () => service.saveSettings(
                            state.settings.copyWith(snoozeMinutes: m),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'These times apply to future events unless you set reminders for a calendar, series or individual event.',
          ),
          const SectionHeading('Device permissions'),
          if (state.demo)
            const Notice(
              'Demo mode never schedules alarms. Leave the demo to test a real alarm.',
            )
          else ...[
            FutureBuilder(
              future: service.alarms.permissions(),
              builder: (context, snapshot) {
                final p = snapshot.data;
                return Card(
                  child: Column(
                    children: [
                      _PermissionRow(
                        'Alarms',
                        p?.alarms,
                        () => perform(
                          context,
                          () => service.host.openSettings('alarms'),
                        ),
                      ),
                      _PermissionRow(
                        'Notifications',
                        p?.notifications,
                        () => perform(
                          context,
                          () => service.host.openSettings('notifications'),
                        ),
                      ),
                      _PermissionRow(
                        'Lock-screen presentation',
                        p?.fullScreen,
                        () => perform(
                          context,
                          () => service.host.openSettings('fullscreen'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            AsyncButton(
              label: 'Allow alarms',
              icon: PhosphorIconsRegular.bellRinging,
              onPressed: () async {
                await service.alarms.requestPermissions();
                await service.alarms.reconcile();
                if (mounted) setState(() {});
              },
            ),
            const SizedBox(height: 10),
            AsyncButton(
              label: 'Test an alarm in 10 seconds',
              outlined: true,
              icon: PhosphorIconsRegular.play,
              onPressed: pause != null
                  ? null
                  : () async {
                      await service.alarms.testAlarm();
                      if (context.mounted) {
                        setState(() => delight++);
                        showMessage(
                          context,
                          'Your test alarm will ring in 10 seconds.',
                        );
                      }
                    },
            ),
          ],
          if (state.alarmError != null) ...[
            const SizedBox(height: 16),
            Notice(state.alarmError!),
          ],
          const SectionHeading('On this phone'),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(20),
              title: Text('${state.alarms.length} alarms scheduled'),
              subtitle: Text(
                pause ??
                    (state.alarms.isEmpty
                        ? 'Enabled future reminders will appear here.'
                        : 'Last scheduled alarm: ${DateFormat.MMMd().add_jm().format(state.alarms.last.fireAt.toLocal())}'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          AsyncButton(
            label: 'Check & repair schedules',
            outlined: true,
            icon: PhosphorIconsRegular.arrowsClockwise,
            onPressed: service.alarms.reconcile,
          ),
          const SizedBox(height: 20),
          const Notice(
            'Downloaded alarms can ring offline. Changes in Google arrive when Nextbell syncs; background refresh timing is controlled by your phone.',
          ),
          const SizedBox(height: 20),
          TextButton(
            onPressed: () async {
              if (await confirm(
                context,
                'Reset all reminder settings?',
                'Restore 10- and 5-minute defaults, a 5-minute snooze, and remove calendar, series, and occurrence overrides. Calendar selections and task alarm times stay as they are.',
              )) {
                if (context.mounted) {
                  await perform(context, service.resetAllReminders);
                }
              }
            },
            child: const Text('Reset reminder settings'),
          ),
          if (!state.settings.onboarded) ...[
            const SizedBox(height: 20),
            AsyncButton(
              label: 'Finish setup',
              onPressed: () async {
                await service.finishOnboarding();
                if (context.mounted) context.go('/today');
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow(this.title, this.allowed, this.open);
  final String title;
  final bool? allowed;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    onTap: open,
    trailing: Icon(
      allowed == true
          ? PhosphorIconsFill.checkCircle
          : PhosphorIconsRegular.arrowSquareOut,
      color: allowed == true
          ? const Color(0xff299e84)
          : Theme.of(context).colorScheme.outline,
      size: 22,
    ),
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy & how it works')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const BrandMark(),
        const SectionHeading('Google access'),
        const Text(
          'Nextbell connects directly to Google to read the calendars and task lists you select. Completing a task updates it in Google. Calendar content, sharing, and Google reminder settings are never edited.',
        ),
        const SectionHeading('On your phone'),
        const Text(
          'Downloaded event and task details, calendar selections, and reminder settings are stored locally. Google authorization is handled by native Google services; iPhone credentials are kept in Keychain. No Nextbell backend, advertising, or analytics is included. Alarm titles may appear on your lock screen.',
        ),
        const SectionHeading('You’re in control'),
        const Text(
          'Remove a connected account in Settings to delete its local data and cancel its alarms. You can revoke Google access separately in your Google account. Demo data is temporary and never schedules real alarms.',
        ),
        TextButton(
          onPressed: () => perform(
            context,
            () => openExternal('https://myaccount.google.com/permissions'),
          ),
          child: const Text('Manage Google access'),
        ),
        const SectionHeading('About reliability'),
        const Text(
          'Native alarms can fire with the app closed or offline, subject to phone settings. Last-minute Google changes may sync late while the app is closed. Open Nextbell regularly to refresh and check scheduling coverage. Android force-stop disables app work until you reopen it. AlarmKit controls the iPhone alarm experience.',
        ),
        const SizedBox(height: 24),
        const SectionHeading('Help & policies'),
        for (final link in nextbellWebsiteLinks.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(link.key),
            trailing: const Icon(PhosphorIconsRegular.arrowSquareOut),
            onTap: () => perform(context, () => openExternal(link.value)),
          ),
        TextButton(
          onPressed: () => showLicensePage(
            context: context,
            applicationName: 'Nextbell',
            applicationVersion: '1.0.0',
          ),
          child: const Text('Open-source licenses'),
        ),
      ],
    ),
  );
}
