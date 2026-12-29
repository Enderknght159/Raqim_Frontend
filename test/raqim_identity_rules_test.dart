import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_colors.dart';

/// Durable source-scanning guards for the Raqim identity rules agreed in
/// `docs/COVER_SYSTEM.md` §0 (round 8) + §4 and `docs/CONTRAST.md`.
///
/// These tests are fast and deterministic: they read UTF-8 sources as text,
/// skip full-line `//` comments (so documentation can still discuss banned
/// APIs) and never pump a widget. Failures list `file:line: source`.
Directory _findRepoRoot() {
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/pubspec.yaml').existsSync() &&
        Directory('${dir.path}/lib').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) return Directory.current;
    dir = parent;
  }
}

final Directory _root = _findRepoRoot();

String _absPath(String relPath) =>
    '${_root.path}/${relPath.replaceAll('/', Platform.pathSeparator)}';

String _rel(File file) {
  final rootPath = _root.path.replaceAll('\\', '/');
  final filePath = file.path.replaceAll('\\', '/');
  if (filePath.startsWith('$rootPath/')) {
    return filePath.substring(rootPath.length + 1);
  }
  return filePath;
}

List<File> _libFiles() {
  final dir = Directory(_absPath('lib'));
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => _rel(a).compareTo(_rel(b)));
}

String _stripCommentLines(String source) {
  final lines = source.split(RegExp(r'\r?\n'));
  return lines
      .map((line) => line.trimLeft().startsWith('//') ? '' : line)
      .join('\n');
}

class _SourceFile {
  _SourceFile(this.path, String source) : code = _stripCommentLines(source);

  final String path;
  final String code;
}

final List<_SourceFile> _sources = [
  for (final f in _libFiles()) _SourceFile(_rel(f), f.readAsStringSync()),
];

final Map<String, _SourceFile> _sourcesByPath = {
  for (final s in _sources) s.path: s,
};

_SourceFile _sourceOf(String path) {
  final source = _sourcesByPath[path];
  expect(source, isNotNull, reason: 'Expected source file $path to exist');
  return source!;
}

List<String> _findAll(RegExp pattern, {Set<String> allow = const {}}) {
  final offenders = <String>[];
  for (final src in _sources) {
    if (allow.contains(src.path)) continue;
    final lines = src.code.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i])) {
        offenders.add('${src.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
  }
  return offenders;
}

void _expectNone(String rule, List<String> offenders, {String? hint}) {
  final preview = offenders.take(25).join('\n');
  final more = offenders.length > 25
      ? '\n... and ${offenders.length - 25} more'
      : '';
  expect(
    offenders,
    isEmpty,
    reason: '$rule violated (${offenders.length}):\n$preview$more'
        '${hint == null ? '' : '\n$hint'}',
  );
}

void _expectMatch(_SourceFile src, RegExp pattern, String description) {
  expect(
    pattern.hasMatch(src.code),
    isTrue,
    reason: '${src.path}: expected $description '
        '(pattern: ${pattern.pattern})',
  );
}

