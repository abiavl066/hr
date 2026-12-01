import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';
import '../widgets/change_password_section.dart';

class ChangePasswordScreen extends StatelessWidget {
  final AuthService authService;
  final String accessToken;
  final bool isArabic;
  final VoidCallback onPasswordChanged;

  const ChangePasswordScreen({
    super.key,
    required this.authService,
    required this.accessToken,
    required this.isArabic,
    required this.onPasswordChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: EmporaTheme.bgSurface,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          centerTitle: true,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: EmporaTheme.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: EmporaTheme.borderSubtle),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: EmporaTheme.navyMidnight,
              ),
            ),
          ),
          title: Text(
            isArabic ? 'تغيير كلمة المرور' : 'Change Password',
            style: EmporaTheme.font(
              isArabic: isArabic,
              isHeading: true,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: EmporaTheme.textPrimary,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(
              height: 1,
              color: EmporaTheme.borderSubtle.withValues(alpha: 0.8),
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Executive Midnight Navy Security Hero Banner
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: EmporaTheme.brandGradient,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: EmporaTheme.goldPrimary.withValues(alpha: 0.45),
                      width: 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.navyDeep.withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: EmporaTheme.goldPrimary.withValues(alpha: 0.16),
                          border: Border.all(
                            color: EmporaTheme.goldLight.withValues(alpha: 0.55),
                            width: 1.3,
                          ),
                        ),
                        child: const Icon(
                          Icons.shield_rounded,
                          color: EmporaTheme.goldLight,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isArabic
                                  ? 'حماية حسابك الوظيفي'
                                  : 'Account Security',
                              style: EmporaTheme.font(
                                isArabic: isArabic,
                                isHeading: true,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isArabic
                                  ? 'استخدم كلمة مرور قوية ومختلفة لحماية بياناتك.'
                                  : 'Use a strong, unique password to keep your HR portal secure.',
                              style: EmporaTheme.font(
                                isArabic: isArabic,
                                fontSize: 12.5,
                                color: Colors.white.withValues(alpha: 0.80),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                // Change Password Form Card
                ChangePasswordSection(
                  authService: authService,
                  accessToken: accessToken,
                  isArabic: isArabic,
                  onPasswordChanged: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                    onPasswordChanged();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
