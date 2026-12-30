import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// The white pill-shaped field used on the auth screens.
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

  /// How much of the page under the field to keep in view while typing in it,
  /// so the keyboard doesn't cover the button that follows.
  final double spaceBelow;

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
    this.spaceBelow = 0,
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
                AppColors.muted,
                BlendMode.srcIn,
              ),
              height: 20.r,
              width: 20.r,
            )
            : widget.prefixIcon != null
            ? Icon(widget.prefixIcon, size: 20.r, color: AppColors.muted)
            : null;
    if (glyph == null) return null;
    return Padding(
      padding: EdgeInsets.only(left: 20.w, right: 14.w),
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
                  // Clears the night strip behind the clock (see AuroraPage)
                  // and the field's own padding.
                  scrollPadding: EdgeInsets.fromLTRB(
                    20,
                    AuroraPage.fieldClearance,
                    20,
                    28 + widget.spaceBelow,
                  ),
                  padding: EdgeInsets.symmetric(vertical: 17.h),
                  cursorColor: AppColors.indigo,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: state.hasError ? AppColors.danger : AppColors.line,
                    ),
                  ),
                  placeholder: widget.hintText,
                  placeholderStyle: TextStyle(
                    color: AppColors.muted,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w400,
                  ),
                  prefix: _prefix(),
                  suffix:
                      toggle
                          ? Padding(
                            // The 44 px target centres the icon about as far
                            // from the edge as the leading one.
                            padding: EdgeInsets.only(right: 8.w),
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
                                  size: 20.r,
                                  color: AppColors.muted,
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
                padding: EdgeInsets.only(top: 6.h, left: 20.w, right: 20.w),
                child: Text(
                  state.errorText!,
                  style: TextStyle(color: AppColors.danger, fontSize: 13.sp),
                ),
              ),
          ],
        );
      },
    );
  }
}
