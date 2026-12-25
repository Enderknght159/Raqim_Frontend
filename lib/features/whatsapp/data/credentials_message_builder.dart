import 'package:raqim/features/links/data/public_app_api.dart';
import 'package:raqim/features/whatsapp/data/credentials_api.dart';
import 'package:raqim/features/whatsapp/domain/message_template.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';

typedef PublicAppInfoFetcher = Future<PublicAppInfo> Function();

/// Builds the Arabic credentials message(s): one per guardian phone group,
/// including every child of that guardian.
abstract final class CredentialsMessageBuilder {
  static const String appLinkFallback = 'اطلب الرابط من إدارة المسجد';

  static const String changedPasswordPlaceholder =
      'غير متاحة — يجب إعادة التعيين';

  static const String noRecipientsNotice =
      'لا يوجد طلاب مؤهلون لإرسال بيانات الدخول';

  static const String changedBlockedNotice =
      'أعد تعيين كلمات المرور المغيّرة قبل الإرسال';

  static Future<String> resolveAppLink(PublicAppInfoFetcher? fetcher) async {
    try {
      final info = await (fetcher ?? _defaultFetchAppInfo)();
      final page = info.downloadPageUrl?.trim() ?? '';
      if (page.isNotEmpty) return page;
      final apk = info.apkUrl?.trim() ?? '';
      if (apk.isNotEmpty) return apk;
    } catch (_) {
      // Fall through to the Arabic fallback text.
    }
    return appLinkFallback;
  }

  static Future<PublicAppInfo> _defaultFetchAppInfo() =>
      PublicAppApiRepository().fetchAppInfo();

  /// Reason the whole preview cannot be sent yet, or null when sendable.
  static String? blockReason(CredentialsPreview preview) {
    if (!preview.hasRecipients) return noRecipientsNotice;
    if (preview.hasChangedPassword) return changedBlockedNotice;
    return null;
  }

  static String buildChildBlock(CredentialStudent student) {
    final name = student.name.trim();
    final username = student.username.trim();
    final password = student.visiblePassword;
    return MessageTemplate.render(
      MessageTemplate.credentialsChildBlock,
      MessageTemplateData(
        name: name.isEmpty ? '—' : name,
        username: username.isEmpty ? '—' : username,
        password: password ?? changedPasswordPlaceholder,
      ),
    );
  }

  static String buildGroupMessage(
    CredentialGroup group, {
    required String mosqueName,
    required String appLink,
  }) {
    final link = appLink.trim();
    final children = [
      for (final student in group.students) buildChildBlock(student),
    ].join('\n\n');
    final rendered = MessageTemplate.render(
      MessageTemplate.credentialsTemplate(mosqueName: mosqueName),
      MessageTemplateData(appLink: link.isEmpty ? appLinkFallback : link),
    );
    return rendered.replaceAll('{children}', children);
  }

  /// One recipient per guardian phone, carrying the full message in memory.
  /// Excluded students are never part of [preview.groups].
  static List<WhatsAppRecipient> buildRecipients({
    required CredentialsPreview preview,
    required String mosqueName,
    required String appLink,
  }) {
    return [
      for (final group in preview.groups)
        if (group.students.isNotEmpty)
          WhatsAppRecipient(
            studentId: group.students.first.studentId,
            studentIds: [for (final student in group.students) student.studentId],
            name: _groupName(group),
            phoneLabel: 'ولي الأمر',
            phoneE164: group.phoneE164,
            childrenNames: [
              for (final student in group.students)
                if (student.name.trim().isNotEmpty) student.name.trim(),
            ],
            message: buildGroupMessage(
              group,
              mosqueName: mosqueName,
              appLink: appLink,
            ),
            sensitive: true,
          ),
    ];
  }

  static String _groupName(CredentialGroup group) {
    for (final student in group.students) {
      final name = student.name.trim();
      if (name.isNotEmpty) return name;
    }
    return group.displayPhone;
  }
}
