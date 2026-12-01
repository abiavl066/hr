import 'package:flutter/material.dart';
import '../l10n/app_language.dart';
import '../theme/empora_theme.dart';

class Empora3DLogoHeader extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool compact;
  final String? subtitleText;

  const Empora3DLogoHeader({
    super.key,
    this.size = 116,
    this.showWordmark = true,
    this.compact = false,
    this.subtitleText,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final strings = AppStrings(lang);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // JCOP360 Gold-Beveled Squircle Logo Image
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.28),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.28),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: const Color(0xFF07152B).withValues(alpha: 0.20),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(size * 0.28),
                child: Image.asset(
                  'assets/images/jcop360_app_icon.png',
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
            if (showWordmark) ...[
              SizedBox(height: compact ? 12 : 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'JCOP ',
                          style: EmporaTheme.font(
                            isArabic: false,
                            isHeading: true,
                            fontSize: compact ? 26 : 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: const Color(0xFF07152B),
                          ),
                        ),
                        TextSpan(
                          text: '360',
                          style: EmporaTheme.font(
                            isArabic: false,
                            isHeading: true,
                            fontSize: compact ? 26 : 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: const Color(0xFFD4AF37),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      gradient: EmporaTheme.goldGradient,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      'HR',
                      style: EmporaTheme.font(
                        isArabic: false,
                        isHeading: true,
                        fontSize: compact ? 11 : 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: const Color(0xFFFAF6EC),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFD4AF37),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      subtitleText ?? strings.subtitle,
                      style: EmporaTheme.font(
                        isArabic: strings.isAr,
                        isHeading: true,
                        fontSize: strings.isAr ? 12.5 : 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: strings.isAr ? 0 : 1.5,
                        color: const Color(0xFF07152B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
