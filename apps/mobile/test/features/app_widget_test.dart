import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextbell/core/application/app_services.dart';
import 'package:nextbell/core/models.dart';
import 'package:nextbell/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Manrope');
    loader.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/Manrope.ttf').readAsBytesSync(),
        ),
      ),
    );
    await loader.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();

    for (final (style, file) in [
      ('Regular', 'Phosphor-Regular'),
      ('Fill', 'Phosphor-Fill'),
    ]) {
      final font = FontLoader('packages/phosphor_glyphs/Phosphor-$style');
      font.addFont(rootBundle.load('packages/phosphor_glyphs/fonts/$file.ttf'));
      await font.load();
    }
  });
  testWidgets('browsing dates and searching never exposes a hidden calendar', (
    tester,
  ) async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 10);

    CalendarEvent meeting(String id, String source) => CalendarEvent(
      id: id,
      title: id,
      location: 'Room 101',
      sourceId: source,
      start: tomorrow.toUtc(),
      end: tomorrow.toUtc().add(const Duration(hours: 1)),
      providerId: id,
      calendarId: source,
    );

    final state = AppSnapshot(
      demo: true,
      sources: const [
        CalendarSource(
          id: 'work',
          accountId: 'a',
          calendarId: 'c',
          name: 'Work',
          accessRole: 'owner',
          mode: SourceMode.alarm,
        ),
        CalendarSource(
          id: 'private',
          accountId: 'a',
          calendarId: 'p',
          name: 'Private',
          accessRole: 'owner',
        ),
      ],
      entries: [
        meeting('Studio visit', 'work'),
        meeting('Hidden meeting', 'private'),
      ],
    );

    await mountPreview(tester, snapshot: state);

    expect(find.text('Tomorrow'), findsOneWidget);
    await tester.tap(find.text('${tomorrow.day}'));
    await tester.pumpAndSettle();

    expect(find.text('Studio visit'), findsOneWidget);
    expect(find.text('Hidden meeting'), findsNothing);

    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('No events'), findsOneWidget);

    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();
    expect(find.text('Today’s schedule'), findsOneWidget);

    await tester.tap(find.text('${tomorrow.day}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    expect(find.text('Today’s schedule'), findsOneWidget);

    await tester.tap(find.byTooltip('Search events'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'room 101');
    await tester.pumpAndSettle();

    expect(find.text('Hidden meeting'), findsNothing);
    await tester.tap(find.text('Studio visit').last);
    await tester.pumpAndSettle();
    expect(find.text('Event details'), findsOneWidget);
    expect(find.text('Room 101'), findsOneWidget);
  });

  testWidgets(
    'reminder choices support start time, custom offsets and inherited times',
    (tester) async {
      final service = await mountPreview(tester, size: const Size(340, 740));

      await tester.tap(find.text('Design sync').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('This occurrence'));
      await tester.tap(find.text('This occurrence'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('At start'));
      await tester.enterText(find.byType(TextField), '35');
      await tester.tap(find.byTooltip('Add custom reminder'));
      await tester.pumpAndSettle();

      expect(find.text('35m'), findsOneWidget);
      await tester.ensureVisible(find.text('Save reminders'));
      await tester.tap(find.text('Save reminders'));
      await tester.pumpAndSettle();

      final state = await tester.runAsync(() => service.db.snapshot());
      expect(state!.overrides.single.minutes, [35, 10, 5, 0]);
    },
  );

  testWidgets('welcome offers Google sign-in and a demo', (tester) async {
    final key = GlobalKey();
    await mountPreview(tester, key: key, snapshot: const AppSnapshot());

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Explore the demo'), findsOneWidget);

    if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
      await capture(tester, key, 'welcome');
    }
  });

  testWidgets(
    'agenda, task and settings navigation renders; reminder sheet is usable',
    (tester) async {
      final key = GlobalKey();
      await mountPreview(tester, key: key, size: previewSize);

      expect(find.text('Today’s schedule'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
        await capture(tester, key, 'today');
        await tester.tap(find.text('Design sync').first);
        await tester.pumpAndSettle();
        await capture(tester, key, 'event');
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Tasks').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Choose task lists'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
        await capture(tester, key, 'tasks');
      }
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
        await capture(tester, key, 'settings');
      }
      await tester.tap(find.text('Alarms & reminders'));
      await tester.pumpAndSettle();
      if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
        await capture(tester, key, 'alarms');
      }
      await tester.tap(find.text('Default reminders'));
      await tester.pumpAndSettle();
      expect(find.text('Your default reminders'), findsOneWidget);
      await tester.tap(find.text('15m'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
        await capture(tester, key, 'reminders');
      }
    },
  );
  testWidgets('large text and reduced motion stay usable', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await mountPreview(tester, size: const Size(320, 720));

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Tasks').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('dark agenda and shared-source settings render', (tester) async {
    final key = GlobalKey();
    await mountPreview(tester, key: key, size: previewSize, dark: true);

    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
      await capture(tester, key, 'today-dark');
    }
    await tester.tap(find.byTooltip('Accounts & calendars'));
    await tester.pumpAndSettle();
    expect(find.text('Accounts & calendars'), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_PREVIEWS')) {
      await capture(tester, key, 'calendars-dark');
    }
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

const previewSize = bool.fromEnvironment('STORE_PREVIEWS')
    ? Size(432, 768)
    : Size(430, 932);

Future<AppServices> mountPreview(
  WidgetTester tester, {
  GlobalKey? key,
  AppSnapshot? snapshot,
  Size size = const Size(390, 844),
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final service = (await tester.runAsync(() async {
    final app = AppServices.create(demo: true);
    await app.ready;

    if (dark) {
      final initial = await app.db.snapshot();
      await app.saveSettings(initial.settings.copyWith(theme: 'dark'));
    }

    return app;
  }))!;
  addTearDown(() => tester.runAsync(service.dispose));

  final state = snapshot ?? await tester.runAsync(() => service.db.snapshot());
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(service),
          snapshotProvider.overrideWith((_) => Stream.value(state!)),
        ],
        child: const NextbellApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return service;
}

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(
      pixelRatio: const bool.fromEnvironment('STORE_PREVIEWS') ? 2.5 : 2,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory(
      const bool.fromEnvironment('STORE_PREVIEWS')
          ? 'build/store-screens'
          : 'build/previews',
    );
    await directory.create(recursive: true);
    await File('${directory.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
