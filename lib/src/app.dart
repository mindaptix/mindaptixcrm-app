import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'theme/app_theme.dart';
import 'services/mindaptix_v1_api.dart';
import 'services/push_service.dart';
import 'features/auth/login_screen.dart';
import 'features/workspace/workspace_shell.dart';
import 'widgets/common/app_skeleton.dart';

final GlobalKey<ScaffoldMessengerState> appScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class MindaptixCrmApp extends StatefulWidget {
  const MindaptixCrmApp({this.apiClient, super.key});
  final MindaptixV1ApiClient? apiClient;

  @override
  State<MindaptixCrmApp> createState() => _MindaptixCrmAppState();
}

class _MindaptixCrmAppState extends State<MindaptixCrmApp> {
  late final MindaptixV1ApiClient _client;
  bool _isAuthenticated = false;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    _client = widget.apiClient ?? MindaptixV1ApiClient();
    _checkSavedSession();
  }

  Future<void> _checkSavedSession() async {
    await _client.init();
    var authenticated = false;
    if (_client.isAuthenticated) {
      final result = await _client.getMe();
      authenticated = result.isSuccess && result.data != null;
      if (!authenticated) await _client.logout();
    }
    if (mounted) {
      setState(() {
        _isAuthenticated = authenticated;
        _checkingSession = false;
      });
    }
    if (authenticated) unawaited(PushService.register(_client));
  }

  Future<String?> _handleLogin(String email, String password) async {
    final result = await _client.login(email, password);
    if (result.isSuccess) {
      if (mounted) setState(() => _isAuthenticated = true);
      unawaited(PushService.register(_client));
      return null;
    }
    return result.error ?? 'Invalid email or password.';
  }

  Future<void> _handleLogout() async {
    await PushService.unregister(_client);
    await _client.logout();
    if (mounted) setState(() => _isAuthenticated = false);
  }

  @override
  Widget build(BuildContext context) => GetMaterialApp(
    scaffoldMessengerKey: appScaffoldMessengerKey,
    debugShowCheckedModeBanner: false,
    title: 'Mindaptix CRM',
    theme: AppTheme.lightTheme,
    home: _checkingSession
        ? Scaffold(
            backgroundColor: const Color(0xFFFAFAFA),
            body: SafeArea(child: AppSkeleton.dashboard()),
          )
        : _isAuthenticated
        ? WorkspaceShell(onLogout: _handleLogout, apiClient: _client)
        : LoginScreen(onLogin: _handleLogin),
  );
}
