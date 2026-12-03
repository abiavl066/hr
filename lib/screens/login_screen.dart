import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';
import '../widgets/empora_3d_logo.dart';
import 'attendance_management_screen.dart';
import 'forgot_password_screen.dart';
import 'home_dashboard_screen.dart';
import '../services/session_manager.dart';

class LoginScreen extends StatefulWidget {
  final AuthService? authService;
  final ValueChanged<LoginResponse>? onLoginSuccess;

  const LoginScreen({
    super.key,
    this.authService,
    this.onLoginSuccess,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _deviceController;
  late final TextEditingController _browserController;
  late final TextEditingController _ipController;

  late final FocusNode _emailFocusNode;
  late final FocusNode _passwordFocusNode;

  late final AuthService _authService;

  bool _obscurePassword = true;
  // Default keep session active = true
  // final bool _rememberMe = true;
  bool _isLoading = false;
  String? _errorMessage;
  String? _emailError;
  String? _passwordError;
  bool _hasAttemptedSubmit = false;
  String? _topAlertMessage;
  Timer? _topAlertTimer;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _deviceController = TextEditingController();
    _browserController = TextEditingController();
    _ipController = TextEditingController();

    _emailFocusNode = FocusNode();
    _passwordFocusNode = FocusNode();

    _emailController.addListener(_onEmailChanged);
    _passwordController.addListener(_onPasswordChanged);

    _loadDynamicTelemetry();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final email = await SessionManager.getSavedEmail();
    if (email != null && email.isNotEmpty && mounted && _emailController.text.isEmpty) {
      _emailController.text = email;
    }
  }

  void _onEmailChanged() {
    final text = _emailController.text.trim();
    bool changed = false;

    // As per value given proper value that time hide, otherwise validate properly
    if (_hasAttemptedSubmit) {
      final strings = AppStrings(appLanguageController.value);
      if (text.isEmpty) {
        if (_emailError != strings.emailRequired) {
          _emailError = strings.emailRequired;
          changed = true;
        }
      } else if (!text.contains('@')) {
        if (_emailError != strings.emailInvalid) {
          _emailError = strings.emailInvalid;
          changed = true;
        }
      } else {
        if (_emailError != null) {
          _emailError = null;
          changed = true;
        }
      }
    }

    if (_errorMessage != null || _topAlertMessage != null) {
      _errorMessage = null;
      _topAlertMessage = null;
      _topAlertTimer?.cancel();
      changed = true;
    }

    if (changed || mounted) {
      setState(() {});
    }
  }

  void _onPasswordChanged() {
    final text = _passwordController.text;
    bool changed = false;

    // As per value given proper value that time hide, otherwise validate properly
    if (_hasAttemptedSubmit) {
      final strings = AppStrings(appLanguageController.value);
      if (text.isEmpty) {
        if (_passwordError != strings.passwordRequired) {
          _passwordError = strings.passwordRequired;
          changed = true;
        }
      } else {
        if (_passwordError != null) {
          _passwordError = null;
          changed = true;
        }
      }
    }

    if (_errorMessage != null || _topAlertMessage != null) {
      _errorMessage = null;
      _topAlertMessage = null;
      _topAlertTimer?.cancel();
      changed = true;
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  void _showTopAlert(String msg) {
    _topAlertTimer?.cancel();
    setState(() {
      _isLoading = false;
      _topAlertMessage = msg;
      _errorMessage = msg;
    });
    // Auto-hide top alert after 3 seconds
    _topAlertTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _topAlertMessage = null);
      }
    });
  }

  void _dismissTopAlert() {
    _topAlertTimer?.cancel();
    if (mounted) {
      setState(() {
        _topAlertMessage = null;
        _errorMessage = null;
      });
    }
  }

  Future<void> _loadDynamicTelemetry() async {
    final telemetry = await _authService.resolveTelemetry();
    if (!mounted) return;
    setState(() {
      if (_deviceController.text.isEmpty) {
        _deviceController.text = telemetry.device;
      }
      if (_browserController.text.isEmpty) {
        _browserController.text = telemetry.browser;
      }
      if (_ipController.text.isEmpty) {
        _ipController.text = telemetry.ip;
      }
    });
  }

  @override
  void dispose() {
    _topAlertTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _deviceController.dispose();
    _browserController.dispose();
    _ipController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    FocusScope.of(context).unfocus();
    _hasAttemptedSubmit = true;

    final strings = AppStrings(appLanguageController.value);
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    bool hasError = false;

    if (email.isEmpty) {
      _emailError = strings.emailRequired;
      hasError = true;
    } else if (!email.contains('@')) {
      _emailError = strings.emailInvalid;
      hasError = true;
    } else {
      _emailError = null;
    }

    if (password.isEmpty) {
      _passwordError = strings.passwordRequired;
      hasError = true;
    } else {
      _passwordError = null;
    }

    if (hasError) {
      // Local validation errors show below their suitable fields, not in top alert
      setState(() {});
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _topAlertMessage = null;
    });

    final telemetry = await _authService.resolveTelemetry();

    final request = LoginRequest(
      email: _emailController.text,
      password: _passwordController.text,
      device: _deviceController.text.trim().isNotEmpty
          ? _deviceController.text.trim()
          : telemetry.device,
      browser: _browserController.text.trim().isNotEmpty
          ? _browserController.text.trim()
          : telemetry.browser,
      ip: _ipController.text.trim().isNotEmpty
          ? _ipController.text.trim()
          : telemetry.ip,
    );

    try {
      final response = await _authService.login(request);
      if (!mounted) return;
      setState(() => _isLoading = false);

      // Persist active session to local storage so hot reload/restart never logs out
      await SessionManager.saveSession(
        response,
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (widget.onLoginSuccess != null) {
        widget.onLoginSuccess!(response);
      } else {
        _navigateToDashboard(response);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      _showTopAlert(strings.localizeAuthError(e.message));
    } catch (e) {
      if (!mounted) return;
      _showTopAlert(strings.localizeAuthError(e.toString()));
    }
  }

  void _navigateToDashboard(LoginResponse session) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => HomeDashboardScreen(
          session: session,
          authService: _authService,
          showWelcomeOnStart: true,
          onLogout: () {
            AttendanceManagementScreen.clearCache();
            SessionManager.clearSession();
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, currentLang, _) {
        final strings = AppStrings(currentLang);

        return Theme(
          data: EmporaTheme.themeFor(isArabic: strings.isAr),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Container(
              decoration: const BoxDecoration(
                gradient: EmporaTheme.bgSurface2,
              ),
              child: Stack(
                children: [
              // Liquid Ambient Glow Orbs in JCOP 360 Liquid Gold & Midnight Navy
              Positioned(
                top: -60,
                left: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFD4AF37).withValues(alpha: 0.12),
                          const Color(0xFFF9DC7A).withValues(alpha: 0.05),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -60,
                right: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF07152B).withValues(alpha: 0.08),
                          const Color(0xFF133863).withValues(alpha: 0.03),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 260,
                right: -40,
                child: IgnorePointer(
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFF9DC7A).withValues(alpha: 0.08),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              SafeArea(
                child: Column(
                  children: [
                    // Top Bar with Direct 1-Tap Circular Flag Language Toggle
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          LanguageFlagButton(controller: appLanguageController),
                        ],
                      ),
                    ),

                    // Scrollable Login Form on Pure White Background
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 16,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Exact Second Uploaded Empora Logo on White Background
                                const Empora3DLogoHeader(
                                  size: 112,
                                  showWordmark: true,
                                ),
                                const SizedBox(height: 26),

                                // Liquid Glass Login Card with Logo Gradient Accent
                                Container(
                                  padding:
                                      const EdgeInsets.fromLTRB(24, 28, 24, 26),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(30),
                                    border: Border.all(
                                      width: 1.3,
                                      color: const Color(0xFFE8E2D2),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFD4AF37)
                                            .withValues(alpha: 0.10),
                                        blurRadius: 36,
                                        offset: const Offset(0, 14),
                                        spreadRadius: -4,
                                      ),
                                      BoxShadow(
                                        color: const Color(0xFF07152B)
                                            .withValues(alpha: 0.05),
                                        blurRadius: 24,
                                        offset: const Offset(0, 8),
                                        spreadRadius: -2,
                                      ),
                                    ],
                                  ),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          strings.welcomeBack,
                                          style: EmporaTheme.font(
                                            isArabic: strings.isAr,
                                            isHeading: true,
                                            fontSize: strings.isAr ? 24 : 25,
                                            fontWeight: FontWeight.w800,
                                            color: EmporaTheme.textPrimary,
                                            letterSpacing: strings.isAr ? 0 : -0.3,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          strings.signInSubtitle,
                                          style: EmporaTheme.font(
                                            isArabic: strings.isAr,
                                            fontSize: strings.isAr ? 13.5 : 14,
                                            fontWeight: FontWeight.w500,
                                            color: EmporaTheme.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 24),

                                        // Email Input (Always LTR so @ and email domains type cleanly in any language/keyboard)
                                        _FieldLabel(strings.emailLabel, isArabic: strings.isAr),
                                        const SizedBox(height: 8),
                                        _EmporaTextField(
                                          controller: _emailController,
                                          focusNode: _emailFocusNode,
                                          hintText: strings.emailHint,
                                          prefixIcon:
                                              Icons.alternate_email_rounded,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          textDirection: TextDirection.ltr,
                                          onFieldSubmitted: (_) =>
                                              _passwordFocusNode.requestFocus(),
                                          textAlign: strings.isAr
                                              ? TextAlign.right
                                              : TextAlign.left,
                                          isArabic: strings.isAr,
                                          errorText: _emailError,
                                          hasError: _emailError != null,
                                        ),
                                        const SizedBox(height: 18),

                                        // Password Input
                                        _FieldLabel(strings.passwordLabel, isArabic: strings.isAr),
                                        const SizedBox(height: 8),
                                        _EmporaTextField(
                                          controller: _passwordController,
                                          focusNode: _passwordFocusNode,
                                          hintText: strings.passwordHint,
                                          prefixIcon:
                                              Icons.lock_outline_rounded,
                                          obscureText: _obscurePassword,
                                          textInputAction: TextInputAction.done,
                                          textDirection: TextDirection.ltr,
                                          textAlign: strings.isAr
                                              ? TextAlign.right
                                              : TextAlign.left,
                                          isArabic: strings.isAr,
                                          onFieldSubmitted: (_) =>
                                              _submitLogin(),
                                          suffixIcon: IconButton(
                                            onPressed: () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              });
                                            },
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                      .visibility_off_outlined,
                                              size: 20,
                                              color: EmporaTheme.textSecondary,
                                            ),
                                          ),
                                          errorText: _passwordError,
                                          hasError: _passwordError != null,
                                        ),

                                        const SizedBox(height: 10),
                                        Align(
                                          alignment: strings.isAr
                                              ? Alignment.centerLeft
                                              : Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: _isLoading
                                                ? null
                                                : () async {
                                                    final returnedEmail =
                                                        await Navigator.of(
                                                      context,
                                                    ).push<String>(
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            ForgotPasswordScreen(
                                                          authService:
                                                              _authService,
                                                          initialEmail:
                                                              _emailController
                                                                  .text
                                                                  .trim(),
                                                        ),
                                                      ),
                                                    );
                                                    if (returnedEmail != null &&
                                                        returnedEmail
                                                            .isNotEmpty &&
                                                        mounted) {
                                                      _emailController.text =
                                                          returnedEmail;
                                                      _passwordController
                                                          .clear();
                                                    }
                                                  },
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 4,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: Text(
                                              strings.isAr
                                                  ? 'هل نسيت كلمة المرور؟'
                                                  : 'Forgot Password?',
                                              style: EmporaTheme.font(
                                                isArabic: strings.isAr,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: EmporaTheme.royalBlue,
                                              ),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 16),

                                        // Gradient Submit Button matching Second Uploaded Logo Colors
                                        _EmporaGradientSubmitButton(
                                          isLoading: _isLoading,
                                          label: strings.signInButton,
                                          loadingLabel: strings.signingIn,
                                          isArabic: strings.isAr,
                                          onPressed: _submitLogin,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Floating Top Alert with Close Button and 3-second Auto-Hide
              if (_topAlertMessage != null)
                Positioned(
                  top: 14,
                  left: 18,
                  right: 18,
                  child: SafeArea(
                    bottom: false,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFECEF),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFFDA4AF),
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFFE11D48).withValues(alpha: 0.14),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                            spreadRadius: -2,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        textDirection: strings.isAr
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFEE2E2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.error_outline_rounded,
                              color: Color(0xFFE11D48),
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _topAlertMessage!,
                              textDirection: strings.isAr
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              textAlign: strings.isAr
                                  ? TextAlign.right
                                  : TextAlign.left,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: EmporaTheme.font(
                                isArabic: strings.isAr,
                                fontSize: strings.isAr ? 13 : 13.5,
                                color: const Color(0xFFBE123C),
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: _dismissTopAlert,
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.85),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Color(0xFFE11D48),
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
            ),
        ),
      );
    },
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final bool isArabic;
  const _FieldLabel(this.text, {this.isArabic = false});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: EmporaTheme.font(
        isArabic: isArabic,
        isHeading: true,
        fontSize: isArabic ? 12.5 : 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: isArabic ? 0 : 0.8,
        color: EmporaTheme.textSecondary,
      ),
    );
  }
}

