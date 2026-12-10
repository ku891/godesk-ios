import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:flutter_hbb/common/widgets/peers_view.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_platform_badge.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_theme.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// Device list page with three tabs (all devices / recent connections /
/// my devices) rendered as row based lists.
class GoDeskDeviceListPage extends StatefulWidget {
  const GoDeskDeviceListPage({super.key});

  @override
  State<GoDeskDeviceListPage> createState() => _GoDeskDeviceListPageState();
}

class _GoDeskDeviceListPageState extends State<GoDeskDeviceListPage> {
  int _tab = 0;
  Timer? _onlineTimer;
  final GlobalKey _stackKey = GlobalKey();
  _RowMenu? _rowMenu;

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

  List<Peer> _match(List<Peer> peers, String query) {
    if (query.isEmpty) return peers;
    return peers.where((p) {
      return p.id.toLowerCase().contains(query) ||
          p.alias.toLowerCase().contains(query) ||
          p.hostname.toLowerCase().contains(query);
    }).toList();
  }

  /// Opens an add-device dialog. Devices can only be added to a signed-in
  /// user's writable address book; signed-out users are asked to log in.
  void _addDevice() {
    if (!gFFI.userModel.isLogin) {
      loginDialog();
      return;
    }
    final idController = IDTextEditingController(text: '');
    final aliasController = TextEditingController(text: '');
    final isInProgress = false.obs;
    String? errorMsg;
    gFFI.dialogManager.show((setState, close, context) {
      submit() async {
        final id = idController.id;
        if (id.isEmpty) {
          setState(() => errorMsg = translate('Invalid ID'));
          return;
        }
        setState(() {
          isInProgress.value = true;
          errorMsg = null;
        });
        final alias = aliasController.text.trim();
        final useAb = gFFI.userModel.isLogin &&
            gFFI.abModel.addressbooks.isNotEmpty &&
            gFFI.abModel.current.canWrite();
        if (useAb) {
          if (gFFI.abModel.isCurrentAbFull(true)) {
            setState(() => isInProgress.value = false);
            return;
          }
          final err = await gFFI.abModel.addIdToCurrent(id, alias, '', [], '');
          if (err != null) {
            setState(() {
              isInProgress.value = false;
              errorMsg = err;
            });
            return;
          }
          if (mounted) this.setState(() => _tab = 2);
        } else {
          setState(() => isInProgress.value = false);
          return;
        }
        close();
        showToast(translate('Successful'));
      }

      cancel() => close();

      return CustomAlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: MyTheme.accent),
            Text(translate('Add device')).paddingOnly(left: 10),
          ],
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: idController,
              autofocus: true,
              inputFormatters: [IDTextInputFormatter()],
              decoration: InputDecoration(
                labelText: translate('ID'),
                errorText: errorMsg,
                errorMaxLines: 5,
              ),
            ).workaroundFreezeLinuxMint(),
            const SizedBox(height: 12),
            TextField(
              controller: aliasController,
              decoration: InputDecoration(labelText: translate('Alias')),
            ).workaroundFreezeLinuxMint(),
            Obx(() => isInProgress.value
                ? const LinearProgressIndicator()
                : const Offstage()),
          ],
        ),
        actions: [
          dialogButton("Cancel",
              icon: const Icon(Icons.close_rounded),
              onPressed: cancel,
              isOutline: true),
          dialogButton("OK",
              icon: const Icon(Icons.done_rounded), onPressed: submit),
        ],
        onSubmit: submit,
        onCancel: cancel,
      );
    });
  }

  void _rename(Peer peer, {required bool fromAb}) async {
    final oldName = await bind.mainGetPeerOption(id: peer.id, key: 'alias');
    renameDialog(
      oldName: oldName,
      onSubmit: (String newName) async {
        if (newName == oldName) return;
        if (fromAb) {
          await gFFI.abModel.changeAlias(id: peer.id, alias: newName);
        }
        await bind.mainSetPeerAlias(id: peer.id, alias: newName);
        await bind.mainLoadRecentPeers();
        showToast(translate('Successful'));
      },
    );
  }

  void _remove(Peer peer, {required bool fromAb}) async {
    if (fromAb) {
      await gFFI.abModel.deletePeers([peer.id]);
    } else {
      await bind.mainRemovePeer(id: peer.id);
      await bind.mainLoadRecentPeers();
    }
    showToast(translate('Successful'));
  }

  void _openRowMenu(BuildContext anchorContext, Peer peer, bool fromAb) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || stackBox == null) return;
    final origin = stackBox.globalToLocal(box.localToGlobal(Offset.zero));
    setState(() {
      _rowMenu = _RowMenu(
        anchor: Rect.fromLTWH(
            origin.dx, origin.dy, box.size.width, box.size.height),
        peer: peer,
        fromAb: fromAb,
      );
    });
  }

  void _closeRowMenu() {
    if (_rowMenu == null) return;
    setState(() => _rowMenu = null);
  }

  Widget _menuItem(BuildContext context, String label, VoidCallback action) {
    return InkWell(
      onTap: () {
        _closeRowMenu();
        action();
      },
      child: Container(
        height: 40,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(label,
            style: TextStyle(
                fontSize: 13.5, color: GoDeskColors.textMain(context))),
      ),
    );
  }

  /// In-window menu: overlay based popups (PopupMenuButton / MenuAnchor) do
  /// not receive taps in this window, so the menu lives in-page instead.
  Widget _buildMenuLayer(BuildContext context) {
    final menu = _rowMenu!;
    const menuWidth = 150.0;
    const menuHeight = 181.0;
    return LayoutBuilder(builder: (context, constraints) {
      var left = menu.anchor.right - menuWidth;
      final maxLeft = constraints.maxWidth - menuWidth - 8;
      if (left > maxLeft) left = maxLeft;
      if (left < 8) left = 8;
      var top = menu.anchor.bottom + 4;
      if (top + menuHeight > constraints.maxHeight - 8) {
        top = menu.anchor.top - menuHeight - 4;
      }
      if (top < 8) top = 8;
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _closeRowMenu,
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: menuWidth,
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
                    _menuItem(context, translate('Connect'),
                        () => connect(context, menu.peer.id)),
                    _menuItem(
                        context,
                        translate('Transfer file'),
                        () => connect(context, menu.peer.id,
                            isFileTransfer: true)),
                    Divider(height: 9, color: GoDeskColors.border(context)),
                    _menuItem(context, translate('Rename'),
                        () => _rename(menu.peer, fromAb: menu.fromAb)),
                    _menuItem(context, translate('Remove'),
                        () => _remove(menu.peer, fromAb: menu.fromAb)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _tabItem(int index, String label, int count) {
    final selected = _tab == index;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: Container(
          margin: const EdgeInsets.only(right: 26),
          padding: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color: selected ? GoDeskColors.primary : Colors.transparent,
              ),
            ),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? GoDeskColors.primary
                      : GoDeskColors.textSub(context),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? GoDeskColors.primarySoft
                      : GoDeskColors.navHoverBg(context),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? GoDeskColors.primary
                        : GoDeskColors.textSub(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(height: 1, color: GoDeskColors.border(context)),
    );
  }

  Widget _deviceList(BuildContext context, List<Peer> peers,
      {required bool fromAb, bool showLocal = false}) {
    return GoDeskCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListView(
        children: [
          if (showLocal) ...[
            ListenableBuilder(
              listenable: gFFI.serverModel,
              builder: (context, _) =>
                  _LocalRow(serverId: gFFI.serverModel.serverId.text),
            ),
            if (peers.isNotEmpty) _divider(context),
          ],
          for (var i = 0; i < peers.length; i++) ...[
            _DeviceRow(
              peer: peers[i],
              fromAb: fromAb,
              onRename: () => _rename(peers[i], fromAb: fromAb),
              onRemove: () => _remove(peers[i], fromAb: fromAb),
              onMenu: (menuContext) =>
                  _openRowMenu(menuContext, peers[i], fromAb),
            ),
            if (i != peers.length - 1) _divider(context),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, List<Peer> all, List<Peer> recent,
      List<Peer> mine) {
    if (_tab == 2) {
      if (!gFFI.userModel.isLogin) {
        return _EmptyState(
          icon: Icons.cloud_outlined,
          title: translate('Not logged in'),
          hint: translate('Log in to sync this list'),
          actionLabel: translate('Login'),
          onAction: () => loginDialog(),
        );
      }
      if (mine.isEmpty) {
        return _EmptyState(
          icon: Icons.devices_other,
          title: translate('No devices'),
          hint: translate(
              'Add devices in the address book, or connect directly with an ID'),
          actionLabel: translate('Add device'),
          onAction: _addDevice,
        );
      }
      return _deviceList(context, mine, fromAb: true);
    }
    if (_tab == 1) {
      if (recent.isEmpty) {
        return _EmptyState(
          icon: Icons.history,
          title: translate('No recent connections'),
          hint:
              translate('Connected devices are listed here, most recent first'),
        );
      }
      return _deviceList(context, recent, fromAb: false);
    }
    return _deviceList(context, all, fromAb: false, showLocal: true);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<Peers>.value(
      value: gFFI.recentPeersModel,
      child: Consumer<Peers>(builder: (context, recentModel, _) {
        return Obx(() {
          final query = peerSearchText.value.trim().toLowerCase();
          final all = _match(recentModel.peers, query);
          final recent = _match(
              recentModel.peers.where((p) => p.lastOnline > 0).toList(), query);
          final mine = _match(gFFI.abModel.currentAbPeers.toList(), query);
          final countAll = recentModel.peers.length;
          final countRecent =
              recentModel.peers.where((p) => p.lastOnline > 0).length;
          final countMine = gFFI.abModel.currentAbPeers.length;
          return Stack(
            key: _stackKey,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _tabItem(0, translate('All devices'), countAll),
                        _tabItem(
                            1, translate('Recent connections'), countRecent),
                        _tabItem(2, translate('My devices'), countMine),
                        const Spacer(),
                        SizedBox(
                          height: 34,
                          child: ElevatedButton.icon(
                            onPressed: _addDevice,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: GoDeskColors.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: Text(translate('Add device')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(child: _buildBody(context, all, recent, mine)),
                  ],
                ),
              ),
              if (_rowMenu != null)
                Positioned.fill(child: _buildMenuLayer(context)),
            ],
          );
        });
      }),
    );
  }
}

class _LocalRow extends StatelessWidget {
  final String serverId;

  const _LocalRow({required this.serverId});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: GoDeskColors.navSelectedBg(context),
      child: Row(
        children: [
          GoDeskPlatformBadge(platform: goDeskLocalPlatformName(), size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Text(translate('This device'),
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: GoDeskColors.textMain(context))),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: GoDeskColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(translate('Local'),
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: GoDeskColors.primary)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(formatID(serverId),
                    style: TextStyle(
                        fontSize: 12, color: GoDeskColors.textSub(context))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: GoDeskColors.success),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 56,
            child: Text(translate('Online'),
                style: TextStyle(
                    fontSize: 12, color: GoDeskColors.textSub(context))),
          ),
          const SizedBox(width: 24),
          SizedBox(
            height: 32,
            child: OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: serverId));
                showToast(translate('Copied'));
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: GoDeskColors.primary,
                side: BorderSide(color: GoDeskColors.primary.withOpacity(0.45)),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                textStyle: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: Text(translate('Copy ID')),
            ),
          ),
          const SizedBox(width: 30),
        ],
      ),
    );
  }
}

