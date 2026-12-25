import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/links/data/public_app_api.dart';
import 'package:raqim/features/links/presentation/deep_link_screen.dart';

/// Scriptable repository fake: either a pending completer, an error, or a value.
class _FakePublicAppRepository implements PublicAppRepository {
  _FakePublicAppRepository({
    this.summary,
    this.summaryError,
    this.appInfo,
    this.appInfoError,
  });

  PublicLinkSummary? summary;
  Object? summaryError;
  PublicAppInfo? appInfo;
  Object? appInfoError;
  Completer<PublicLinkSummary>? pending;

  int linkCalls = 0;
  int appInfoCalls = 0;
  final List<String> tokens = <String>[];

  @override
  Future<PublicLinkSummary> fetchLinkSummary(String token) {
    linkCalls++;
    tokens.add(token);
    final completer = pending;
    if (completer != null) return completer.future;
    final error = summaryError;
    if (error != null) return Future.error(error);
    return Future.value(summary ?? const PublicLinkSummary());
  }

  @override
  Future<PublicAppInfo> fetchAppInfo({bool forceRefresh = false}) {
    appInfoCalls++;
    final error = appInfoError;
    if (error != null) return Future.error(error);
    return Future.value(appInfo ?? const PublicAppInfo());
  }
}

DateTime _futureExpiry() => DateTime.now().add(const Duration(days: 30));

const Object _defaultExpiry = Object();

PublicLinkSummary _summary({
  String? mosqueName = 'مسجد النور',
  List<String> students = const ['أحمد محمد', 'سارة محمد'],
  String? courseName = 'دورة الحفظ',
  Object? expiresAt = _defaultExpiry,
  PublicAppLinks app = const PublicAppLinks(
    apkUrl: 'https://raqim.app/app.apk',
    downloadPageUrl: 'https://raqim.app/download',
  ),
}) {
  return PublicLinkSummary(
    mosqueName: mosqueName,
    students: students,
    courseName: courseName,
    expiresAt: identical(expiresAt, _defaultExpiry)
        ? _futureExpiry()
        : expiresAt as DateTime?,
    app: app,
  );
}

Widget _wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: child);

