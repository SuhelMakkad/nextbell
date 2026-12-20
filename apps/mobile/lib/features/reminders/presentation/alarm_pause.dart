import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../../core/application/app_services.dart';
import '../../../core/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';

// The timer only refreshes the label. Alarms after the cutoff are already
// scheduled with the OS, including when the app is closed.
final alarmPauseLabelProvider = Provider.autoDispose<String?>((ref) {
  final settings = ref.watch(snapshotProvider.select((s) => s.value?.settings));
  final now = DateTime.now();
  if (settings == null || settings.allowsAlarmAt(now)) return null;
  if (!settings.alarmsEnabled) return 'All alarms are off';

  final until = settings.alarmsPausedUntil!.toLocal();
  final timer = Timer(until.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);

  final format = DateUtils.isSameDay(now, until)
      ? DateFormat.jms()
      : DateFormat.MMMd().add_jms();
  return 'Alarms paused until ${format.format(until)}';
});

class AlarmPauseNotice extends ConsumerWidget {
  const AlarmPauseNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(alarmPauseLabelProvider);
    if (status == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Notice(
        status,
        icon: PhosphorIconsRegular.bellSlash,
        onTap: () => context.push('/alarm-settings'),
      ),
    );
  }
}

class AlarmControls extends ConsumerStatefulWidget {
  const AlarmControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final AppSettings settings;
  final Future<void> Function(AppSettings) onChanged;

  @override
  ConsumerState<AlarmControls> createState() => _AlarmControlsState();
}

class _AlarmControlsState extends ConsumerState<AlarmControls> {
  bool saving = false;

  Future<void> save(bool enabled, {Duration? pause}) async {
    if (saving) return;
    setState(() => saving = true);

    final updated = widget.settings.copyWith(
      alarmsEnabled: enabled,
      alarmsPausedUntil: pause == null
          ? null
          : DateTime.now().toUtc().add(pause),
    );

    await perform(context, () => widget.onChanged(updated));
    if (mounted) setState(() => saving = false);
  }

  Future<void> chooseDuration() async {
    final duration = await showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: Motion.sheet(context),
      builder: (_) => const _PauseSheet(),
    );

    if (duration != null && mounted) await save(true, pause: duration);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(alarmPauseLabelProvider);

    return Card(
      child: Column(
        children: [
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
            title: const Text('All alarms'),
            subtitle: Text(status ?? 'Calendar and task reminders'),
            value: status == null,
            onChanged: saving ? null : save,
          ),
          const Divider(indent: 20, endIndent: 20),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 4,
            ),
            leading: const Icon(PhosphorIconsRegular.timer),
            title: Text(
              status == null
                  ? 'Pause alarms'
                  : widget.settings.alarmsEnabled
                  ? 'Change pause timer'
                  : 'Set a resume timer',
            ),
            trailing: const Icon(PhosphorIconsRegular.caretRight, size: 18),
            onTap: saving ? null : chooseDuration,
          ),
        ],
      ),
    );
  }
}

class _PauseSheet extends StatefulWidget {
  const _PauseSheet();

  @override
  State<_PauseSheet> createState() => _PauseSheetState();
}

class _PauseSheetState extends State<_PauseSheet> {
  final input = TextEditingController(text: '30');

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = int.tryParse(input.text) ?? 0;
    final presets = {
      15: '15 min',
      30: '30 min',
      60: '1 hour',
      120: '2 hours',
      480: '8 hours',
    };

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Pause all alarms',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Reminders during the pause are skipped. Alarms resume automatically, even if you close Nextbell.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final preset in presets.entries)
                  ChoiceChip(
                    label: Text(preset.value),
                    selected: minutes == preset.key,
                    onSelected: (_) =>
                        setState(() => input.text = preset.key.toString()),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: input,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              decoration: const InputDecoration(
                labelText: 'Duration in minutes',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: minutes == 0
                  ? null
                  : () => Navigator.pop(context, Duration(minutes: minutes)),
              child: const Text('Start pause'),
            ),
          ],
        ),
      ),
    );
  }
}
