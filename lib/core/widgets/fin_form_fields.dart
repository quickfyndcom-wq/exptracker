import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

Widget _fieldLabel(String label) {
  return Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 6),
    child: Text(
      label,
      style: const TextStyle(
        color: AppColors.charcoal,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
  );
}

Widget _fieldHelper(String helper) {
  return Padding(
    padding: const EdgeInsets.only(left: 4, top: 6),
    child: Text(
      helper,
      style: const TextStyle(
        color: AppColors.slate,
        fontSize: 11,
        height: 1.25,
      ),
    ),
  );
}

Widget? _prefixBadge(IconData? icon) {
  if (icon == null) return null;
  return Padding(
    // Keep identical inset on every field so icons never look flush/shifted.
    padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
    child: Align(
      alignment: Alignment.center,
      widthFactor: 1,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.purple.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 18, color: AppColors.purple),
      ),
    ),
  );
}

InputDecoration _boxDecoration(
  BuildContext context, {
  String? hint,
  IconData? prefixIcon,
  Widget? suffixIcon,
  String? counterText,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final fill = isDark ? AppColors.navyLight : Colors.white;
  final radius = BorderRadius.circular(18);

  return InputDecoration(
    hintText: hint,
    counterText: counterText,
    // Labels sit outside the box — never float into the border.
    floatingLabelBehavior: FloatingLabelBehavior.never,
    hintStyle: TextStyle(
      color: AppColors.slate.withValues(alpha: 0.7),
      fontWeight: FontWeight.w500,
      fontSize: 14,
    ),
    filled: true,
    fillColor: fill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    prefixIcon: _prefixBadge(prefixIcon),
    prefixIconConstraints: const BoxConstraints(
      minWidth: 54,
      minHeight: 48,
      maxHeight: 48,
    ),
    suffixIcon: suffixIcon,
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: AppColors.purple.withValues(alpha: 0.10)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: AppColors.purple.withValues(alpha: 0.12)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: AppColors.purple, width: 1.6),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: AppColors.coral, width: 1.2),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: AppColors.coral, width: 1.6),
    ),
  );
}

/// Soft card-style text field used across FinTrack forms.
class FinTextField extends StatelessWidget {
  const FinTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.obscureText = false,
    this.maxLength,
    this.maxLines = 1,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.enabled = true,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final bool obscureText;
  final int? maxLength;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.purple.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            enabled: enabled,
            autofocus: autofocus,
            obscureText: obscureText,
            maxLength: maxLength,
            maxLines: maxLines,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            textCapitalization: textCapitalization,
            inputFormatters: inputFormatters,
            onChanged: onChanged,
            cursorColor: AppColors.purple,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  letterSpacing: -0.1,
                  height: 1.2,
                ),
            decoration: _boxDecoration(
              context,
              hint: hint,
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
              counterText: maxLength == null ? null : '',
            ),
          ),
        ),
        if (helper != null) _fieldHelper(helper!),
      ],
    );
  }
}

class FinAmountField extends StatelessWidget {
  const FinAmountField({
    super.key,
    required this.controller,
    required this.label,
    this.currency,
    this.helper,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? currency;
  final String? helper;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return FinTextField(
      controller: controller,
      label: currency == null ? label : '$label ($currency)',
      helper: helper,
      hint: '0.00',
      prefixIcon: Icons.payments_outlined,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      onChanged: onChanged,
    );
  }
}

/// Mobile-safe picker: opens a bottom sheet instead of a clipped menu.
class FinDropdown<T> extends StatelessWidget {
  const FinDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.label,
    required this.onChanged,
    this.prefixIcon,
    this.helper,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final String label;
  final ValueChanged<T?> onChanged;
  final IconData? prefixIcon;
  final String? helper;

  String? _labelFor(T? v) {
    if (v == null) return null;
    for (final item in items) {
      if (item.value == v) {
        final child = item.child;
        if (child is Text) return child.data ?? v.toString();
        return v.toString();
      }
    }
    return v.toString();
  }

  Future<void> _openPicker(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selected = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final height = MediaQuery.sizeOf(ctx).height * 0.55;
        return Container(
          height: height,
          decoration: const BoxDecoration(
            color: Color(0xFFF8F5FC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    final selected = item.value == value;
                    final text = item.child is Text
                        ? (item.child as Text).data ?? ''
                        : item.value.toString();
                    return Material(
                      color: selected ? AppColors.purpleSoft : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(ctx, item.value),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: selected
                                    ? AppColors.purple
                                    : AppColors.slate,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    fontSize: 14,
                                    color: selected
                                        ? AppColors.purple
                                        : AppColors.charcoal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selectedLabel = _labelFor(value);
    final empty = selectedLabel == null || selectedLabel.isEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.purple.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: isDark ? AppColors.navyLight : Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openPicker(context),
              child: Container(
                constraints: const BoxConstraints(minHeight: 54),
                padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.purple.withValues(alpha: 0.12),
                  ),
                ),
                child: Row(
                  children: [
                    if (prefixIcon != null) _prefixBadge(prefixIcon)!,
                    Expanded(
                      child: Text(
                        empty ? 'Tap to choose' : selectedLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: empty
                              ? AppColors.slate.withValues(alpha: 0.7)
                              : AppColors.charcoal,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.purple,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (helper != null) _fieldHelper(helper!),
      ],
    );
  }
}

class FinPrimaryButton extends StatelessWidget {
  const FinPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.expand = false,
    this.icon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Text(label),
            ],
          );

    final button = FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: AppColors.purple.withValues(alpha: 0.25),
        minimumSize: Size(expand ? double.infinity : 64, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: child,
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class ColorAccentBadge extends StatelessWidget {
  const ColorAccentBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
