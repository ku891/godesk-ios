import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Device families reported by peers through the `platform` field.
enum GoDeskPlatform { windows, macos, linux, android, ios, other }

/// Peer configs store the raw platform string ("Windows", "Mac OS", "Linux",
/// "Android", "iOS"), so the match here is case-insensitive and also accepts
/// the lowercase names used elsewhere in the code base.
GoDeskPlatform goDeskPlatformOf(String platform) {
  switch (platform.trim().toLowerCase()) {
    case 'windows':
    case 'win':
      return GoDeskPlatform.windows;
    case 'mac os':
    case 'macos':
    case 'mac':
      return GoDeskPlatform.macos;
    case 'linux':
      return GoDeskPlatform.linux;
    case 'android':
      return GoDeskPlatform.android;
    case 'ios':
      return GoDeskPlatform.ios;
    default:
      return GoDeskPlatform.other;
  }
}

/// Display name for [platform]; unknown platforms are shown as-is.
String goDeskPlatformName(String platform) {
  switch (goDeskPlatformOf(platform)) {
    case GoDeskPlatform.windows:
      return 'Windows';
    case GoDeskPlatform.macos:
      return 'macOS';
    case GoDeskPlatform.linux:
      return 'Linux';
    case GoDeskPlatform.android:
      return 'Android';
    case GoDeskPlatform.ios:
      return 'iOS';
    case GoDeskPlatform.other:
      return platform.trim();
  }
}

/// Platform of the machine running this client, for the local device row.
String goDeskLocalPlatformName() {
  if (isWindows) return 'Windows';
  if (isMacOS) return 'Mac OS';
  return 'Linux';
}

Color _platformColor(GoDeskPlatform platform) {
  switch (platform) {
    case GoDeskPlatform.windows:
      return const Color(0xFF2E6BE6);
    case GoDeskPlatform.macos:
      return const Color(0xFF7C6CE8);
    case GoDeskPlatform.linux:
      return const Color(0xFFE8943D);
    case GoDeskPlatform.android:
      return const Color(0xFF2FA36B);
    case GoDeskPlatform.ios:
      return const Color(0xFF64748B);
    case GoDeskPlatform.other:
      return const Color(0xFF8A919B);
  }
}

/// Device thumbnail showing the brand mark of [platform]'s operating system,
/// used in front of the recent connection and device list rows.
class GoDeskPlatformBadge extends StatelessWidget {
  final String platform;
  final double size;

  const GoDeskPlatformBadge(
      {super.key, required this.platform, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final kind = goDeskPlatformOf(platform);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _platformColor(kind),
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: _brandMark(kind, size * 0.54),
    );
  }

  Widget _brandMark(GoDeskPlatform kind, double size) {
    // The Apple mark would render macOS and iOS identically; a phone glyph
    // keeps "Apple computer" and "Apple phone" distinguishable.
    if (kind == GoDeskPlatform.ios) {
      return Icon(Icons.phone_iphone, size: size, color: Colors.white);
    }
    final asset = switch (kind) {
      GoDeskPlatform.windows => 'assets/win.svg',
      GoDeskPlatform.macos => 'assets/mac.svg',
      GoDeskPlatform.linux => 'assets/linux.svg',
      GoDeskPlatform.android => 'assets/android.svg',
      GoDeskPlatform.ios || GoDeskPlatform.other => null,
    };
    if (asset == null) {
      return Icon(Icons.devices_other, size: size, color: Colors.white);
    }
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
    );
  }
}