/// Scrolls [key] into view (the success card is taller than the test viewport)
/// then taps it.
Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('formatArabicDate', () {
    test('formats day, Arabic month and year with Western digits', () {
      expect(formatArabicDate(DateTime(2027, 3, 5)), '5 مارس 2027');
      expect(formatArabicDate(DateTime(2026, 12, 31)), '31 ديسمبر 2026');
      expect(formatArabicDate(DateTime(2027, 1, 1)), '1 يناير 2027');
    });
  });

  group('DeepLinkScreen', () {
    testWidgets('shows loading while the link summary is pending', (
      tester,
    ) async {
      final repo = _FakePublicAppRepository()
        ..pending = Completer<PublicLinkSummary>();

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'tok12345', repository: repo)),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('deep-link-loading')), findsOneWidget);
      expect(find.text('جارٍ تحميل الملخص…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(repo.linkCalls, 1);
      expect(repo.tokens, ['tok12345']);

      repo.pending!.complete(_summary());
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-loading')), findsNothing);
      expect(find.byKey(const ValueKey('deep-link-success')), findsOneWidget);
    });

    testWidgets('shows the summary and opens both download URLs', (
      tester,
    ) async {
      final launched = <Uri>[];
      final repo = _FakePublicAppRepository(
        summary: _summary(expiresAt: DateTime(2027, 3, 5, 12)),
      );

      await tester.pumpWidget(
        _wrap(
          DeepLinkScreen(
            token: 'abcdefgh12345678',
            repository: repo,
            launcher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مسجد النور'), findsWidgets);
      expect(find.text('دورة الحفظ'), findsOneWidget);
      expect(find.text('أحمد محمد'), findsOneWidget);
      expect(find.text('سارة محمد'), findsOneWidget);
      expect(find.text('الطلاب (2)'), findsOneWidget);
      expect(find.text('تاريخ الانتهاء'), findsOneWidget);
      expect(find.text('5 مارس 2027'), findsOneWidget);
      expect(find.text('abcd••••5678'), findsOneWidget);
      expect(find.text('abcdefgh12345678'), findsNothing);

      expect(find.text('تحميل التطبيق (APK)'), findsOneWidget);
      expect(find.text('صفحة التحميل'), findsOneWidget);

      await _tapKey(tester, 'deep-link-apk-button');
      expect(launched, [Uri.parse('https://raqim.app/app.apk')]);

      await _tapKey(tester, 'deep-link-download-page-button');
      expect(launched.last, Uri.parse('https://raqim.app/download'));
      expect(launched, hasLength(2));
      expect(repo.appInfoCalls, 0);
    });

    testWidgets('hides optional rows when mosque, course and expiry are null', (
      tester,
    ) async {
      final repo = _FakePublicAppRepository(
        summary: _summary(
          mosqueName: null,
          courseName: null,
          students: const [],
          expiresAt: null,
        ),
      );

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'abc123', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.text('ملخصك في رقيم'), findsOneWidget);
      expect(find.text('المسجد'), findsNothing);
      expect(find.text('الدورة'), findsNothing);
      expect(find.text('تاريخ الانتهاء'), findsNothing);
      expect(find.text('الطلاب (0)'), findsOneWidget);
      expect(find.text('لا توجد أسماء طلاب في هذا الرابط.'), findsOneWidget);
    });

    testWidgets('does not crash when the expiry date is malformed', (
      tester,
    ) async {
      final summary = PublicLinkSummary.fromJson({
        'mosqueName': 'مسجد النور',
        'students': ['أحمد'],
        'courseName': null,
        'expiresAt': 'not-a-date',
        'app': {'apkUrl': null, 'downloadPageUrl': null},
      });
      final repo = _FakePublicAppRepository(summary: summary);

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'tok123', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('deep-link-success')), findsOneWidget);
      expect(find.text('تاريخ الانتهاء'), findsNothing);
      expect(find.text('أحمد'), findsOneWidget);
    });

    testWidgets('test token with malformed characters is reported not found', (
      tester,
    ) async {
      final repo = _FakePublicAppRepository(summary: _summary());

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'bad token!', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(repo.linkCalls, 0);
      expect(find.byKey(const ValueKey('deep-link-not-found')), findsOneWidget);
      expect(find.text('الرابط غير موجود'), findsOneWidget);
    });

    testWidgets('disables the APK button with a clear Arabic message when null', (
      tester,
    ) async {
      final launched = <Uri>[];
      final repo = _FakePublicAppRepository(
        summary: _summary(
          app: const PublicAppLinks(
            apkUrl: null,
            downloadPageUrl: 'https://raqim.app/download',
          ),
        ),
        appInfo: const PublicAppInfo(apkUrl: null),
      );

      await tester.pumpWidget(
        _wrap(
          DeepLinkScreen(
            token: 'tok12345',
            repository: repo,
            launcher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('deep-link-apk-missing')),
        findsOneWidget,
      );
      expect(
        find.text(
          'رابط تحميل التطبيق (APK) غير متوفر حاليًا. اطلب الرابط من إدارة المسجد.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('deep-link-page-missing')), findsNothing);

      await _tapKey(tester, 'deep-link-apk-button');
      expect(launched, isEmpty);

      await _tapKey(tester, 'deep-link-download-page-button');
      expect(launched, [Uri.parse('https://raqim.app/download')]);
    });

    testWidgets('falls back to the cached public app info when link has no URLs', (
      tester,
    ) async {
      final launched = <Uri>[];
      final repo = _FakePublicAppRepository(
        summary: _summary(app: const PublicAppLinks()),
        appInfo: const PublicAppInfo(
          apkUrl: 'https://cdn.raqim.app/raqim.apk',
          downloadPageUrl: 'https://cdn.raqim.app/download',
        ),
      );

      await tester.pumpWidget(
        _wrap(
          DeepLinkScreen(
            token: 'tok12345',
            repository: repo,
            launcher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.appInfoCalls, 1);
      expect(find.byKey(const ValueKey('deep-link-apk-missing')), findsNothing);

      await _tapKey(tester, 'deep-link-apk-button');
      expect(launched, [Uri.parse('https://cdn.raqim.app/raqim.apk')]);
    });

    testWidgets('disables both buttons when the app info fallback also fails', (
      tester,
    ) async {
      final launched = <Uri>[];
      final repo = _FakePublicAppRepository(
        summary: _summary(app: const PublicAppLinks()),
        appInfoError: const ApiException.network(),
      );

      await tester.pumpWidget(
        _wrap(
          DeepLinkScreen(
            token: 'tok12345',
            repository: repo,
            launcher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('deep-link-success')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('deep-link-apk-missing')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('deep-link-page-missing')),
        findsOneWidget,
      );
      expect(find.text('أحمد محمد'), findsOneWidget);

      await _tapKey(tester, 'deep-link-apk-button');
      await _tapKey(tester, 'deep-link-download-page-button');
      expect(launched, isEmpty);
    });

    testWidgets('shows a clear message when launching fails', (tester) async {
      final repo = _FakePublicAppRepository(summary: _summary());

      await tester.pumpWidget(
        _wrap(
          DeepLinkScreen(
            token: 'tok12345',
            repository: repo,
            launcher: (uri) async => false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapKey(tester, 'deep-link-apk-button');

      expect(find.text('تعذر فتح الرابط. حاول مرة أخرى.'), findsOneWidget);
    });

    testWidgets('shows the not-found state for 404 / E5', (tester) async {
      final repo = _FakePublicAppRepository(
        summaryError: const PublicLinkNotFoundException(),
      );

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'tok12345', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-not-found')), findsOneWidget);
      expect(find.text('الرابط غير موجود'), findsOneWidget);
      expect(find.byKey(const ValueKey('deep-link-retry')), findsNothing);
    });

    testWidgets('shows the expired state for 410 / E5', (tester) async {
      final repo = _FakePublicAppRepository(
        summaryError: const PublicLinkExpiredException(),
      );

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'tok12345', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-expired')), findsOneWidget);
      expect(find.text('انتهت صلاحية الرابط'), findsOneWidget);
      expect(find.text('تحميل التطبيق (APK)'), findsNothing);
    });

    testWidgets('treats a past expiry date as expired', (tester) async {
      final repo = _FakePublicAppRepository(
        summary: _summary(
          expiresAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'tok12345', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-expired')), findsOneWidget);
      expect(find.text('انتهت صلاحية الرابط'), findsOneWidget);
    });

    testWidgets('shows a network error and retries successfully', (
      tester,
    ) async {
      final repo = _FakePublicAppRepository(
        summaryError: const ApiException.network(),
        summary: _summary(),
      );

      await tester.pumpWidget(
        _wrap(DeepLinkScreen(token: 'tok12345', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-error')), findsOneWidget);
      expect(find.text('تعذر تحميل الملخص'), findsOneWidget);
      expect(find.byKey(const ValueKey('deep-link-retry')), findsOneWidget);
      expect(repo.linkCalls, 1);

      repo.summaryError = null;
      await _tapKey(tester, 'deep-link-retry');

      expect(repo.linkCalls, 2);
      expect(find.byKey(const ValueKey('deep-link-error')), findsNothing);
      expect(find.byKey(const ValueKey('deep-link-success')), findsOneWidget);
      expect(find.text('مسجد النور'), findsWidgets);
    });
  });
}
