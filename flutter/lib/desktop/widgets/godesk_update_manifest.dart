// Platform-aware resolution of the GoDesk update manifest (latest.json).
//
// The manifest may carry one package per platform:
//
// {
//   "version": "1.5.11",
//   "url": ".../GoDesk-1.5.11-x86_64.exe",
//   "sha256": "...",
//   "platforms": {
//     "windows": { "version": "1.5.11", "url": "...", "sha256": "..." },
//     "linux":   { "version": "1.5.11", "url": "...tar.gz", "sha256": "...",
//                  "deb_url": "...", "deb_sha256": "..." }
//   }
// }
//
// Manifests written before the per-platform schema only describe the Windows
// build at the top level; they are still honoured on Windows so clients that
// predate this file keep upgrading.

class GoDeskUpdateEntry {
  final String version;
  final String url;
  final String sha256;

  const GoDeskUpdateEntry({
    required this.version,
    required this.url,
    required this.sha256,
  });
}

/// Manifest key of the running platform, '' when the platform is unknown.
String godeskPlatformKey({
  required bool windows,
  required bool linux,
  required bool macOS,
  required bool android,
}) {
  if (windows) return 'windows';
  if (linux) return 'linux';
  if (macOS) return 'macos';
  if (android) return 'android';
  return '';
}

/// Compares dotted version strings; >0 means [a] is newer than [b].
int compareVersions(String a, String b) {
  final pa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final pb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final n = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < n; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// Returns the upgrade package for [platformKey], or null when the manifest
/// carries none. With [preferDeb], a Linux entry's `deb_url`/`deb_sha256`
/// pair takes precedence, so an installed package upgrades through the distro
/// package manager instead of replacing files behind its back.
GoDeskUpdateEntry? resolveUpdateEntry(
  Map data,
  String platformKey, {
  bool preferDeb = false,
}) {
  Map? entry;
  final platforms = data['platforms'];
  if (platforms is Map && platforms[platformKey] is Map) {
    entry = platforms[platformKey] as Map;
  } else if (platformKey == 'windows') {
    entry = data;
  }
  if (entry == null) return null;
  final version = (entry['version'] ?? data['version'] ?? '').toString().trim();
  var url = (entry['url'] ?? '').toString().trim();
  var sha256 = (entry['sha256'] ?? '').toString().trim();
  if (preferDeb) {
    final debUrl = (entry['deb_url'] ?? '').toString().trim();
    if (debUrl.isNotEmpty) {
      url = debUrl;
      sha256 = (entry['deb_sha256'] ?? '').toString().trim();
    }
  }
  if (version.isEmpty || url.isEmpty) return null;
  return GoDeskUpdateEntry(version: version, url: url, sha256: sha256);
}
