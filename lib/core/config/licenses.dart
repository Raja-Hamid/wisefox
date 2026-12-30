import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The SIL Open Font License of the bundled Plus Jakarta Sans. It ships as
/// an asset (pubspec.yaml) next to the font files.
const fontLicenseAsset = 'assets/fonts/OFL.txt';

/// Adds the font licence to [LicenseRegistry], next to the packages'
/// licences, so it travels with every build. Call once at startup.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(fontLicenseAsset);
    yield LicenseEntryWithLineBreaks(const ['Plus Jakarta Sans'], text);
  });
}
