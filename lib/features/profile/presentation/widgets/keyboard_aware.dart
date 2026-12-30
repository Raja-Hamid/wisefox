import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Builds [builder] with whether the on-screen keyboard is open, and again
/// whenever that changes.
///
/// It reads the view's own insets: inside a tab, `CupertinoTabScaffold`
/// takes the keyboard out of `MediaQuery.viewInsets`, so screens pushed
/// there can't see it through `MediaQuery`.
class KeyboardAware extends StatefulWidget {
  final Widget Function(BuildContext context, bool keyboardOpen) builder;

  const KeyboardAware({super.key, required this.builder});

  @override
  State<KeyboardAware> createState() => _KeyboardAwareState();
}

class _KeyboardAwareState extends State<KeyboardAware>
    with WidgetsBindingObserver {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open = _isOpen();
  }

  bool _isOpen() => View.of(context).viewInsets.bottom > 0;

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final open = _isOpen();
    if (open != _open) setState(() => _open = open);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _open);
}

/// Where a gradient screen's form card starts while the keyboard is open:
/// just under the title row (the status bar, the row's 8.h inset and the
/// 44 px back button), with a small gap.
double compactFormTop(BuildContext context) =>
    MediaQuery.paddingOf(context).top +
    8.h +
    kMinInteractiveDimensionCupertino +
    8.h;
