import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mindaptix_crm_app/src/app.dart';
import 'package:mindaptix_crm_app/src/features/auth/login_screen.dart';
import 'package:mindaptix_crm_app/src/features/v1/v1_api_screens.dart';
import 'package:mindaptix_crm_app/src/services/mindaptix_v1_api.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app boots into login when no saved session exists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MindaptixCrmApp());
    await tester.pumpAndSettle();

    expect(find.text('Log in to Mindaptix'), findsOneWidget);
    expect(find.byKey(const Key('emailField')), findsOneWidget);
    expect(find.byKey(const Key('passwordField')), findsOneWidget);
  });

  testWidgets('login submits entered CRM credentials', (tester) async {
    String? submittedEmail;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onLogin: (email, password) async {
            submittedEmail = email;
            return null;
          },
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('emailField')),
      'admin@mindaptix.com',
    );
    await tester.enterText(find.byKey(const Key('passwordField')), 'password');
    tester.testTextInput.hide();
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('loginButton')));
    await tester.tap(find.byKey(const Key('loginButton')));
    await tester.pumpAndSettle();
    expect(submittedEmail, 'admin@mindaptix.com');
  });

  test('v1 client persists and sends the session cookie', () async {
    String? meCookie;
    final httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'sessionId': 'database-session-id',
            'expiresAt': '2026-12-01T00:00:00.000Z',
            'user': {
              'id': 'user-1',
              'fullName': 'Test User',
              'email': 'test@mindaptix.com',
              'role': 'EMPLOYEE',
              'managerId': '',
              'projectIds': [],
              'leadIds': [],
            },
          }),
          200,
          headers: {
            'set-cookie':
                'mindaptix_session=secret-cookie-token; Path=/; HttpOnly',
          },
        );
      }
      meCookie = request.headers['cookie'];
      return http.Response(
        jsonEncode({
          'session': {
            'user': {
              'id': 'user-1',
              'fullName': 'Test User',
              'email': 'test@mindaptix.com',
              'role': 'EMPLOYEE',
            },
          },
        }),
        200,
      );
    });
    final client = MindaptixV1ApiClient(httpClient: httpClient);
    final login = await client.login('test@mindaptix.com', 'password');
    expect(login.isSuccess, isTrue);
    await client.getMe();
    expect(meCookie, 'mindaptix_session=secret-cookie-token');
  });

  test('v1 client hides completed and closed tasks by default', () async {
    final httpClient = MockClient((request) async {
      expect(request.url.path, '/api/v1/tasks');
      expect(request.url.queryParameters['limit'], '50');
      return http.Response(
        jsonEncode({
          'tasks': [
            {'id': '1', 'title': 'Pending task', 'status': 'PENDING'},
            {'id': '2', 'title': 'Active task', 'status': 'IN_PROGRESS'},
            {'id': '3', 'title': 'Done task', 'status': 'COMPLETED'},
            {'id': '4', 'title': 'Closed task', 'status': 'CLOSED'},
          ],
        }),
        200,
      );
    });
    final client = MindaptixV1ApiClient(httpClient: httpClient);

    final result = await client.getTasks(limit: 50);

    expect(result.isSuccess, isTrue);
    expect(
      result.data?.map((task) => task['status']),
      orderedEquals(['PENDING', 'IN_PROGRESS']),
    );
  });

  test(
    'v1 client reuses recent task data to reduce duplicate requests',
    () async {
      var requestCount = 0;
      final client = MindaptixV1ApiClient(
        httpClient: MockClient((_) async {
          requestCount++;
          return http.Response(
            jsonEncode({
              'tasks': [
                {'id': '1', 'title': 'Cached task', 'status': 'PENDING'},
              ],
            }),
            200,
          );
        }),
      );

      await client.getTasks(limit: 50);
      await client.getTasks(limit: 50);

      expect(requestCount, 1);
    },
  );

  testWidgets('DSR project cards render without border paint errors', (
    tester,
  ) async {
    final client = MindaptixV1ApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'hasTodayDsr': false,
            'totalDsr': 1,
            'submissionPolicyMessage': 'Submit within the current work week.',
            'projects': [
              {
                'id': 'project-1',
                'name': 'Mindaptix CRM',
                'summary': 'Mobile and website CRM development.',
                'status': 'IN_PROGRESS',
                'priority': 'HIGH',
              },
            ],
            'updates': [],
          }),
          200,
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: V1DsrScreen(client: client)));
    await tester.pumpAndSettle();

    expect(find.text('Mindaptix CRM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkout reason dialog closes without disposed controller', (
    tester,
  ) async {
    final client = MindaptixV1ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/attendance/today')) {
          return http.Response(
            jsonEncode({
              'attendance': {
                'status': 'PRESENT',
                'workMode': 'OFFICE',
                'checkInAt': '2026-11-26T04:30:00.000Z',
                'checkOutAt': null,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/checkout-pending-tasks')) {
          return http.Response(
            jsonEncode({
              'tasks': [
                {'id': 'task-1', 'title': 'Pending task'},
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: V1AttendanceScreen(client: client)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final checkout = find.text('Check Out');
    await tester.ensureVisible(checkout);
    await tester.tap(checkout);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 incomplete task(s) today'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Waiting for dependency');
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
  });

  testWidgets('home shows tasks due today when API returns an ISO date', (
    tester,
  ) async {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final client = MindaptixV1ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/tasks')) {
          return http.Response(
            jsonEncode({
              'tasks': [
                {
                  'id': 'task-today',
                  'title': 'Today API task',
                  'description': 'Must appear in the due-today section.',
                  'status': 'PENDING',
                  'priority': 'HIGH',
                  'dueDate': '${today}T00:00:00.000Z',
                  'deadlineAt': '${today}T18:00:00.000Z',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/projects')) {
          return http.Response(jsonEncode({'projects': []}), 200);
        }
        if (request.url.path.endsWith('/attendance/today')) {
          return http.Response(jsonEncode({'attendance': null}), 200);
        }
        if (request.url.path.endsWith('/dsr')) {
          return http.Response(jsonEncode({'hasTodayDsr': false}), 200);
        }
        return http.Response(jsonEncode({'notifications': []}), 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: V1DashboardScreen(client: client, onNavigate: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today API task'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