class _DeviceRow extends StatefulWidget {
  final Peer peer;
  final bool fromAb;
  final VoidCallback onRename;
  final VoidCallback onRemove;
  final void Function(BuildContext anchorContext) onMenu;

  const _DeviceRow({
    required this.peer,
    required this.fromAb,
    required this.onRename,
    required this.onRemove,
    required this.onMenu,
  });

  @override
  State<_DeviceRow> createState() => _DeviceRowState();
}

class _DeviceRowState extends State<_DeviceRow> {
  bool _hover = false;

  Peer get peer => widget.peer;

  String get _name {
    if (peer.alias.isNotEmpty) return peer.alias;
    if (peer.hostname.isNotEmpty) return peer.hostname;
    return formatID(peer.id);
  }

  String get _statusSub {
    if (peer.online) {
      return goDeskPlatformName(peer.platform);
    }
    if (peer.lastOnline > 0) {
      return translate('Last online: {${goDeskRelativeTime(peer.lastOnline)}}');
    }
    return translate('Never connected');
  }

  @override
  Widget build(BuildContext context) {
    final online = peer.online;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => connect(context, peer.id),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          color: _hover ? GoDeskColors.navHoverBg(context) : null,
          child: Row(
            children: [
              GoDeskPlatformBadge(platform: peer.platform, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: GoDeskColors.textMain(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: widget.onRename,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.edit_outlined,
                              size: 14,
                              color: GoDeskColors.textSub(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatID(peer.id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: GoDeskColors.textSub(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      online ? GoDeskColors.success : const Color(0xFFC2C7CF),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 44,
                child: Text(online ? translate('Online') : translate('Offline'),
                    style: TextStyle(
                        fontSize: 12, color: GoDeskColors.textSub(context))),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 170,
                child: Text(
                  _statusSub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: GoDeskColors.textSub(context)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 32,
                child: online
                    ? ElevatedButton(
                        onPressed: () => connect(context, peer.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: GoDeskColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          textStyle: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        child: Text(translate('Connect')),
                      )
                    : OutlinedButton(
                        onPressed: () => connect(context, peer.id),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: GoDeskColors.primary,
                          side: BorderSide(
                              color: GoDeskColors.primary.withOpacity(0.45)),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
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
                  onTap: () => widget.onMenu(menuContext),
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

class _RowMenu {
  final Rect anchor;
  final Peer peer;
  final bool fromAb;

  const _RowMenu({
    required this.anchor,
    required this.peer,
    required this.fromAb,
  });
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.hint,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return GoDeskCard(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 40,
                color: GoDeskColors.textSub(context).withOpacity(0.5)),
            const SizedBox(height: 12),
            Text(title,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: GoDeskColors.textMain(context))),
            const SizedBox(height: 4),
            Text(hint,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12.5, color: GoDeskColors.textSub(context))),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: 140,
                child: GoDeskPrimaryButton(
                  text: actionLabel!,
                  onTap: onAction,
                  height: 38,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
