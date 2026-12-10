import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:window_manager/window_manager.dart';

/// Shared visual language for the GoDesk desktop shell.
/// Colors are derived from the current [Theme] brightness so the shell
/// follows the existing light/dark theme switch.
class GoDeskColors {
  const GoDeskColors._();

  static const Color primary = Color(0xFF2E6BE6);
  static const Color primaryDark = Color(0xFF1F54C4);
  static const Color primarySoft = Color(0xFFEBF1FE);
  static const Color success = Color(0xFF2FA36B);
  static const Color warning = Color(0xFFE8A23D);
  static const Color danger = Color(0xFFDE5A5F);

  /// Display font for the GoDesk wordmark; Bahnschrift ships with Windows.
  static const String brandFontFamily = 'Bahnschrift';

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color pageBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF15171B) : const Color(0xFFF5F6F8);

  static Color cardBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF1E2126) : Colors.white;

  static Color sidebarBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF1A1D21) : Colors.white;

  static Color border(BuildContext context) =>
      isDark(context) ? const Color(0xFF2B2F36) : const Color(0xFFE6E8ED);

  static Color textMain(BuildContext context) =>
      isDark(context) ? const Color(0xFFE9EBEF) : const Color(0xFF1F2329);

  static Color textSub(BuildContext context) =>
      isDark(context) ? const Color(0xFF9BA1AA) : const Color(0xFF7A8088);

  static Color navSelectedBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF243149) : const Color(0xFFEDF2FC);

  static Color navHoverBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF23262C) : const Color(0xFFF3F5F8);

  /// Theme for the settings page when it is hosted inside the shell, so its
  /// Material cards, switches and dividers match the GoDesk visual language.
  static ThemeData settingsTheme(BuildContext context) {
    final base = Theme.of(context);
    return base.copyWith(
      cardColor: cardBg(context),
      cardTheme: CardTheme(
        color: cardBg(context),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border(context)),
        ),
      ),
      dividerColor: border(context),
      colorScheme: base.colorScheme.copyWith(
        primary: primary,
        secondary: primary,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textMain(context),
        displayColor: textMain(context),
        // Settings subpages are dense; the app default body size reads one
        // notch too large in the fixed shell frame.
        fontSizeFactor: 0.9,
      ),
    );
  }
}

/// A rounded white card used across all shell pages.
class GoDeskCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;

  const GoDeskCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = EdgeInsets.zero,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: GoDeskColors.cardBg(context),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: GoDeskColors.border(context)),
      ),
      child: child,
    );
  }
}

/// Primary blue action button matching the design mockups.
class GoDeskPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final bool loading;

  const GoDeskPrimaryButton({
    super.key,
    required this.text,
    this.onTap,
    this.icon,
    this.height = 44,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: enabled ? onTap : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: GoDeskColors.primary,
          disabledBackgroundColor:
              GoDeskColors.primary.withOpacity(loading ? 0.7 : 0.4),
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) Icon(icon, size: 18),
                  if (icon != null) const SizedBox(width: 6),
                  Text(text,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                ],
              ),
      ),
    );
  }
}

/// Live network quality at the bottom right of the shell.
///
/// The idle shell has no session transport counters, so the configured
/// API server is probed with a lightweight HTTP round-trip and latency,
/// jitter and loss are derived from the recent samples.
class _GoDeskNetworkQuality extends StatefulWidget {
  const _GoDeskNetworkQuality();

  @override
  State<_GoDeskNetworkQuality> createState() => _GoDeskNetworkQualityState();
}

class _GoDeskNetworkQualityState extends State<_GoDeskNetworkQuality> {
  static const _kProbeInterval = Duration(seconds: 4);
  static const _kProbeTimeout = Duration(seconds: 3);
  static const _kWindow = 8;

  final List<int> _rtts = [];
  final List<bool> _oks = [];
  Timer? _timer;
  Uri? _target;
  bool _probing = false;

