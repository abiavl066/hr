import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n/app_language.dart';
import 'models/auth_models.dart';
import 'screens/attendance_management_screen.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/reset_password_screen.dart';
import 'services/session_manager.dart';
import 'theme/empora_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  LoginResponse? savedSession;
  try {
    savedSession = await SessionManager.loadSavedSession();
  } catch (_) {}

  runApp(EmporaApp(initialSession: savedSession));
}

class EmporaApp extends StatefulWidget {
  final LoginResponse? initialSession;

  const EmporaApp({super.key, this.initialSession});

  @override
  State<EmporaApp> createState() => _EmporaAppState();
}

class _EmporaAppState extends State<EmporaApp> {
  late final ValueNotifier<LoginResponse?> _sessionNotifier;
  bool _showWelcome = false;

  @override
  void initState() {
    super.initState();
    _sessionNotifier = ValueNotifier<LoginResponse?>(widget.initialSession);
    _showWelcome = true; // Show welcome popup on session startup
  }

  @override
  void dispose() {
    _sessionNotifier.dispose();
    super.dispose();
  }

  void _handleLoginSuccess(LoginResponse session) {
    _showWelcome = true; // Show welcome popup on explicit fresh login
    _sessionNotifier.value = session;
  }

  void _handleLogout() async {

    
    AttendanceManagementScreen.clearCache();
    await SessionManager.clearSession();
    if (mounted) {
      _showWelcome = false;
      _sessionNotifier.value = null;
    }
  }

  Widget _buildRootHome() {
    return ValueListenableBuilder<LoginResponse?>(
      valueListenable: _sessionNotifier,
      builder: (context, session, _) {
        final hasValidSession =
            session != null &&
            session.success &&
            session.tokens?.accessToken.isNotEmpty == true;

        return hasValidSession
            ? HomeDashboardScreen(
                key: ValueKey(
                  'home_${session.tokens?.accessToken}_$_showWelcome',
                ),
                session: session,
                onLogout: _handleLogout,
                showWelcomeOnStart: _showWelcome,
              )
            : LoginScreen(onLoginSuccess: _handleLoginSuccess);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;

        return MaterialApp(
          title: 'Jcop360',
          debugShowCheckedModeBanner: false,
          theme: EmporaTheme.themeFor(isArabic: isAr),
          builder: (context, child) {
            return Directionality(
              textDirection: appLanguageController.textDirection,
              child: child ?? const SizedBox.shrink(),
            );
          },
          onGenerateInitialRoutes: (initialRoute) {
            if (initialRoute.contains('/reset-password/')) {
              return [
                MaterialPageRoute(
                  settings: RouteSettings(name: initialRoute),
                  builder: (_) => ResetPasswordScreen(rawToken: initialRoute),
                ),
              ];
            }
            return [
              MaterialPageRoute(
                settings: const RouteSettings(name: '/'),
                builder: (_) => _buildRootHome(),
              ),
            ];
          },
          onGenerateRoute: (settings) {
            final name = settings.name ?? '';
            if (name.contains('/reset-password/')) {
              return MaterialPageRoute(
                settings: settings,
                builder: (_) => ResetPasswordScreen(rawToken: name),
              );
            }
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => _buildRootHome(),
            );
          },
        );
      },
    );
  }
}
