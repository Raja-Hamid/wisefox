import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A titled form field on a white rounded box.
///
/// The field's form value always mirrors [controller] (an internal one is
/// used when none is given): it starts from the controller's text and follows
/// every change to it, typed or programmatic, so a prefilled field validates
/// without being edited.
///
/// [icon] is a trailing icon (tappable through [onIconTap]); [prefixIcon] a
/// leading one. With [obscureText] and [showObscureToggle], a built-in eye
/// button replaces [icon] and toggles visibility.
class CustomTextField extends StatefulWidget {
  final String title;
  final String hintedText;
  final TextInputType? keyboardType;
  final IconData? icon;
  final IconData? prefixIcon;
  final void Function()? onTap;
  final void Function()? onIconTap;
  final TextEditingController? controller;
  final bool obscureText;
  final bool showObscureToggle;
  final bool readOnly;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final AutovalidateMode? autovalidateMode;

  const CustomTextField({
    super.key,
    required this.title,
    required this.hintedText,
    this.keyboardType,
    this.icon,
    this.prefixIcon,
    this.onTap,
    this.onIconTap,
    this.controller,
    this.obscureText = false,
    this.showObscureToggle = false,
    this.readOnly = false,
    this.validator,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.autovalidateMode,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  final _fieldKey = GlobalKey<FormFieldState<String>>();
  TextEditingController? _ownController;
  late bool _obscured;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
    _controller.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant CustomTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(
        _syncFromController,
      );
      if (widget.controller != null) {
        _ownController?.dispose();
        _ownController = null;
      }
      _controller.addListener(_syncFromController);
      _syncFromController();
    }
    if (oldWidget.obscureText != widget.obscureText) {
      _obscured = widget.obscureText;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_syncFromController);
    _ownController?.dispose();
    super.dispose();
  }

  void _syncFromController() {
    final state = _fieldKey.currentState;
    if (state == null || state.value == _controller.text) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // Text set during a build: update the form value after the frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncFromController();
      });
      return;
    }
    state.didChange(_controller.text);
  }

  Widget? _suffix() {
    if (widget.obscureText && widget.showObscureToggle) {
      return Padding(
        padding: EdgeInsets.only(right: 2.w),
        child: GestureDetector(
          key: const ValueKey('obscure-toggle'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _obscured = !_obscured),
          // A 44 px target around the 20 px icon.
          child: SizedBox.square(
            dimension: kMinInteractiveDimensionCupertino,
            child: Icon(
              _obscured ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
              size: 20,
              color: AppColors.muted,
              semanticLabel: _obscured ? 'Show password' : 'Hide password',
            ),
          ),
        ),
      );
    }
    if (widget.icon == null) return null;
    return Padding(
      padding: EdgeInsets.only(right: 12.w),
      child: GestureDetector(
        onTap: widget.onIconTap,
        child: Icon(widget.icon, size: 20, color: AppColors.muted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final obscure =
        widget.showObscureToggle && widget.obscureText
            ? _obscured
            : widget.obscureText;
    // Shown but never edited here (a picker field has an onTap).
    final locked = widget.readOnly && widget.onTap == null;
    return FormField<String>(
      key: _fieldKey,
      initialValue: _controller.text,
      validator: widget.validator,
      autovalidateMode: widget.autovalidateMode,
      builder: (FormFieldState<String> state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Announced with the field below instead, so a filled field
            // (whose placeholder is gone) still has a name.
            ExcludeSemantics(
              child: Text(
                widget.title,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(height: 8.h),
            Semantics(
              label: widget.title,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kMinInteractiveDimensionCupertino,
                ),
                child: CupertinoTextField(
                  scrollPadding: const EdgeInsets.fromLTRB(
                    20,
                    AuroraPage.fieldClearance,
                    20,
                    20,
                  ),
                  controller: _controller,
                  placeholder: widget.hintedText,
                  placeholderStyle: TextStyle(
                    color: AppColors.muted,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w400,
                  ),
                  cursorColor: AppColors.indigo,
                  keyboardType: widget.keyboardType,
                  obscureText: obscure,
                  readOnly: widget.readOnly,
                  onTap: widget.onTap,
                  textInputAction: widget.textInputAction,
                  inputFormatters: widget.inputFormatters,
                  autofillHints: widget.autofillHints ?? const <String>[],
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 14.h,
                  ),
                  decoration: BoxDecoration(
                    color: locked ? AppColors.track : AppColors.white,
                    border: Border.all(
                      color:
                          state.hasError
                              ? AppColors.danger
                              : locked
                              ? AppColors.track
                              : AppColors.line,
                    ),
                    borderRadius: BorderRadius.circular(18.r),
                  ),
                  prefix:
                      widget.prefixIcon != null
                          ? Padding(
                            padding: EdgeInsets.only(left: 12.w),
                            child: Icon(
                              widget.prefixIcon,
                              size: 20,
                              color: AppColors.muted,
                            ),
                          )
                          : null,
                  suffix: _suffix(),
                  style: TextStyle(
                    color: locked ? AppColors.muted : AppColors.ink,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            if (state.hasError)
              Padding(
                padding: EdgeInsets.only(top: 6.h, left: 12.w),
                child: Text(
                  state.errorText!,
                  style: TextStyle(color: AppColors.danger, fontSize: 12.sp),
                ),
              ),
          ],
        );
      },
    );
  }
}
