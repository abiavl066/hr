import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_language.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';
import '../widgets/empora_3d_logo.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String rawToken;
  final AuthService? authService;

  const ResetPasswordScreen({
    super.key,
    required this.rawToken,
    this.authService,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  late final AuthService _authService;
  late final String _decodedToken;

  final _formKey = GlobalKey<FormState>();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  bool _attemptedSubmit = false;
  bool _resetSuccess = false;
  String _successMessage = '';

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    // Silently extract and URL-decode the token (%3A -> :) — never exposed to UI
    _decodedToken = AuthService.extractAndDecodeResetToken(widget.rawToken);
  }

  @override
  void dispose() {
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  int _passwordStrengthScore(String password) {
    if (password.isEmpty) return 0;
    int score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'[0-9]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[!@#\$%^&*(),.?":{}|<>_\-+=\[\]\\\/~`]').hasMatch(password)) {
      score++;
    }
    return score.clamp(1, 4);
  }

  String _strengthLabel(int score, bool isAr) {
    switch (score) {
      case 1:
        return isAr ? 'ضعيفة' : 'Weak';
      case 2:
        return isAr ? 'متوسطة' : 'Fair';
      case 3:
        return isAr ? 'جيدة' : 'Good';
      case 4:
        return isAr ? 'قوية جداً' : 'Strong';
      default:
        return '';
    }
  }

  Color _strengthColor(int score) {
    switch (score) {
      case 1:
        return const Color(0xFFDC2626);
      case 2:
        return const Color(0xFFD97706);
      case 3:
        return EmporaTheme.royalBlue;
      case 4:
        return const Color(0xFF15803D);
      default:
        return EmporaTheme.borderSubtle;
    }
  }

  ({String title, String message, String hint}) _friendlyErrorDetails(
    AuthException error,
    bool isAr,
  ) {
    final raw = error.message.trim();
    final lower = raw.toLowerCase();

    if (lower.contains('expired') ||
        lower.contains('invalid') ||
        lower.contains('decrypt') ||
        lower.contains('malformed') ||
        lower.contains('token')) {
      return (
        title: isAr ? 'انتهت صلاحية الرابط' : 'Link Expired or Invalid',
        message: isAr
            ? 'رابط إعادة تعيين كلمة المرور غير صالح أو انتهت صلاحيته.'
            : raw,
        hint: isAr
            ? 'يرجى طلب رابط إعادة تعيين جديد من صفحة تسجيل الدخول.'
            : 'Please request a new password reset link from the Sign In screen.',
      );
    }

    if (lower.contains('timed out') ||
        lower.contains('internet') ||
        lower.contains('network') ||
        lower.contains('reach')) {
      return (
        title: isAr ? 'مشكلة في الاتصال' : 'Connection Problem',
        message: isAr ? 'تعذر الاتصال بالخادم حالياً.' : raw,
        hint: isAr
            ? 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.'
            : 'Please check your internet connection and try again.',
      );
    }

    return (
      title: isAr ? 'تعذر تغيير كلمة المرور' : 'Unable to Reset Password',
      message: raw.isNotEmpty
          ? raw
          : (isAr
              ? 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.'
              : 'An unexpected error occurred. Please try again.'),
      hint: isAr
          ? 'يرجى المحاولة مرة أخرى أو طلب رابط جديد.'
          : 'Please try again or request a fresh reset link.',
    );
  }

  Future<void> _showErrorDialog(AuthException error, bool isAr) async {
    final details = _friendlyErrorDetails(error, isAr);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Dialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: EmporaTheme.errorRose.withValues(alpha: 0.10),
                      border: Border.all(
                        color: EmporaTheme.errorRose.withValues(alpha: 0.22),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.gpp_bad_rounded,
                      color: EmporaTheme.errorRose,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    details.title,
                    textAlign: TextAlign.center,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      isHeading: true,
                      fontSize: isAr ? 18 : 19,
                      fontWeight: FontWeight.w800,
                      color: EmporaTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(
                      details.message,
                      textAlign: TextAlign.center,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: EmporaTheme.errorRose,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    details.hint,
                    textAlign: TextAlign.center,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      color: EmporaTheme.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: EmporaTheme.navyMidnight,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isAr ? 'حسناً' : 'Got It',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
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

  Future<void> _submit(bool isAr) async {
    FocusScope.of(context).unfocus();
    setState(() => _attemptedSubmit = true);

    if (!(_formKey.currentState?.validate() ?? false)) {
      HapticFeedback.lightImpact();
      return;
    }

    if (_decodedToken.isEmpty) {
      await _showErrorDialog(
        const AuthException(
          'This password reset link is invalid or incomplete. Please request a new reset link.',
        ),
        isAr,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      final result = await _authService.resetPassword(
        token: _decodedToken,
        newPassword: _newPasswordCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _resetSuccess = true;
        _successMessage = result.message;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      HapticFeedback.heavyImpact();
      await _showErrorDialog(e, isAr);
    }
  }

  InputDecoration _inputDecoration({
    required bool isAr,
    required String hint,
    required IconData prefixIcon,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: EmporaTheme.font(
        isArabic: isAr,
        fontSize: 13.5,
        color: EmporaTheme.textMuted.withValues(alpha: 0.75),
      ),
      filled: true,
      fillColor: EmporaTheme.bgSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      prefixIcon: Icon(
        prefixIcon,
        size: 19,
        color: EmporaTheme.royalBlue.withValues(alpha: 0.85),
      ),
      suffixIcon: IconButton(
        onPressed: _isSubmitting ? null : onToggle,
        icon: Icon(
          obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
          color: EmporaTheme.textMuted,
        ),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.royalBlue, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.errorRose, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.errorRose, width: 1.5),
      ),
      errorMaxLines: 2,
      errorStyle: EmporaTheme.font(
        isArabic: isAr,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: EmporaTheme.errorRose,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;
        final newPwd = _newPasswordCtrl.text;
        final score = _passwordStrengthScore(newPwd);
        final strengthColor = _strengthColor(score);

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: Colors.white,
            body: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 260,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          EmporaTheme.navyMidnight.withValues(alpha: 0.06),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 36),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          children: [
                            const Empora3DLogoHeader(
                              size: 102,
                              showWordmark: true,
                            ),
                            const SizedBox(height: 26),
                            Container(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                26,
                                24,
                                24,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: EmporaTheme.borderSubtle,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: EmporaTheme.navyDeep
                                        .withValues(alpha: 0.06),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: _resetSuccess
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Center(
                                          child: Container(
                                            width: 68,
                                            height: 68,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: const Color(0xFF15803D)
                                                  .withValues(alpha: 0.10),
                                              border: Border.all(
                                                color: const Color(0xFF15803D)
                                                    .withValues(alpha: 0.25),
                                                width: 1.5,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.verified_user_rounded,
                                              color: Color(0xFF15803D),
                                              size: 36,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          isAr
                                              ? 'تم تغيير كلمة المرور بنجاح'
                                              : 'Password Updated!',
                                          textAlign: TextAlign.center,
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            isHeading: true,
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            color: EmporaTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          isAr
                                              ? 'يمكنك الآن تسجيل الدخول إلى JCOP 360 HR باستخدام كلمة المرور الجديدة.'
                                              : (_successMessage.isNotEmpty
                                                  ? _successMessage
                                                  : 'Your password has been updated. You can now sign in with your new password.'),
                                          textAlign: TextAlign.center,
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            fontSize: 13.5,
                                            color: EmporaTheme.textSecondary,
                                            height: 1.45,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        SizedBox(
                                          height: 50,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient:
                                                  EmporaTheme.buttonGradient,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: EmporaTheme.goldPrimary
                                                    .withValues(alpha: 0.72),
                                                width: 1.15,
                                              ),
                                            ),
                                            child: ElevatedButton.icon(
                                              onPressed: () {
                                                Navigator.of(context)
                                                    .pushNamedAndRemoveUntil(
                                                  '/',
                                                  (_) => false,
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.login_rounded,
                                                size: 18,
                                                color: EmporaTheme.goldLight,
                                              ),
                                              label: Text(
                                                isAr
                                                    ? 'تسجيل الدخول'
                                                    : 'Sign In to Jcop360',
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.transparent,
                                                shadowColor: Colors.transparent,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Form(
                                      key: _formKey,
                                      autovalidateMode: _attemptedSubmit
                                          ? AutovalidateMode.onUserInteraction
                                          : AutovalidateMode.disabled,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            isAr
                                                ? 'تعيين كلمة مرور جديدة'
                                                : 'Set New Password',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              isHeading: true,
                                              fontSize: 22,
                                              fontWeight: FontWeight.w800,
                                              color: EmporaTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            isAr
                                                ? 'أدخل كلمة المرور الجديدة لحسابك في JCOP 360 HR.'
                                                : 'Create a strong new password for your JCOP 360 HR account.',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 13.5,
                                              color: EmporaTheme.textMuted,
                                              height: 1.45,
                                            ),
                                          ),
                                          const SizedBox(height: 22),

                                          Text(
                                            isAr
                                                ? 'كلمة المرور الجديدة'
                                                : 'NEW PASSWORD',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: isAr ? 0 : 0.45,
                                              color: EmporaTheme.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          TextFormField(
                                            controller: _newPasswordCtrl,
                                            obscureText: _obscureNew,
                                            enabled: !_isSubmitting,
                                            textInputAction:
                                                TextInputAction.next,
                                            onChanged: (_) => setState(() {}),
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: EmporaTheme.textPrimary,
                                            ),
                                            decoration: _inputDecoration(
                                              isAr: isAr,
                                              hint: isAr
                                                  ? 'أدخل كلمة المرور الجديدة'
                                                  : 'Enter your new password',
                                              prefixIcon:
                                                  Icons.vpn_key_outlined,
                                              obscure: _obscureNew,
                                              onToggle: () => setState(
                                                () =>
                                                    _obscureNew = !_obscureNew,
                                              ),
                                            ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.isEmpty) {
                                                return isAr
                                                    ? 'يرجى إدخال كلمة المرور الجديدة'
                                                    : 'Please enter a new password';
                                              }
                                              if (value.length < 6) {
                                                return isAr
                                                    ? 'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل'
                                                    : 'Password must be at least 6 characters';
                                              }
                                              return null;
                                            },
                                          ),

                                          if (newPwd.isNotEmpty) ...[
                                            const SizedBox(height: 10),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Row(
                                                    children: List.generate(
                                                      4,
                                                      (idx) {
                                                        final active =
                                                            idx < score;
                                                        return Expanded(
                                                          child:
                                                              AnimatedContainer(
                                                            duration:
                                                                const Duration(
                                                              milliseconds: 220,
                                                            ),
                                                            height: 4.5,
                                                            margin:
                                                                EdgeInsets.only(
                                                              right: idx < 3
                                                                  ? 5
                                                                  : 0,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: active
                                                                  ? strengthColor
                                                                  : EmporaTheme
                                                                      .borderSubtle,
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                10,
                                                              ),
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  _strengthLabel(score, isAr),
                                                  style: EmporaTheme.font(
                                                    isArabic: isAr,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: strengthColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],

                                          const SizedBox(height: 16),

                                          Text(
                                            isAr
                                                ? 'تأكيد كلمة المرور الجديدة'
                                                : 'CONFIRM NEW PASSWORD',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: isAr ? 0 : 0.45,
                                              color: EmporaTheme.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          TextFormField(
                                            controller: _confirmPasswordCtrl,
                                            obscureText: _obscureConfirm,
                                            enabled: !_isSubmitting,
                                            textInputAction:
                                                TextInputAction.done,
                                            onFieldSubmitted: (_) =>
                                                _submit(isAr),
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: EmporaTheme.textPrimary,
                                            ),
                                            decoration: _inputDecoration(
                                              isAr: isAr,
                                              hint: isAr
                                                  ? 'أعد إدخال كلمة المرور الجديدة'
                                                  : 'Re-enter your new password',
                                              prefixIcon:
                                                  Icons.verified_outlined,
                                              obscure: _obscureConfirm,
                                              onToggle: () => setState(
                                                () => _obscureConfirm =
                                                    !_obscureConfirm,
                                              ),
                                            ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.isEmpty) {
                                                return isAr
                                                    ? 'يرجى تأكيد كلمة المرور الجديدة'
                                                    : 'Please confirm your new password';
                                              }
                                              if (value !=
                                                  _newPasswordCtrl.text) {
                                                return isAr
                                                    ? 'كلمتا المرور غير متطابقتين'
                                                    : 'Passwords do not match';
                                              }
                                              return null;
                                            },
                                          ),

                                          const SizedBox(height: 24),

                                          SizedBox(
                                            height: 52,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                gradient:
                                                    EmporaTheme.buttonGradient,
                                                borderRadius:
                                                    BorderRadius.circular(15),
                                                border: Border.all(
                                                  color: EmporaTheme.goldPrimary
                                                      .withValues(alpha: 0.72),
                                                  width: 1.15,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: EmporaTheme.navyDeep
                                                        .withValues(
                                                      alpha: 0.22,
                                                    ),
                                                    blurRadius: 14,
                                                    offset: const Offset(0, 6),
                                                  ),
                                                ],
                                              ),
                                              child: ElevatedButton(
                                                onPressed: _isSubmitting
                                                    ? null
                                                    : () => _submit(isAr),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  disabledBackgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      15,
                                                    ),
                                                  ),
                                                ),
                                                child: _isSubmitting
                                                    ? const SizedBox(
                                                        width: 22,
                                                        height: 22,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2.3,
                                                          valueColor:
                                                              AlwaysStoppedAnimation<
                                                                  Color>(
                                                            Colors.white,
                                                          ),
                                                        ),
                                                      )
                                                    : Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          const Icon(
                                                            Icons
                                                                .lock_reset_rounded,
                                                            size: 19,
                                                            color: EmporaTheme
                                                                .goldLight,
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Text(
                                                            isAr
                                                                ? 'تغيير كلمة المرور'
                                                                : 'Reset Password',
                                                            style: EmporaTheme
                                                                .font(
                                                              isArabic: isAr,
                                                              fontSize: 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color:
                                                                  Colors.white,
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
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
