import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

class ChangePasswordSection extends StatefulWidget {
  final AuthService authService;
  final String accessToken;
  final bool isArabic;
  final VoidCallback onPasswordChanged;

  const ChangePasswordSection({
    super.key,
    required this.authService,
    required this.accessToken,
    required this.isArabic,
    required this.onPasswordChanged,
  });

  @override
  State<ChangePasswordSection> createState() => _ChangePasswordSectionState();
}

class _ChangePasswordSectionState extends State<ChangePasswordSection> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  bool _hasAttemptedSubmit = false;

  @override
  void dispose() {
    _currentPasswordCtrl.dispose();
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

  ({String title, String message, String hint, bool isSessionExpired})
      _friendlyErrorDetails(
    AuthException error,
    bool isAr,
  ) {
    final raw = error.message.trim();
    final lower = raw.toLowerCase();

    if (lower.contains('current password is incorrect') ||
        lower.contains('incorrect password') ||
        lower.contains('wrong password') ||
        lower.contains('invalid current password')) {
      return (
        title: isAr ? 'كلمة المرور الحالية غير صحيحة' : 'Incorrect Current Password',
        message: isAr
            ? 'كلمة المرور الحالية التي أدخلتها غير مطابقة لحسابك.'
            : raw,
        hint: isAr
            ? 'يرجى التأكد من كلمة المرور الحالية والمحاولة مرة أخرى.'
            : 'Please double-check your current password and try again.',
        isSessionExpired: false,
      );
    }

    if (error.statusCode == 401 ||
        lower.contains('unauthorized') ||
        lower.contains('jwt expired') ||
        lower.contains('session expired')) {
      return (
        title: isAr ? 'انتهت صلاحية الجلسة' : 'Session Expired',
        message: isAr
            ? 'انتهت صلاحية جلسة تسجيل الدخول الخاصة بك.'
            : 'Your login session has expired.',
        hint: isAr
            ? 'اضغط أدناه لتسجيل الدخول مجدداً ثم قم بتغيير كلمة المرور.'
            : 'Tap below to sign in again with a fresh session, then update your password.',
        isSessionExpired: true,
      );
    }

    if (lower.contains('same as') || lower.contains('different')) {
      return (
        title: isAr ? 'كلمة مرور غير صالحة' : 'Choose a Different Password',
        message: isAr
            ? 'يجب أن تكون كلمة المرور الجديدة مختلفة عن كلمة المرور الحالية.'
            : raw,
        hint: isAr
            ? 'أدخل كلمة مرور جديدة لم تستخدمها حالياً.'
            : 'Please enter a new password you are not currently using.',
        isSessionExpired: false,
      );
    }

    if (lower.contains('timed out') ||
        lower.contains('internet') ||
        lower.contains('network') ||
        lower.contains('reach')) {
      return (
        title: isAr ? 'مشكلة في الاتصال' : 'Connection Problem',
        message: isAr
            ? 'تعذر الاتصال بالخادم لتحديث كلمة المرور.'
            : raw,
        hint: isAr
            ? 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.'
            : 'Check your internet connection and try again.',
        isSessionExpired: false,
      );
    }

    return (
      title: isAr ? 'تعذر تحديث كلمة المرور' : 'Unable to Update Password',
      message: raw.isNotEmpty
          ? raw
          : (isAr
              ? 'حدث خطأ غير متوقع أثناء تحديث كلمة المرور.'
              : 'An unexpected error occurred while updating your password.'),
      hint: isAr
          ? 'يرجى مراجعة البيانات المدخلة والمحاولة مرة أخرى.'
          : 'Please review your entries and try again.',
      isSessionExpired: false,
    );
  }

  Future<void> _showErrorAlert(AuthException error) async {
    final isAr = widget.isArabic;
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
                      border: Border.all(
                        color: const Color(0xFFFECACA),
                      ),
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
                      onPressed: () {
                        Navigator.of(dialogCtx).pop();
                        if (details.isSessionExpired && mounted) {
                          widget.onPasswordChanged();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: EmporaTheme.navyMidnight,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        details.isSessionExpired
                            ? (isAr ? 'تسجيل الدخول مجدداً' : 'Sign In Again')
                            : (isAr
                                ? 'حسناً، سأحاول مجدداً'
                                : 'Got It, Try Again'),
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

  Future<void> _showSuccessAlert(String serverMessage) async {
    final isAr = widget.isArabic;
    final displayMsg = isAr
        ? 'تم تغيير كلمة المرور بنجاح. يرجى تسجيل الدخول مرة أخرى باستخدام كلمة المرور الجديدة.'
        : serverMessage;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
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
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF15803D).withValues(alpha: 0.10),
                      border: Border.all(
                        color: const Color(0xFF15803D).withValues(alpha: 0.25),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: Color(0xFF15803D),
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isAr ? 'تم تحديث كلمة المرور' : 'Password Updated',
                    textAlign: TextAlign.center,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      isHeading: true,
                      fontSize: isAr ? 19 : 20,
                      fontWeight: FontWeight.w800,
                      color: EmporaTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    displayMsg,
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
                    width: double.infinity,
                    height: 48,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: EmporaTheme.buttonGradient,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: EmporaTheme.goldPrimary.withValues(alpha: 0.7),
                          width: 1.1,
                        ),
                      ),
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                        icon: const Icon(
                          Icons.login_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        label: Text(
                          isAr ? 'تسجيل الدخول مجدداً' : 'Sign In Again',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 14,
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
              ),
            ),
          ),
        );
      },
    );

    if (mounted) {
      widget.onPasswordChanged();
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _hasAttemptedSubmit = true);

    if (!(_formKey.currentState?.validate() ?? false)) {
      HapticFeedback.lightImpact();
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      final result = await widget.authService.changePassword(
        accessToken: widget.accessToken,
        currentPassword: _currentPasswordCtrl.text,
        newPassword: _newPasswordCtrl.text,
      );

      if (!mounted) return;
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      setState(() {
        _isSubmitting = false;
        _hasAttemptedSubmit = false;
      });

      await _showSuccessAlert(result.message);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      HapticFeedback.heavyImpact();
      await _showErrorAlert(e);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      HapticFeedback.heavyImpact();
      await _showErrorAlert(
        const AuthException(
          'Unable to update your password right now. Please try again.',
        ),
      );
    }
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData prefixIcon,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
    required String? Function(String?) validator,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onChanged,
    VoidCallback? onFieldSubmitted,
  }) {
    final isAr = widget.isArabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: isAr ? 0 : 0.4,
            color: EmporaTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          enabled: !_isSubmitting,
          textInputAction: textInputAction,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted != null ? (_) => onFieldSubmitted() : null,
          validator: validator,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: EmporaTheme.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 13.5,
              color: EmporaTheme.textMuted.withValues(alpha: 0.75),
            ),
            filled: true,
            fillColor: EmporaTheme.bgSurface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            prefixIcon: Icon(
              prefixIcon,
              size: 19,
              color: EmporaTheme.royalBlue.withValues(alpha: 0.85),
            ),
            suffixIcon: IconButton(
              onPressed: _isSubmitting ? null : onToggleVisibility,
              tooltip: obscureText
                  ? (isAr ? 'إظهار كلمة المرور' : 'Show password')
                  : (isAr ? 'إخفاء كلمة المرور' : 'Hide password'),
              icon: Icon(
                obscureText
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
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
              borderSide: const BorderSide(
                color: EmporaTheme.royalBlue,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: EmporaTheme.errorRose,
                width: 1.2,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: EmporaTheme.errorRose,
                width: 1.5,
              ),
            ),
            errorMaxLines: 2,
            errorStyle: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: EmporaTheme.errorRose,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final newPwd = _newPasswordCtrl.text;
    final score = _passwordStrengthScore(newPwd);
    final strengthColor = _strengthColor(score);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: EmporaTheme.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: EmporaTheme.navyDeep.withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: _hasAttemptedSubmit
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row matching _ExecutiveSectionCard
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        EmporaTheme.navyMidnight.withValues(alpha: 0.12),
                        EmporaTheme.royalBlue.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: EmporaTheme.royalBlue.withValues(alpha: 0.18),
                    ),
                  ),
                  child: const Icon(
                    Icons.lock_reset_rounded,
                    color: EmporaTheme.navyMidnight,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'تغيير كلمة المرور' : 'Change Password',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          isHeading: true,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: EmporaTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? 'قم بتحديث كلمة المرور لحماية حسابك'
                            : 'Keep your HR account protected',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11.5,
                          color: EmporaTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: EmporaTheme.goldPrimary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: EmporaTheme.goldPrimary.withValues(alpha: 0.38),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        size: 13,
                        color: EmporaTheme.goldDark,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAr ? 'الأمان' : 'Security',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: EmporaTheme.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            Divider(
              height: 1,
              color: EmporaTheme.borderSubtle.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 18),

            // Current Password
            _buildPasswordField(
              controller: _currentPasswordCtrl,
              label: isAr ? 'كلمة المرور الحالية' : 'CURRENT PASSWORD',
              hint: isAr
                  ? 'أدخل كلمة المرور الحالية'
                  : 'Enter your current password',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: _obscureCurrent,
              onToggleVisibility: () =>
                  setState(() => _obscureCurrent = !_obscureCurrent),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return isAr
                      ? 'يرجى إدخال كلمة المرور الحالية'
                      : 'Please enter your current password';
                }
                return null;
              },
            ),

            const SizedBox(height: 14),

            // New Password
            _buildPasswordField(
              controller: _newPasswordCtrl,
              label: isAr ? 'كلمة المرور الجديدة' : 'NEW PASSWORD',
              hint: isAr
                  ? 'أدخل كلمة المرور الجديدة'
                  : 'Enter a strong new password',
              prefixIcon: Icons.vpn_key_outlined,
              obscureText: _obscureNew,
              onToggleVisibility: () =>
                  setState(() => _obscureNew = !_obscureNew),
              onChanged: (_) => setState(() {}),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return isAr
                      ? 'يرجى إدخال كلمة المرور الجديدة'
                      : 'Please enter a new password';
                }
                if (value.length < 6) {
                  return isAr
                      ? 'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل'
                      : 'New password must be at least 6 characters';
                }
                if (value == _currentPasswordCtrl.text) {
                  return isAr
                      ? 'يجب أن تختلف كلمة المرور الجديدة عن الحالية'
                      : 'New password must be different from current password';
                }
                return null;
              },
            ),

            // Live Password Strength Meter
            if (newPwd.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: List.generate(4, (idx) {
                        final active = idx < score;
                        return Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            height: 4.5,
                            margin: EdgeInsets.only(right: idx < 3 ? 5 : 0),
                            decoration: BoxDecoration(
                              color: active
                                  ? strengthColor
                                  : EmporaTheme.borderSubtle,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        );
                      }),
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

            const SizedBox(height: 14),

            // Confirm New Password
            _buildPasswordField(
              controller: _confirmPasswordCtrl,
              label: isAr ? 'تأكيد كلمة المرور الجديدة' : 'CONFIRM NEW PASSWORD',
              hint: isAr
                  ? 'أعد إدخال كلمة المرور الجديدة'
                  : 'Re-enter your new password',
              prefixIcon: Icons.verified_outlined,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onToggleVisibility: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
              onFieldSubmitted: _submit,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return isAr
                      ? 'يرجى تأكيد كلمة المرور الجديدة'
                      : 'Please confirm your new password';
                }
                if (value != _newPasswordCtrl.text) {
                  return isAr
                      ? 'كلمتا المرور غير متطابقتين'
                      : 'Passwords do not match';
                }
                return null;
              },
            ),

            const SizedBox(height: 18),

            // Subtle security notice
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: EmporaTheme.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: EmporaTheme.borderSubtle.withValues(alpha: 0.9),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: EmporaTheme.royalBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'بعد تغيير كلمة المرور سيُطلب منك تسجيل الدخول مرة أخرى.'
                          : 'You will be asked to sign in again after updating your password.',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: EmporaTheme.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Stunning Midnight Navy + Gold Rim Submit Button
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
                  boxShadow: [
                    BoxShadow(
                      color: EmporaTheme.navyDeep.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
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
                              Icons.lock_rounded,
                              size: 18,
                              color: EmporaTheme.goldLight,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isAr ? 'تحديث كلمة المرور' : 'Update Password',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 14.5,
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
      ),
    );
  }
}
