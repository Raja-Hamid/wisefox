import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/app_assets.dart';

void main() {
  test('every AppAssets path exists on disk', () {
    final missing = AppAssets.all.where((p) => !File(p).existsSync()).toList();
    expect(missing, isEmpty, reason: 'Missing asset files: $missing');
  });

  test('AppAssets lists every file in assets/icons and assets/images', () {
    final onDisk = [
      for (final dir in ['assets/icons', 'assets/images'])
        ...Directory(dir)
            .listSync()
            .whereType<File>()
            .map((f) => f.path.replaceAll(r'\', '/'))
            .where((p) => !p.split('/').last.startsWith('.')),
    ];
    expect(AppAssets.all.toSet(), containsAll(onDisk));
    expect(AppAssets.all.toSet().length, AppAssets.all.length);
  });
}
