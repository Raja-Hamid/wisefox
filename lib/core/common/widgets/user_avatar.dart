import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A round avatar: the image at [avatarUrl] once it has loaded; while it
/// loads, when it fails, or without a URL, the first letter of [firstName],
/// otherwise `?`. [size] is the diameter in
/// logical pixels (pass a ScreenUtil value such as `48.r`).
class UserAvatar extends StatelessWidget {
  final String? firstName;
  final String? avatarUrl;
  final double size;

  const UserAvatar({super.key, this.firstName, this.avatarUrl, this.size = 48});

  /// The uppercase first character of [firstName], or `?` when blank.
  static String initialOf(String? firstName) {
    final name = firstName?.trim() ?? '';
    if (name.isEmpty) return '?';
    return name.characters.first.toUpperCase();
  }

  Widget _fallback() {
    return Container(
      key: const ValueKey('user-avatar-initial'),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: AppColors.roundedButtonGradient),
      ),
      child: Text(
        initialOf(firstName),
        style: TextStyle(
          color: AppColors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl?.trim() ?? '';
    final label =
        (firstName?.trim().isNotEmpty ?? false)
            ? '${firstName!.trim()} avatar'
            : 'Avatar';
    if (url.isEmpty) {
      return Semantics(label: label, image: true, child: _fallback());
    }
    return Semantics(
      label: label,
      image: true,
      child: ClipOval(
        key: const ValueKey('user-avatar-image'),
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          // The initial shows until the first frame is decoded, and stays
          // when the image fails to load.
          frameBuilder:
              (_, child, frame, wasSynchronouslyLoaded) =>
                  frame == null && !wasSynchronouslyLoaded
                      ? _fallback()
                      : child,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      ),
    );
  }
}
