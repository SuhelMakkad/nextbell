import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../../core/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';

class OffsetChoice {
  const OffsetChoice(this.minutes);
  final List<int>? minutes;
}

Future<OffsetChoice?> showOffsetEditor(
  BuildContext context, {
  required String title,
  required List<int>? current,
  required List<int> inherited,
  bool allowInherit = true,
}) => showModalBottomSheet<OffsetChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  sheetAnimationStyle: Motion.sheet(context),
  builder: (_) => _OffsetEditor(
    title: title,
    current: current,
    inherited: inherited,
    allowInherit: allowInherit,
  ),
);

class _OffsetEditor extends StatefulWidget {
  const _OffsetEditor({
    required this.title,
    required this.current,
    required this.inherited,
    required this.allowInherit,
  });
  final String title;
  final List<int>? current;
  final List<int> inherited;
  final bool allowInherit;
  @override
  State<_OffsetEditor> createState() => _OffsetEditorState();
}

class _OffsetEditorState extends State<_OffsetEditor> {
  late bool inherit = widget.current == null && widget.allowInherit;
  late final Set<int> values = {...widget.current ?? widget.inherited};
  final input = TextEditingController();
  int unit = 1;
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void toggle(int minutes, bool selected) {
    setState(() {
      if (inherit) {
        values
          ..clear()
          ..addAll(widget.inherited);
      }

      inherit = false;
      selected ? values.add(minutes) : values.remove(minutes);
      error = null;
    });
  }

  void add() {
    final value = int.tryParse(input.text);
    if (value == null || value < 0 || value > 40320 ~/ unit) {
      setState(() => error = 'Choose a time from 0 minutes to 4 weeks.');
      return;
    }

    toggle(value * unit, true);
    input.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final selected = inherit ? widget.inherited.toSet() : values;
    final options = {0, 5, 10, 15, 30, 60, ...selected}.toList()..sort();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            const Text('Choose when each alarm should ring.'),
            if (widget.allowInherit)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Use defaults'),
                subtitle: Text(formatOffsets(widget.inherited)),
                value: inherit,
                onChanged: (v) => setState(() => inherit = v),
              ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, bounds) {
                final label = MediaQuery.textScalerOf(context).scale(14);
                final columns = (bounds.maxWidth / (label * 6.5)).floor().clamp(
                  1,
                  3,
                );
                final width = (bounds.maxWidth - (columns - 1) * 8) / columns;

                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final minutes in options)
                      SizedBox(
                        key: ValueKey(minutes),
                        width: width,
                        child: _OffsetButton(
                          minutes: minutes,
                          selected: selected.contains(minutes),
                          onTap: () =>
                              toggle(minutes, !selected.contains(minutes)),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            _customInput(context),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => setState(() {
                inherit = false;
                values.clear();
              }),
              icon: const Icon(PhosphorIconsRegular.bellSlash, size: 18),
              label: const Text('No reminders'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                    OffsetChoice(inherit ? null : normalizeOffsets(values)),
                  );
                },
                child: Text(
                  inherit
                      ? 'Use defaults'
                      : values.isEmpty
                      ? 'Turn reminders off'
                      : 'Save reminders',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _customInput(BuildContext context) {
    final field = TextField(
      controller: input,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      decoration: const InputDecoration(labelText: 'Custom'),
      onSubmitted: (_) => add(),
    );

    final units = DropdownButtonFormField<int>(
      initialValue: unit,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Unit'),
      items: const [
        DropdownMenuItem(value: 1, child: Text('Minutes')),
        DropdownMenuItem(value: 60, child: Text('Hours')),
        DropdownMenuItem(value: 1440, child: Text('Days')),
      ],
      onChanged: (v) => setState(() => unit = v!),
    );

    final button = IconButton.filled(
      onPressed: add,
      tooltip: 'Add custom reminder',
      icon: const Icon(PhosphorIconsRegular.plus),
    );

    return LayoutBuilder(
      builder: (context, bounds) {
        final compact =
            bounds.maxWidth <
            180 + MediaQuery.textScalerOf(context).scale(16) * 8;
        return Column(
          children: [
            if (compact) ...[field, const SizedBox(height: 12)],
            Row(
              children: [
                if (!compact) ...[
                  Expanded(child: field),
                  const SizedBox(width: 10),
                ],
                Expanded(child: units),
                const SizedBox(width: 8),
                button,
              ],
            ),
          ],
        );
      },
    );
  }
}

class _OffsetButton extends StatelessWidget {
  const _OffsetButton({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final check = Icon(
      PhosphorIconsRegular.check,
      size: 16,
      color: colors.onPrimary,
    );

    return Semantics(
      button: true,
      selected: selected,
      child: PressFeedback(
        spring: true,
        child: Material(
          animationDuration: Motion.duration(context, Motion.quick),
          color: selected ? colors.primary : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Motion.reduced(context)
                        ? check
                        : check.animate().scaleXY(
                            begin: .6,
                            duration: Motion.standard,
                            curve: Curves.easeOutBack,
                          ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      offsetLabel(minutes),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall!.copyWith(
                        color: selected ? colors.onPrimary : colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String offsetLabel(int value) => value == 0
    ? 'At start'
    : value % 1440 == 0
    ? '${value ~/ 1440}d'
    : value % 60 == 0
    ? '${value ~/ 60}h'
    : '${value}m';

String formatOffsets(List<int> values) {
  if (values.isEmpty) return 'No reminders';

  final before = values
      .where((value) => value > 0)
      .map(offsetLabel)
      .join(' · ');
  if (before.isEmpty) return 'At start';

  return '$before before${values.contains(0) ? ' + at start' : ''}';
}
