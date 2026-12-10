import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/pages/godesk_shell.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_platform_badge.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_theme.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// Remote control home page: local ID/password card, connect card and
/// recent sessions list.
class GoDeskRemotePage extends StatefulWidget {
  const GoDeskRemotePage({super.key});

  @override
  State<GoDeskRemotePage> createState() => _GoDeskRemotePageState();
}

class _GoDeskRemotePageState extends State<GoDeskRemotePage> {
  final GlobalKey _stackKey = GlobalKey();
  _MenuState? _menu;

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
    final color = entry.disabled
        ? GoDeskColors.textSub(context)
        : GoDeskColors.textMain(context);
    return InkWell(
      onTap: entry.disabled
          ? null
          : () {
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
              Icon(entry.icon, size: 16, color: GoDeskColors.textSub(context)),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, color: color),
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
    var height = 12.0;
    for (final entry in menu.entries) {
      height += 40;
      if (entry.dividerBefore) height += 9;
    }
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
                    for (final entry in menu.entries) ...[
                      if (entry.dividerBefore)
                        Divider(height: 9, color: GoDeskColors.border(context)),
                      _menuItem(context, entry),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isOutgoingOnly = bind.isOutgoingOnly();
    return Stack(
      key: _stackKey,
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isOutgoingOnly) buildPresetPasswordWarning(),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isOutgoingOnly)
                      Expanded(child: _IdPasswordCard())
                    else
                      Expanded(child: _OutgoingOnlyBanner()),
                    const SizedBox(width: 16),
                    SizedBox(
                        width: 330, child: _ConnectCard(onMenu: _openMenu)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GoDeskSectionHeader(
                icon: Icons.history,
                title: translate('Recent connections'),
                trailing: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => Get.find<GoDeskNavController>()
                        .go(GoDeskNavController.devices),
                    child: Row(
                      children: [
                        Text(translate('More'),
                            style: TextStyle(
                                fontSize: 13, color: GoDeskColors.primary)),
                        Icon(Icons.chevron_right,
                            size: 18, color: GoDeskColors.primary),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _RecentConnections(onMenu: _openMenu),
            ],
          ),
        ),
        if (_menu != null) Positioned.fill(child: _buildMenuLayer(context)),
      ],
    );
  }
}