void main() {
  group('shadows, gradients, blur and backdrop', () {
    test('inline BoxShadow( only in raqim_shadows.dart', () {
      _expectNone(
        'Inline BoxShadow(',
        _findAll(
          RegExp(r'BoxShadow\('),
          allow: const {'lib/core/theme/raqim_shadows.dart'},
        ),
        hint: 'Use RaqimShadows.<token> tokens only.',
      );
    });

    test('no gradients, blurred ImageFilter or BackdropFilter in lib/', () {
      _expectNone(
        'Gradient / blur / BackdropFilter',
        _findAll(
          RegExp(
            r'LinearGradient|RadialGradient|SweepGradient'
            r'|ImageFilter\.blur|BackdropFilter',
          ),
        ),
        hint: 'Glow, gradients and backdrop blur are banned by §0-7 / §4.',
      );
    });
  });

  group('raw colour allowlists', () {
    const paletteAllowlist = <String>{
      // Theme token files.
      'lib/core/theme/app_colors.dart',
      'lib/core/theme/app_theme.dart',
      'lib/core/theme/raqim_shadows.dart',
      'lib/core/theme/raqim_contrast.dart',
      'lib/core/theme/raqim_radii.dart',
      'lib/core/theme/raqim_type.dart',
      // Kiosk pre-blended solid tokens.
      'lib/features/admin/presentation/screens/kiosk_palette.dart',
      // Cover system files (prototype rgba circles / white cover text).
      'lib/core/widgets/raqim_backdrop.dart',
      'lib/core/widgets/raqim_cover.dart',
      'lib/core/widgets/raqim_cover_scaffold.dart',
      'lib/core/widgets/raqim_cover_character.dart',
      'lib/shared/mode_switcher.dart',
      'lib/shared/splash_screen.dart',
      // Barcode PDF generator (PDF-only colours).
      'lib/features/barcodes/data/barcode_pdf_builder.dart',
    };

    test('raw Color(0x only in the §0-12 allowlist', () {
      _expectNone(
        'Raw Color(0x outside allowlist',
        _findAll(
          RegExp(r'Color\(\s*0x'),
          allow: paletteAllowlist,
        ),
        hint: 'Use AppColors.* / RaqimSurface.* / KioskPalette.* instead.',
      );
    });

    test('raw Colors.* outside allowlist only Colors.transparent', () {
      final offenders = <String>[];
      final pattern = RegExp(r'(?<![A-Za-z0-9_])Colors\.([A-Za-z0-9_]+)');
      for (final src in _sources) {
        if (paletteAllowlist.contains(src.path)) continue;
        final lines = src.code.split('\n');
        for (var i = 0; i < lines.length; i++) {
          final matches = pattern.allMatches(lines[i]);
          for (final match in matches) {
            if (match.group(0) == 'Colors.transparent') continue;
            offenders.add('${src.path}:${i + 1}: ${lines[i].trim()}');
            break;
          }
        }
      }
      _expectNone(
        'Raw Colors.* outside allowlist',
        offenders,
        hint: 'White content belongs to RaqimSurface.*.on; only '
            'Colors.transparent is neutral and allowed.',
      );
    });

    const alphaAllowlist = <String>{
      'lib/core/widgets/adaptive_sheet.dart',
      'lib/core/widgets/metric_charts.dart',
      'lib/core/widgets/raqim_backdrop.dart',
      'lib/core/widgets/raqim_confetti.dart',
      'lib/core/widgets/raqim_cover.dart',
      'lib/core/widgets/raqim_cover_scaffold.dart',
      'lib/core/widgets/sparkline.dart',
      'lib/shared/splash_screen.dart',
    };

    test('alpha withValues/withOpacity only in the §0-12 allowlist', () {
      _expectNone(
        'withValues(alpha:)/withOpacity( outside allowlist',
        _findAll(
          RegExp(r'withValues\(\s*alpha:|withOpacity\('),
          allow: alphaAllowlist,
        ),
        hint: 'Features/theme use solid tokens (AppColors/KioskPalette).',
      );
    });
  });

  group('radii and shapes', () {
    test('legacy RaqimRadii.xs..hero banned outside raqim_radii.dart', () {
      _expectNone(
        'Legacy RaqimRadii.xs..hero',
        _findAll(
          RegExp(r'RaqimRadii\.(xs|sm|md|lg|xl|xxl|hero)\b'),
          allow: const {'lib/core/theme/raqim_radii.dart'},
        ),
        hint: 'Surfaces use the identity scale r1..r8; aliases stay compat-only.',
      );
    });

    const numericSquircleAllowlist = <String>{
      'lib/core/theme/app_theme.dart',
      'lib/core/widgets/raqim_backdrop.dart',
      'lib/core/widgets/raqim_cover.dart',
      'lib/core/widgets/raqim_cover_scaffold.dart',
      'lib/core/widgets/raqim_cover_character.dart',
      'lib/shared/splash_screen.dart',
    };

    test('numeric-literal RaqimRadii.squircle/squircleTop outside allowlist', () {
      _expectNone(
        'Numeric-literal squircle radius',
        _findAll(
          RegExp(r'RaqimRadii\.(squircle|squircleTop)\(\s*[0-9]'),
          allow: numericSquircleAllowlist,
        ),
        hint: 'Use named RaqimRadii.r1..r8 (or RaqimRadii.pill where exempt).',
      );
    });

    test('plain RoundedRectangleBorder banned outside app_theme.dart', () {
      _expectNone(
        'RoundedRectangleBorder(',
        _findAll(
          RegExp(r'(?<![A-Za-z0-9_])RoundedRectangleBorder\('),
          allow: const {'lib/core/theme/app_theme.dart'},
        ),
        hint: 'Use RaqimRadii.squircle / squircleTop.',
      );
    });

    const borderRadiusAllowlist = <String>{
      // Theme + radii helper.
      'lib/core/theme/app_theme.dart',
      'lib/core/theme/raqim_radii.dart',
      // Documented input-field exceptions (OutlineInputBorder).
      'lib/core/widgets/ghost_text_field.dart',
      'lib/core/widgets/sheet_search_field.dart',
      'lib/core/widgets/search_picker_field.dart',
      'lib/core/widgets/number_stepper.dart',
      // Pill / bar-cap / grip exceptions (§0-12).
      'lib/core/widgets/adaptive_sheet.dart',
      'lib/core/widgets/metric_charts.dart',
      'lib/core/widgets/progress_bar.dart',
      'lib/core/widgets/raqim_fab.dart',
      'lib/core/widgets/raqim_scan_line.dart',
      'lib/core/widgets/raqim_cover_scaffold.dart',
      'lib/core/widgets/raqim_character.dart',
      'lib/features/admin/presentation/screens/admin_sync_kiosk_screen.dart',
    };

    test('BorderRadius.circular only in documented input/pill/cap files', () {
      _expectNone(
        'BorderRadius.circular( outside allowlist',
        _findAll(
          RegExp(r'BorderRadius\.circular\('),
          allow: borderRadiusAllowlist,
        ),
        hint: 'Use RaqimRadii.squircle(rN) for surface shapes.',
      );
    });
  });

  group('typography and dialogs', () {
    test('raw TextStyle( only in raqim_type.dart and barcode PDF builder', () {
      _expectNone(
        'Raw TextStyle(',
        _findAll(
          RegExp(r'(?<![A-Za-z0-9_])TextStyle\('),
          allow: const {
            'lib/core/theme/raqim_type.dart',
            'lib/features/barcodes/data/barcode_pdf_builder.dart',
          },
        ),
        hint: 'Use Theme.of(context).textTheme.*.copyWith / RaqimType.',
      );
    });

    test('raw fontSize: only barcode PDF (legacy PointsValue calls exempt)', () {
      final pointsValueCall = RegExp(r'PointsValue\s*\([^()]*\)', dotAll: true);
      final offenders = <String>[];
      for (final src in _sources) {
        if (src.path == 'lib/features/barcodes/data/barcode_pdf_builder.dart' ||
            src.path == 'lib/core/theme/raqim_type.dart') {
          continue;
        }
        final withoutPointsValue = src.code.replaceAllMapped(
          pointsValueCall,
          (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
        );
        final lines = withoutPointsValue.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('fontSize:')) {
            offenders.add('${src.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
      _expectNone(
        'Raw fontSize:',
        offenders,
        hint: 'Use RaqimType tokens; only PointsValue(fontSize: 12) legacy '
            'calls and the PDF builder are exempt.',
      );
    });

    test('raw showDialog( banned in lib (use showRaqimDialog)', () {
      _expectNone(
        'Raw showDialog(',
        _findAll(RegExp(r'(?<![A-Za-z0-9_])showDialog\(')),
        hint: 'Use showRaqimDialog/showRaqimSheet from adaptive_sheet.dart.',
      );
    });
  });

  group('shared widget and screen contracts', () {
    test('AdaptiveSheet uses r7 dialog, squircleTop(r8) sheet, grip 999', () {
      final sheet = _sourceOf('lib/core/widgets/adaptive_sheet.dart');
      final expected = <String, RegExp>{
        'dialog squircle(RaqimRadii.r7)':
            RegExp(r'RaqimRadii\.squircle\(\s*RaqimRadii\.r7\b'),
        'sheet squircleTop(RaqimRadii.r8)':
            RegExp(r'RaqimRadii\.squircleTop\(\s*RaqimRadii\.r8\b'),
        'sheet surface RaqimShadows.sheet': RegExp(r'RaqimShadows\.sheet\b'),
        'grip BorderRadius.circular(999)': RegExp(r'BorderRadius\.circular\(\s*999\s*\)'),
      };
      final missing = [
        for (final entry in expected.entries)
          if (!entry.value.hasMatch(sheet.code)) entry.key,
      ];
      expect(
        missing,
        isEmpty,
        reason: '${sheet.path} missing contract items: ${missing.join(', ')}',
      );
      final circularCount =
          RegExp(r'BorderRadius\.circular\(').allMatches(sheet.code).length;
      expect(
        circularCount,
        1,
        reason: '${sheet.path} must only keep the documented grip '
            'BorderRadius.circular(999); found $circularCount occurrences.',
      );
    });

    test('RaqimCoverScaffold uses RaqimShadows.sheet and RaqimRadii.r7', () {
      final scaffold = _sourceOf('lib/core/widgets/raqim_cover_scaffold.dart');
      final expected = <String, RegExp>{
        'sheet shadow RaqimShadows.sheet': RegExp(r'RaqimShadows\.sheet\b'),
        'sheet radius RaqimRadii.r7': RegExp(r'_sheetRadius\s*=\s*RaqimRadii\.r7\b'),
        'squircle usage': RegExp(r'RaqimRadii\.squircle'),
      };
      final missing = [
        for (final entry in expected.entries)
          if (!entry.value.hasMatch(scaffold.code)) entry.key,
      ];
      expect(
        missing,
        isEmpty,
        reason: '${scaffold.path} missing contract items: ${missing.join(', ')}',
      );
    });

    test('RaqimFab stays flat (no shadow/elevation) and token-only', () {
      final fab = _sourceOf('lib/core/widgets/raqim_fab.dart');
      final offenders = <String>[];
      final banned = <String, RegExp>{
        'inline BoxShadow(': RegExp(r'BoxShadow\('),
        'RaqimShadows': RegExp(r'RaqimShadows'),
        'raw Colors.*': RegExp(r'(?<![A-Za-z0-9_])Colors\.(?!transparent\b)'),
        'raw Color(0x': RegExp(r'Color\(\s*0x'),
      };
      final lines = fab.code.split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final entry in banned.entries) {
          if (entry.value.hasMatch(lines[i])) {
            offenders.add('${fab.path}:${i + 1}: [${entry.key}] ${lines[i].trim()}');
          }
        }
        final elevation =
            RegExp(r'elevation\s*:\s*([0-9]+(?:\.[0-9]+)?)').firstMatch(lines[i]);
        if (elevation != null && double.parse(elevation.group(1)!) > 0) {
          offenders.add('${fab.path}:${i + 1}: elevation > 0: ${lines[i].trim()}');
        }
      }
      _expectNone('RaqimFab flat rule', offenders);
      _expectMatch(
        fab,
        RegExp(r'RoundedSuperellipseBorder\('),
        'squircle RoundedSuperellipseBorder shape',
      );
    });

    test('hand-rolled top-level cards carry RaqimShadows.card', () {
      const cardFiles = <String>[
        'lib/features/admin/presentation/screens/admin_system_screen.dart',
        'lib/features/admin/presentation/screens/admin_change_requests_screen.dart',
        'lib/features/whatsapp/presentation/screens/whatsapp_queue_screen.dart',
        'lib/features/student/presentation/screens/quran_screen.dart',
        'lib/features/admin/presentation/screens/admin_sync_kiosk_screen.dart',
        'lib/features/auth/presentation/screens/login_screen.dart',
      ];
      final card = RegExp(r'RaqimShadows\.card\b');
      final missing = [
        for (final path in cardFiles)
          if (!card.hasMatch(_sourceOf(path).code)) path,
      ];
      expect(
        missing,
        isEmpty,
        reason: 'These top-level cards lost RaqimShadows.card:\n'
            '${missing.join('\n')}',
      );
    });

    test(
      'sort_sheet uses squircle(RaqimRadii.r2) and no plain '
      'RoundedRectangleBorder',
      () {
        final sheet =
            _sourceOf('lib/features/admin/presentation/widgets/sort_sheet.dart');
        _expectMatch(
          sheet,
          RegExp(r'RaqimRadii\.squircle\(\s*RaqimRadii\.r2\b'),
          'RaqimRadii.squircle(RaqimRadii.r2)',
        );
        final offenders = <String>[];
        final pattern = RegExp(r'RoundedRectangleBorder\(');
        final lines = sheet.code.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (pattern.hasMatch(lines[i])) {
            offenders.add('${sheet.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
        _expectNone('sort_sheet plain RoundedRectangleBorder', offenders);
      },
    );

    test('shared primitives carry no raw white or Color(0x literals', () {
      const files = <String>[
        'lib/core/widgets/app_chip.dart',
        'lib/core/widgets/status_badge.dart',
        'lib/core/widgets/app_button.dart',
        'lib/core/widgets/raqim_fab.dart',
        'lib/core/widgets/rating_bar.dart',
      ];
      final rawColors = RegExp(r'(?<![A-Za-z0-9_])Colors\.(?!transparent\b)');
      final rawHex = RegExp(r'Color\(\s*0x');
      final offenders = <String>[];
      for (final path in files) {
        final src = _sourceOf(path);
        final lines = src.code.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (rawColors.hasMatch(lines[i]) || rawHex.hasMatch(lines[i])) {
            offenders.add('${src.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
      _expectNone('Raw white / raw hex in shared primitives', offenders);
    });

    test('AppColors exposes all round-8 semantic tokens', () {
      const tokens = <String>[
        'scrimSheet',
        'scrimDialog',
        'dangerOutlineBorder',
        'dangerSurface',
        'starGold',
        'greenLight',
        'neutralFill',
        'softBlue',
        'accentViolet',
        'controlOff',
        'growTrack',
        'brandFlash',
        'scrimSoft',
        'sessionSurface',
        'sessionOutline',
      ];
      final source = _sourceOf('lib/core/theme/app_colors.dart').code;
      final missing = [
        for (final token in tokens)
          if (!RegExp('static\\s+const\\s+Color\\s+$token\\b').hasMatch(source))
            token,
      ];
      expect(
        missing,
        isEmpty,
        reason: 'AppColors is missing tokens: ${missing.join(', ')}',
      );
      // Compile-time existence check: removing a token breaks compilation.
      const values = <Color>[
        AppColors.scrimSheet,
        AppColors.scrimDialog,
        AppColors.dangerOutlineBorder,
        AppColors.dangerSurface,
        AppColors.starGold,
        AppColors.greenLight,
        AppColors.neutralFill,
        AppColors.softBlue,
        AppColors.accentViolet,
        AppColors.controlOff,
        AppColors.growTrack,
        AppColors.brandFlash,
        AppColors.scrimSoft,
        AppColors.sessionSurface,
        AppColors.sessionOutline,
      ];
      expect(values, hasLength(tokens.length));
    });
  });

  group('roles and wording', () {
    const feminineSupervisor = '\u0627\u0644\u0645\u0634\u0631\u0641\u0629';

    test('quoted feminine supervisor label appears nowhere in lib/', () {
      final quoted = RegExp("['\"]$feminineSupervisor['\"]");
      final offenders = <String>[];
      for (final src in _sources) {
        final lines = src.code.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (quoted.hasMatch(lines[i])) {
            offenders.add('${src.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
      _expectNone(
        'Feminine label literal',
        offenders,
        hint: 'AppMode labels are masculine (student / supervisor / teacher)',
      );
    });

    test('ModeSwitcher is mounted on all 13 root screens', () {
      const rootScreens = <String>[
        'lib/features/admin/presentation/screens/admin_courses_screen.dart',
        'lib/features/admin/presentation/screens/admin_students_screen.dart',
        'lib/features/admin/presentation/screens/admin_content_screen.dart',
        'lib/features/admin/presentation/screens/admin_system_screen.dart',
        'lib/features/admin/presentation/screens/admin_account_screen.dart',
        'lib/features/teacher/presentation/screens/teacher_today_screen.dart',
        'lib/features/teacher/presentation/screens/teacher_students_screen.dart',
        'lib/features/teacher/presentation/screens/teacher_account_screen.dart',
        'lib/features/student/presentation/screens/achievement_screen.dart',
        'lib/features/student/presentation/screens/my_courses_screen.dart',
        'lib/features/student/presentation/screens/my_teams_screen.dart',
        'lib/features/student/presentation/screens/profile_screen.dart',
        'lib/features/student/presentation/screens/quran_screen.dart',
      ];
      final call = RegExp(r'(?<![A-Za-z0-9_])ModeSwitcher\s*\(');
      final missing = [
        for (final path in rootScreens)
          if (!call.hasMatch(_sourceOf(path).code)) path,
      ];
      expect(
        missing,
        isEmpty,
        reason: 'Root screens missing a ModeSwitcher() mount:\n'
            '${missing.join('\n')}',
      );
    });

    test('legacy role_switch_button.dart stays absent', () {
      final legacy = File(_absPath('lib/shared/role_switch_button.dart'));
      expect(
        legacy.existsSync(),
        isFalse,
        reason: '${legacy.path} was replaced by ModeSwitcher and must not '
            'return.',
      );
    });
  });
}
