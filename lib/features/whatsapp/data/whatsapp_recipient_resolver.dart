import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/phone_normalizer.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';

class WhatsAppPhone {
  const WhatsAppPhone({
    required this.e164,
    required this.label,
    this.isPrimary = false,
  });

  final String e164;
  final String label;
  final bool isPrimary;
}

class WhatsAppPhoneBook {
  WhatsAppPhoneBook(this.repository);

  static const String parentLabel = 'ولي الأمر';
  static const String studentLabel = 'الطالب';
  static const int fallbackConcurrency = 4;

  final AdminRepository repository;

  final Map<int, List<WhatsAppPhone>> _cache = {};
  String? _countryCode;

  Future<List<WhatsAppPhone>> numbersFor(int studentId) async {
    final cached = _cache[studentId];
    if (cached != null) return cached;
    final all = await numbersForStudents([studentId]);
    return all[studentId] ?? const [];
  }

  Future<Map<int, List<WhatsAppPhone>>> numbersForStudents(
    Iterable<int> ids,
  ) async {
    final unique = <int>{
      for (final id in ids)
        if (id > 0) id,
    }.toList();
    final result = <int, List<WhatsAppPhone>>{};
    if (unique.isEmpty) return result;

    final pending = <int>[];
    for (final id in unique) {
      final cached = _cache[id];
      if (cached != null) {
        result[id] = cached;
      } else {
        pending.add(id);
      }
    }
    if (pending.isEmpty) return result;

    final code = await _defaultCountryCode();
    final rows = await _batchPhones(pending);
    if (rows == null || rows.isEmpty) {
      await _forEachBounded(pending, fallbackConcurrency, (id) async {
        final phones = await _readProfilePhones(id, code);
        _cache[id] = phones;
        result[id] = phones;
      });
      return result;
    }

    final grouped = <int, List<AdminPhoneRow>>{};
    final wanted = pending.toSet();
    for (final row in rows) {
      if (wanted.contains(row.studentId)) {
        grouped.putIfAbsent(row.studentId, () => []).add(row);
      }
    }
    for (final id in pending) {
      final phones = _collect(grouped[id] ?? const [], code);
      _cache[id] = phones;
      result[id] = phones;
    }
    return result;
  }

  Future<List<AdminPhoneRow>?> _batchPhones(List<int> ids) async {
    try {
      return await repository.phonesForStudents(ids);
    } on ApiException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<WhatsAppPhone>> _readProfilePhones(
    int studentId,
    String countryCode,
  ) async {
    try {
      final profile = await repository.studentProfile(studentId);
      final rows = [
        for (final phone in profile.profile.phones)
          AdminPhoneRow(
            studentId: studentId,
            number: phone.phone,
            type: phone.type,
          ),
      ];
      return _collect(rows, countryCode);
    } catch (_) {
      return const [];
    }
  }

  List<WhatsAppPhone> _collect(
    Iterable<AdminPhoneRow> rows,
    String countryCode,
  ) {
    final parents = <AdminPhoneRow>[];
    final students = <AdminPhoneRow>[];
    for (final row in rows) {
      if (row.type == 'parent') {
        parents.add(row);
      } else if (row.type == 'student') {
        students.add(row);
      }
    }

    AdminPhoneRow? primary;
    for (final row in parents) {
      if (row.isPrimary) {
        primary = row;
        break;
      }
    }
    primary ??= parents.isEmpty ? null : parents.first;

    final ordered = [
      ?primary,
      ...parents.where((row) => !identical(row, primary)),
      ...students,
    ];

    final seen = <String>{};
    final numbers = <WhatsAppPhone>[];
    for (final row in ordered) {
      final normalized = PhoneNormalizer.normalize(
        row.number,
        defaultCountryCode: countryCode,
      );
      if (!normalized.isValid || !seen.add(normalized.e164)) continue;
      numbers.add(
        WhatsAppPhone(
          e164: normalized.e164,
          label: row.type == 'parent' ? parentLabel : studentLabel,
          isPrimary: identical(row, primary),
        ),
      );
    }
    return numbers;
  }

  Future<String> _defaultCountryCode() async {
    final cached = _countryCode;
    if (cached != null) return cached;
    final raw =
        (await WhatsAppStore.instance.loadSettings()).defaultCountryCode;
    final resolved = RegExp(r'^\+\d{1,4}$').hasMatch(raw.trim())
        ? raw.trim()
        : RegExp(r'^\d{1,4}$').hasMatch(raw.trim())
        ? '+${raw.trim()}'
        : '+963';
    _countryCode = resolved;
    return resolved;
  }
}

class WhatsAppRecipientResolver {
  WhatsAppRecipientResolver(this.repository, {WhatsAppPhoneBook? phoneBook})
    : phoneBook = phoneBook ?? WhatsAppPhoneBook(repository);

  final AdminRepository repository;
  final WhatsAppPhoneBook phoneBook;

  final Map<int, String> _names = {};
  bool? _allPhones;

