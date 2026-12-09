abstract final class WhatsAppStrings {
  static const String sendTitle = 'إرسال عبر واتساب';
  static const String generalChat = 'محادثة واتساب';
  static const String whatsappLabel = 'واتساب';

  static const String launchFailed = 'تعذر فتح واتساب على هذا الجهاز';
  static const String copyLink = 'نسخ الرابط';
  static const String linkCopied = 'تم نسخ الرابط';

  static String invalidPhone(String? errorCode) {
    final reason = switch (errorCode) {
      'empty' => 'لم يُدخَل رقم',
      'containsLetters' => 'الرقم يحتوي حروفًا',
      'noDigits' => 'الرقم لا يحتوي أرقامًا',
      'tooShort' => 'الرقم قصير جدًا',
      'tooLong' => 'الرقم طويل جدًا',
      _ => 'صيغة الرقم غير صحيحة',
    };
    return 'رقم واتساب غير صالح: $reason';
  }
}
