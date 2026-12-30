import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// The pill-shaped field used on the auth screens.
///
/// Its form value mirrors [controller]: it starts from the controller's text
/// and follows every change, so a prefilled field validates without edits.
///
/// The leading icon is the SVG at [icon] (an `AppAssets` path) or, when that
/// is null, the [prefixIcon] glyph (e.g. `CupertinoIcons.person` for names).
/// With [obscureText], an eye button toggles visibility unless
/// [showObscureToggle] is false.
class RoundedTextField extends StatefulWidget {
  final String hintText;
  final String? icon;
  final IconData? prefixIcon;
  final TextEditingController controller;
  final bool obscureText;
  final bool showObscureToggle;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final AutovalidateMode? autovalidateMode;

  const RoundedTextField({
    super.key,
    required this.hintText,
    required this.controller,
    this.icon,
    this.prefixIcon,
    this.obscureText = false,
    this.showObscureToggle = true,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.autovalidateMode,
  });

  @override
  State<RoundedTextField> createState() => _RoundedTextFieldState();
}

class _RoundedTextFieldState extends State<RoundedTextField> {
  final _fieldKey = GlobalKey<FormFieldState<String>>();
  late bool _isObscure;

  @override
  void initState() {
    super.initState();
    _isObscure = widget.obscureText;
    widget.controller.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant RoundedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromController);
      widget.controller.addListener(_syncFromController);
      _syncFromController();
    }
    if (oldWidget.obscureText != widget.obscureText) {
      _isObscure = widget.obscureText;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    super.dispose();
  }

  void _syncFromController() {
    final state = _fieldKey.currentState;
    final text = widget.controller.text;
    if (state == null || state.value == text) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncFromController();
      });
      return;
    }
    state.didChange(text);
  }

  Widget? _prefix() {
    final Widget? glyph =
        widget.icon != null
            ? SvgPicture.asset(
              widget.icon!,
              colorFilter: const ColorFilter.mode(
                AppColors.offWhite,
                BlendMode.srcIn,
              ),
              height: 20.h,
              width: 20.w,
            )
            : widget.prefixIcon != null
            ? Icon(widget.prefixIcon, size: 20.sp, color: AppColors.offWhite)
            : null;
    if (glyph == null) return null;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: glyph,
    );
  }

  @override
  Widget build(BuildContext context) {
    final toggle = widget.obscureText && widget.showObscureToggle;
    return FormField<String>(
      key: _fieldKey,
      initialValue: widget.controller.text,
      validator: widget.validator,
      autovalidateMode: widget.autovalidateMode,
      builder: (FormFieldState<String> state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // An empty field is announced by its placeholder; once filled
            // the placeholder is gone, so the hint becomes the label.
            Semantics(
              label: (state.value ?? '').isEmpty ? null : widget.hintText,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kMinInteractiveDimensionCupertino,
                ),
                child: CupertinoTextField(
                  controller: widget.controller,
                  obscureText: toggle ? _isObscure : widget.obscureText,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  inputFormatters: widget.inputFormatters,
                  autofillHints: widget.autofillHints ?? const <String>[],
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  padding: EdgeInsets.symmetric(vertical: 20.h),
                  decoration: BoxDecoration(
                    color: AppColors.lightGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(25.r),
                    border: Border.all(
                      color:
                          state.hasError
                              ? CupertinoColors.systemRed
                              : AppColors.lightGreen,
                      width: 1.w,
                    ),
                  ),
                  placeholder: widget.hintText,
                  placeholderStyle: TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 14.sp,
                  ),
                  prefix: _prefix(),
                  suffix:
                      toggle
                          ? Padding(
                            // The 44 px target centres the icon about where
                            // a 15.w inset put it.
                            padding: EdgeInsets.only(right: 3.w),
                            child: GestureDetector(
                              key: const ValueKey('obscure-toggle'),
                              behavior: HitTestBehavior.opaque,
                              onTap:
                                  () => setState(() {
                                    _isObscure = !_isObscure;
                                  }),
                              child: SizedBox.square(
                                dimension: kMinInteractiveDimensionCupertino,
                                child: Icon(
                                  _isObscure
                                      ? CupertinoIcons.eye_slash
                                      : CupertinoIcons.eye,
                                  size: 20.sp,
                                  color: CupertinoColors.systemGrey,
                                  semanticLabel:
                                      _isObscure
                                          ? 'Show password'
                                          : 'Hide password',
                                ),
                              ),
                            ),
                          )
                          : null,
                ),
              ),
            ),
            if (state.hasError)
              Padding(
                padding: EdgeInsets.only(top: 6.h, left: 12.w),
                child: Text(
                  state.errorText!,
                  style: TextStyle(
                    color: CupertinoColors.systemRed,
                    fontSize: 12.sp,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
