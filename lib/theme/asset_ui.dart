import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/empora_theme.dart';

// ── App bar ─────────────────────────────────────────────────

PreferredSizeWidget assetAppBar(
  String title, {
  List<Widget>? actions,
  bool isArabic = false,
}) => AppBar(
  backgroundColor: EmporaTheme.navyDeep,
  foregroundColor: Colors.white,
  elevation: 0,
  systemOverlayStyle: SystemUiOverlayStyle.light,
  flexibleSpace: Container(
    decoration: const BoxDecoration(gradient: EmporaTheme.liquidHeroGradient),
  ),
  title: Text(
    title,
    style: EmporaTheme.font(
      isArabic: isArabic,
      isHeading: true,
      color: Colors.white,
      fontWeight: FontWeight.w700,
    ),
  ),
  actions: actions,
);

// ── Input decoration ────────────────────────────────────────

InputDecoration assetInput(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  filled: true,
  fillColor: EmporaTheme.bgInput,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: EmporaTheme.borderSubtle),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: EmporaTheme.goldPrimary, width: 1.5),
  ),
);

// ── Validators & snackbar ───────────────────────────────────

String? requiredField(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Required' : null;

void showAssetSnack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

// ── Date picker (returns yyyy-MM-dd) ────────────────────────

Future<String?> pickApiDate(BuildContext context, {String? current}) async {
  final picked = await showDatePicker(
    context: context,
    initialDate:
        (current != null ? DateTime.tryParse(current) : null) ?? DateTime.now(),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
    builder: (ctx, child) => Theme(
      data: Theme.of(ctx).copyWith(
        colorScheme: const ColorScheme.light(
          primary: EmporaTheme.navyMidnight,
          secondary: EmporaTheme.goldPrimary,
        ),
      ),
      child: child!,
    ),
  );
  return picked?.toIso8601String().split('T').first;
}

// ── Confirm dialog ──────────────────────────────────────────

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            confirmLabel,
            style: TextStyle(
              color: danger ? EmporaTheme.errorRose : EmporaTheme.navyMidnight,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}

// ── Card surface ────────────────────────────────────────────

class AssetSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const AssetSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: EmporaTheme.bgCard,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: EmporaTheme.borderSubtle),
      boxShadow: [
        BoxShadow(
          color: EmporaTheme.navyDeep.withValues(alpha: 0.05),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

// ── Label / value row ───────────────────────────────────────

class InfoRow extends StatelessWidget {
  final String label;
  final dynamic value;
  final bool isArabic;

  const InfoRow({
    super.key,
    required this.label,
    this.value,
    this.isArabic = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = value?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: EmporaTheme.font(
                isArabic: isArabic,
                color: EmporaTheme.textMuted,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text.isEmpty ? '—' : text,
              style: EmporaTheme.font(
                isArabic: isArabic,
                color: EmporaTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Date field (tap to pick) ────────────────────────────────

class ApiDateField extends StatelessWidget {
  final String label;
  final String? value;
  final ValueChanged<String> onChanged;

  const ApiDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () async {
      final d = await pickApiDate(context, current: value);
      if (d != null) onChanged(d);
    },
    child: InputDecorator(
      decoration: assetInput(label),
      child: Text(
        value ?? '—',
        style: EmporaTheme.font(color: EmporaTheme.textPrimary, fontSize: 15),
      ),
    ),
  );
}

// ── Gold CTA button ─────────────────────────────────────────

class GoldButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final bool isArabic;
  final VoidCallback? onPressed;

  const GoldButton({
    super.key,
    required this.label,
    this.icon = Icons.check,
    this.loading = false,
    this.isArabic = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: EmporaTheme.buttonGradient,
        borderRadius: BorderRadius.circular(14),
        border: EmporaTheme.goldBorder,
        boxShadow: [
          BoxShadow(
            color: EmporaTheme.navyDeep.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: loading ? null : onPressed,
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: EmporaTheme.goldPrimary,
                ),
              )
            : Icon(icon, color: EmporaTheme.goldLight, size: 18),
        label: Text(
          label,
          style: EmporaTheme.font(
            isArabic: isArabic,
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
    ),
  );
}