  @override
  void initState() {
    super.initState();
    _target = _resolveTarget();
    _probe();
    _timer = Timer.periodic(_kProbeInterval, (_) => _probe());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Prefers the login API server; falls back to the rendezvous host's
  /// default API port.
  Uri? _resolveTarget() {
    var base = bind.mainGetOptionSync(key: 'api-server').trim();
    if (base.isEmpty) {
      final host =
          bind.mainGetOptionSync(key: 'custom-rendezvous-server').trim();
      if (host.isNotEmpty) base = 'http://$host:21114';
    }
    if (base.isEmpty) return null;
    if (!base.startsWith('http://') && !base.startsWith('https://')) {
      base = 'http://$base';
    }
    if (!base.endsWith('/')) base = '$base/';
    return Uri.tryParse(base);
  }

  Future<void> _probe() async {
    final target = _target;
    if (target == null || _probing) return;
    _probing = true;
    final watch = Stopwatch()..start();
    var ok = false;
    try {
      final resp = await http.get(target).timeout(_kProbeTimeout);
      // Any HTTP answer below 5xx proves reachability; only transport
      // failures and server errors count as lost probes.
      ok = resp.statusCode < 500;
    } catch (_) {
      ok = false;
    }
    watch.stop();
    _probing = false;
    if (!mounted) return;
    setState(() {
      if (ok) _rtts.add(watch.elapsedMilliseconds);
      if (_rtts.length > _kWindow) _rtts.removeAt(0);
      _oks.add(ok);
      if (_oks.length > _kWindow) _oks.removeAt(0);
    });
  }

  int get _avgRtt => _rtts.isEmpty
      ? 0
      : (_rtts.reduce((a, b) => a + b) / _rtts.length).round();

  int get _jitter {
    if (_rtts.length < 2) return 0;
    var sum = 0;
    for (var i = 1; i < _rtts.length; i++) {
      sum += (_rtts[i] - _rtts[i - 1]).abs();
    }
    return (sum / (_rtts.length - 1)).round();
  }

  int get _lossPct => _oks.isEmpty
      ? 0
      : ((_oks.where((e) => !e).length / _oks.length) * 100).round();

  String get _qualityLabelText {
    if (_oks.isEmpty) return translate('Checking...');
    if (_rtts.isEmpty || _lossPct >= 50) return translate('Poor');
    if (_lossPct > 0 || _avgRtt > 250) return translate('Fair');
    if (_avgRtt <= 150 && _jitter <= 40) return translate('Excellent');
    return translate('Fair');
  }

  Color _qualityColor(BuildContext context) {
    if (_oks.isEmpty) return GoDeskColors.textSub(context);
    if (_rtts.isEmpty || _lossPct >= 50) return GoDeskColors.danger;
    if (_lossPct > 0 || _avgRtt > 250) return GoDeskColors.warning;
    if (_avgRtt <= 150 && _jitter <= 40) return GoDeskColors.success;
    return GoDeskColors.warning;
  }

  String get _tooltip {
    final target = _target;
    if (target == null) {
      return translate(
          'No server configured. Network quality cannot be checked.');
    }
    return [
      translate('Network quality: {$_qualityLabelText}'),
      translate('Probe server: {$target}'),
      '${translate('Latency')}: $_avgRtt ms (${translate('average of the last {$_rtts.length} successful responses')})',
      '${translate('Jitter')}: $_jitter ms (${translate('average variation between adjacent latencies')})',
      '${translate('Loss')}: $_lossPct% (${translate('share of failed probes among the last {$_oks.length} probes')})',
      '',
      translate('Bandwidth cannot be measured without a remote session.'),
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    if (_target == null) {
      return Tooltip(
        message: _tooltip,
        child: Icon(Icons.wifi_off,
            size: 14, color: GoDeskColors.textSub(context)),
      );
    }
    final color = _qualityColor(context);
    final text = _oks.isEmpty
        ? translate('Checking...')
        : '${translate('Latency')} $_avgRtt ms · ${translate('Jitter')} $_jitter ms · ${translate('Loss')} $_lossPct%';
    return Tooltip(
      message: _tooltip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  fontSize: 11.5, color: GoDeskColors.textSub(context))),
        ],
      ),
    );
  }
}

