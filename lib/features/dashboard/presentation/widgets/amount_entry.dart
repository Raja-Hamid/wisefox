import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/dashboard/presentation/utils/decimal_amount_formatter.dart';

/// The large amount at the top of a money sheet. It is typed on an
/// [AmountKeypad] sharing its [controller], never on the system keyboard.
///
/// It is a form field: it validates with the enclosing Form and shows its
/// error underneath.
class AmountDisplay extends StatefulWidget {
  final TextEditingController controller;

  /// ISO code, shown as its symbol before the amount.
  final String currency;
  final String? Function(String?)? validator;

  const AmountDisplay({
    super.key,
    required this.controller,
    required this.currency,
    this.validator,
  });

  @override
  State<AmountDisplay> createState() => _AmountDisplayState();
}

class _AmountDisplayState extends State<AmountDisplay> {
  final _field = GlobalKey<FormFieldState<String>>();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
  }

  @override
  void didUpdateWidget(covariant AmountDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    super.dispose();
  }

  void _sync() => _field.currentState?.didChange(widget.controller.text);

  /// Groups the whole part ("12500.5" shows as "12,500.5"), keeping a
  /// trailing dot while it is being typed.
  static String grouped(String text) {
    if (text.isEmpty) return '0';
    final dot = text.indexOf('.');
    final whole = dot < 0 ? text : text.substring(0, dot);
    final rest = dot < 0 ? '' : text.substring(dot);
    final out = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
      out.write(whole[i]);
    }
    return '${out.isEmpty ? '0' : out}$rest';
  }

  @override
  Widget build(BuildContext context) {
    final symbol = (currencySymbols[widget.currency] ?? widget.currency).trim();
    return FormField<String>(
      key: _field,
      initialValue: widget.controller.text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (field) {
        final text = widget.controller.text;
        return Column(
          children: [
            Semantics(
              label: 'Amount',
              value: '$symbol ${grouped(text)}',
              liveRegion: true,
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$symbol ',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 24.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      grouped(text),
                      maxLines: 1,
                      style: TextStyle(
                        color: text.isEmpty ? AppColors.muted : AppColors.ink,
                        fontSize: 52.sp,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (field.hasError)
              Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Text(
                  field.errorText!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.danger, fontSize: 13.sp),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A number pad that types into [controller] through
/// [DecimalAmountFormatter], so it accepts what the money text fields do.
/// Holding Delete clears the amount.
///
/// Keys carry `keypad-0` to `keypad-9`, `keypad-dot` and `keypad-delete`.
class AmountKeypad extends StatelessWidget {
  final TextEditingController controller;

  const AmountKeypad({super.key, required this.controller});

  void _type(String character) {
    final old = controller.value;
    // No third decimal, and no "05".
    if (RegExp(r'\.\d{2}$').hasMatch(old.text)) return;
    final text =
        old.text == '0' && character != '.' ? character : old.text + character;
    controller.value = const DecimalAmountFormatter().formatEditUpdate(
      old,
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
  }

  void _delete() {
    final text = controller.text;
    if (text.isEmpty) return;
    controller.text = text.substring(0, text.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    Widget key(String name, Widget child, VoidCallback onPressed) => Expanded(
      child: CupertinoButton(
        key: ValueKey('keypad-$name'),
        padding: EdgeInsets.zero,
        minimumSize: Size(
          kMinInteractiveDimensionCupertino,
          54.h < kMinInteractiveDimensionCupertino
              ? kMinInteractiveDimensionCupertino
              : 54.h,
        ),
        onPressed: () {
          // The pad and the system keyboard never compete for the sheet.
          FocusManager.instance.primaryFocus?.unfocus();
          onPressed();
        },
        onLongPress: name == 'delete' ? controller.clear : null,
        child: child,
      ),
    );
    Widget character(String c, {String? name}) => key(
      name ?? c,
      Text(
        c,
        semanticsLabel: name == 'dot' ? 'Decimal point' : null,
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 25.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
      () => _type(c),
    );
    // The digits are large already; more would push the fields off screen.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        children: [
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            Row(children: [for (final c in row) character(c)]),
          Row(
            children: [
              character('.', name: 'dot'),
              character('0'),
              key(
                'delete',
                Icon(
                  CupertinoIcons.delete_left,
                  color: AppColors.ink,
                  size: 24.r,
                  semanticLabel: 'Delete',
                ),
                _delete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
