import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:raqim/core/router/app_router.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/presentation/screens/admin_system_screen.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';

import 'support/fake_excel.dart';

const _admin = UserProfile(
  id: 1,
  name: 'مدير',
  role: AppRole.admin,
  sections: [AppSection.admin],
);

const _supervisorWithAbility = UserProfile(
  id: 2,
  name: 'مشرف',
  role: AppRole.supervisor,
  sections: [AppSection.admin],
  specialAbilities: ['excelImportExport'],
);

const _supervisorPlain = UserProfile(
  id: 3,
  name: 'مشرف بلا صلاحية',
  role: AppRole.supervisor,
  sections: [AppSection.admin],
);

const _teacherPlain = UserProfile(
  id: 4,
  name: 'معلم',
  role: AppRole.teacher,
  sections: [AppSection.teacher],
);

Future<StubAuthCubit> _pumpSystem(WidgetTester tester, UserProfile profile) async {
  final cubit = StubAuthCubit()..forceState(AuthAuthenticated(profile));
  addTearDown(cubit.close);
  await tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: cubit,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const AdminSystemScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cubit;
}

GoRouter _guardedRouter(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  redirect: adminExcelRedirect,
  routes: [
    GoRoute(
      path: '/admin/excel',
      builder: (context, state) =>
          const Scaffold(body: Text('excel-center-route')),
    ),
    GoRoute(
      path: '/admin/import',
      redirect: (context, state) => '/admin/excel',
      builder: (context, state) =>
          const Scaffold(body: Text('legacy-import-route')),
    ),
    GoRoute(
      path: '/not-allowed',
      builder: (context, state) =>
          const Scaffold(body: Text('not-allowed-route')),
    ),
  ],
);

Future<void> _pumpRoute(
  WidgetTester tester,
  UserProfile? profile, {
  String location = '/admin/excel',
}) async {
  final cubit = StubAuthCubit()
    ..forceState(
      profile == null
          ? const AuthUnauthenticated()
          : AuthAuthenticated(profile),
    );
  addTearDown(cubit.close);
  await tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: cubit,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: _guardedRouter(location),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Admin system entry visibility', () {
    testWidgets('admin sees the Excel center entry only', (tester) async {
      await _pumpSystem(tester, _admin);
      expect(find.text('الاستيراد والتصدير'), findsOneWidget);
      expect(find.text('الاستيراد'), findsNothing);
      expect(find.text('التصدير'), findsNothing);
      expect(find.text('الأدوات'), findsOneWidget);
    });

    testWidgets('supervisor with excelImportExport sees the entry', (
      tester,
    ) async {
      await _pumpSystem(tester, _supervisorWithAbility);
      expect(find.text('الاستيراد والتصدير'), findsOneWidget);
      expect(find.text('الأدوات'), findsOneWidget);
    });

    testWidgets('supervisor without the ability does not see the entry', (
      tester,
    ) async {
      await _pumpSystem(tester, _supervisorPlain);
      expect(find.text('الاستيراد والتصدير'), findsNothing);
      expect(find.text('الأدوات'), findsNothing);
      expect(find.text('الإدارة'), findsNothing);
    });

    testWidgets('teacher without the ability does not see the entry', (
      tester,
    ) async {
      await _pumpSystem(tester, _teacherPlain);
      expect(find.text('الاستيراد والتصدير'), findsNothing);
    });
  });

  group('adminExcelRedirect route guard', () {
    testWidgets('admin reaches /admin/excel', (tester) async {
      await _pumpRoute(tester, _admin);
      expect(find.text('excel-center-route'), findsOneWidget);
      expect(find.text('not-allowed-route'), findsNothing);
    });

    testWidgets('supervisor with the ability reaches /admin/excel', (
      tester,
    ) async {
      await _pumpRoute(tester, _supervisorWithAbility);
      expect(find.text('excel-center-route'), findsOneWidget);
      expect(find.text('not-allowed-route'), findsNothing);
    });

    testWidgets('supervisor without the ability is redirected to /not-allowed', (
      tester,
    ) async {
      await _pumpRoute(tester, _supervisorPlain);
      expect(find.text('not-allowed-route'), findsOneWidget);
      expect(find.text('excel-center-route'), findsNothing);
    });

    testWidgets('teacher without the ability is redirected to /not-allowed', (
      tester,
    ) async {
      await _pumpRoute(tester, _teacherPlain);
      expect(find.text('not-allowed-route'), findsOneWidget);
      expect(find.text('excel-center-route'), findsNothing);
    });

    testWidgets('legacy /admin/import redirects to the Excel center', (
      tester,
    ) async {
      await _pumpRoute(tester, _admin, location: '/admin/import');
      expect(find.text('excel-center-route'), findsOneWidget);
      expect(find.text('legacy-import-route'), findsNothing);
    });

    testWidgets('standalone routers without an AuthCubit stay permissive', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: _guardedRouter('/admin/excel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('excel-center-route'), findsOneWidget);
    });
  });
}
