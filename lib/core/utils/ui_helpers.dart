import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../errors/app_error.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// أدوات مساعدة للتنبيهات والحوارات مع هوية بصرية أنيقة واستجابة لمسية (Haptic).
class AppFeedback {
  AppFeedback._();

  static void success(BuildContext context, String message) =>
      _show(context, message, AppColors.success, Icons.check_circle_rounded);

  static void error(BuildContext context, String message) =>
      _show(context, message, AppColors.danger, Icons.error_rounded);

  static void info(BuildContext context, String message) =>
      _show(context, message, AppColors.navy, Icons.info_rounded);

  static void warning(BuildContext context, String message) =>
      _show(context, message, AppColors.warning, Icons.warning_rounded);

  static void fromError(BuildContext context, Object err) =>
      error(context, describeError(err));

  static void _show(
    BuildContext context,
    String message,
    Color color,
    IconData icon,
  ) {
    if (color == AppColors.danger) {
      HapticFeedback.heavyImpact();
    } else if (color == AppColors.success) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.navy,
          elevation: 4,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.borderSm,
            side: BorderSide(
              color: AppColors.white.withValues(alpha: 0.1),
              width: 0.8,
            ),
          ),
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  /// حوار تأكيد أنيق مع هوية بصرية موحدة — يعيد true عند الموافقة.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'تأكيد',
    String cancelLabel = 'إلغاء',
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.ofSurface(ctx),
        surfaceTintColor: AppColors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.borderLg,
          side: BorderSide(color: AppColors.ofBorder(ctx), width: 0.8),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 10,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: destructive
                    ? (AppColors.isDark(ctx)
                          ? AppColors.dangerSoftDark
                          : AppColors.dangerSoft)
                    : AppColors.ofPrimarySoft(ctx),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                destructive
                    ? Icons.warning_amber_rounded
                    : Icons.help_outline_rounded,
                size: 20,
                color: destructive
                    ? AppColors.ofDanger(ctx)
                    : AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(ctx),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(
            fontSize: 13.5,
            color: AppColors.ofTextSecondary(ctx),
            height: 1.45,
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ofTextSecondary(ctx),
                    side: BorderSide(color: AppColors.ofBorder(ctx)),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.borderSm,
                    ),
                    minimumSize: const Size(0, 42),
                  ),
                  child: Text(cancelLabel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: destructive
                        ? AppColors.ofDanger(ctx)
                        : AppColors.primary,
                    backgroundBuilder: destructive
                        ? AppTheme.flatButtonBackground
                        : null,
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.borderSm,
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.of(ctx).pop(true);
                  },
                  child: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

/// حوار إدخال نصي واحد بتصميم حديث ومتناسق
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? hint,
  String? initialValue,
  String confirmLabel = 'حفظ',
  int maxLines = 1,
  TextInputType keyboardType = TextInputType.text,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _PromptTextDialog(
      title: title,
      hint: hint,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      maxLines: maxLines,
      keyboardType: keyboardType,
    ),
  );
}

class _PromptTextDialog extends StatefulWidget {
  const _PromptTextDialog({
    required this.title,
    this.hint,
    this.initialValue,
    required this.confirmLabel,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
  });

  final String title;
  final String? hint;
  final String? initialValue;
  final String confirmLabel;
  final int maxLines;
  final TextInputType keyboardType;

  @override
  State<_PromptTextDialog> createState() => _PromptTextDialogState();
}

class _PromptTextDialogState extends State<_PromptTextDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.ofSurface(context),
      surfaceTintColor: AppColors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.borderLg,
        side: BorderSide(color: AppColors.ofBorder(context), width: 0.8),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      title: Text(
        widget.title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.ofTextPrimary(context),
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: widget.maxLines,
        minLines: widget.maxLines > 1 ? widget.maxLines : 1,
        keyboardType: widget.keyboardType,
        style: TextStyle(fontSize: 14, color: AppColors.ofTextPrimary(context)),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: TextStyle(fontSize: 13, color: AppColors.ofMuted(context)),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.ofTextSecondary(context),
                  side: BorderSide(color: AppColors.ofBorder(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.borderSm,
                  ),
                  minimumSize: const Size(0, 42),
                ),
                child: const Text('إلغاء'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(0, 42),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.borderSm,
                  ),
                ),
                onPressed: _submit,
                child: Text(widget.confirmLabel),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