  Future<WhatsAppRecipient?> forStudent(int studentId) async {
    final phones = await phoneBook.numbersFor(studentId);
    final primary = _primary(phones);
    if (primary == null) return null;
    await _ensureNames([studentId]);
    final name = _nameOf(studentId);
    return _recipient(
      studentIds: [studentId],
      name: name,
      phone: primary,
      childrenNames: [name],
    );
  }

  Future<List<WhatsAppRecipient>> forStudentAll(int studentId) async {
    final phones = await phoneBook.numbersFor(studentId);
    if (phones.isEmpty) return const [];
    await _ensureNames([studentId]);
    final name = _nameOf(studentId);
    return [
      for (final phone in phones)
        _recipient(
          studentIds: [studentId],
          name: name,
          phone: phone,
          childrenNames: [name],
        ),
    ];
  }

  Future<List<WhatsAppRecipient>> forStudents(Iterable<int> studentIds) async {
    final unique = <int>{
      for (final id in studentIds)
        if (id > 0) id,
    }.toList();
    if (unique.isEmpty) return const [];
    final allPhones = await _allPhonesDefault();
    final phones = await phoneBook.numbersForStudents(unique);
    await _ensureNames(unique);

    final groups = <String, _RecipientGroup>{};
    for (final id in unique) {
      final available = phones[id] ?? const <WhatsAppPhone>[];
      final picked = allPhones ? available : _primaryOnly(available);
      if (picked.isEmpty) continue;
      final name = _nameOf(id);
      for (final phone in picked) {
        groups
            .putIfAbsent(phone.e164, () => _RecipientGroup(phone))
            .add(id, name);
      }
    }
    return [
      for (final group in groups.values)
        _recipient(
          studentIds: group.studentIds,
          name: group.names.first,
          phone: group.phone,
          childrenNames: group.names,
        ),
    ];
  }

  static WhatsAppPhone? _primary(List<WhatsAppPhone> phones) {
    for (final phone in phones) {
      if (phone.isPrimary) return phone;
    }
    return phones.isEmpty ? null : phones.first;
  }

  static List<WhatsAppPhone> _primaryOnly(List<WhatsAppPhone> phones) {
    return [?_primary(phones)];
  }

  Future<bool> _allPhonesDefault() async {
    final cached = _allPhones;
    if (cached != null) return cached;
    final settings = await WhatsAppStore.instance.loadSettings();
    _allPhones = settings.allPhonesDefault;
    return settings.allPhonesDefault;
  }

  Future<void> _ensureNames(List<int> ids) async {
    final pending = [
      for (final id in ids)
        if (!_names.containsKey(id)) id,
    ];
    if (pending.isEmpty) return;
    try {
      final rows = await repository.studentsByIds(pending);
      final byId = {for (final row in rows) row.id: row.name.trim()};
      for (final id in pending) {
        final name = byId[id];
        if (name != null && name.isNotEmpty) _names[id] = name;
      }
      if (rows.isEmpty) await _fallbackNames(pending);
    } on ApiException catch (error) {
      if (_batchUnavailable(error)) {
        await _fallbackNames(pending);
      } else {
        _fallbackPlaceholder(pending);
      }
    } catch (_) {
      await _fallbackNames(pending);
    }
    _fallbackPlaceholder(pending);
  }

  Future<void> _fallbackNames(List<int> ids) async {
    await _forEachBounded(ids, WhatsAppPhoneBook.fallbackConcurrency, (
      id,
    ) async {
      var name = '';
      try {
        name = (await repository.studentProfile(id)).profile.name.trim();
      } catch (_) {
        name = '';
      }
      if (name.isNotEmpty) _names[id] = name;
    });
  }

  void _fallbackPlaceholder(List<int> ids) {
    for (final id in ids) {
      _names.putIfAbsent(id, () => 'طالب');
    }
  }

  String _nameOf(int studentId) => _names[studentId] ?? 'طالب';

  WhatsAppRecipient _recipient({
    required List<int> studentIds,
    required String name,
    required WhatsAppPhone phone,
    required List<String> childrenNames,
  }) {
    return WhatsAppRecipient(
      studentId: studentIds.first,
      studentIds: studentIds,
      name: name,
      phoneLabel: phone.label,
      phoneE164: phone.e164,
      childrenNames: childrenNames,
    );
  }
}

class _RecipientGroup {
  _RecipientGroup(this.phone);

  final WhatsAppPhone phone;
  final List<int> studentIds = [];
  final List<String> names = [];

  void add(int studentId, String name) {
    if (!studentIds.contains(studentId)) studentIds.add(studentId);
    if (!names.contains(name)) names.add(name);
  }
}

bool _batchUnavailable(ApiException error) {
  final status = error.statusCode;
  return status == 403 || status == 404 || status == 405;
}

Future<void> _forEachBounded<T>(
  List<T> items,
  int limit,
  Future<void> Function(T item) action,
) async {
  if (items.isEmpty) return;
  var next = 0;
  Future<void> worker() async {
    while (true) {
      final index = next;
      if (index >= items.length) return;
      next = index + 1;
      await action(items[index]);
    }
  }

  final workers = <Future<void>>[];
  for (var i = 0; i < limit && i < items.length; i++) {
    workers.add(worker());
  }
  await Future.wait(workers);
}
