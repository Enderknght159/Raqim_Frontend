import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';

void main() {
  WhatsAppQueueState build({
    int index = 0,
    List<String?> statuses = const [],
    int sent = 0,
    int skipped = 0,
    int failed = 0,
    int recipientCount = 3,
  }) {
    return WhatsAppQueueState(
      recipients: [
        for (var i = 0; i < recipientCount; i++)
          WhatsAppRecipient(
            studentId: i + 1,
            name: 'طالب $i',
            phoneE164: '+96394400000$i',
          ),
      ],
      index: index,
      statuses: statuses,
      sent: sent,
      skipped: skipped,
      failed: failed,
      updatedAt: DateTime(2026, 1, 1),
    );
  }

  group('WhatsAppQueueState statuses', () {
    test('counts sent, skipped, failed and opened separately', () {
      final state = build(
        statuses: const [
          WhatsAppQueueStatus.sent,
          WhatsAppQueueStatus.skipped,
          WhatsAppQueueStatus.failed,
        ],
      );

      expect(state.sentCount, 1);
      expect(state.skippedCount, 1);
      expect(state.failedCount, 1);
      expect(state.progress, closeTo(1, 0.0001));
    });

    test('opened and null do not count as completed', () {
      final state = build(
        index: 2,
        statuses: const [
          WhatsAppQueueStatus.sent,
          WhatsAppQueueStatus.opened,
          null,
        ],
      );

      expect(state.sentCount, 1);
      expect(state.skippedCount, 0);
      expect(state.failedCount, 0);
      expect(state.progress, closeTo(1 / 3, 0.0001));
      expect(state.current, isNotNull);
      expect(state.currentStatus, isNull);
      expect(state.isDone, isFalse);
    });

    test('progress is one for an empty queue and for a finished queue', () {
      expect(build(recipientCount: 0).progress, 1);
      expect(build(index: 3).progress, 0);
      expect(build(index: 3).isDone, isTrue);
      expect(build(index: 3).current, isNull);
    });

    test('falls back to legacy counters when statuses are absent', () {
      final state = build(sent: 2, skipped: 1, failed: 1);

      expect(state.statuses, isEmpty);
      expect(state.sent, 2);
      expect(state.skipped, 1);
      expect(state.failed, 1);
      expect(state.sentCount, 2);
      expect(state.skippedCount, 1);
      expect(state.failedCount, 1);
      expect(state.progress, 1);
    });
  });

  group('WhatsAppQueueState navigation', () {
    test('next marks the current recipient skipped and advances', () {
      final state = build(index: 0, statuses: const [null, null, null]);
      final next = state.copyWith(
        statuses: const [WhatsAppQueueStatus.skipped, null, null],
        index: state.index + 1,
      );

      expect(next.index, 1);
      expect(next.statuses.first, WhatsAppQueueStatus.skipped);
      expect(next.skippedCount, 1);
      expect(next.sentCount, 0);
      expect(next.currentStatus, isNull);
    });

    test('previous keeps statuses and allows skipped to become sent', () {
      final state = build(
        index: 1,
        statuses: const [WhatsAppQueueStatus.sent, null, null],
      );
      final previous = state.copyWith(index: 0);
      expect(previous.index, 0);
      expect(previous.statuses, state.statuses);
      expect(previous.currentStatus, WhatsAppQueueStatus.sent);

      final corrected = previous.copyWith(
        statuses: const [WhatsAppQueueStatus.sent, null, null],
      );
      final reopened = build(
        index: 1,
        statuses: const [WhatsAppQueueStatus.skipped, null, null],
      );
      final marked = reopened.copyWith(
        statuses: const [WhatsAppQueueStatus.sent, null, null],
      );

      expect(corrected.statuses.first, WhatsAppQueueStatus.sent);
      expect(marked.sentCount, 1);
      expect(marked.skippedCount, 0);
    });

    test('copyWith preserves recipients, log and timestamp', () {
      final state = build(statuses: const [WhatsAppQueueStatus.sent]);
      final next = state.copyWith(index: 1);

      expect(next.recipients, state.recipients);
      expect(next.log, state.log);
      expect(next.updatedAt, state.updatedAt);
      expect(next.statuses, state.statuses);
    });
  });

  group('WhatsAppQueueState JSON', () {
    test('round-trips statuses and counts', () {
      final state = build(
        index: 2,
        statuses: const [
          WhatsAppQueueStatus.sent,
          WhatsAppQueueStatus.opened,
          WhatsAppQueueStatus.skipped,
          WhatsAppQueueStatus.failed,
        ],
        recipientCount: 4,
      );

      final loaded = WhatsAppQueueState.fromJson(state.toJson());

      expect(loaded.statuses, state.statuses);
      expect(loaded.index, 2);
      expect(loaded.sentCount, 1);
      expect(loaded.skippedCount, 1);
      expect(loaded.failedCount, 1);
      expect(loaded.recipients, hasLength(4));
    });

    test('reads legacy JSON without statuses', () {
      final loaded = WhatsAppQueueState.fromJson({
        'recipients': [
          WhatsAppRecipient(
            studentId: 1,
            name: 'أحمد',
            phoneE164: '+963944000001',
          ).toJson(),
          {'studentId': 2, 'name': 'سارة', 'phoneE164': '+963944000002'},
        ],
        'index': 1,
        'sent': 1,
        'skipped': 0,
        'failed': 1,
        'updatedAt': '2026-01-01T10:00:00.000',
      });

      expect(loaded.statuses, isEmpty);
      expect(loaded.sentCount, 1);
      expect(loaded.failedCount, 1);
      expect(loaded.progress, closeTo(1, 0.0001));
      expect(loaded.currentStatus, isNull);
      expect(loaded.recipients.last.name, 'سارة');
    });

    test('sanitizes unknown statuses to null', () {
      final loaded = WhatsAppQueueState.fromJson({
        'recipients': [
          {'name': 'أحمد', 'phoneE164': '+963944000001'},
          {'name': 'سارة', 'phoneE164': '+963944000002'},
        ],
        'index': 0,
        'statuses': ['sent', 'bogus', 3],
        'updatedAt': '2026-01-01T10:00:00.000',
      });

      expect(loaded.statuses, [WhatsAppQueueStatus.sent, null, null]);
    });

    test('clamps an out-of-range index', () {
      expect(
        WhatsAppQueueState.fromJson({
          'recipients': [
            {'name': 'أحمد', 'phoneE164': '+963944000001'},
          ],
          'index': 9,
          'updatedAt': '2026-01-01T10:00:00.000',
        }).index,
        1,
      );
      expect(
        WhatsAppQueueState.fromJson({
          'recipients': [],
          'index': -4,
          'updatedAt': '2026-01-01T10:00:00.000',
        }).index,
        0,
      );
    });
  });

  group('WhatsAppRecipient compatibility', () {
    test('round-trips studentIds and phoneLabel', () {
      const recipient = WhatsAppRecipient(
        studentId: 1,
        studentIds: [1, 2],
        name: 'ولي الأمر',
        phoneLabel: 'ولي الأمر',
        phoneE164: '+963944000001',
        childrenNames: ['أحمد', 'سارة'],
      );

      final loaded = WhatsAppRecipient.fromJson(recipient.toJson());

      expect(loaded.studentId, 1);
      expect(loaded.studentIds, [1, 2]);
      expect(loaded.phoneLabel, 'ولي الأمر');
      final copied = loaded.copyWith(phoneLabel: 'الطالب');
      expect(copied.phoneLabel, 'الطالب');
      expect(copied.studentIds, [1, 2]);
      expect(copied.name, 'ولي الأمر');
    });

    test('derives studentIds from a legacy studentId', () {
      final loaded = WhatsAppRecipient.fromJson({
        'studentId': 4,
        'name': 'أحمد',
        'phoneE164': '+963944000001',
      });

      expect(loaded.studentIds, [4]);
      expect(loaded.phoneLabel, isNull);
    });
  });
}
