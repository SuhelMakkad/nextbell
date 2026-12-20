import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_glyphs/phosphor_glyphs.dart';

import 'core/application/app_services.dart';
import 'core/theme/app_theme.dart';
import 'features/accounts/presentation/welcome_screen.dart';
import 'features/agenda/presentation/today_screen.dart';
import 'features/agenda/presentation/event_detail_screen.dart';
import 'features/calendar_sources/presentation/calendars_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/tasks/presentation/tasks_screen.dart';
import 'features/sync/application/background_sync.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Manrope',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(const ProviderScope(child: NextbellApp()));
}

CustomTransitionPage<void> motionPage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  bool tab = false,
}) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: Motion.duration(context, Motion.standard),
  reverseTransitionDuration: Motion.duration(
    context,
    tab ? Motion.standard : Motion.quick,
  ),
  child: child,
  transitionsBuilder: (context, animation, secondary, child) {
    if (Motion.reduced(context)) return child;

    if (tab) {
      return FadeThroughTransition(
        animation: animation,
        secondaryAnimation: secondary,
        child: child,
      );
    }

    return SharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondary,
      transitionType: SharedAxisTransitionType.horizontal,
      child: child,
    );
  },
);

final routerProvider = Provider<GoRouter>((ref) {
  final rootNavigator = GlobalKey<NavigatorState>();
  final refresh = ValueNotifier(0);
  ref.listen(snapshotProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: '/today',
    refreshListenable: refresh,
    redirect: (context, route) {
      final state = ref.read(snapshotProvider).value;
      if (state == null) return null;
      if (state.accounts.isEmpty &&
          !state.settings.onboarded &&
          !state.demo &&
          !const ['/welcome', '/about'].contains(route.matchedLocation)) {
        return '/welcome';
      }
      if ((state.accounts.isNotEmpty ||
              state.settings.onboarded ||
              state.demo) &&
          route.matchedLocation == '/welcome') {
        return !state.settings.onboarded && !state.demo
            ? '/today/calendars'
            : '/today';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/welcome',
        pageBuilder: (context, state) =>
            motionPage(context, state, const WelcomeScreen()),
      ),
      ShellRoute(
        builder: (_, state, child) =>
            _Shell(path: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/today',
            pageBuilder: (context, state) =>
                motionPage(context, state, const TodayScreen(), tab: true),
            routes: [
              // The agenda stays beneath first-time calendar setup. Neither
              // system Back nor the toolbar can uncover the sign-in screen.
              GoRoute(
                path: 'calendars',
                parentNavigatorKey: rootNavigator,
                pageBuilder: (context, state) =>
                    motionPage(context, state, const CalendarsScreen()),
              ),
            ],
          ),
          GoRoute(
            path: '/tasks',
            pageBuilder: (context, state) =>
                motionPage(context, state, const TasksScreen(), tab: true),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                motionPage(context, state, const SettingsScreen(), tab: true),
          ),
        ],
      ),
      GoRoute(path: '/calendars', redirect: (_, _) => '/today/calendars'),
      GoRoute(
        path: '/alarm-settings',
        pageBuilder: (context, state) =>
            motionPage(context, state, const AlarmSettingsScreen()),
      ),
      GoRoute(
        path: '/about',
        pageBuilder: (context, state) =>
            motionPage(context, state, const AboutScreen()),
      ),
      GoRoute(
        path: '/event/:id',
        pageBuilder: (context, state) => motionPage(
          context,
          state,
          EventDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/task/:id',
        pageBuilder: (context, state) => motionPage(
          context,
          state,
          TaskDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class NextbellApp extends ConsumerStatefulWidget {
  const NextbellApp({super.key});
  @override
  ConsumerState<NextbellApp> createState() => _NextbellAppState();
}

class _NextbellAppState extends ConsumerState<NextbellApp>
    with WidgetsBindingObserver {
  Timer? timer;
  bool active = true;
  bool started = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (active) unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    final service = ref.read(servicesProvider);
    await service.ready;
    if (service.demo || !mounted) return;
    try {
      if ((await service.db.snapshot()).accounts.isNotEmpty) {
        try {
          await registerBackgroundSync();
          await service.db.health({'backgroundError': null});
        } catch (_) {
          await service.db.health({
            'backgroundError':
                'Background refresh is unavailable. Open Nextbell to refresh.',
          });
        }
        await service.sync.run();
      } else {
        await service.alarms.reconcile();
      }
    } catch (_) {
      /* Repositories persist actionable status; no private data is logged. */
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    if (active) {
      unawaited(refresh());
      setState(() {});
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(snapshotProvider).value;
    if (snapshot != null && !started) {
      started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(refresh()));
    }
    final theme = switch (snapshot?.settings.theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp.router(
      title: 'Nextbell',
      debugShowCheckedModeBanner: false,
      theme: nextbellTheme(Brightness.light),
      darkTheme: nextbellTheme(Brightness.dark),
      themeMode: theme,
      themeAnimationDuration:
          WidgetsBinding
              .instance
              .platformDispatcher
              .accessibilityFeatures
              .disableAnimations
          ? Duration.zero
          : Motion.standard,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.path, required this.child});
  final String path;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final index = path.startsWith('/tasks')
        ? 1
        : path.startsWith('/settings')
        ? 2
        : 0;
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: child,
            ),
          ),
        ),
      ),
      bottomNavigationBar: _TabBar(index: index),
    );
  }
}

class _TabBar extends ConsumerWidget {
  const _TabBar({required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labels = AppLocalizations.of(context);

    final demo = ref.watch(
      snapshotProvider.select((s) => s.value?.demo == true),
    );
    final destinations = [
      (
        labels.today,
        '/today',
        PhosphorIconsRegular.calendarDots,
        PhosphorIconsFill.calendarDots,
      ),
      (
        labels.tasks,
        '/tasks',
        PhosphorIconsRegular.checkSquare,
        PhosphorIconsFill.checkSquare,
      ),
      (
        labels.settings,
        '/settings',
        PhosphorIconsRegular.gearSix,
        PhosphorIconsFill.gearSix,
      ),
    ];

    return Material(
      color: theme.cardTheme.color,
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (demo)
                  Material(
                    color: colors.surfaceContainerLow,
                    child: InkWell(
                      onTap: () {
                        ref.read(demoModeProvider.notifier).set(false);
                        context.go('/today');
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.bellSlash,
                              size: 17,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Demo mode · No real alarms',
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                            Text(
                              'Exit',
                              style: theme.textTheme.labelMedium!.copyWith(
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  const Divider(),
                AnimatedAlign(
                  duration: Motion.duration(context, Motion.standard),
                  alignment: AlignmentDirectional(index - 1.0, 0),
                  curve: Motion.smooth,
                  child: FractionallySizedBox(
                    widthFactor: 1 / 3,
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 3,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final (i, tab) in destinations.indexed)
                      Expanded(
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          child: InkWell(
                            onTap: () {
                              if (index == 0 && i == index) {
                                ref.invalidate(agendaSelectionProvider);
                              } else if (index != i) {
                                context.go(tab.$2);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Column(
                                children: [
                                  AnimatedSwitcher(
                                    duration: Motion.duration(
                                      context,
                                      Motion.standard,
                                    ),
                                    transitionBuilder: (child, animation) =>
                                        ScaleTransition(
                                          scale: Tween(begin: .8, end: 1.0)
                                              .chain(
                                                CurveTween(
                                                  curve: Motion.smooth,
                                                ),
                                              )
                                              .animate(animation),
                                          child: FadeTransition(
                                            opacity: animation,
                                            child: child,
                                          ),
                                        ),
                                    child: Icon(
                                      i == index ? tab.$4 : tab.$3,
                                      key: ValueKey(i == index),
                                      color: i == index
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                      size: 25,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    tab.$1,
                                    style: theme.textTheme.labelSmall!.copyWith(
                                      color: i == index
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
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
        ),
      ),
    );
  }
}
