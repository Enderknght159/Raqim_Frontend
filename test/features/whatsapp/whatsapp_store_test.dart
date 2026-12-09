import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final store = WhatsAppStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.clearQueue();
    await store.clearLog();
    await store.saveSettings(WhatsAppSettings.defaults);
  });

  group('WhatsAppStore settings', () {
    test('returns defaults when nothing is stored', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await store.loadSettings();
      expect(settings.enabled, isTrue);
      expect(settings.defaultCountryCode, '+963');
      expect(settings.maxConsecutiveAbsences, 3);
      expect(settings.quietHoursEnabled, isFalse);
      expect(settings.primaryPhoneOnly, isFalse);
      expect(settings.allPhonesDefault, isTrue);
    });

    test('infers allPhonesDefault from legacy primaryPhoneOnly', () async {
      SharedPreferences.setMockInitialValues({
        WhatsAppStore.settingsKey: jsonEncode({'primaryPhoneOnly': true}),
      });
      final settings = await store.loadSettings();
      expect(settings.primaryPhoneOnly, isTrue);
      expect(settings.allPhonesDefault, isFalse);

      SharedPreferences.setMockInitialValues({
        WhatsAppStore.settingsKey: jsonEncode({'primaryPhoneOnly': false}),
      });
      final inferred = await store.loadSettings();
      expect(inferred.allPhonesDefault, isTrue);
    });

    test('saves and loads every field', () async {
      await store.saveSettings(
        const WhatsAppSettings(
          enabled: false,
          linksEnabled: false,
          defaultCountryCode: '+966',
          maxConsecutiveAbsences: 5,
          quietHoursEnabled: true,
          quietStart: '22:30',
          quietEnd: '05:15',
          primaryPhoneOnly: true,
          allPhonesDefault: false,
        ),
      );

      final loaded = await store.loadSettings();
      expect(loaded.enabled, isFalse);
      expect(loaded.linksEnabled, isFalse);
      expect(loaded.defaultCountryCode, '+966');
      expect(loaded.maxConsecutiveAbsences, 5);
      expect(loaded.quietHoursEnabled, isTrue);
      expect(loaded.quietStart, '22:30');
      expect(loaded.quietEnd, '05:15');
      expect(loaded.primaryPhoneOnly, isTrue);
      expect(loaded.allPhonesDefault, isFalse);
    });
  });

  group('WhatsAppStore queue', () {
    test('starts empty', () async {
      expect(await store.loadQueue(), isNull);
    });

    test('saves, reloads and clears the queue', () async {
      final state = WhatsAppQueueState(
        recipients: const [
          WhatsAppRecipient(
            studentId: 7,
            studentIds: [7, 8],
            name: 'أحمد',
            phoneLabel: 'ولي الأمر',
            phoneE164: '+963944123456',
            childrenNames: ['أحمد', 'سارة'],
            message: 'رسالة تجريبية',
          ),
          WhatsAppRecipient(
            studentId: 9,
            name: 'خالد',
            phoneE164: '+963955111222',
          ),
          WhatsAppRecipient(
            studentId: 10,
            name: 'ليلى',
            phoneE164: '+963999888777',
          ),
        ],
        index: 1,
        statuses: const ['sent', null, 'skipped'],
        log: [
          WhatsAppLogEntry(
            name: 'أحمد',
            phoneE164: '+963944123456',
            status: WhatsAppLogEntry.sent,
            at: DateTime(2026, 1, 2, 3, 4),
          ),
        ],
        updatedAt: DateTime(2026, 1, 2, 3, 5),
      );

      await store.saveQueue(state);
      final loaded = await store.loadQueue();

      expect(loaded, isNotNull);
      expect(loaded!.recipients, hasLength(3));
      expect(loaded.recipients.first.name, 'أحمد');
      expect(loaded.recipients.first.phoneE164, '+963944123456');
      expect(loaded.recipients.first.message, 'رسالة تجريبية');
      expect(loaded.recipients.first.studentIds, [7, 8]);
      expect(loaded.recipients.first.phoneLabel, 'ولي الأمر');
      expect(loaded.recipients.first.childrenNames, ['أحمد', 'سارة']);
      expect(loaded.index, 1);
      expect(loaded.statuses, ['sent', null, 'skipped']);
      expect(loaded.sentCount, 1);
      expect(loaded.skippedCount, 1);
      expect(loaded.failedCount, 0);
      expect(loaded.log, hasLength(1));

      await store.clearQueue();
      expect(await store.loadQueue(), isNull);
    });
  });

  group('WhatsAppStore log', () {
    test('appends newest first and clears', () async {
      await store.appendLog(
        WhatsAppLogEntry(
          name: 'سارة',
          phoneE164: '+963955111222',
          status: WhatsAppLogEntry.skipped,
          at: DateTime(2026, 2, 3, 9),
          reason: 'تخطي يدوي',
        ),
      );
      await store.appendLog(
        WhatsAppLogEntry(
          name: 'خالد',
          phoneE164: '+963999888777',
          status: WhatsAppLogEntry.sent,
          at: DateTime(2026, 2, 3, 10),
        ),
      );

      final log = await store.loadLog();
      expect(log, hasLength(2));
      expect(log.first.name, 'خالد');
      expect(log.last.name, 'سارة');
      expect(log.last.reason, 'تخطي يدوي');

      await store.clearLog();
      expect(await store.loadLog(), isEmpty);
    });

    test('caps the log at 200 entries', () async {
      for (var i = 0; i < WhatsAppStore.maxLogEntries + 5; i++) {
        await store.appendLog(
          WhatsAppLogEntry(
            name: 'مستلم $i',
            phoneE164: '+96390000000$i',
            status: WhatsAppLogEntry.sent,
            at: DateTime(2026, 1, 1).add(Duration(minutes: i)),
          ),
        );
      }

      final log = await store.loadLog();
      expect(log, hasLength(WhatsAppStore.maxLogEntries));
      expect(log.first.name, 'مستلم 204');
      expect(log.last.name, 'مستلم 5');
    });
  });
}
