import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:wisefox/core/common/widgets/glass.dart';

/// The round glass Back button used on the sky.
///
/// It is announced as "Back" to screen readers. [onPressed] defaults to
/// `Navigator.maybePop`, which behaves like the system back gesture.
class BackChevronButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const BackChevronButton({super.key, this.onPressed});

  static const String semanticLabel = 'Back';

  @override
  Widget build(BuildContext context) => SkyIconButton(
    icon: CupertinoIcons.back,
    semanticLabel: semanticLabel,
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
  );
}
