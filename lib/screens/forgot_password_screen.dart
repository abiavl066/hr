import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_language.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';
import '../widgets/empora_3d_logo.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final AuthService? authService;
  final String? initialEmail;

  const ForgotPasswordScreen({
    super.key,
    this.authService,
    this.initialEmail,
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final AuthService _authService;
  final _emailFormKey = GlobalKey<FormState>();
  late final TextEditingController _emailCtrl;

  bool _isSubmitting = false;
  bool _attemptedSubmit = false;
  bool _linkSent = false;
  String _serverSuccessMessage = '';

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _emailCtrl = TextEditingController(text: widget.initialEmail?.trim() ?? '');
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  ({String title, String message, String hint}) _friendlyErrorDetails(
    AuthException error,
    bool isAr,
  ) {
    final raw = error.message.trim();
    final lower = raw.toLowerCase();

    if (lower.contains('email not found') ||
        lower.contains('user not found') ||
        lower.contains('no user')) {
      return (
        title: isAr ? 'البريد الإلكتروني غير مسجل' : 'Email Not Found',
        message: isAr
            ? 'لم نتمكن من العثور على حساب مرتبط بهذا البريد الإلكتروني.'
            : raw,
        hint: isAr
            ? 'يرجى التأكد من البريد الإلكتروني الوظيفي والمحاولة مرة أخرى.'
            : 'Please double-check your work email address and try again.',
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
      title: isAr ? 'تعذر إرسال الرابط' : 'Unable to Send Reset Link',
      message: raw.isNotEmpty
          ? raw
          : (isAr
              ? 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.'
              : 'An unexpected error occurred. Please try again.'),
      hint: isAr
          ? 'يرجى مراجعة البريد الإلكتروني والمحاولة مرة أخرى.'
          : 'Please verify your email address and try again.',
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

  Future<void> _submitForgotPassword(bool isAr) async {
    FocusScope.of(context).unfocus();
    setState(() => _attemptedSubmit = true);

    if (!(_emailFormKey.currentState?.validate() ?? false)) {
      HapticFeedback.lightImpact();
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      final result = await _authService.forgotPassword(
        email: _emailCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _linkSent = true;
        _serverSuccessMessage = result.message;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      HapticFeedback.heavyImpact();
      await _showErrorDialog(e, isAr);
    }
  }

  Widget _buildEmailFormCard(bool isAr) {
    return Form(
      key: _emailFormKey,
      autovalidateMode: _attemptedSubmit
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isAr ? 'نسيت كلمة المرور؟' : 'Forgot Password?',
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
                ? 'أدخل بريدك الإلكتروني الوظيفي وسنرسل لك رابطاً آمناً لإعادة تعيين كلمة المرور.'
                : 'Enter your registered work email and we will send you a secure password reset link.',
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 13.5,
              color: EmporaTheme.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          Text(
            isAr ? 'البريد الإلكتروني الوظيفي' : 'WORK EMAIL ADDRESS',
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
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            textDirection: TextDirection.ltr,
            enabled: !_isSubmitting,
            onFieldSubmitted: (_) => _submitForgotPassword(isAr),
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: EmporaTheme.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: isAr ? 'name@company.com' : 'Enter your work email',
              hintStyle: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 13.5,
                color: EmporaTheme.textMuted.withValues(alpha: 0.75),
              ),
              filled: true,
              fillColor: EmporaTheme.bgSurface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              prefixIcon: Icon(
                Icons.alternate_email_rounded,
                size: 19,
                color: EmporaTheme.royalBlue.withValues(alpha: 0.85),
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
                borderSide:
                    const BorderSide(color: EmporaTheme.royalBlue, width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: EmporaTheme.errorRose, width: 1.2),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    const BorderSide(color: EmporaTheme.errorRose, width: 1.5),
              ),
              errorMaxLines: 2,
              errorStyle: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: EmporaTheme.errorRose,
              ),
            ),
            validator: (value) {
              final v = value?.trim() ?? '';
              if (v.isEmpty) {
                return isAr
                    ? 'يرجى إدخال البريد الإلكتروني'
                    : 'Please enter your email address';
              }
              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
                return isAr
                    ? 'يرجى إدخال بريد إلكتروني صحيح'
                    : 'Please enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: EmporaTheme.buttonGradient,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: EmporaTheme.goldPrimary.withValues(alpha: 0.72),
                  width: 1.15,
                ),
                boxShadow: [
                  BoxShadow(
                    color: EmporaTheme.navyDeep.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed:
                    _isSubmitting ? null : () => _submitForgotPassword(isAr),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.send_rounded,
                            size: 18,
                            color: EmporaTheme.goldLight,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isAr
                                ? 'إرسال رابط إعادة التعيين'
                                : 'Send Reset Link',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckEmailCard(bool isAr) {
    final email = _emailCtrl.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF15803D).withValues(alpha: 0.10),
              border: Border.all(
                color: const Color(0xFF15803D).withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.mark_email_read_rounded,
              color: Color(0xFF15803D),
              size: 34,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          isAr ? 'تحقق من بريدك الإلكتروني' : 'Check Your Email',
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Text(
            isAr
                ? 'تم إرسال رابط إعادة تعيين كلمة المرور إلى $email'
                : '${_serverSuccessMessage.isNotEmpty ? _serverSuccessMessage : "Reset link sent to your email"}\n$email',
            textAlign: TextAlign.center,
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF166534),
              height: 1.45,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isAr
              ? 'افتح رسالة JCOP360 HR واضغط على رابط "Reset Password" لتعيين كلمة مرور جديدة. ينتهي صلاحية الرابط خلال ساعة واحدة.'
              : 'Open the email from JCOP360 HR and tap "Reset Password" to set your new password. The link will expire in 1 hour.',
          textAlign: TextAlign.center,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 13,
            color: EmporaTheme.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 50,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: EmporaTheme.buttonGradient,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: EmporaTheme.goldPrimary.withValues(alpha: 0.72),
                width: 1.15,
              ),
            ),
            child: ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(email),
              icon: const Icon(
                Icons.login_rounded,
                size: 18,
                color: EmporaTheme.goldLight,
              ),
              label: Text(
                isAr ? 'العودة لتسجيل الدخول' : 'Back to Sign In',
                style: EmporaTheme.font(
                  isArabic: isAr,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;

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
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: EmporaTheme.borderSubtle,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 16,
                                  color: EmporaTheme.navyMidnight,
                                ),
                              ),
                            ),
                            const Spacer(),
                            LanguageFlagButton(
                              controller: appLanguageController,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(22, 10, 22, 32),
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
                                    child: AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      child: _linkSent
                                          ? KeyedSubtree(
                                              key: const ValueKey('sent'),
                                              child: _buildCheckEmailCard(isAr),
                                            )
                                          : KeyedSubtree(
                                              key: const ValueKey('form'),
                                              child: _buildEmailFormCard(isAr),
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
              ],
            ),
          ),
        );
      },
    );
  }
}
