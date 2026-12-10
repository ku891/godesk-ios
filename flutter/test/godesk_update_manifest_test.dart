import 'dart:convert';

import 'package:flutter_hbb/desktop/widgets/godesk_update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = jsonDecode('''
  {
    "version": "1.5.11",
    "url": "https://godesk.nucifer.net/upgrade/GoDesk-1.5.11-x86_64.exe",
    "sha256": "aa",
    "platforms": {
      "windows": {
        "version": "1.5.11",
        "url": "https://godesk.nucifer.net/upgrade/GoDesk-1.5.11-x86_64.exe",
        "sha256": "aa"
      },
      "linux": {
        "version": "1.5.11",
        "url": "https://godesk.nucifer.net/upgrade/GoDesk-1.5.11-linux-x64.tar.gz",
        "sha256": "bb",
        "deb_url": "https://godesk.nucifer.net/upgrade/GoDesk-1.5.11-linux-amd64.deb",
        "deb_sha256": "cc"
      }
    }
  }''') as Map;

  test('picks the package for the running platform', () {
    expect(resolveUpdateEntry(manifest, 'linux')!.url, endsWith('.tar.gz'));
    expect(resolveUpdateEntry(manifest, 'windows')!.sha256, 'aa');
    expect(resolveUpdateEntry(manifest, 'android'), isNull);
  });

  test('installed linux prefers the deb package', () {
    final entry = resolveUpdateEntry(manifest, 'linux', preferDeb: true)!;
    expect(entry.url, endsWith('.deb'));
    expect(entry.sha256, 'cc');
  });

  test('legacy manifests without platforms still serve windows', () {
    final legacy = {
      'version': '1.5.4',
      'url': 'https://godesk.nucifer.net/upgrade/GoDesk-1.5.4-x86_64.exe',
      'sha256': 'dd'
    };
    expect(resolveUpdateEntry(legacy, 'windows')!.url, endsWith('.exe'));
    expect(resolveUpdateEntry(legacy, 'linux'), isNull);
  });

  test('compareVersions orders dotted versions', () {
    expect(compareVersions('1.5.11', '1.5.10'), greaterThan(0));
    expect(compareVersions('1.5.10', '1.5.10'), 0);
    expect(compareVersions('1.6', '1.5.99'), greaterThan(0));
  });
}
