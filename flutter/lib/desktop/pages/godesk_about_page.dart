import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/godesk_shell.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_theme.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_update_manifest.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher_string.dart';

/// About page of the GoDesk shell.
class GoDeskAboutPage extends StatefulWidget {
  const GoDeskAboutPage({super.key});

  @override
  State<GoDeskAboutPage> createState() => _GoDeskAboutPageState();
}

class _GoDeskAboutPageState extends State<GoDeskAboutPage> {
  String _version = '';
  String _buildDate = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final version = await bind.mainGetVersion();
    final buildDate = await bind.mainGetBuildDate();
    if (mounted) {
      setState(() {
        _version = version;
        _buildDate = buildDate;
      });
    }
  }

  Widget _infoRow(
      BuildContext context, IconData icon, String label, Widget value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 20, color: GoDeskColors.textMain(context)),
          const SizedBox(width: 14),
          SizedBox(
            width: 90,
            child: Text(label,
                style: TextStyle(
                    fontSize: 13.5, color: GoDeskColors.textSub(context))),
          ),
          Expanded(child: value),
        ],
      ),
    );
  }

  Widget _link(BuildContext context, String text, String url,
      {IconData? trailing}) {
    return InkWell(
      onTap: () async {
        if (await canLaunchUrlString(url)) {
          launchUrlString(url);
        }
      },
      borderRadius: BorderRadius.circular(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13.5, color: GoDeskColors.primary)),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            Icon(trailing, size: 15, color: GoDeskColors.primary),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appName = bind.mainGetAppNameSync();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(translate('About'),
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: GoDeskColors.textMain(context))),
          const SizedBox(height: 12),
          GoDeskCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                // Brand banner
                Container(
                  height: 260,
                  decoration: BoxDecoration(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(14)),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: GoDeskColors.isDark(context)
                          ? [
                              const Color(0xFF1C2430),
                              const Color(0xFF191C21),
                            ]
                          : [
                              const Color(0xFFEBF1FB),
                              const Color(0xFFFAFBFD),
                            ],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -60,
                        top: -70,
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: GoDeskColors.primary.withOpacity(
                                GoDeskColors.isDark(context) ? 0.12 : 0.06),
                          ),
                        ),
                      ),
                      Positioned(
                        left: -50,
                        bottom: -80,
                        child: Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: GoDeskColors.primary.withOpacity(
                                GoDeskColors.isDark(context) ? 0.10 : 0.05),
                          ),
                        ),
                      ),
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            loadIcon(84),
                            const SizedBox(height: 12),
                            Text(
                              appName,
                              style: TextStyle(
                                fontFamily: GoDeskColors.brandFontFamily,
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: GoDeskColors.isDark(context)
                                    ? GoDeskColors.textMain(context)
                                    : const Color(0xFF1B3A6B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                                translate(
                                    'Connecting the world, at your fingertips'),
                                style: TextStyle(
                                    fontSize: 13,
                                    color: GoDeskColors.textSub(context))),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 7),
                              decoration: BoxDecoration(
                                color: GoDeskColors.cardBg(context)
                                    .withOpacity(0.8),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: GoDeskColors.border(context)),
                              ),
                              child: Text(
                                _version.isEmpty
                                    ? ''
                                    : '${translate('Version')} $_version (Build $_buildDate)',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: GoDeskColors.textMain(context)),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const _UpdateCheck(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 1, color: GoDeskColors.border(context)),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _infoRow(
                              context,
                              Icons.inventory_2_outlined,
                              translate('Based on project'),
                              Text(translate('RustDesk open source project'),
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      color: GoDeskColors.textMain(context))),
                            ),
                            _infoRow(
                              context,
                              Icons.balance_outlined,
                              translate('Open source license'),
                              Text('AGPL-3.0',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      color: GoDeskColors.textMain(context))),
                            ),
                            _infoRow(
                              context,
                              Icons.public_outlined,
                              translate('Official website'),
                              _link(context, 'https://godesk.nucifer.net',
                                  'https://godesk.nucifer.net',
                                  trailing: Icons.open_in_new),
                            ),
                            _infoRow(
                              context,
                              Icons.mail_outline,
                              translate('Contact us'),
                              _link(context, 'support@nucifer.net',
                                  'mailto:support@nucifer.net',
                                  trailing: Icons.open_in_new),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 120,
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        color: GoDeskColors.border(context),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ShaderMask(
                            shaderCallback: (bounds) => LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: GoDeskColors.isDark(context)
                                  ? [
                                      const Color(0xFF8FB8FF),
                                      const Color(0xFF4C86F5),
                                    ]
                                  : [
                                      const Color(0xFF2E6BE6),
                                      const Color(0xFF7FA9F5),
                                    ],
                            ).createShader(bounds),
                            child: Text(
                              translate('Making remote connections simple'),
                              style: const TextStyle(
                                fontSize: 23,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: 46,
                            height: 3.5,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              gradient: LinearGradient(
                                colors: GoDeskColors.isDark(context)
                                    ? [
                                        const Color(0xFF8FB8FF),
                                        const Color(0xFF4C86F5),
                                      ]
                                    : [
                                        const Color(0xFF2E6BE6),
                                        const Color(0xFF7FA9F5),
                                      ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '© ${DateTime.now().year} GoDesk. ${translate('Based on the RustDesk open source project, licensed under AGPL-3.0.')}',
                  style: TextStyle(
                      fontSize: 12.5, color: GoDeskColors.textSub(context)),
                ),
              ),
              SizedBox(
                width: 108,
                height: 38,
                child: ElevatedButton(
                  onPressed: () => Get.find<GoDeskNavController>()
                      .go(GoDeskNavController.remote),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GoDeskColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(translate('OK'), style: TextStyle(fontSize: 14)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _UpdatePhase {
  idle,
  checking,
  latest,
  available,
  downloading,
  installing,
  saved,
  unsupported,
  failed
}

/// Checks the GoDesk upgrade manifest and offers the new build for download.
class _UpdateCheck extends StatefulWidget {
  const _UpdateCheck();

  @override
  State<_UpdateCheck> createState() => _UpdateCheckState();
}

class _UpdateCheckState extends State<_UpdateCheck> {
  static const _kManifestUrl = String.fromEnvironment('GODESK_MANIFEST_URL',
      defaultValue: 'https://godesk.nucifer.net/upgrade/latest.json');
  static const _kWebsite = 'https://godesk.nucifer.net';

  _UpdatePhase _phase = _UpdatePhase.idle;
  String _latest = '';
  String _downloadUrl = '';
  String _sha256 = '';
  String _savedPath = '';
  double? _progress;

  String get _platformKey => godeskPlatformKey(
      windows: isWindows, linux: isLinux, macOS: isMacOS, android: isAndroid);

  Future<void> _check() async {
    setState(() => _phase = _UpdatePhase.checking);
    try {
      final resp = await http
          .get(Uri.parse(_kManifestUrl))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        throw Exception('HTTP ${resp.statusCode}');
      }
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map;
      final entry = resolveUpdateEntry(data, _platformKey,
          preferDeb: isLinux && bind.mainIsInstalled());
      final current = await bind.mainGetVersion();
      if (!mounted) return;
      if (entry == null) {
        setState(() => _phase = _UpdatePhase.unsupported);
      } else if (compareVersions(entry.version, current) > 0) {
        setState(() {
          _phase = _UpdatePhase.available;
          _latest = entry.version;
          _downloadUrl = entry.url;
          _sha256 = entry.sha256;
        });
      } else {
        setState(() => _phase = _UpdatePhase.latest);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _phase = _UpdatePhase.failed);
    }
  }

  static String _downloadsDir() {
    final home = Platform.environment['HOME'] ?? '';
    return home.isEmpty
        ? Directory.systemTemp.path
        : '$home${Platform.pathSeparator}Downloads';
  }

  /// Hands the saved package to the system installer; when no handler is
  /// registered the file simply stays in Downloads.
  static Future<void> _openPath(String path) async {
    try {
      await Process.start('xdg-open', [path], mode: ProcessStartMode.detached);
    } catch (_) {}
  }

  /// Downloads the platform package into a temp file and verifies its SHA256.
  Future<({File file, Directory dir})> _fetchVerified() async {
    final uri = Uri.parse(_downloadUrl);
    final client = http.Client();
    Directory? tempDir;
    try {
      final resp = await client.send(http.Request('GET', uri));
      if (resp.statusCode != 200) {
        throw Exception('HTTP ${resp.statusCode}');
      }
      final total = resp.contentLength ?? -1;
      tempDir = await Directory.systemTemp.createTemp('godesk_update_');
      final name =
          uri.pathSegments.isNotEmpty && uri.pathSegments.last.isNotEmpty
              ? uri.pathSegments.last
              : 'GoDesk-update';
      final file = File('${tempDir.path}${Platform.pathSeparator}$name');
      final sink = file.openWrite();
      var received = 0;
      var lastPercent = -1;
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        received += chunk.length;
        final percent = total > 0 ? received * 100 ~/ total : -1;
        if (percent != lastPercent) {
          lastPercent = percent;
          if (mounted) {
            setState(() => _progress = total > 0 ? received / total : null);
          }
        }
      }
      await sink.flush();
      await sink.close();
      if (_sha256.isNotEmpty) {
        final actual = (await sha256.bind(file.openRead()).first).toString();
        if (actual.toLowerCase() != _sha256.toLowerCase()) {
          throw Exception('SHA256 mismatch');
        }
      }
      return (file: file, dir: tempDir);
    } catch (_) {
      try {
        await tempDir?.delete(recursive: true);
      } catch (_) {}
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Downloads the new build, verifies its SHA256, then hands it to the
  /// platform updater. On Windows the portable installer replaces the app and
  /// exits this process. On Linux the package is copied to Downloads and the
  /// system installer is opened so the distro package manager takes over.
  Future<void> _downloadAndInstall() async {
    setState(() {
      _phase = _UpdatePhase.downloading;
      _progress = null;
    });
    Directory? tempDir;
    try {
      final fetched = await _fetchVerified();
      tempDir = fetched.dir;
      final file = fetched.file;
      if (!mounted) return;
      if (!isWindows) {
        final path =
            '${_downloadsDir()}${Platform.pathSeparator}${file.uri.pathSegments.last}';
        await Directory(_downloadsDir()).create(recursive: true);
        final saved = await file.copy(path);
        await tempDir.delete(recursive: true);
        tempDir = null;
        unawaited(_openPath(saved.path));
        if (!mounted) return;
        setState(() {
          _phase = _UpdatePhase.saved;
          _savedPath = saved.path;
        });
        return;
      }
      setState(() => _phase = _UpdatePhase.installing);
      // An installed copy is replaced in place: the updater closes this process
      // itself and relaunches the new build, so this process must stay alive
      // instead of exiting right after spawning the package. A portable copy is
      // still only spawned, and this process exits so that instance takes over.
      final installed = bind.mainIsInstalled();
      await Process.start(file.path, installed ? const ['--update'] : const [],
          mode: ProcessStartMode.detached);
      if (installed) {
        // Fallback so a package that never reaches the updater cannot leave the
        // dialog stuck; the normal update path kills this process long before.
        Timer(const Duration(seconds: 90), () {
          if (mounted && _phase == _UpdatePhase.installing) {
            setState(() => _phase = _UpdatePhase.available);
          }
        });
      } else {
        await Future.delayed(const Duration(milliseconds: 300));
        exit(0);
      }
    } catch (_) {
      try {
        await tempDir?.delete(recursive: true);
      } catch (_) {}
      if (!mounted) return;
      setState(() => _phase = _UpdatePhase.failed);
    }
  }

  Widget _linkRow(IconData icon, String text, Color color,
      {required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(fontSize: 12.5, color: color)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _UpdatePhase.checking:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(strokeWidth: 1.6)),
            const SizedBox(width: 8),
            Text(translate('Checking for updates...'),
                style: TextStyle(
                    fontSize: 12.5, color: GoDeskColors.textSub(context))),
          ],
        );
      case _UpdatePhase.latest:
        return _linkRow(Icons.check_circle_outline,
            translate('You are up to date'), const Color(0xFF34A853),
            onTap: _check);
      case _UpdatePhase.failed:
        return _linkRow(
            Icons.refresh,
            translate('Failed to check for updates. Click to retry.'),
            GoDeskColors.textSub(context),
            onTap: _check);
      case _UpdatePhase.available:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(translate('New version found: v{$_latest}'),
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: GoDeskColors.primary)),
            const SizedBox(width: 10),
            SizedBox(
              height: 28,
              child: ElevatedButton(
                onPressed: _downloadAndInstall,
                style: ElevatedButton.styleFrom(
                  backgroundColor: GoDeskColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                    isWindows
                        ? translate('Download and install')
                        : translate('Download'),
                    style: TextStyle(fontSize: 12.5)),
              ),
            ),
          ],
        );
      case _UpdatePhase.downloading:
        final percent =
            _progress == null ? null : (_progress! * 100).toStringAsFixed(0);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                percent == null
                    ? translate('Download')
                    : translate('Downloading {$percent%}'),
                style: TextStyle(
                    fontSize: 12.5, color: GoDeskColors.textSub(context))),
            const SizedBox(width: 10),
            SizedBox(
              width: 140,
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 5,
                backgroundColor: GoDeskColors.border(context),
                color: GoDeskColors.primary,
              ),
            ),
          ],
        );
      case _UpdatePhase.installing:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(strokeWidth: 1.6)),
            const SizedBox(width: 8),
            Text(translate('Installing ...'),
                style: TextStyle(
                    fontSize: 12.5, color: GoDeskColors.textSub(context))),
          ],
        );
      case _UpdatePhase.saved:
        return _linkRow(Icons.download_done,
            translate('Saved to {$_savedPath}'), const Color(0xFF34A853),
            onTap: () => unawaited(_openPath(_savedPath)));
      case _UpdatePhase.unsupported:
        return _linkRow(
            Icons.open_in_new,
            translate('Download from the official website'),
            GoDeskColors.primary, onTap: () async {
          if (await canLaunchUrlString(_kWebsite)) {
            launchUrlString(_kWebsite);
          }
        });
      case _UpdatePhase.idle:
        return _linkRow(Icons.system_update_alt, translate('Check for updates'),
            GoDeskColors.primary,
            onTap: _check);
    }
  }
}