class _OutgoingOnlyBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GoDeskCard(
      child: Row(
        children: [
          Icon(Icons.info_outline, color: GoDeskColors.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              translate('outgoing_only_desk_tip'),
              style:
                  TextStyle(fontSize: 13, color: GoDeskColors.textSub(context)),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdPasswordCard extends StatefulWidget {
  @override
  State<_IdPasswordCard> createState() => _IdPasswordCardState();
}

class _IdPasswordCardState extends State<_IdPasswordCard> {
  bool _showPassword = false;

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    showToast(translate('Copied'));
  }

  // The whole password stays masked until the eye button reveals it; the
  // copy button still copies the full password.
  String _maskedPassword(String password) => '*' * password.length;

  @override
  Widget build(BuildContext context) {
    return GoDeskCard(
      padding: EdgeInsets.zero,
      child: ChangeNotifierProvider.value(
        value: gFFI.serverModel,
        child: Consumer<ServerModel>(builder: (context, model, _) {
          final showOneTime = model.approveMode != 'click' &&
              model.verificationMethod != kUsePermanentPassword;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(translate('Local device ID'),
                          style: TextStyle(
                              fontSize: 13.5,
                              color: GoDeskColors.textSub(context))),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatID(model.serverId.text),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: GoDeskColors.textMain(context),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _copyIcon(() => _copy(model.serverId.text)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(translate('Local connection password'),
                          style: TextStyle(
                              fontSize: 13.5,
                              color: GoDeskColors.textSub(context))),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _showPassword
                                    ? model.serverPasswd.text
                                    : _maskedPassword(model.serverPasswd.text),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2,
                                  color: GoDeskColors.textMain(context),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _copyIcon(() => _copy(model.serverPasswd.text)),
                          IconButton(
                            tooltip: translate(_showPassword
                                ? 'Hide password'
                                : 'Show password'),
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                                _showPassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                size: 19,
                                color: GoDeskColors.textSub(context)),
                          ),
                          if (showOneTime)
                            IconButton(
                              tooltip: translate('Refresh Password'),
                              onPressed: () =>
                                  bind.mainUpdateTemporaryPassword(),
                              icon: Icon(Icons.refresh,
                                  size: 19,
                                  color: GoDeskColors.textSub(context)),
                            ),
                          if (!bind.isDisableSettings())
                            IconButton(
                              tooltip: translate('Change Password'),
                              onPressed: () => DesktopSettingPage.switch2page(
                                  SettingsTabKey.safety),
                              icon: Icon(Icons.edit,
                                  size: 19,
                                  color: GoDeskColors.textSub(context)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _brandPane(context),
            ],
          );
        }),
      ),
    );
  }

  Widget _copyIcon(VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(Icons.copy_rounded, size: 17, color: GoDeskColors.primary),
      ),
    );
  }

  /// Brand block on the right edge of the card. The gradient fades in
  /// horizontally and follows the card corner, so no hard seam is visible
  /// against the card border.
  Widget _brandPane(BuildContext context) {
    final dark = GoDeskColors.isDark(context);
    return Container(
      width: 220,
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: dark
              ? [
                  GoDeskColors.primary.withOpacity(0.0),
                  GoDeskColors.primary.withOpacity(0.16),
                ]
              : [const Color(0x00EAF3FF), const Color(0xFFEAF3FF)],
        ),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(13),
          bottomRight: Radius.circular(13),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          loadIcon(64),
          const SizedBox(height: 10),
          Text(
            bind.mainGetAppNameSync(),
            style: TextStyle(
              fontFamily: GoDeskColors.brandFontFamily,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: dark
                  ? GoDeskColors.textMain(context)
                  : const Color(0xFF0B2E6E),
            ),
          ),
          const SizedBox(height: 4),
          Text(translate('Efficient · Safe · Convenient'),
              style: TextStyle(
                  fontSize: 12, color: GoDeskColors.textSub(context))),
        ],
      ),
    );
  }
}

class _MenuEntry {
  final String label;
  final IconData? icon;
  final bool disabled;
  final bool dividerBefore;
  final VoidCallback? onTap;

  const _MenuEntry({
    required this.label,
    this.icon,
    this.disabled = false,
    this.dividerBefore = false,
    this.onTap,
  });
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

class _ConnectCard extends StatefulWidget {
  final void Function(BuildContext, List<_MenuEntry>, double) onMenu;

  const _ConnectCard({required this.onMenu});

