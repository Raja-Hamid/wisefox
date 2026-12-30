import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/config/licenses.dart';

/// The `Plus Jakarta Sans` entries of pubspec.yaml as (asset, weight); an
/// entry without a weight is 400.
List<(String, int)> _fontEntries() {
  final lines = File('pubspec.yaml').readAsLinesSync();
  final entries = <(String, int)>[];
  for (var i = 0; i < lines.length; i++) {
    final asset = RegExp(
      r'^\s+- asset: (assets/fonts/\S+)$',
    ).firstMatch(lines[i]);
    if (asset == null) continue;
    final next = i + 1 < lines.length ? lines[i + 1] : '';
    final weight = RegExp(r'^\s+weight: (\d+)$').firstMatch(next);
    entries.add((asset[1]!, int.parse(weight?[1] ?? '400')));
  }
  return entries;
}

void main() {
  test('Regular to ExtraBold are each bundled under their own weight', () {
    final entries = _fontEntries();
    expect(
      {for (final e in entries) e.$2: e.$1},
      {
        400: 'assets/fonts/Plus-Jakarta-Sans.ttf',
        500: 'assets/fonts/Plus-Jakarta-Sans-Medium.ttf',
        600: 'assets/fonts/Plus-Jakarta-Sans-SemiBold.ttf',
        700: 'assets/fonts/Plus-Jakarta-Sans-Bold.ttf',
        800: 'assets/fonts/Plus-Jakarta-Sans-ExtraBold.ttf',
      },
    );
    final missing = entries.where((e) => !File(e.$1).existsSync()).toList();
    expect(missing, isEmpty, reason: 'Missing font files: $missing');
  });

  test('the OFL licence is bundled as an asset', () {
    expect(File(fontLicenseAsset).existsSync(), isTrue);
    final assets = RegExp(
      r'^\s+- (\S+)$',
      multiLine: true,
    ).allMatches(File('pubspec.yaml').readAsStringSync()).map((m) => m[1]);
    expect(assets, contains(fontLicenseAsset));
  });

  testWidgets('registerFontLicenses adds the OFL to the licence registry', (
    tester,
  ) async {
    registerFontLicenses();
    final entries = await tester.runAsync(
      () => LicenseRegistry.licenses.toList(),
    );
    final font = entries!.where(
      (e) => e.packages.contains('Plus Jakarta Sans'),
    );
    expect(font, hasLength(1));
    final text = font.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('SIL Open Font License, Version 1.1'));
  });
}
