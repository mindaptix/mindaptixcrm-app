import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mindaptix_crm_app/src/features/workspace/app_modules.dart';
import 'package:mindaptix_crm_app/src/features/workspace/workspace_shell.dart';
import 'package:mindaptix_crm_app/src/services/mindaptix_v1_api.dart';
import 'package:mindaptix_crm_app/src/theme/app_theme.dart';

Future<MindaptixV1ApiClient> signedInClient(
  String role,
  List<String> requested,
) async {
  final client = MindaptixV1ApiClient(
    baseUrl: 'https://crm.test/api/v1',
    httpClient: MockClient((request) async {
      requested.add(request.url.path);
      final path = request.url.path;
      Map<String, dynamic> body = {};
      if (path.endsWith('/auth/login')) {
        body = {
          'user': {
            'id': 'u1',
            'fullName': 'Asha Verma',
            'email': 'asha@test.dev',
            'role': role,
          },
        };
      } else if (path.endsWith('/modules/overview')) {
        body = {
          'data': {
            'title': 'Super Admin Dashboard',
            'description': 'Company overview',
            'cards': [
              {
                'label': 'Present today',
                'value': '12',
                'detail': 'of 14 staff',
              },
            ],
            'primaryItems': [],
            'secondaryItems': [],
          },
        };
      } else if (path.endsWith('/navigation')) {
        return http.Response('{"error":"not deployed"}', 404);
      }
      return http.Response(
        jsonEncode(body),
        200,
        headers: {
          'content-type': 'application/json',
          if (path.endsWith('/auth/login'))
            'set-cookie': 'mindaptix_session=abc; Path=/',
        },
      );
    }),
  );
  await client.init();
  await client.login('asha@test.dev', 'secret');
  return client;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('each role gets the same modules as the web sidebar', () {
    List<String> keys(String role) =>
        modulesForRole(role).map((m) => m.key).toList();
    expect(
      keys('SUPER_ADMIN'),
      containsAll(['payroll', 'payments', 'clients', 'employees', 'reports']),
    );
    expect(keys('MANAGER'), isNot(contains('payroll')));
    expect(keys('MANAGER'), containsAll(['employees', 'reports', 'alldocs']));
    expect(
      keys('EMPLOYEE'),
      containsAll(['salary', 'documents', 'dsr', 'regularize']),
    );
    expect(keys('EMPLOYEE'), isNot(contains('employees')));
    expect(keys('EMPLOYEE'), isNot(contains('payroll')));
    expect(
      keys('SALES'),
      containsAll(['employees', 'attendance', 'tasks', 'assets']),
    );
    expect(keys('SALES'), isNot(contains('payroll')));
  });

  testWidgets(
    'super admin lands on the leadership dashboard with approval tabs',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      final requested = <String>[];
      final client = await tester.runAsync(
        () => signedInClient('SUPER_ADMIN', requested),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: WorkspaceShell(onLogout: () {}, apiClient: client!),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Approvals'), findsOneWidget);
      expect(find.text('Team'), findsWidgets);
      expect(find.textContaining('Super Admin'), findsWidgets);
      expect(requested, contains('/api/v1/modules/overview'));
      expect(find.text('Present today'), findsOneWidget);
    },
  );

  testWidgets('employee gets attendance and leaves tabs, not team management', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    final requested = <String>[];
    final client = await tester.runAsync(
      () => signedInClient('EMPLOYEE', requested),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: WorkspaceShell(onLogout: () {}, apiClient: client!),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Attendance'), findsWidgets);
    expect(find.text('Leaves'), findsOneWidget);
    expect(find.text('Team'), findsNothing);
    expect(find.text('Approvals'), findsNothing);
    expect(requested, isNot(contains('/api/v1/modules/overview')));
  });
}
