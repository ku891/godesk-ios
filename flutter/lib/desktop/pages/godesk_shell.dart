import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/pages/godesk_about_page.dart';
import 'package:flutter_hbb/desktop/pages/godesk_device_list_page.dart';
import 'package:flutter_hbb/desktop/pages/godesk_file_transfer_page.dart';
import 'package:flutter_hbb/desktop/pages/godesk_remote_page.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_theme.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/utils/multi_window_manager.dart';
import 'package:get/get.dart';

import '../../common/widgets/login.dart';
import '../../common/widgets/peers_view.dart';

/// Navigation state of the main window shell.
class GoDeskNavController extends GetxController {
  static const int remote = 0;
  static const int devices = 1;
  static const int fileTransfer = 2;
  static const int settings = 3;
  static const int about = 4;

  final RxInt index = remote.obs;

  void go(int i) => index.value = i;

  void openSettings([SettingsTabKey? tab]) {
    index.value = settings;
    if (tab != null) {
      Future.delayed(const Duration(milliseconds: 60),
          () => DesktopSettingPage.jumpToTab(tab));
    }
  }
}

class GoDeskShell extends StatefulWidget {
  const GoDeskShell({super.key});

  @override
  State<GoDeskShell> createState() => _GoDeskShellState();
}

class _GoDeskShellState extends State<GoDeskShell> {
  late final GoDeskNavController _nav;
  final Set<int> _visited = {GoDeskNavController.remote};
  final GlobalKey _stackKey = GlobalKey();
  _MenuState? _menu;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<GoDeskNavController>()) {
      _nav = Get.find<GoDeskNavController>();
      _visited.add(_nav.index.value);
    } else {
      _nav = Get.put(GoDeskNavController());
    }
    ever<int>(_nav.index, (i) {
      if (!_visited.contains(i) && mounted) {
        setState(() => _visited.add(i));
      }
    });
    platformFFI.registerEventHandler('godesk_navigate', 'godesk_navigate',
        (evt) async {
      final page = evt['page'];
      if (page == 'settings') {
        _nav.openSettings();
      } else if (page == 'update') {
        _nav.go(GoDeskNavController.about);
      }
    });
  }

  @override
  void dispose() {
    platformFFI.unregisterEventHandler('godesk_navigate', 'godesk_navigate');
    if (Get.isRegistered<GoDeskNavController>()) {
      Get.delete<GoDeskNavController>();
    }
    super.dispose();
  }

  void _openMenu(
      BuildContext anchorContext, List<_MenuEntry> entries, double width) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || stackBox == null) return;
    final origin = stackBox.globalToLocal(box.localToGlobal(Offset.zero));
    setState(() {
      _menu = _MenuState(
        anchor: Rect.fromLTWH(
            origin.dx, origin.dy, box.size.width, box.size.height),
        entries: entries,
        width: width,
      );
    });
  }

  void _closeMenu() {
    if (_menu == null) return;
    setState(() => _menu = null);
  }

  Widget _menuItem(BuildContext context, _MenuEntry entry) {
    return InkWell(
      onTap: () {
        _closeMenu();
        entry.onTap?.call();
      },
      child: Container(
        height: 40,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            if (entry.icon != null) ...[
              Icon(entry.icon, size: 18, color: GoDeskColors.textSub(context)),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5, color: GoDeskColors.textMain(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Overlay based popups (PopupMenuButton / MenuAnchor) do not receive taps
  /// in this window, so menus are rendered in-page instead.
  Widget _buildMenuLayer(BuildContext context) {
    final menu = _menu!;
    final height = 12.0 + menu.entries.length * 40;
    return LayoutBuilder(builder: (context, constraints) {
      var left = menu.anchor.right - menu.width;
      final maxLeft = constraints.maxWidth - menu.width - 8;
      if (left > maxLeft) left = maxLeft;
      if (left < 8) left = 8;
      var top = menu.anchor.bottom + 4;
      if (top + height > constraints.maxHeight - 8) {
        top = menu.anchor.top - height - 4;
      }
      if (top < 8) top = 8;
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _closeMenu,
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: menu.width,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: GoDeskColors.cardBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: GoDeskColors.border(context)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final e in menu.entries) _menuItem(context, e),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _page(int i) {
    switch (i) {
      case GoDeskNavController.devices:
        return const GoDeskDeviceListPage();
      case GoDeskNavController.fileTransfer:
        return const GoDeskFileTransferPage();
      case GoDeskNavController.settings:
        return Builder(
          builder: (context) => Theme(
            data: GoDeskColors.settingsTheme(context),
            child: DesktopSettingPage(
              key: ValueKey('godesk-settings'),
              initialTabkey: SettingsTabKey.general,
              embedded: true,
            ),
          ),
        );
      case GoDeskNavController.about:
        return const GoDeskAboutPage();
      case GoDeskNavController.remote:
      default:
        return const GoDeskRemotePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: _stackKey,
      children: [
        _buildShell(context),
        if (_menu != null) Positioned.fill(child: _buildMenuLayer(context)),
      ],
    );
  }

  Widget _buildShell(BuildContext context) {
    return Container(
      color: GoDeskColors.pageBg(context),
      child: Row(
        children: [
          _GoDeskSidebar(nav: _nav),
          Expanded(
            child: Column(
              children: [
                _GoDeskTopBar(nav: _nav, onMenu: _openMenu),
                const _GoDeskInstallBanner(),
                Expanded(
                  child: Obx(() => IndexedStack(
                        index: _nav.index.value,
                        children: List.generate(5, (i) {
                          return _visited.contains(i)
                              ? _page(i)
                              : const SizedBox.shrink();
                        }),
                      )),
                ),
                const GoDeskStatusBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoDeskSidebar extends StatelessWidget {
  final GoDeskNavController nav;
  const _GoDeskSidebar({required this.nav});

  static const _items = [
    (
      GoDeskNavController.remote,
      Icons.desktop_windows_outlined,
      Icons.desktop_windows,
      'Remote Control'
    ),
    (
      GoDeskNavController.devices,
      Icons.grid_view_outlined,
      Icons.grid_view_rounded,
      'Device list'
    ),
    (
      GoDeskNavController.fileTransfer,
      Icons.folder_outlined,
      Icons.folder,
      'File Transfer'
    ),
    (
      GoDeskNavController.settings,
      Icons.settings_outlined,
      Icons.settings,
      'Settings'
    ),
    (GoDeskNavController.about, Icons.info_outline, Icons.info, 'About'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 216,
      decoration: BoxDecoration(
        color: GoDeskColors.sidebarBg(context),
        border: Border(right: BorderSide(color: GoDeskColors.border(context))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, isMacOS ? 40 : 22, 16, 18),
            child: Row(
              children: [
                loadIcon(30),
                const SizedBox(width: 10),
                Text(
                  bind.mainGetAppNameSync(),
                  style: TextStyle(
                    fontFamily: GoDeskColors.brandFontFamily,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: GoDeskColors.textMain(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          ..._items.map((e) => _GoDeskNavItem(
                index: e.$1,
                unselected: e.$2,
                selected: e.$3,
                label: translate(e.$4),
                nav: nav,
              )),
          const Spacer(),
          _brandCard(context),
        ],
      ),
    );
  }

  Widget _brandCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      padding: const EdgeInsets.only(top: 18, bottom: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: GoDeskColors.isDark(context)
              ? [
                  GoDeskColors.primary.withOpacity(0.22),
                  GoDeskColors.primary.withOpacity(0.05),
                ]
              : [
                  const Color(0xFFE7EEFB),
                  const Color(0xFFF7F9FD),
                ],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Opacity(
            opacity: 0.16,
            child: Image.asset('assets/icon.png',
                width: 72, errorBuilder: (_, __, ___) => const SizedBox()),
          ),
          const SizedBox(height: 8),
          Text(
            bind.mainGetAppNameSync(),
            style: TextStyle(
              fontFamily: GoDeskColors.brandFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: GoDeskColors.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            translate('Connecting the world, at your fingertips'),
            textAlign: TextAlign.center,
            style:
                TextStyle(fontSize: 10.5, color: GoDeskColors.textSub(context)),
          ),
        ],
      ),
    );
  }
}

class _GoDeskNavItem extends StatefulWidget {
  final int index;
  final IconData unselected;
  final IconData selected;
  final String label;
  final GoDeskNavController nav;

  const _GoDeskNavItem({
    required this.index,
    required this.unselected,
    required this.selected,
    required this.label,
    required this.nav,
  });

  @override
  State<_GoDeskNavItem> createState() => _GoDeskNavItemState();
}

class _GoDeskNavItemState extends State<_GoDeskNavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final active = widget.nav.index.value == widget.index;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: () => widget.nav.go(widget.index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            height: 44,
            decoration: BoxDecoration(
              color: active
                  ? GoDeskColors.navSelectedBg(context)
                  : (_hover
                      ? GoDeskColors.navHoverBg(context)
                      : Colors.transparent),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 20,
                  decoration: BoxDecoration(
                    color: active ? GoDeskColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 13),
                Icon(
                  active ? widget.selected : widget.unselected,
                  size: 20,
                  color: active
                      ? GoDeskColors.primary
                      : GoDeskColors.textSub(context),
                ),
                const SizedBox(width: 11),
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active
                        ? GoDeskColors.primary
                        : GoDeskColors.textMain(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _GoDeskTopBar extends StatelessWidget {
  final GoDeskNavController nav;
  final void Function(BuildContext, List<_MenuEntry>, double) onMenu;
  const _GoDeskTopBar({required this.nav, required this.onMenu});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => startDragging(true),
      child: Container(
        height: 48,
        padding: EdgeInsets.only(left: isMacOS ? 78 : 16, right: 10),
        child: Row(
          children: [
            Obx(() => nav.index.value == GoDeskNavController.devices
                ? const _GoDeskGlobalSearch()
                : const SizedBox.shrink()),
            const Spacer(),
            _GoDeskUserMenu(onMenu: onMenu),
            const SizedBox(width: 6),
            const GoDeskWindowButtons(),
          ],
        ),
      ),
    );
  }
}

/// Large search box shown on the device list page; drives the shared
/// [peerSearchText] filter used by the peers views.
class _GoDeskGlobalSearch extends StatelessWidget {
  const _GoDeskGlobalSearch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 420,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: GoDeskColors.cardBg(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GoDeskColors.border(context)),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 18, color: GoDeskColors.textSub(context)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: peerSearchTextController,
              onChanged: (v) => peerSearchText.value = v,
              style: TextStyle(
                  fontSize: 13.5, color: GoDeskColors.textMain(context)),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: translate('Search ID'),
                hintStyle: TextStyle(
                    fontSize: 13.5, color: GoDeskColors.textSub(context)),
              ),
            ).workaroundFreezeLinuxMint(),
          ),
          if (peerSearchTextController.text.isNotEmpty)
            InkWell(
              onTap: () {
                peerSearchTextController.clear();
                peerSearchText.value = '';
              },
              child: Icon(Icons.close,
                  size: 16, color: GoDeskColors.textSub(context)),
            ),
        ],
      ),
    );
  }
}

class _MenuEntry {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  const _MenuEntry({required this.label, this.icon, this.onTap});
}

class _MenuState {
  final Rect anchor;
  final List<_MenuEntry> entries;
  final double width;

  const _MenuState({
    required this.anchor,
    required this.entries,
    required this.width,
  });
}

class _GoDeskUserMenu extends StatelessWidget {
  final void Function(BuildContext, List<_MenuEntry>, double) onMenu;

  const _GoDeskUserMenu({required this.onMenu});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final loggedIn = gFFI.userModel.userName.value.isNotEmpty;
      return Builder(
        builder: (menuContext) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onMenu(
              menuContext,
              [
                if (!loggedIn)
                  _MenuEntry(
                    label: translate('Login'),
                    icon: Icons.login,
                    onTap: loginDialog,
                  )
                else
                  _MenuEntry(
                    label: translate('Logout'),
                    icon: Icons.logout,
                    onTap: logOutConfirmDialog,
                  ),
              ],
              130),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: GoDeskColors.primarySoft
                  .withOpacity(GoDeskColors.isDark(context) ? 0.2 : 1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              loggedIn ? Icons.person : Icons.person_outline,
              size: 18,
              color: GoDeskColors.primary,
            ),
          ),
        ),
      );
    });
  }
}

/// Reminds the user to install GoDesk when running the portable or
/// development build, so the system service is available.
class _GoDeskInstallBanner extends StatefulWidget {
  const _GoDeskInstallBanner();

  @override
  State<_GoDeskInstallBanner> createState() => _GoDeskInstallBannerState();
}

class _GoDeskInstallBannerState extends State<_GoDeskInstallBanner> {
  bool _closed = false;

  @override
  Widget build(BuildContext context) {
    if (_closed ||
        !isWindows ||
        bind.isDisableInstallation() ||
        bind.mainIsInstalled()) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      height: 36,
      decoration: BoxDecoration(
        color: GoDeskColors.primarySoft
            .withOpacity(GoDeskColors.isDark(context) ? 0.16 : 1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: GoDeskColors.primary.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 16, color: GoDeskColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              translate(
                  'GoDesk is not installed. Install it to enable auto start and a stable background service.'),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5, color: GoDeskColors.textMain(context)),
            ),
          ),
          TextButton(
            onPressed: () async {
              await rustDeskWinManager.closeAllSubWindows();
              bind.mainGotoInstall();
            },
            style: TextButton.styleFrom(
              foregroundColor: GoDeskColors.primary,
              textStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(translate('Install now')),
          ),
          InkWell(
            onTap: () => setState(() => _closed = true),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(Icons.close,
                  size: 14, color: GoDeskColors.textSub(context)),
            ),
          ),
        ],
      ),
    );
  }
}
