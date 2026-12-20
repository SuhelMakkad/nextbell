// Emulator/device prerequisites (for this app only): grant exact-alarm and
// notification access in system settings, or use the adb commands in VALIDATION.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nextbell/core/models.dart';
import 'package:nextbell_platform/nextbell_platform.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'two simultaneous alarms ring and stop independently without Flutter presentation',
    (tester) async {
      final host = NextbellHostApi();
      expect(
        (await host.permissions()).alarms,
        true,
        reason: 'Grant exact-alarm access on the test device first.',
      );

      final now = DateTime.now();
      final ids = [
        for (final index in [1, 2])
          stableId(['delivery-test', now.microsecondsSinceEpoch, index]),
      ];

      Future<List<NativeAlarm>> scheduled() async =>
          (await host.alarms()).where((a) => ids.contains(a.id)).toList();

      try {
        for (final id in ids) {
          await host.scheduleAlarm(
            NativeAlarm(
              id: id,
              entryId: 'test',
              title: 'Nextbell delivery test ${ids.indexOf(id) + 1}',
              subtitle: 'Temporary development alarm',
              fireAtMillis: now
                  .add(const Duration(seconds: 4))
                  .millisecondsSinceEpoch,
              snoozeMinutes: 5,
              sourceIds: [],
            ),
          );
        }

        expect(await scheduled(), hasLength(2));
        await Future<void>.delayed(const Duration(seconds: 7));

        final ringing = await scheduled();
        expect(ringing.where((alarm) => alarm.ringing), hasLength(2));

        await host.cancelAlarms([ids.first]);
        final remaining = (await scheduled()).single;
        expect(remaining.id, ids.last);
        expect(remaining.ringing, isTrue);
      } finally {
        await host.cancelAlarms(ids);
        final actions = await host.pendingActions();
        await host.acknowledgeActions(
          actions
              .where((a) => ids.contains(a.alarmId))
              .map((a) => a.id)
              .toList(),
        );
      }

      expect(await scheduled(), isEmpty);
    },
  );
}
