/// The launcher icon a signed-in mosque account uses.
///
/// Every icon is compiled into the binary: switching only flips the enabled
/// Android `activity-alias` (icon **and** launcher label) or the iOS alternate
/// app icon. No icon is downloaded at runtime.
enum MosqueAppIcon {
  /// The neutral Raqim brand icon, used when no mosque is signed in or when the
  /// mosque has no dedicated icon yet.
  raqim(
    alias: 'default',
    iosIconName: null,
    arabicLabel: 'رقيم',
    asset: 'assets/mosque_icons/raqim.png',
  ),

  /// جامع سيدنا عمار بن ياسر (mosque code `aby`).
  aby(
    alias: 'aby',
    iosIconName: 'AppIcon-ABY',
    arabicLabel: 'جامع سيدنا عمار بن ياسر',
    asset: 'assets/mosque_icons/aby.png',
  ),

  /// جامع الرازي (mosque code `razi`).
  razi(
    alias: 'razi',
    iosIconName: 'AppIcon-RAZI',
    arabicLabel: 'جامع الرازي',
    asset: 'assets/mosque_icons/razi.png',
  );

  const MosqueAppIcon({
    required this.alias,
    required this.iosIconName,
    required this.arabicLabel,
    required this.asset,
  });

  /// Stable key shared with the Android channel (`default`/`aby`/`razi`).
  final String alias;

  /// Alternate icon set name on iOS, or `null` for the primary icon.
  final String? iosIconName;

  /// Mosque name used as the launcher label on Android. iOS cannot change the
  /// bundle display name per icon, so this is only applied there for the
  /// in-app surfaces.
  final String arabicLabel;

  /// Embedded master used by the in-app account switcher.
  final String asset;

  /// Resolves the icon for a mosque profile.
  ///
  /// The backend's mosque `code` is authoritative (`aby`, `razi`, ...). The
  /// name check only covers old cached profiles where the code is missing; an
  /// unknown mosque always falls back to the generic Raqim icon rather than
  /// borrowing another mosque's branding.
  static MosqueAppIcon forMosque({String? code, String? name}) {
    final normalizedCode = _normalizeCode(code);
    switch (normalizedCode) {
      case 'aby':
        return aby;
      case 'razi':
        return razi;
    }

    final normalizedName = (name ?? '').trim();
    if (normalizedName.contains('عمار')) return aby;
    if (normalizedName.contains('الرازي') || normalizedName.contains('رازي')) {
      return razi;
    }
    return raqim;
  }

  /// Maps the native icon key back to the enum. Accepts the Android alias, the
  /// iOS alternate icon name, and the legacy component spelling.
  static MosqueAppIcon fromAlias(String? alias) {
    final normalized = (alias ?? '')
        .trim()
        .toLowerCase()
        .replaceFirst('appicon-', '')
        .replaceAll('-', '');
    switch (normalized) {
      case 'aby':
        return aby;
      case 'razi':
        return razi;
      default:
        return raqim;
    }
  }

  static String _normalizeCode(String? code) {
    final normalized = (code ?? '').trim().toLowerCase();
    // Some proxies send the mosque code with its identity separator
    // (`aby-1`, `aby_1`); the icon key is the leading code.
    final separator = normalized.indexOf(RegExp(r'[-_ ]'));
    return separator <= 0 ? normalized : normalized.substring(0, separator);
  }
}
