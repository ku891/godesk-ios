import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/desktop/pages/godesk_shell.dart';
import 'package:flutter_hbb/desktop/widgets/godesk_theme.dart';
import 'package:get/get.dart';

/// File transfer page: pick a remote device to start a file transfer
/// session, which opens the existing dual-pane file manager.
class _MenuEntry {
  final String label;
  final IconData? icon;
  final bool disabled;
  final VoidCallback? onTap;

  const _MenuEntry({
    required this.label,
    this.icon,
    this.disabled = false,
    this.onTap,
  });
}

class GoDeskFileTransferPage extends StatefulWidget {
  const GoDeskFileTransferPage({super.key});

  @override
  State<GoDeskFileTransferPage> createState() => _GoDeskFileTransferPageState();
}

class _GoDeskFileTransferPageState extends State<GoDeskFileTransferPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final GlobalKey _stackKey = GlobalKey();
  Rect? _menuAnchor;
  List<_MenuEntry>? _menuEntries;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startTransfer() {
    final id = _controller.text.trim().replaceAll(' ', '');
    if (id.isEmpty) {
      showToast(translate('Prompt'));
      return;
    }
    connect(context, id, isFileTransfer: true);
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
        onTap: () => setState(() => _controller.text = p.id),
      );
    }).toList();
  }

  void _openMenu(BuildContext anchorContext) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || stackBox == null) return;
    final origin = stackBox.globalToLocal(box.localToGlobal(Offset.zero));
    setState(() {
      _menuAnchor =
          Rect.fromLTWH(origin.dx, origin.dy, box.size.width, box.size.height);
      _menuEntries = _recentMenuEntries();
    });
  }

  void _closeMenu() {
    if (_menuEntries == null) return;
    setState(() {
      _menuAnchor = null;
      _menuEntries = null;
    });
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
    final entries = _menuEntries!;
    final anchor = _menuAnchor!;
    const menuWidth = 170.0;
    final height = 12.0 + entries.length * 40;
    return LayoutBuilder(builder: (context, constraints) {
      var left = anchor.right - menuWidth;
      final maxLeft = constraints.maxWidth - menuWidth - 8;
      if (left > maxLeft) left = maxLeft;
      if (left < 8) left = 8;
      var top = anchor.bottom + 4;
      if (top + height > constraints.maxHeight - 8) {
        top = anchor.top - height - 4;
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
                  children: [for (final e in entries) _menuItem(context, e)],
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
    return Stack(
      key: _stackKey,
      children: [
        _buildContent(context),
        if (_menuEntries != null)
          Positioned.fill(child: _buildMenuLayer(context)),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: GoDeskColors.primarySoft
                      .withOpacity(GoDeskColors.isDark(context) ? 0.2 : 1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.folder_rounded,
                    size: 26, color: GoDeskColors.primary),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(translate('File Transfer'),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: GoDeskColors.textMain(context))),
                  const SizedBox(height: 2),
                  Text(translate('Transfer files and share data with ease'),
                      style: TextStyle(
                          fontSize: 12.5,
                          color: GoDeskColors.textSub(context))),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          GoDeskCard(
            padding: const EdgeInsets.all(24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(translate('Select a remote device'),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: GoDeskColors.textMain(context))),
                      const SizedBox(height: 6),
                      Text(
                          translate(
                              'Enter the remote device ID to open a dual-pane file manager for sending and receiving files.'),
                          style: TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              color: GoDeskColors.textSub(context))),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 46,
                              padding: const EdgeInsets.only(left: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: GoDeskColors.border(context)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.desktop_windows_outlined,
                                      size: 18,
                                      color: GoDeskColors.textSub(context)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _controller,
                                      focusNode: _focusNode,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      keyboardType:
                                          TextInputType.visiblePassword,
                                      inputFormatters: [IDTextInputFormatter()],
                                      style: TextStyle(
                                          fontSize: 15,
                                          color:
                                              GoDeskColors.textMain(context)),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        hintText: translate('Enter Remote ID'),
                                        hintStyle: TextStyle(
                                            fontSize: 14,
                                            color:
                                                GoDeskColors.textSub(context)),
                                      ),
                                      onSubmitted: (_) => _startTransfer(),
                                    ).workaroundFreezeLinuxMint(),
                                  ),
                                  Builder(
                                    builder: (menuContext) => GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _openMenu(menuContext),
                                      child: Tooltip(
                                        message: translate('Recent sessions'),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Icon(Icons.keyboard_arrow_down,
                                              size: 20,
                                              color: GoDeskColors.textSub(
                                                  context)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 160),
                            child: GoDeskPrimaryButton(
                              text: translate('Connect and transfer'),
                              icon: Icons.swap_horiz_rounded,
                              onTap: _startTransfer,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                IgnorePointer(
                  child: Opacity(
                    opacity: 0.9,
                    child: SizedBox(
                      width: 180,
                      height: 150,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 150,
                            height: 150,
                            decoration: BoxDecoration(
                              color: GoDeskColors.primarySoft.withOpacity(
                                  GoDeskColors.isDark(context) ? 0.15 : 0.7),
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          Positioned(
                            left: 18,
                            top: 34,
                            child: Icon(Icons.folder_copy_rounded,
                                size: 64,
                                color: GoDeskColors.primary.withOpacity(0.55)),
                          ),
                          Positioned(
                            right: 16,
                            bottom: 22,
                            child: Icon(Icons.desktop_windows_rounded,
                                size: 58,
                                color: GoDeskColors.primary.withOpacity(0.75)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GoDeskCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 20, color: GoDeskColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    translate(
                        'Bidirectional transfer: drag files between the two panes, or use the send and receive buttons.'),
                    style: TextStyle(
                        fontSize: 13, color: GoDeskColors.textSub(context)),
                  ),
                ),
                TextButton(
                  onPressed: () => Get.find<GoDeskNavController>()
                      .go(GoDeskNavController.devices),
                  child: Text(translate('Select from device list')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