class _EmporaTextField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final IconData prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextDirection? textDirection;
  final TextAlign textAlign;
  final ValueChanged<String>? onFieldSubmitted;
  final String? errorText;
  final bool hasError;
  final bool isArabic;

  const _EmporaTextField({
    required this.controller,
    this.focusNode,
    required this.hintText,
    required this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.onFieldSubmitted,
    this.errorText,
    this.hasError = false,
    this.isArabic = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textDirection: textDirection,
      textAlign: textAlign,
      autocorrect: false,
      enableSuggestions: !obscureText,
      onFieldSubmitted: onFieldSubmitted,
      style: EmporaTheme.font(
        isArabic: isArabic,
        color: EmporaTheme.textPrimary,
        fontSize: isArabic ? 14.5 : 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: EmporaTheme.font(
          isArabic: isArabic,
          color: EmporaTheme.textMuted,
          fontSize: isArabic ? 14 : 14.5,
          fontWeight: FontWeight.w400,
        ),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        prefixIcon: Icon(
          prefixIcon,
          size: 20,
          color: hasError ? const Color(0xFFF43F5E) : const Color(0xFF2563EB),
        ),
        suffixIcon: suffixIcon,
        errorText: errorText,
        errorStyle: EmporaTheme.font(
          isArabic: isArabic,
          color: const Color(0xFFE11D48),
          fontSize: isArabic ? 12 : 12.5,
          fontWeight: FontWeight.w600,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: hasError
                ? const Color(0xFFF43F5E)
                : const Color(0xFFE2E8F0),
            width: hasError ? 1.4 : 1.2,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: hasError
                ? const Color(0xFFF43F5E)
                : const Color(0xFFD4AF37),
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFFF43F5E),
            width: 1.4,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFFF43F5E),
            width: 1.6,
          ),
        ),
      ),
    );
  }
}

class _EmporaGradientSubmitButton extends StatelessWidget {
  final bool isLoading;
  final String label;
  final String loadingLabel;
  final bool isArabic;
  final VoidCallback onPressed;

  const _EmporaGradientSubmitButton({
    required this.isLoading,
    required this.label,
    required this.loadingLabel,
    required this.isArabic,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onPressed,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF07152B),
                Color(0xFF0C2340),
                Color(0xFF133863),
              ],
            ),
            border: Border.all(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: isLoading
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Color(0xFFF9DC7A)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        loadingLabel,
                        style: EmporaTheme.font(
                          isArabic: isArabic,
                          isHeading: true,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFF9DC7A),
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EmporaTheme.font(
                            isArabic: isArabic,
                            isHeading: true,
                            fontSize: isArabic ? 15 : 15.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: isArabic ? 0 : 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Transform.scale(
                        scaleX: isArabic ? -1.0 : 1.0,
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: Color(0xFFF9DC7A),
                          size: 19,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