/// Section title with leading icon, e.g. "最近连接".
class GoDeskSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final Color? iconColor;

  const GoDeskSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon,
            size: 20, color: iconColor ?? GoDeskColors.textMain(context)),
        const SizedBox(width: 8),
        Text(title,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: GoDeskColors.textMain(context))),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// The small "— □ ✕" window controls shown at the top right of the mockups.
class GoDeskWindowButtons extends StatelessWidget {
  const GoDeskWindowButtons({super.key});

  Widget _button(BuildContext context, IconData icon, VoidCallback onTap,
      {bool close = false}) {
    final hover = false.obs;
    return Obx(() => MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hover.value = true,
          onExit: (_) => hover.value = false,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 36,
              height: 30,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: hover.value
                    ? (close
                        ? GoDeskColors.danger
                        : GoDeskColors.navHoverBg(context))
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                size: 16,
                color: hover.value && close
                    ? Colors.white
                    : GoDeskColors.textSub(context),
              ),
            ),
          ),
        ));
  }

  @override
  Widget build(BuildContext context) {
    if (isMacOS) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(context, Icons.remove, () => windowManager.minimize()),
        _button(context, Icons.close, () => windowManager.close(), close: true),
      ],
    );
  }
}

/// Bottom status bar showing the server connection state.
class GoDeskStatusBar extends StatelessWidget {
  final Widget? trailing;
  const GoDeskStatusBar({super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: GoDeskColors.cardBg(context),
        border: Border(top: BorderSide(color: GoDeskColors.border(context))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ListenableBuilder(
        listenable: gFFI.serverModel,
        builder: (context, _) {
          // connectStatus: -1 not ready, 0 connecting, >0 ready.
          final status = gFFI.serverModel.connectStatus;
          final ok = status > 0;
          final connecting = status == 0;
          final text = ok
              ? translate('Ready')
              : connecting
                  ? translate('connecting_status')
                  : translate('not_ready_status');
          return Row(
            children: [
              Icon(
                ok
                    ? Icons.check_circle
                    : connecting
                        ? Icons.sync
                        : Icons.error_outline,
                size: 15,
                color: ok
                    ? GoDeskColors.success
                    : connecting
                        ? GoDeskColors.warning
                        : GoDeskColors.danger,
              ),
              const SizedBox(width: 7),
              Text(text,
                  style: TextStyle(
                      fontSize: 12, color: GoDeskColors.textSub(context))),
              const Spacer(),
              if (trailing != null) trailing!,
              const SizedBox(width: 12),
              const _GoDeskNetworkQuality(),
            ],
          );
        },
      ),
    );
  }
}

/// Fixed main-window layout size used by the GoDesk design reference.
const kGoDeskWindowSize = Size(1100, 740);

/// Pins the main window to [kGoDeskWindowSize] and disables resizing and
/// maximizing, matching the fixed-size GoDesk layout.
Future<void> applyGoDeskWindowConstraints() async {
  if (!isWindows) return;
  try {
    await windowManager.setResizable(false);
    await windowManager.setMaximumSize(kGoDeskWindowSize);
    await windowManager.setSize(kGoDeskWindowSize);
    await windowManager.center();
  } catch (e) {
    debugPrint('applyGoDeskWindowConstraints: $e');
  }
}

/// Coarse relative time for a peer's last connection, e.g. "Just now", "2 hours ago".
String goDeskRelativeTime(int epochMillis) {
  if (epochMillis <= 0) return '';
  final diff = DateTime.now()
      .difference(DateTime.fromMillisecondsSinceEpoch(epochMillis));
  if (diff.inMinutes < 1) return translate('Just now');
  if (diff.inMinutes < 60) return translate('{${diff.inMinutes}} minutes ago');
  if (diff.inHours < 24) return translate('{${diff.inHours}} hours ago');
  if (diff.inDays < 30) return translate('{${diff.inDays}} days ago');
  return translate('{${(diff.inDays / 30).floor()}} months ago');
}
