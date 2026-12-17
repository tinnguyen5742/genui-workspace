import 'package:flutter/material.dart';
import 'package:flutter_core/helper/theme/admin_theme.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';

/// Shared text input widget with a unified border, fill, and focus style
/// that adapts to the active [AdminTheme] light/dark palette.
class AppInput extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final String? helperText;
  final Widget? prefixIcon;
  final BoxConstraints? prefixIconConstraints;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final bool obscureText;
  final int? maxLines;
  final int? minLines;
  final double fontSize;
  final EdgeInsetsGeometry? contentPadding;

  const AppInput({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.helperText,
    this.prefixIcon,
    this.prefixIconConstraints,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.keyboardType,
    this.obscureText = false,
    this.maxLines = 1,
    this.minLines,
    this.fontSize = 13,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context) {
    final contentTheme = AdminTheme.theme.contentTheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: contentTheme.cardBorder),
    );

    final field = TextField(
      controller: controller,
      textInputAction: textInputAction,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: obscureText ? 1 : maxLines,
      minLines: obscureText ? 1 : minLines,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: TextStyle(
        fontSize: fontSize,
        color: contentTheme.onBackground,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: contentTheme.cardTextMuted,
          fontSize: fontSize,
        ),
        helperText: helperText,
        helperStyle: TextStyle(
          color: contentTheme.cardTextMuted,
          fontSize: 11.5,
        ),
        prefixIcon: prefixIcon,
        prefixIconConstraints: prefixIconConstraints,
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: contentTheme.background,
        isDense: true,
        contentPadding: contentPadding ??
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: contentTheme.primary, width: 1.2),
        ),
      ),
    );

    if (label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyText.labelMedium(label!, fontWeight: 600),
        MySpacing.height(6),
        field,
      ],
    );
  }
}
