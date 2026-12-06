import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool _registered = false;

void registerEventlyLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['OpenStreetMap map data'],
      '© OpenStreetMap contributors. Map data is available under the Open '
      'Database License (ODbL) 1.0.\n\n'
      'https://www.openstreetmap.org/copyright\n'
      'https://opendatacommons.org/licenses/odbl/1-0/',
    );
    yield LicenseEntryWithLineBreaks([
      'Evently third-party notices',
    ], await rootBundle.loadString('assets/licenses/third_party.txt'));
  });
}
