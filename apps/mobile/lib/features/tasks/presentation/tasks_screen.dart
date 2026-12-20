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

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(snapshotProvider).value;
    if (state == null) return const Center(child: CircularProgressIndicator());

    final lists = {
      for (final list in state.taskLists)
        if (list.selected) list.id: list.title,
    };
    final items = state.tasks
        .where((t) => lists.containsKey(t.listId))
        .toList();

    final open = items.where((t) => !t.completed).toList();
    final done = items.where((t) => t.completed).toList();
    final theme = Theme.of(context);

    Widget row(TaskItem task) =>
        _TaskRow(key: ValueKey(task.id), task: task, list: lists[task.listId]!);

    return RefreshIndicator(
      onRefresh: ref.read(servicesProvider).sync.run,
      child: ListView(
        key: const PageStorageKey('tasks'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context).tasksHeadline,
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              IconButton(
                tooltip: 'Choose task lists',
                onPressed: () => context.push('/calendars'),
                icon: const Icon(PhosphorIconsRegular.slidersHorizontal),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const AlarmPauseNotice(),
          if (items.isEmpty)
            EmptyState(
              icon: PhosphorIconsRegular.listChecks,
              title: 'No tasks here yet',
              message: lists.isEmpty
                  ? 'Choose a Google task list to see your tasks here.'
                  : 'Add a task in Google Tasks, then pull down to refresh.',
              action: TextButton(
                onPressed: () => context.push('/calendars'),
                child: const Text('Choose task lists'),
              ),
            )
          else ...[
            _Progress(completed: done.length, total: items.length),
            if (open.isNotEmpty) ...[
              const SectionHeading('To do'),
              for (final task in open) row(task),
            ],
            if (done.isNotEmpty) ...[
              const SectionHeading('Completed'),
              for (final task in done) row(task),
            ],
            const SizedBox(height: 20),
            Text(
              'Google Tasks shares due dates. Tap a bell to add an alarm on this phone.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.completed, required this.total});

  final int completed, total;

  @override
  Widget build(BuildContext context) {
    final remaining = total - completed;
    final theme = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: completed / total),
        duration: Motion.duration(context, Motion.delight),
        curve: Motion.smooth,
        builder: (_, value, _) => Stack(
          children: [
            Positioned.fill(child: Harbour(voyage: value)),
            Padding(
              padding: const EdgeInsets.all(21),
              child: FractionallySizedBox(
                widthFactor: .56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: Motion.duration(context, Motion.quick),
                      child: Text(
                        remaining == 0
                            ? 'All done'
                            : '$remaining ${remaining == 1 ? 'task' : 'tasks'} left',
                        key: ValueKey(remaining),
                        style: theme.textTheme.headlineMedium!.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$completed of $total completed',
                      style: theme.textTheme.titleSmall!.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    LinearProgressIndicator(
                      value: value,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(5),
                      backgroundColor: Colors.white30,
                      color: AppColors.apricot,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({super.key, required this.task, required this.list});

  final TaskItem task;
  final String list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final alarm = task.alarmAt?.toLocal();
    final hasAlarm = alarm != null && !task.completed;

    final check = Icon(
      PhosphorIconsFill.checkCircle,
      size: 27,
      color: theme.colorScheme.primary,
    );
    final label = task.pendingCompletion
        ? 'Waiting for Google sync'
        : hasAlarm
        ? DateFormat.MMMd().add_jm().format(alarm)
        : task.dueDate != null && !task.completed
        ? 'Due ${task.dueDate}'
        : list;

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push('/task/${task.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                if (task.completed)
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Motion.reduced(context) || !task.pendingCompletion
                        ? check
                        : check.animate().scaleXY(
                            begin: .7,
                            duration: Motion.standard,
                            curve: Curves.easeOutBack,
                          ),
                  )
                else
                  IconButton(
                    tooltip: 'Complete ${task.title}',
                    icon: const Icon(PhosphorIconsRegular.circle, size: 27),
                    onPressed: () => perform(
                      context,
                      () => ref.read(servicesProvider).completeTask(task),
                    ),
                  ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: theme.textTheme.titleMedium!.copyWith(
                          decoration: task.completed
                              ? TextDecoration.lineThrough
                              : null,
                          color: task.completed
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        style: theme.textTheme.bodySmall!.copyWith(
                          color: hasAlarm ? theme.colorScheme.primary : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!task.completed)
                  IconButton(
                    tooltip: hasAlarm
                        ? 'Change alarm for ${task.title}'
                        : 'Set alarm for ${task.title}',
                    icon: Icon(
                      hasAlarm
                          ? PhosphorIconsFill.bellRinging
                          : PhosphorIconsRegular.bell,
                      color: hasAlarm
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      size: 22,
                    ),
                    onPressed: () => perform(
                      context,
                      () =>
                          _pickAlarm(context, ref.read(servicesProvider), task),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Divider(indent: 54),
      ],
    );
  }
}

Future<void> _pickAlarm(
  BuildContext context,
  AppServices service,
  TaskItem task,
) async {
  final now = DateTime.now();
  final existing = task.alarmAt?.toLocal();
  final initial = existing != null && existing.isAfter(now)
      ? existing
      : now.add(const Duration(hours: 1));

  final chosen = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateUtils.dateOnly(now),
    lastDate: DateTime(now.year + 5),
  );
  if (chosen == null || !context.mounted) return;

  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null || !context.mounted) return;

  await service.setTaskAlarm(
    task,
    DateTime(chosen.year, chosen.month, chosen.day, time.hour, time.minute),
  );
}

class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(snapshotProvider).value;
    final task = state?.tasks.where((t) => t.id == id).firstOrNull;
    final theme = Theme.of(context);

    if (task == null || state == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Task unavailable',
          message: 'It may have been removed or its list turned off.',
        ),
      );
    }

    final list = state.taskLists.where((l) => l.id == task.listId).firstOrNull;
    final service = ref.read(servicesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Task details')),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Text(
            list?.title ?? 'Google Tasks',
            style: theme.textTheme.titleSmall!.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          Text(task.title, style: theme.textTheme.headlineLarge),
          if (task.notes?.isNotEmpty ?? false) ...[
            const SizedBox(height: 14),
            Text(task.notes!, style: theme.textTheme.bodyLarge),
          ],
          if (task.dueDate != null) ...[
            const SizedBox(height: 16),
            Text('Due ${task.dueDate} in Google Tasks'),
          ],
          const SectionHeading('Alarm'),
          const AlarmPauseNotice(),
          Card(
            child: ListTile(
              leading: Icon(
                task.completed
                    ? PhosphorIconsRegular.checkCircle
                    : PhosphorIconsRegular.bell,
              ),
              title: Text(
                task.completed
                    ? 'Completed'
                    : task.alarmAt == null
                    ? 'Set alarm'
                    : DateFormat.yMMMd().add_jm().format(
                        task.alarmAt!.toLocal(),
                      ),
              ),
              subtitle: Text(
                task.completed
                    ? 'Alarms stopped'
                    : task.alarmAt == null
                    ? 'Choose a date and time'
                    : 'Change alarm time',
              ),
              trailing: task.completed
                  ? null
                  : const Icon(PhosphorIconsRegular.caretRight, size: 18),
              onTap: task.completed
                  ? null
                  : () => perform(
                      context,
                      () => _pickAlarm(context, service, task),
                    ),
            ),
          ),
          if (task.alarmAt != null)
            TextButton(
              onPressed: () =>
                  perform(context, () => service.setTaskAlarm(task, null)),
              child: const Text('Remove alarm'),
            ),
          if (!task.completed) ...[
            const SizedBox(height: 14),
            const Text(
              'Your alarm stays at the same instant when you travel. It doesn’t change the due date in Google Tasks.',
            ),
            const SizedBox(height: 30),
            AsyncButton(
              label: 'Mark complete',
              icon: PhosphorIconsRegular.check,
              onPressed: () => service.completeTask(task),
            ),
          ],
          if (task.pendingCompletion)
            const Notice(
              'Completed on this phone. Google Tasks will update when you’re connected.',
            ),
        ],
      ),
    );
  }
}
