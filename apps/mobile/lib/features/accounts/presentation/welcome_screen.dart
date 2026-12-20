import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import '../../../core/application/app_services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/harbour.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your calendar, with alarms.',
          style: theme.textTheme.headlineLarge!.copyWith(fontSize: 39),
        ),
        const SizedBox(height: 14),
        Text(
          'Choose which Google Calendar events ring and how early. Set a time for your Google Tasks, too.',
          style: theme.textTheme.bodyLarge!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 30),
        AsyncButton(
          label: 'Continue with Google',
          icon: PhosphorIconsFill.googleLogo,
          onPressed: () async {
            await ref.read(servicesProvider).ready;
            await ref.read(servicesProvider).connect();

            // Authentication may have already replaced this screen.
            if (context.mounted) context.go('/calendars');
          },
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => ref.read(demoModeProvider.notifier).set(true),
          child: const Text('Explore the demo'),
        ),
        const SizedBox(height: 24),
        Text(
          'Your reminder settings stay on this phone.',
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        TextButton(
          onPressed: () => context.push('/about'),
          child: const Text('Privacy & how it works'),
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                SizedBox(
                  height:
                      MediaQuery.sizeOf(context).height.clamp(590, 940) * .41,
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: AnnotatedRegion<SystemUiOverlayStyle>(
                          value: SystemUiOverlayStyle.light,
                          child: Harbour(cover: true),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(26, 25, 0, 0),
                          child: Row(
                            children: [
                              const Icon(
                                PhosphorIconsFill.bellSimple,
                                color: AppColors.apricot,
                                size: 30,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  'nextbell',
                                  style: theme.textTheme.headlineMedium!
                                      .copyWith(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 32, 28, 18),
                  child: Motion.reduced(context)
                      ? actions
                      : actions
                            .animate()
                            .fadeIn(duration: Motion.reveal)
                            .moveY(
                              begin: 12,
                              duration: Motion.reveal,
                              curve: Motion.smooth,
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
