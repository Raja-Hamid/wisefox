import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:wisefox/core/utilities/app_colors.dart';

/// A lightweight, non-modal message shown near the bottom of the screen.
///
/// Only one toast is visible at a time: showing a new one replaces the
/// current one. It never touches the navigator, so it cannot pop a route.
class Toast {
  Toast._();

  static const Duration defaultDuration = Duration(milliseconds: 2500);

  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(
    BuildContext context,
    String message, {
    Duration duration = defaultDuration,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismiss();
    final entry = OverlayEntry(builder: (_) => _ToastView(message: message));
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(duration, () {
      if (identical(_entry, entry)) dismiss();
    });
  }

  /// Removes the visible toast, if any.
  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }

  /// Whether a toast is currently on screen.
  static bool get isShowing => _entry?.mounted ?? false;
}

class _ToastView extends StatelessWidget {
  final String message;

  const _ToastView({required this.message});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.maybeOf(context)?.padding.bottom ?? 0;
    return Positioned(
      left: 24,
      right: 24,
      bottom: bottom + 96,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 200),
          builder: (_, t, child) => Opacity(opacity: t, child: child),
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.toastBackground,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 14,
                    decoration: TextDecoration.none,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
