class NormalizedPhone {
  const NormalizedPhone({
    required this.raw,
    required this.e164,
    required this.digits,
    required this.isValid,
    this.errorCode,
  });

  final String raw;
  final String e164;
  final String digits;
  final bool isValid;
  final String? errorCode;

  @override
  String toString() =>
      'NormalizedPhone(e164: $e164, valid: $isValid, error: $errorCode)';
}
