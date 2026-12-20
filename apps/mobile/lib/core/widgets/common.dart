import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 38, this.wordmark = true});
  final double size;
  final bool wordmark;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.indigo,
          borderRadius: BorderRadius.circular(size * .32),
        ),
        child: Transform.rotate(
          angle: -.13,
          child: Icon(
            PhosphorIconsFill.bellSimple,
            size: size * .65,
            color: Colors.white,
          ),
        ),
      ),
      if (wordmark) ...[
        const SizedBox(width: 10),
        Text(
          'nextbell',
          style: TextStyle(
            fontSize: size * .61,
            fontWeight: FontWeight.w800,
            letterSpacing: -.9,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    ],
  );
}

class PressFeedback extends StatefulWidget {
  const PressFeedback({super.key, required this.child, this.spring = false});
  final Widget child;
  final bool spring;
  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => down = true),
    onPointerCancel: (_) => setState(() => down = false),
    onPointerUp: (_) => setState(() => down = false),
    child: AnimatedScale(
      scale: down && !Motion.reduced(context) ? .97 : 1,
      duration: Motion.duration(context, Motion.quick),
      curve: widget.spring && !down ? Curves.easeOutBack : Curves.easeOutCubic,
      child: widget.child,
    ),
  );
}

class AsyncButton extends StatefulWidget {
  const AsyncButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
  });
  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final bool outlined;
  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> {
  bool busy = false;
  Future<void> _run() async {
    if (busy || widget.onPressed == null) return;
    setState(() => busy = true);
    await perform(context, widget.onPressed!);
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (widget.icon != null)
          Icon(widget.icon, size: 21),
        if (busy || widget.icon != null) const SizedBox(width: 10),
        Flexible(child: Text(widget.label)),
      ],
    );
    return PressFeedback(
      child: widget.outlined
          ? OutlinedButton(
              onPressed: busy || widget.onPressed == null ? null : _run,
              child: child,
            )
          : FilledButton(
              onPressed: busy || widget.onPressed == null ? null : _run,
              child: child,
            ),
    );
  }
}

Future<bool> perform(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) showMessage(context, success);
    return true;
  } catch (e) {
    if (context.mounted) {
      final message = switch (e) {
        StateError e => e.message,
        ArgumentError e => e.message.toString(),
        PlatformException e when e.code == 'cancelled' =>
          'Connection cancelled. You can try again any time.',
        PlatformException e when e.code == 'permission' =>
          'Allow alarms in your device settings first.',
        _ => 'That didn’t finish. Check Settings for details and try again.',
      };
      showMessage(context, message);
    }
    return false;
  }
}

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

class BellDelight extends StatelessWidget {
  const BellDelight({
    super.key,
    required this.trigger,
    this.size = 28,
    this.color,
  });

  final int trigger;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final bell = Icon(
      PhosphorIconsFill.bellRinging,
      size: size,
      color: color ?? Theme.of(context).colorScheme.primary,
    );

    if (trigger == 0 || Motion.reduced(context)) return bell;

    return bell
        .animate(key: ValueKey(trigger))
        .shake(
          duration: Motion.delight,
          curve: Curves.easeOutQuad,
          rotation: .18,
          hz: 4,
        );
  }
}

class AccountAvatar extends StatelessWidget {
  const AccountAvatar(this.name, {super.key, this.radius = 19});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      child: Text(
        name.characters.firstOrNull?.toUpperCase() ?? 'N',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: colors.onPrimaryContainer,
          fontSize: radius * .85,
        ),
      ),
    );
  }
}

/// Shared selection control for mutually exclusive, immediate settings.
class ChoiceStrip<T> extends StatelessWidget {
  const ChoiceStrip({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> items;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final index = items.keys.toList().indexOf(value);

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                duration: Motion.duration(context, Motion.standard),
                curve: Motion.smooth,
                alignment: AlignmentDirectional(
                  2 * index / (items.length - 1) - 1,
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / items.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.cardTheme.color,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x120f1244),
                          blurRadius: 5,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final option in items.entries)
                  Expanded(
                    child: Semantics(
                      selected: value == option.key,
                      inMutuallyExclusiveGroup: true,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onChanged == null
                            ? null
                            : () => onChanged!(option.key),
                        child: Container(
                          alignment: Alignment.center,
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: Text(
                            option.value,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelMedium!.copyWith(
                              color: onChanged == null
                                  ? theme.disabledColor
                                  : value == option.key
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 14),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice(
    this.message, {
    super.key,
    this.onTap,
    this.icon = PhosphorIconsRegular.info,
  });
  final String message;
  final VoidCallback? onTap;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (onTap != null)
              const Icon(PhosphorIconsRegular.caretRight, size: 18),
          ],
        ),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.action,
    this.icon = PhosphorIconsRegular.sunHorizon,
  });
  final String title, message;
  final Widget? action;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 42,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = 'Reset',
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: Motion.sheet(context),
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
