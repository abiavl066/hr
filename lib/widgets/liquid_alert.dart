import 'dart:ui';
import 'package:flutter/material.dart';

enum LiquidAlertType { success, error, warning, info }

class LiquidAlert {
  static void show(
    BuildContext context, {
    required String message,
    String? title,
    LiquidAlertType type = LiquidAlertType.info,
    bool isArabic = false,
    Duration duration = const Duration(seconds: 4),
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => _LiquidAlertWidget(
        title: title,
        message: message,
        type: type,
        isArabic: isArabic,
        onDismiss: () => entry.remove(),
      ),
    );

    overlay.insert(entry);
    Future.delayed(duration, () {
      if (entry.mounted) {
        entry.remove();
      }
    });
  }

  static void success(BuildContext context, {required String message, String? title, bool isArabic = false}) {
    show(context, message: message, title: title, type: LiquidAlertType.success, isArabic: isArabic);
  }

  static void error(BuildContext context, {required String message, String? title, bool isArabic = false}) {
    show(context, message: message, title: title, type: LiquidAlertType.error, isArabic: isArabic);
  }

  static void warning(BuildContext context, {required String message, String? title, bool isArabic = false}) {
    show(context, message: message, title: title, type: LiquidAlertType.warning, isArabic: isArabic);
  }

  static void info(BuildContext context, {required String message, String? title, bool isArabic = false}) {
    show(context, message: message, title: title, type: LiquidAlertType.info, isArabic: isArabic);
  }
}

class _LiquidAlertWidget extends StatefulWidget {
  final String? title;
  final String message;
  final LiquidAlertType type;
  final bool isArabic;
  final VoidCallback onDismiss;

  const _LiquidAlertWidget({
    this.title,
    required this.message,
    required this.type,
    required this.isArabic,
    required this.onDismiss,
  });

  @override
  State<_LiquidAlertWidget> createState() => _LiquidAlertWidgetState();
}

class _LiquidAlertWidgetState extends State<_LiquidAlertWidget> with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
    _fade = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, -0.6), end: Offset.zero).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic),
    );
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    await _animCtrl.reverse();
    widget.onDismiss();
  }

  Color get _baseColor {
    switch (widget.type) {
      case LiquidAlertType.success:
        return const Color(0xFF10B981); // Emerald
      case LiquidAlertType.error:
        return const Color(0xFFEF4444); // Crimson
      case LiquidAlertType.warning:
        return const Color(0xFFF59E0B); // Amber
      case LiquidAlertType.info:
        return const Color(0xFF0D9488); // Teal
    }
  }

  IconData get _icon {
    switch (widget.type) {
      case LiquidAlertType.success:
        return Icons.check_circle_rounded;
      case LiquidAlertType.error:
        return Icons.error_rounded;
      case LiquidAlertType.warning:
        return Icons.warning_rounded;
      case LiquidAlertType.info:
        return Icons.info_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned(
      top: media.padding.top + 16,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: SlideTransition(
          position: _slide,
          child: FadeTransition(
            opacity: _fade,
            child: Directionality(
              textDirection: widget.isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                _baseColor.withValues(alpha: 0.25),
                                Colors.black.withValues(alpha: 0.85),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.95),
                                _baseColor.withValues(alpha: 0.12),
                              ],
                      ),
                      border: Border.all(
                        color: _baseColor.withValues(alpha: 0.45),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _baseColor.withValues(alpha: 0.22),
                          blurRadius: 20,
                          spreadRadius: 2,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _baseColor.withValues(alpha: 0.18),
                            border: Border.all(color: _baseColor.withValues(alpha: 0.4)),
                          ),
                          child: Icon(_icon, color: _baseColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.title != null) ...[
                                Text(
                                  widget.title!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: _baseColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              Text(
                                widget.message,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.3,
                                  color: isDark ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _close,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.grey.withValues(alpha: 0.15),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: isDark ? Colors.white70 : Colors.black54,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

