import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _res = 'android/app/src/main/res';

/// The `LaunchTheme` style of [file], or null when it has none.
String? _launchTheme(File file) =>
    RegExp(
      r'<style name="LaunchTheme"[\s\S]*?</style>',
    ).firstMatch(file.readAsStringSync())?[0];

void main() {
  group('Android splash', () {
    // Android ranks the night qualifier above the API level, so every
    // qualifier set with a LaunchTheme (values, values-night) needs its own
    // -v31 variant, or Android 12+ in that mode skips the splash config.
    final dirs =
        Directory(_res)
            .listSync()
            .whereType<Directory>()
            .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last)
            .where((name) => name.startsWith('values'))
            .toList();
    final withLaunchTheme =
        dirs.where((name) => !name.endsWith('-v31')).where((name) {
          final styles = File('$_res/$name/styles.xml');
          return styles.existsSync() && _launchTheme(styles) != null;
        }).toList();

    test('values and values-night both define a LaunchTheme', () {
      expect(withLaunchTheme, containsAll(['values', 'values-night']));
    });

    for (final name in withLaunchTheme) {
      test('$name-v31 uses the Android 12 splash', () {
        final styles = File('$_res/$name-v31/styles.xml');
        expect(styles.existsSync(), isTrue, reason: '$name-v31 is missing');
        final theme = _launchTheme(styles)!;
        expect(theme, contains('parent="Theme.SplashScreen"'));
        expect(
          theme,
          contains(
            '<item name="windowSplashScreenBackground">'
            '@color/splash_color</item>',
          ),
        );
        expect(
          theme,
          contains(
            '<item name="windowSplashScreenAnimatedIcon">'
            '@mipmap/ic_launcher</item>',
          ),
        );
      });
    }

    for (final name in dirs) {
      final styles = File('$_res/$name/styles.xml');
      if (!styles.existsSync() || _launchTheme(styles) == null) continue;
      test('$name hands over to NormalTheme', () {
        expect(
          _launchTheme(styles),
          contains('<item name="postSplashScreenTheme">@style/NormalTheme'),
        );
      });
    }
  });

  group('iOS launch screen', () {
    const storyboard = 'ios/Runner/Base.lproj/LaunchScreen.storyboard';
    const images = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';

    test('has the splash colour (#0A1F33), not the white template', () {
      final xml = File(storyboard).readAsStringSync();
      final color =
          RegExp(
            r'<color key="backgroundColor" red="([\d.]+)" green="([\d.]+)" '
            r'blue="([\d.]+)"',
          ).firstMatch(xml)!;
      final rgb = [
        for (var i = 1; i <= 3; i++) (double.parse(color[i]!) * 255).round(),
      ];
      expect(rgb, [0x0A, 0x1F, 0x33]);
      final splash =
          File('android/app/src/main/res/values/colors.xml').readAsStringSync();
      expect(splash, contains('<color name="splash_color">#0A1F33</color>'));
    });

    test('shows the logo, not the 1 px placeholder', () {
      for (final name in [
        'LaunchImage.png',
        'LaunchImage@2x.png',
        'LaunchImage@3x.png',
      ]) {
        expect(File('$images/$name').lengthSync(), greaterThan(1000));
      }
    });
  });
}
