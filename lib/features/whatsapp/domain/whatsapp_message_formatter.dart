import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';

abstract final class WhatsAppMessageFormatter {
  static const _core = 0;
  static const _points = 1;
  static const _quran = 2;
  static const _matn = 3;
  static const _streak = 4;
  static const _breakdown = 5;
  static const _extra = 6;
  static const _link = 7;
  static const _footer = 8;

  static String format(
    WhatsAppGroupMessageData group, {
    required WhatsAppMessageScope scope,
    required WhatsAppMessageOptions options,
  }) {
    final maxLength = options.maxLength;
    if (maxLength <= 0) return '';

    final full = _compose(group, options, _footer);
    if (full.length <= maxLength) return full;

    final budget = maxLength - 1;
    var level = _footer;
    var message = full;
    while (message.length > budget && level > _core) {
      level--;
      message = _compose(group, options, level);
    }

    if (message.length <= budget) {
      return message.endsWith('…') ? message : '$message…';
    }
    return _truncate(message, maxLength);
  }

  static String _compose(
    WhatsAppGroupMessageData group,
    WhatsAppMessageOptions options,
    int level,
  ) {
    final lines = <String>[];

    if (options.header) {
      final title = group.courseName.trim();
      final date = group.dateLabel.trim();
      final heading = [
        if (title.isNotEmpty) title,
        if (date.isNotEmpty) date,
      ].join(' | ');
      if (heading.isNotEmpty) lines.add('📋 $heading');
    }

    for (final student in group.students) {
      final name = student.name.trim();
      final head = name.isEmpty ? '👤' : '👤 $name';
      final segments = _segments(student, options, level);
      lines.add([head, ...segments].join(' | '));
    }

    if (options.link && level >= _link) {
      final url = _linkUrl(group);
      if (url != null) lines.add('🔗 التفاصيل: $url');
    }

    if (options.footer && level >= _footer) {
      lines.add('— رقيم');
    }

    return lines.where((line) => line.trim().isNotEmpty).join('\n');
  }

  static List<String> _segments(
    WhatsAppStudentMessageData student,
    WhatsAppMessageOptions options,
    int level,
  ) {
    final segments = <String>[];

    if (options.attendance) {
      final status = _attendance(student);
      if (status != null) segments.add(status);
    }

    if (options.absenceStreak &&
        level >= _streak &&
        (student.consecutiveAbsences ?? 0) > 0) {
      segments.add(
        '🔁 غياب متتالٍ ${_occurrences(student.consecutiveAbsences!)}',
      );
    }

    if (options.attendance) {
      final percent = _attendancePercent(student);
      if (percent != null) segments.add(percent);
    }

    if (options.quran && level >= _quran) {
      final pages = student.pagesHeard;
      if (pages != null && pages > 0) {
        segments.add('📖 سمّع ${_heardPages(pages)}');
      }
      for (final line in student.quranLines) {
        final text = line.trim();
        if (text.isNotEmpty) segments.add('📖 $text');
      }
    }

    if (options.matn && level >= _matn) {
      for (final line in student.matnLines) {
        final text = _matnText(line);
        if (text.isNotEmpty) segments.add('📚 متن $text');
      }
    }

    if (options.points && level >= _points) {
      final total = _pointsTotal(student);
      if (total != null) segments.add('⭐ رصيد النقاط $total');
    }

    if (options.pointsBreakdown && level >= _breakdown) {
      final breakdown = student.pointsBreakdown;
      if (breakdown != null) segments.add(_breakdownText(breakdown));
    }

    if (level >= _extra) {
      if (options.exams) {
        for (final line in student.examLines) {
          final text = line.trim();
          if (text.isNotEmpty) segments.add('📝 $text');
        }
      }
      if (options.certificates) {
        for (final line in student.certificateLines) {
          final text = line.trim();
          if (text.isNotEmpty) segments.add('🏅 $text');
        }
      }
      if (options.transactions) {
        for (final line in student.transactionLines) {
          final text = line.trim();
          if (text.isNotEmpty) segments.add('💳 $text');
        }
      }
    }

    return segments;
  }

  static String? _attendance(WhatsAppStudentMessageData student) {
    final status = student.attendanceStatus?.trim();
    if (status == null || status.isEmpty) return null;
    final time = student.attendanceTime?.trim();
    final suffix = time == null || time.isEmpty ? '' : ' $time';

    return switch (status.toLowerCase()) {
      'حاضر' || 'حضور' || 'present' || 'attended' => '✅ حضر$suffix',
      'غائب' || 'غياب' || 'absent' || 'missed' => '❌ تم تسجيل غياب',
      'متأخر' || 'تأخر' || 'late' || 'delayed' => '⏰ حضر متأخرًا$suffix',
      _ => null,
    };
  }

  static String? _attendancePercent(WhatsAppStudentMessageData student) {
    final percent = student.attendancePercent;
    if (percent == null) return null;
    final present = student.presentCount;
    final total = student.totalSessions;
    final counts = present != null && total != null
        ? ' ($present من $total)'
        : '';
    return '📅 الحضور ${_number(percent)}%$counts';
  }

  static String _breakdownText(WhatsAppPointsBreakdown breakdown) {
    return '📊 الحضور ${breakdown.attendance} · التسميع ${breakdown.memorization} · '
        'المتون ${breakdown.matn} · الاختبارات ${breakdown.exams} · '
        'الشهادات ${breakdown.certificates}';
  }

  /// Arabic counted noun for a repeated absence (`مرة واحدة`, `مرتين`,
  /// `3 مرات`, `11 مرة`).
  static String _occurrences(int count) {
    if (count == 1) return 'مرة واحدة';
    if (count == 2) return 'مرتين';
    if (count <= 10) return '$count مرات';
    return '$count مرة';
  }

  /// Arabic counted noun for heard pages (`صفحة واحدة`, `صفحتين`,
  /// `3 صفحات`, `11 صفحة`).
  static String _heardPages(int count) {
    if (count == 1) return 'صفحة واحدة';
    if (count == 2) return 'صفحتين';
    if (count <= 10) return '$count صفحات';
    return '$count صفحة';
  }

  /// The formatter already prints the `متن` label, so a line that carries it
  /// from the backend must not repeat it.
  static String _matnText(String value) {
    var text = value.trim();
    while (true) {
      final next = text.replaceFirst(RegExp(r'^(?:متن\s*[:：]\s*|متن\s+)'), '');
      if (next == text) break;
      text = next.trim();
    }
    return text;
  }

  static int? _pointsTotal(WhatsAppStudentMessageData student) {
    if (student.pointsTotal != null) return student.pointsTotal;
    final total = student.pointsBreakdown?.total;
    return total == null || total == 0 ? null : total;
  }

  static String? _linkUrl(WhatsAppGroupMessageData group) {
    final groupLink = group.linkUrl?.trim();
    if (groupLink != null && groupLink.isNotEmpty) return groupLink;
    for (final student in group.students) {
      final link = student.linkUrl?.trim();
      if (link != null && link.isNotEmpty) return link;
    }
    return null;
  }

  static String _number(num value) {
    final text = value.toString();
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  static String _truncate(String value, int maxLength) {
    if (maxLength <= 0) return '';
    if (value.length <= maxLength) return value;
    if (maxLength == 1) return '…';

    var end = maxLength - 1;
    if (end > 0 && _isHighSurrogate(value.codeUnitAt(end - 1))) {
      end -= 1;
    }
    final head = value.substring(0, end).replaceFirst(RegExp(r'[\s|·]+$'), '');
    return '$head…';
  }

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;
}
