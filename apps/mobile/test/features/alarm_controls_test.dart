import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextbell/core/application/app_services.dart';
import 'package:nextbell/core/models.dart';
import 'package:nextbell/features/reminders/presentation/alarm_pause.dart';

void main() {
  testWidgets(
    'the switch, custom timer and early resume preserve reminder preferences',
    (tester) async {
      const initial = AppSettings(minutes: [3, 1]);
      final snapshots = StreamController<AppSnapshot>();
      snapshots.add(const AppSnapshot(settings: initial));

      var saved = initial;
      Future<void> save(AppSettings settings) async {
        saved = settings;
        snapshots.add(AppSnapshot(settings: settings));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [snapshotProvider.overrideWith((_) => snapshots.stream)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (_, ref, _) {
                  final data = ref.watch(snapshotProvider).value;
                  if (data == null) return const SizedBox();
                  return AlarmControls(
                    settings: data.settings,
                    onChanged: save,
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.tap(find.text('All alarms'));
      await tester.pumpAndSettle();
      expect(saved.alarmsEnabled, isFalse);
      expect(find.text('All alarms are off'), findsOneWidget);

      await tester.tap(find.text('Set a resume timer'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      await tester.enterText(find.byType(TextField), '17');
      await tester.pump();
      final now = DateTime.now();

      await tester.tap(find.text('Start pause'));
      await tester.pumpAndSettle();

      expect(saved.alarmsPausedUntil!.difference(now).inMinutes, 17);
      expect(find.textContaining('Alarms paused until'), findsOneWidget);

      await tester.tap(find.text('All alarms'));
      await tester.pumpAndSettle();

      expect(saved.alarmsPausedUntil, isNull);
      expect(saved.minutes, initial.minutes);
      expect(saved.allowsAlarmAt(now), isTrue);

      await tester.pumpWidget(const SizedBox());
      unawaited(snapshots.close());
      await tester.pump();
    },
  );
}