  @override
  State<_ConnectCard> createState() => _ConnectCardState();
}

class _ConnectCardState extends State<_ConnectCard> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final lastRemoteId = await bind.mainGetLastRemoteId();
      if (mounted && _controller.text.isEmpty && lastRemoteId.isNotEmpty) {
        setState(() => _controller.text = lastRemoteId);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _connect() {
    final id = _controller.text.trim().replaceAll(' ', '');
    if (id.isEmpty) {
      showToast(translate('Prompt'));
      return;
    }
    connect(context, id);
  }

  void _connectMore(String v) {
    final id = _controller.text.trim().replaceAll(' ', '');
    if (id.isEmpty) {
      showToast(translate('Prompt'));
      return;
    }
    switch (v) {
      case 'file':
        connect(context, id, isFileTransfer: true);
        break;
      case 'camera':
        connect(context, id, isViewCamera: true);
        break;
      case 'terminal':
        connect(context, id, isTerminal: true);
        break;
      case 'tcp':
        connect(context, id, isTcpTunneling: true);
        break;
      case 'approval':
        connect(context, id, loginMethod: 'request-approval');
        break;
    }
  }

  List<_MenuEntry> _recentMenuEntries() {
    final peers = gFFI.recentPeersModel.peers;
    if (peers.isEmpty) {
      return [
        _MenuEntry(label: translate('No recent connections'), disabled: true),
      ];
    }
    return peers.take(8).map((p) {
      final label = p.alias.isNotEmpty ? p.alias : formatID(p.id);
      return _MenuEntry(
        label: label,
        icon: Icons.desktop_windows_outlined,
        onTap: () {
          setState(() => _controller.text = p.id);
          _focusNode.requestFocus();
        },
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return GoDeskCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.send_rounded,
                  size: 20, color: GoDeskColors.primary),
              const SizedBox(width: 8),
              Text(translate('Remote connection'),
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: GoDeskColors.textMain(context))),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            height: 46,
            padding: const EdgeInsets.only(left: 12, right: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: GoDeskColors.border(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.visiblePassword,
                    inputFormatters: [IDTextInputFormatter()],
                    style: TextStyle(
                        fontSize: 15, color: GoDeskColors.textMain(context)),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: translate('Enter Remote ID'),
                      hintStyle: TextStyle(
                          fontSize: 14, color: GoDeskColors.textSub(context)),
                    ),
                    onSubmitted: (_) => _connect(),
                  ).workaroundFreezeLinuxMint(),
                ),
                Builder(
                  builder: (menuContext) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        widget.onMenu(menuContext, _recentMenuEntries(), 170),
                    child: Tooltip(
                      message: translate('Recent sessions'),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.keyboard_arrow_down,
                            size: 20, color: GoDeskColors.textSub(context)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GoDeskPrimaryButton(
                  text: translate('Connect'),
                  icon: Icons.bolt,
                  onTap: _connect,
                ),
              ),
              const SizedBox(width: 8),
              Builder(
                builder: (menuContext) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onMenu(
                      menuContext,
                      [
                        _MenuEntry(
                            label: translate('Transfer file'),
                            onTap: () => _connectMore('file')),
                        _MenuEntry(
                            label: translate('View camera'),
                            onTap: () => _connectMore('camera')),
                        _MenuEntry(
                            label: '${translate('Terminal')} (beta)',
                            onTap: () => _connectMore('terminal')),
                        if (isDesktop)
                          _MenuEntry(
                              label: translate('TCP tunneling'),
                              onTap: () => _connectMore('tcp')),
                        _MenuEntry(
                            label: translate('Request approval'),
                            onTap: () => _connectMore('approval')),
                      ],
                      150),
                  child: Tooltip(
                    message: translate('More'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: GoDeskColors.border(context)),
                      ),
                      child: Icon(Icons.more_horiz,
                          size: 20, color: GoDeskColors.textSub(context)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Row based recent connection list: platform tile, device name, last seen
/// time and a context menu per row.
class _RecentConnections extends StatefulWidget {
  final void Function(BuildContext, List<_MenuEntry>, double) onMenu;

  const _RecentConnections({required this.onMenu});

  @override
  State<_RecentConnections> createState() => _RecentConnectionsState();
}

class _RecentConnectionsState extends State<_RecentConnections> {
  static const _maxRows = 4;
  Timer? _onlineTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await bind.mainLoadRecentPeers();
      _queryOnlines();
      _onlineTimer =
          Timer.periodic(const Duration(seconds: 10), (_) => _queryOnlines());
    });
  }

  // Peer online states only arrive after an explicit query; without it every
  // row keeps the offline default.
  void _queryOnlines() {
    final ids = gFFI.recentPeersModel.peers.map((p) => p.id).toList();
    if (ids.isNotEmpty) bind.queryOnlines(ids: ids);
  }

  @override
  void dispose() {
    _onlineTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GoDeskCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ChangeNotifierProvider<Peers>.value(
        value: gFFI.recentPeersModel,
        child: Consumer<Peers>(builder: (context, model, _) {
          final peers = model.peers.take(_maxRows).toList();
          if (peers.isEmpty) {
            return SizedBox(
              height: 88,
              child: Center(
                  child: Text(translate('No recent connections'),
                      style: TextStyle(
                          fontSize: 13, color: GoDeskColors.textSub(context)))),
            );
          }
          return Column(
            children: [
              for (var i = 0; i < peers.length; i++) ...[
                _RecentRow(peer: peers[i], onMenu: widget.onMenu),
                if (i != peers.length - 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child:
                        Divider(height: 1, color: GoDeskColors.border(context)),
                  ),
              ],
            ],
          );
        }),
      ),
    );
  }
}

class _RecentRow extends StatefulWidget {
  final Peer peer;
  final void Function(BuildContext, List<_MenuEntry>, double) onMenu;

  const _RecentRow({required this.peer, required this.onMenu});

  @override
  State<_RecentRow> createState() => _RecentRowState();
}

class _RecentRowState extends State<_RecentRow> {
  bool _hover = false;

  Peer get peer => widget.peer;

  String get _name => peer.alias.isNotEmpty ? peer.alias : formatID(peer.id);

  // When the name already is the formatted ID, show the platform instead
  // of repeating the same ID on the second line.
  String get _subtitle {
    final id = formatID(peer.id);
    if (_name != id) return id;
    return goDeskPlatformName(peer.platform);
  }

  Future<void> _rename() async {
    final oldName = await bind.mainGetPeerOption(id: peer.id, key: 'alias');
    renameDialog(
      oldName: oldName,
      onSubmit: (String newName) async {
        if (newName != oldName) {
          await bind.mainSetPeerAlias(id: peer.id, alias: newName);
          await bind.mainLoadRecentPeers();
          showToast(translate('Successful'));
        }
      },
    );
  }

  Future<void> _remove() async {
    await bind.mainRemovePeer(id: peer.id);
    await bind.mainLoadRecentPeers();
    showToast(translate('Successful'));
  }

  @override
  Widget build(BuildContext context) {
    final online = peer.online;
    final timeLabel =
        peer.lastOnline > 0 ? goDeskRelativeTime(peer.lastOnline) : '';
    final status = online
        ? translate('Online')
        : (timeLabel.isEmpty ? translate('Offline') : timeLabel);
    final statusColor = online ? GoDeskColors.success : const Color(0xFFC2C7CF);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => connect(context, peer.id),
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          color: _hover ? GoDeskColors.navHoverBg(context) : null,
          child: Row(
            children: [
              GoDeskPlatformBadge(platform: peer.platform, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: GoDeskColors.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5, color: GoDeskColors.textSub(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: statusColor),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 96,
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: GoDeskColors.textSub(context)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 30,
                child: OutlinedButton(
                  onPressed: () => connect(context, peer.id),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: GoDeskColors.primary,
                    side: BorderSide(
                        color: GoDeskColors.primary.withOpacity(0.45)),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    textStyle: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  child: Text(translate('Connect')),
                ),
              ),
              const SizedBox(width: 2),
              Builder(
                builder: (menuContext) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onMenu(
                      menuContext,
                      [
                        _MenuEntry(
                            label: translate('Connect'),
                            onTap: () => connect(context, peer.id)),
                        _MenuEntry(
                            label: translate('Transfer file'),
                            onTap: () => connect(context, peer.id,
                                isFileTransfer: true)),
                        _MenuEntry(
                            label: translate('Rename'),
                            dividerBefore: true,
                            onTap: _rename),
                        _MenuEntry(label: translate('Remove'), onTap: _remove),
                      ],
                      150),
                  child: Tooltip(
                    message: translate('More'),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.more_horiz,
                          size: 18, color: GoDeskColors.textSub(context)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
