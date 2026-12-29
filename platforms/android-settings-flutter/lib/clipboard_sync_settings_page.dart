import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/clipboard_sync.dart';
import 'webdav_settings_page.dart';

const _windowsPluginId = 'builtin.windows.secure';

class ClipboardSyncSettingsPage extends StatefulWidget {
  const ClipboardSyncSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<ClipboardSyncSettingsPage> createState() =>
      _ClipboardSyncSettingsPageState();
}

class _ClipboardSyncSettingsPageState extends State<ClipboardSyncSettingsPage>
    with WidgetsBindingObserver {
  ClipboardSyncData? _data;
  Object? _loadError;
  Timer? _poll;
  bool _refreshing = false;
  bool _advanced = false;
  bool _showNearbyHostsWhenConnected = false;
  bool _editingRelay = false;
  bool _relaySaving = false;
  bool _imageBusy = false;
  bool _sendingLocalSend = false;
  bool _offerDialogOpen = false;
  String? _relayError;
  String? _pluginError;
  String? _bannerMessage;
  String? _localSendFeedback;
  final _relayCode = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enter();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _relayCode.dispose();
    widget.host.leaveClipboardSyncPage().catchError((_) {});
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enter();
    } else if (state == AppLifecycleState.paused) {
      widget.host.leaveClipboardSyncPage().catchError((_) {});
    }
  }

  Future<void> _enter() async {
    try {
      await widget.host.enterClipboardSyncPage();
    } catch (_) {
      // Polling still works even if lifecycle hint fails.
    }
    await _load();
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getClipboardSyncSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadError = null;
      });
      _maybeShowOffer(data);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _refresh() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final data = await widget.host.getClipboardSyncSettings();
      if (!mounted) return;
      setState(() => _data = data);
      _maybeShowOffer(data);
    } catch (_) {
      // Keep the last snapshot while background refresh fails.
    } finally {
      _refreshing = false;
    }
  }

  void _maybeShowOffer(ClipboardSyncData data) {
    final offer = data.hostOffer;
    if (offer == null || _offerDialogOpen) return;
    _offerDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _showQrDialog(
        title: '扫码连接 ${data.deviceName}',
        text: offer,
        caption: '120 秒内有效，只能使用一次',
        countdownSeconds: 120,
        onClosed: () => widget.host.deviceHostCloseOffer(),
      );
      _offerDialogOpen = false;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _run(
    Future<void> Function() action, {
    String? failureMessage,
  }) async {
    try {
      await action();
      await _refresh();
    } catch (error) {
      if (error is PlatformException && (error.message ?? '').isNotEmpty) {
        _showMessage(error.message!);
      } else {
        _showMessage(failureMessage ?? '操作失败，请重试');
      }
    }
  }

  Future<void> _setHistoryEnabled(bool enabled) => _run(
    () => widget.host.setClipboardHistoryEnabled(enabled),
    failureMessage: '保存失败，请重试',
  );

  Future<void> _chooseHistory(int maxCount, int keepDays) async {
    try {
      final removed = await widget.host.clipboardHistoryRemoved(
        maxCount,
        keepDays,
      );
      if (!mounted) return;
      if (removed > 0) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text('删掉 $removed 条记录？'),
            content: Text('按新设置，较早的 $removed 条历史记录会被删掉，固定和分组的保留。'),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('删除'),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
      }
      await widget.host.setClipboardHistoryLimits(maxCount, keepDays);
      await _refresh();
    } catch (_) {
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _scanAndConnect() async {
    try {
      await widget.host.windowsCancelPairing();
      final code = await widget.host.scanPairingCode();
      if (!mounted || code == null || code.isEmpty) return;
      final outcome = await widget.host.handlePairingCode(code);
      final kind = outcome['kind'];
      if (kind == 'relay') {
        final relayCode = outcome['code'];
        setState(() {
          _editingRelay = true;
          _relayError = null;
          _relayCode.text = relayCode is String ? relayCode : code;
        });
      } else if (kind == 'lan_error') {
        final message = outcome['message'];
        _showMessage(
          message is String && message.isNotEmpty ? message : '扫码配对失败：未知错误',
        );
      }
      await _refresh();
    } catch (_) {
      _showMessage('扫码失败，请重试');
    }
  }

  Future<void> _pushImage() async {
    setState(() {
      _imageBusy = true;
      _bannerMessage = null;
    });
    try {
      final message = await widget.host.pushLanImage();
      if (!mounted) return;
      setState(() => _bannerMessage = message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _bannerMessage = '发图失败，请重试');
    } finally {
      if (mounted) setState(() => _imageBusy = false);
      await _refresh();
    }
  }

  Future<void> _pullImage() async {
    setState(() {
      _imageBusy = true;
      _bannerMessage = '正在从电脑剪贴板拉取图片…';
    });
    try {
      final message = await widget.host.pullLanImage();
      if (!mounted) return;
      setState(() => _bannerMessage = message.isEmpty ? null : message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _bannerMessage = '拉取失败，请重试');
    } finally {
      if (mounted) setState(() => _imageBusy = false);
      await _refresh();
    }
  }

  Future<void> _scanLocalSend() async {
    setState(() => _localSendFeedback = '正在扫描局域网 LocalSend 设备…');
    try {
      await widget.host.localSendScan();
    } catch (_) {
      if (!mounted) return;
      setState(() => _localSendFeedback = '扫描失败，请重试');
    }
  }

  Future<void> _sendLocalSendText(LocalSendPeerData peer) async {
    setState(() {
      _sendingLocalSend = true;
      _localSendFeedback = '正在发送剪贴板文本至 ${peer.alias}…';
    });
    try {
      final result = await widget.host.localSendSendText(peer);
      if (!mounted) return;
      setState(
        () => _localSendFeedback = result.isEmpty ? '当前剪贴板没有文本内容' : result,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _localSendFeedback = '发送失败，请重试');
    } finally {
      if (mounted) setState(() => _sendingLocalSend = false);
    }
  }

  Future<void> _sendLocalSendFile(LocalSendPeerData peer) async {
    setState(() {
      _sendingLocalSend = true;
      _localSendFeedback = '正在选择要发送的文件…';
    });
    try {
      final result = await widget.host.localSendSendFile(peer);
      if (!mounted) return;
      setState(() => _localSendFeedback = result.isEmpty ? null : result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _localSendFeedback = '发送失败，请重试');
    } finally {
      if (mounted) setState(() => _sendingLocalSend = false);
    }
  }

  Future<void> _toggleRelay(bool enabled, ClipboardSyncData data) async {
    if (!enabled) {
      setState(() {
        _editingRelay = false;
        _relayError = null;
        _relayCode.clear();
      });
      await _run(
        () => widget.host.setRelayEnabled(false),
        failureMessage: '保存失败，请重试',
      );
      return;
    }
    if (data.relayConfigured) {
      await _run(
        () => widget.host.setRelayEnabled(true),
        failureMessage: '保存失败，请重试',
      );
    } else {
      setState(() {
        _editingRelay = true;
        _relayError = null;
      });
    }
  }

  Future<void> _saveRelay() async {
    setState(() {
      _relaySaving = true;
      _relayError = null;
    });
    try {
      await widget.host.relayConfigure(_relayCode.text.trim());
      if (!mounted) return;
      setState(() {
        _editingRelay = false;
        _relayCode.clear();
      });
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _relayError = error is PlatformException
            ? (error.message ?? '连接网盘失败')
            : '连接网盘失败，请重试';
      });
    } finally {
      if (mounted) setState(() => _relaySaving = false);
    }
  }

  Future<void> _showRelayCode() async {
    try {
      final code = await widget.host.relayShowCode();
      if (!mounted || code == null || code.isEmpty) {
        _showMessage('同步码不可用，请重新配置网盘同步');
        return;
      }
      await _showQrDialog(
        title: '同步码',
        text: code,
        caption: '在另一台设备上扫码或粘贴这串字加入。同步码就是钥匙，不要发给别人。',
        showText: true,
      );
    } catch (_) {
      _showMessage('无法读取同步码');
    }
  }

  Future<void> _showQrDialog({
    required String title,
    required String text,
    required String caption,
    int? countdownSeconds,
    bool showText = false,
    Future<void> Function()? onClosed,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _QrCodeDialog(
        host: widget.host,
        title: title,
        text: text,
        caption: caption,
        showText: showText,
        countdownSeconds: countdownSeconds,
        onClosed: onClosed,
      ),
    );
  }

  Future<void> _openWebDav() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WebDavSettingsPage(host: widget.host),
      ),
    );
    if (!mounted) return;
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '跨端同步与快传',
      code: 'ZIME // CROSS-DEVICE SYNC',
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final data = _data;
    if (data == null && _loadError == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (data == null || _loadError != null) {
      return RheinmetallLoadError(message: '加载同步设置失败', onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _buildHistoryCard(data),
        const SizedBox(height: 14),
        _buildHeroCard(data),
        const SizedBox(height: 14),
        _buildNodeRoleCard(data),
        const SizedBox(height: 14),
        _buildLocalSendCard(data),
        if (_showWindowsSection(data)) ...[
          const SizedBox(height: 14),
          ..._buildWindowsCards(data),
        ],
        const SizedBox(height: 14),
        _buildDeviceHostCard(data),
        const SizedBox(height: 14),
        _buildRelayCard(data),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _advanced = !_advanced),
            child: Text(_advanced ? '收起手动连接与其他服务' : '备用：手动连接与其他服务'),
          ),
        ),
        if (_advanced) _buildAdvanced(data),
      ],
    );
  }

  Widget _buildHistoryCard(ClipboardSyncData data) {
    final history = data.history;
    final counts = {...history.countOptions, history.maxCount}.toList()..sort();
    final days = {...history.dayOptions, history.keepDays}.toList()..sort();
    return RheinmetallCard(
      title: '剪贴板历史',
      code: 'MODULE // HISTORY',
      children: [
        RheinmetallSwitchTile(
          title: const Text('剪贴板历史'),
          subtitle: const Text('记下最近复制的文字，关闭后不再记录'),
          semanticLabel: '剪贴板历史',
          value: history.enabled,
          onChanged: _setHistoryEnabled,
        ),
        if (history.enabled) ...[
          const RheinmetallRuleDivider(),
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 2),
            child: Text(
              '现在存着 ${history.unpinnedTextCount < 0 ? 0 : history.unpinnedTextCount} 条未固定的文字',
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const RheinmetallSettingRow(
            title: Text('数量上限'),
            subtitle: Text('超出时删最早的，固定和分组的不算'),
            contentPadding: EdgeInsets.symmetric(vertical: 4),
          ),
          const SizedBox(height: 6),
          RheinmetallSegmented<int>(
            values: counts,
            selected: history.maxCount,
            labelOf: (value) => value == 0 ? '不限' : '$value',
            onSelected: (value) => _chooseHistory(value, history.keepDays),
          ),
          const SizedBox(height: 10),
          const RheinmetallSettingRow(
            title: Text('保留时间'),
            subtitle: Text('到期自动删，固定和分组的保留'),
            contentPadding: EdgeInsets.symmetric(vertical: 4),
          ),
          const SizedBox(height: 6),
          RheinmetallSegmented<int>(
            values: days,
            selected: history.keepDays,
            labelOf: (value) => value == 0 ? '不过期' : '$value 天',
            onSelected: (value) => _chooseHistory(history.maxCount, value),
          ),
        ],
      ],
    );
  }

  Widget _buildHeroCard(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final busy = data.syncing || _imageBusy;
    final state = data.connectionState;
    late final String badge;
    late final String headline;
    late final String subline;
    late final Color accent;
    if (busy) {
      accent = cs.primary;
      badge = '正在同步';
      headline = '正在与电脑双向合并数据…';
      subline = '正在同步剪贴板、词库记忆与输入统计';
    } else if (data.blocked && state == 'ONLINE') {
      accent = tokens.amber;
      badge = '暂停';
      headline = '主节点已暂停本机';
      subline = '保留配对，等待主节点恢复';
    } else if (state == 'CHECKING') {
      accent = cs.primary;
      badge = '检测中';
      headline = '正在检测局域网连接…';
      subline = _hostOf(data.endpoint ?? '');
    } else if (state == 'ONLINE') {
      accent = tokens.success;
      badge = '在线 · 已连接';
      headline = '已连接到电脑同步服务';
      subline = data.muted ? '已暂停分享，仅接收局域网数据' : '同一 Wi-Fi 下自动同步剪贴板、词库记忆与输入统计';
    } else if (state == 'AUTH_ERROR') {
      accent = cs.error;
      badge = '配对码失效';
      headline = '局域网授权已失效';
      subline = '请扫描附近电脑，点击「一键配对」，在电脑上重新批准。';
    } else if (data.endpoint != null) {
      accent = tokens.amber;
      badge = '已配对 · 未连通';
      headline = '暂未连接到电脑';
      subline = '已保留配对。请让两端连接同一 Wi-Fi 并开启 Mac 同步，换网后手机会自动重连';
    } else {
      accent = cs.outline;
      badge = '未连接';
      headline = '尚未配对电脑设备';
      subline = '与 Mac 或 Windows 电脑连接同一 Wi-Fi，下方自动发现后点「一键配对」即可免扫码互联';
    }
    final banner = _bannerMessage ?? data.status;
    final bannerError =
        _bannerMessage != null ||
        data.lastSyncOk == false ||
        state == 'AUTH_ERROR';
    final bannerSuccess =
        _bannerMessage == null && data.lastSyncOk == true && !busy;

    return RheinmetallCard(
      title: '电脑连接状态',
      code: 'MODULE // LINK',
      trailing: RheinmetallStatusTag(label: badge),
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Center(
                child: busy || state == 'CHECKING'
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: accent,
                        ),
                      )
                    : Icon(
                        state == 'ONLINE'
                            ? Icons.wifi_rounded
                            : state == 'AUTH_ERROR'
                            ? Icons.error_outline_rounded
                            : state == 'OFFLINE'
                            ? Icons.wifi_off_rounded
                            : Icons.devices_rounded,
                        size: 22,
                        color: accent,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headline,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  if (subline.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subline,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (busy || state == 'CHECKING')
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: accent,
                backgroundColor: accent.withValues(alpha: 0.16),
              ),
            ),
          ),
        if (data.endpoint != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.6),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _hostOf(data.endpoint!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                for (final label in const ['剪贴板', '词库', '统计'])
                  Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: state == 'ONLINE'
                            ? tokens.success.withValues(alpha: 0.12)
                            : cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: state == 'ONLINE'
                              ? tokens.success
                              : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (banner != null && banner.isNotEmpty && !busy) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bannerError
                  ? cs.errorContainer
                  : bannerSuccess
                  ? tokens.success.withValues(alpha: 0.14)
                  : cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(2),
            ),
            child: Row(
              children: [
                Icon(
                  bannerError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_rounded,
                  size: 17,
                  color: bannerError
                      ? cs.onErrorContainer
                      : bannerSuccess
                      ? tokens.success
                      : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    banner,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: bannerError
                          ? cs.onErrorContainer
                          : bannerSuccess
                          ? tokens.success
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        ..._buildNearbyDesktopSection(data),
        if (data.endpoint != null) ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => _run(
                      widget.host.syncLanNow,
                      failureMessage: '同步失败，请重试',
                    ),
              icon: busy
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded, size: 17),
              label: Text(busy ? '正在双向合并词库与统计…' : '立即同步词库与输入统计'),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _scanAndConnect,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                  label: const Text('扫码重连'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy || state == 'CHECKING'
                      ? null
                      : () => _run(
                          widget.host.probeLanConnection,
                          failureMessage: '检测失败，请重试',
                        ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('检测连接'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : _pushImage,
                  child: const Text('发图到电脑'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : _pullImage,
                  child: const Text('拉取电脑截图'),
                ),
              ),
            ],
          ),
        ] else ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () =>
                  _run(widget.host.localSendScan, failureMessage: '扫描附近电脑失败'),
              icon: const Icon(Icons.radar_rounded, size: 18),
              label: const Text('扫描附近 ZIME 电脑（免扫码）'),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _scanAndConnect,
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 15),
              label: const Text('扫码连接电脑', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ],
    );
  }

  bool _isHostConnected(ClipboardSyncData data, LocalSendPeerData host) {
    final ep = data.endpoint;
    if (ep == null || ep.isEmpty) return false;
    final cleanHost = _hostOf(ep);
    if (cleanHost == '${host.ip}:${host.zimeSyncPort}') return true;
    final parsedHost = Uri.tryParse(ep)?.host ?? '';
    return parsedHost.isNotEmpty && parsedHost == host.ip;
  }

  bool _isSameMesh(ClipboardSyncData data, LocalSendPeerData host) =>
      !data.managed && host.deviceModel != 'macOS' &&
      data.localSendMeshId.isNotEmpty &&
      host.zimeSyncMeshId.isNotEmpty &&
      host.zimeSyncMeshId == data.localSendMeshId;

  List<Widget> _buildNearbyDesktopSection(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    final pairing = data.localSendLanPairing;
    final hosts = data.localSendPeers.where((p) => p.isZimeSyncHost).toList();
    final isConnected = data.connectionState == 'ONLINE';
    final current = hosts.where((h) => _isHostConnected(data, h)).firstOrNull;
    final otherHosts = hosts.where((h) => !_isHostConnected(data, h)).toList();
    final widgets = <Widget>[
      if (data.managed && data.isHub)
        MeshTopology(
          mobile: true,
          nodes: [
            for (final f in data.followers)
              (
                name: f.name,
                mobile: f.platform.toLowerCase() == 'android',
                link: data.pausedMember(f.id)
                    ? MeshLink.paused
                    : data.mutedMember(f.id)
                    ? MeshLink.muted
                    : f.id == data.mesh['host'] && isConnected
                    ? MeshLink.direct
                    : MeshLink.mesh,
              ),
          ],
          actionFor: (i) => _memberMenu(data, data.followers[i]),
        )
      else
        MeshTopology(
          mobile: true,
          nodes: [
            if (current != null || (data.endpoint?.isNotEmpty ?? false))
              (
                name: current?.alias ?? '已配对电脑',
                mobile: false,
                link: data.blocked
                    ? MeshLink.paused
                    : data.muted && isConnected
                    ? MeshLink.muted
                    : isConnected
                    ? MeshLink.direct
                    : MeshLink.offline,
              ),
            for (final host in otherHosts.where((h) => _isSameMesh(data, h)))
              (name: host.alias, mobile: false, link: MeshLink.mesh),
          ],
        ),
      if (data.managed && !data.isHub)
        MeshSelfActions(
          paused: data.blocked,
          muted: data.muted,
          command: _meshCommand,
        ),
    ];
    if (pairing != null) {
      final code = pairing.code.length == 6
          ? '${pairing.code.substring(0, 3)} ${pairing.code.substring(3)}'
          : pairing.code;
      widgets.add(
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: pairing.status == 'error'
                ? cs.errorContainer
                : cs.primaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: (pairing.status == 'error' ? cs.error : cs.primary)
                  .withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      pairing.message,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: pairing.status == 'error'
                            ? cs.onErrorContainer
                            : cs.onSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        unawaited(widget.host.localSendCancelPairing()),
                    child: const Text('取消', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              if (pairing.status == 'pending' && code.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '6 位确认码：$code',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: cs.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    // 已经在线组网成功时，不反复提示连接附近电脑；仅在发现其他未连电脑时给一个静默折叠开关
    if (isConnected && !_showNearbyHostsWhenConnected) {
      if (otherHosts.isNotEmpty) {
        widgets.add(
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => _showNearbyHostsWhenConnected = true),
              icon: const Icon(Icons.swap_horiz_rounded, size: 15),
              label: Text(
                '切换其他附近电脑（${otherHosts.length}）',
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ),
        );
      }
      return widgets;
    }

    final displayHosts = isConnected ? otherHosts : hosts;
    if (displayHosts.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Text(
                isConnected
                    ? '其他附近 ZIME 电脑（${displayHosts.length}）'
                    : '附近 ZIME 电脑（${displayHosts.length}）',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
              const Spacer(),
              if (isConnected)
                TextButton(
                  onPressed: () =>
                      setState(() => _showNearbyHostsWhenConnected = false),
                  child: const Text('收起', style: TextStyle(fontSize: 11.5)),
                ),
              TextButton(
                onPressed: () => unawaited(widget.host.localSendScan()),
                child: const Text('刷新', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ),
      );
      for (final host in displayHosts) {
        final alreadyCurrent = _isHostConnected(data, host);
        final sameMesh = _isSameMesh(data, host);
        widgets.add(
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.65),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.computer_rounded, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        host.alias,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${host.deviceModel} · ${host.ip}:${host.zimeSyncPort}${sameMesh ? ' · 同网已组网' : ''}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (alreadyCurrent && isConnected)
                  const RheinmetallStatusTag(label: '已连接')
                else if (sameMesh)
                  OutlinedButton(
                    onPressed: () => _run(
                      () => widget.host.localSendDirectMeshConnect(host),
                      failureMessage: '同网切换连接失败',
                    ),
                    child: const Text('免密切换', style: TextStyle(fontSize: 12)),
                  )
                else
                  FilledButton(
                    onPressed: pairing?.status == 'pending'
                        ? null
                        : () => _run(
                            () => widget.host.localSendPairPeer(host),
                            failureMessage: '发起免扫码配对失败',
                          ),
                    child: Text(
                      isConnected ? '切换配对' : '一键配对',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        );
      }
      widgets.add(const SizedBox(height: 6));
    }
    return widgets;
  }

  String _hostOf(String endpoint) =>
      endpoint.replaceFirst(RegExp(r'^https?://'), '');

  Future<void> _meshCommand(String action, String id) => _run(
    () => widget.host.meshCommand(action, id),
    failureMessage: '无法更新设备授权',
  );

  Widget _memberMenu(ClipboardSyncData data, SyncFollowerData f) =>
      MeshMemberMenu(
        id: f.id,
        name: f.name,
        paused: data.pausedMember(f.id),
        host: data.mesh['host'] == f.id,
        command: _meshCommand,
      );

  Widget _buildNodeRoleCard(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    final description = data.isHub
        ? '本机是唯一根服务器：短语、固定与屏蔽名单、细胞词库及英文开关以本机为准，同步后会整表覆盖所有从节点。'
        : data.lastHubName.trim().isNotEmpty
        ? '当前跟随主节点「${data.lastHubName}」。同步时以主节点为准整表覆盖本机词库配置；若其他设备被设为根服务器，本机将自动降为从节点。'
        : '尚未发现主节点。任一设备被设为根服务器后，本机同步时会自动跟随，并以主节点词库配置整表覆盖本机。';
    return RheinmetallCard(
      title: '多端节点角色',
      code: 'MODULE // NODE',
      trailing: RheinmetallStatusTag(
        label: data.kicked
            ? '被移出同步'
            : data.isHub
            ? '根服务器'
            : '跟随节点',
      ),
      children: [
        Text(
          '${data.deviceId} · 已合并 ${data.peerCount} 台设备',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        if (!data.managed)
          RheinmetallSegmented<bool>(
            values: const [false, true],
            selected: data.isHub,
            labelOf: (value) => value ? '根服务器（主节点）' : '跟随节点',
            onSelected: (value) => _run(
              () => widget.host.setLanHub(value),
              failureMessage: '保存失败，请重试',
            ),
          ),
        const SizedBox(height: 10),
        Text(
          description,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: cs.onSurfaceVariant,
          ),
        ),
        if (data.kicked) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('node-role-kicked-banner'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: cs.error.withValues(alpha: 0.45),
                width: 0.7,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.block_rounded, size: 16, color: cs.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    data.lastHubName.trim().isNotEmpty
                        ? '本机已被主节点「${data.lastHubName}」移出同步，自动同步已暂停，词库不会再被覆盖。请让主节点恢复本机后重新检查同步。'
                        : '本机已被主节点移出同步，自动同步已暂停，词库不会再被覆盖。请让主节点恢复本机后重新检查同步。',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: cs.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('node-role-recheck'),
              onPressed: () => _run(
                () => widget.host.syncLanNow(),
                failureMessage: '同步失败，请重试',
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('重新检查同步'),
            ),
          ),
        ],
        if (data.isHub) ...[
          const SizedBox(height: 12),
          Text(
            '从节点（${data.followers.length}）',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          if (data.managed)
            const Text(
              '局域网授权不影响 WebDAV 和手动快传。',
              style: TextStyle(fontSize: 12),
            ),
          if (data.followers.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '暂无已同步的从节点。从节点完成一次同步后会出现在这里。',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
            )
          else
            for (final follower in data.followers) _buildFollowerRow(follower),
        ],
        if (data.kickedDevices.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '已移出同步的设备（${data.kickedDevices.length}）',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          for (final id in data.kickedDevices) _buildKickedDeviceRow(id),
        ],
      ],
    );
  }

  Widget _buildFollowerRow(SyncFollowerData follower) {
    final cs = Theme.of(context).colorScheme;
    final platform = _syncPlatformLabel(follower.platform);
    final meta = [
      if (platform.isNotEmpty) platform,
      '最近同步 ${_formatFollowerSeen(follower.lastSeen)}',
    ].join(' · ');
    return Container(
      key: ValueKey('follower-row-${follower.id}'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.devices_rounded, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  follower.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${follower.id}${meta.isEmpty ? '' : ' · $meta'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_data?.managed == true)
            _memberMenu(_data!, follower)
          else
            OutlinedButton(
              key: ValueKey('kick-follower-${follower.id}'),
              onPressed: () => _run(
                () => widget.host.kickLanFollower(follower.id),
                failureMessage: '移出失败，请重试',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.error,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 30),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('移出', style: TextStyle(fontSize: 11.5)),
            ),
        ],
      ),
    );
  }

  Widget _buildKickedDeviceRow(String id) {
    final cs = Theme.of(context).colorScheme;
    SyncFollowerData? known;
    for (final follower in _data?.followers ?? const <SyncFollowerData>[]) {
      if (follower.id == id) {
        known = follower;
        break;
      }
    }
    return Container(
      key: ValueKey('kicked-row-$id'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.block_rounded, size: 16, color: cs.error),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  known?.name ?? id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: ValueKey('unkick-follower-$id'),
            onPressed: () => _run(
              () => widget.host.unkickLanFollower(id),
              failureMessage: '恢复失败，请重试',
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 30),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('恢复', style: TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  String _syncPlatformLabel(String platform) {
    switch (platform.toLowerCase()) {
      case 'macos':
      case 'mac':
        return 'macOS';
      case 'windows':
        return 'Windows';
      case 'android':
        return 'Android';
      case 'ios':
        return 'iOS';
      case 'linux':
        return 'Linux';
      default:
        return platform;
    }
  }

  String _formatFollowerSeen(int milliseconds) {
    if (milliseconds <= 0) return '尚未上报';
    final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
  }

  Widget _buildLocalSendCard(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final feedback = _localSendFeedback ?? data.localSendEvent;
    return RheinmetallCard(
      title: 'LocalSend 局域网快传',
      code: 'MODULE // LOCALSEND',
      trailing: RheinmetallStatusTag(
        label: data.localSendRunning ? '运行中' : '未启动',
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                data.localSendStatus,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _scanLocalSend,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text('扫描'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (data.localSendPeers.isEmpty)
          RheinmetallInfoNote(
            text:
                '已开启 LocalSend v2.1 组播广播（${data.localSendAlias}）。官方 LocalSend（Windows / macOS / iOS / Android）可直接发现本机；收到文本自动写剪贴板，文件存至 Download/ZIME。',
          )
        else
          for (final peer in data.localSendPeers) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.65),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.devices_rounded, size: 17, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              peer.alias,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${peer.ip}:${peer.port} · ${peer.protocolName.toUpperCase()}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _sendingLocalSend
                              ? null
                              : () => _sendLocalSendText(peer),
                          child: const Text('发剪贴板'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: _sendingLocalSend
                              ? null
                              : () => _sendLocalSendFile(peer),
                          child: const Text('发文件/图'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        if (feedback != null && feedback.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: (data.localSendRunning ? tokens.success : cs.outline)
                  .withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(feedback, style: const TextStyle(fontSize: 11)),
          ),
      ],
    );
  }

  bool _showWindowsSection(ClipboardSyncData data) =>
      data.paired != null ||
      data.confirmation != null ||
      (data.connectionState != 'ONLINE' && data.nearbyDevices.isNotEmpty) ||
      (data.endpoint == null && data.failureHint != null);

  List<Widget> _buildWindowsCards(ClipboardSyncData data) {
    final cards = <Widget>[];
    final confirmation = data.confirmation;
    if (confirmation != null || data.failureHint != null) {
      cards.add(
        RheinmetallCard(
          title: '局域网配对',
          code: 'MODULE // PAIR',
          children: [
            Text(
              data.windowsStatus,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            if (data.failureHint != null &&
                (data.paired == null ||
                    data.reachable[data.paired!.id] != true)) ...[
              const SizedBox(height: 6),
              Text(
                data.failureHint!,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (confirmation != null) ...[
              const SizedBox(height: 10),
              Text(
                '${confirmation.computerName} · 连接码',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 4),
              Text(
                confirmation.code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              const Text('和电脑上显示的连接码一致再确认。'),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (confirmation.ready)
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _run(
                          () => widget.host.windowsConfirmPairing(
                            confirmation.requestId,
                          ),
                          failureMessage: '连接保存失败，请重试',
                        ),
                        child: const Text('我已核对，连接并同步'),
                      ),
                    ),
                  if (confirmation.ready) const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _run(widget.host.windowsCancelPairing),
                    child: const Text('取消'),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }
    final paired = data.paired;
    if (paired != null) {
      if (cards.isNotEmpty) cards.add(const SizedBox(height: 14));
      cards.add(
        RheinmetallCard(
          title: '我的设备',
          code: 'MODULE // DEVICES',
          children: [
            for (final peer in data.saved) ...[
              RheinmetallSettingRow(
                contentPadding: const EdgeInsets.symmetric(vertical: 5),
                title: Text(peer.name),
                subtitle: Text(
                  _peerStatus(peer, paired, data.reachable[peer.id]),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (peer.id != paired.id)
                      TextButton(
                        onPressed: () =>
                            _run(() => widget.host.windowsUse(peer.id)),
                        child: const Text('改用'),
                      ),
                    TextButton(
                      onPressed: () =>
                          _run(() => widget.host.windowsForget(peer.id)),
                      child: const Text('取消配对'),
                    ),
                  ],
                ),
              ),
            ],
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('同步剪贴板'),
              subtitle: const Text('自动同步复制的文字，暂不同步图片。'),
              semanticLabel: '同步剪贴板',
              value: data.windowsEnabled,
              onChanged: (value) => _run(
                () => widget.host.windowsSetClipboardSync(value),
                failureMessage: '保存失败，请重试',
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _run(widget.host.windowsRetryDiscovery),
                child: const Text('重新连接'),
              ),
            ),
          ],
        ),
      );
    }
    if (data.nearbyDevices.isNotEmpty) {
      final savedIds = data.saved.map((peer) => peer.id).toSet();
      final unpaired = data.nearbyDevices
          .where((peer) => !savedIds.contains(peer.id))
          .toList();
      if (unpaired.isNotEmpty) {
        if (cards.isNotEmpty) cards.add(const SizedBox(height: 14));
        cards.add(
          RheinmetallCard(
            title: paired == null ? '附近可连接设备' : '添加设备',
            code: 'MODULE // NEARBY',
            children: [
              for (final peer in unpaired) ...[
                OutlinedButton(
                  onPressed: () =>
                      _run(() => widget.host.windowsRequestNearby(peer.id)),
                  child: Text('连接 ${peer.name}'),
                ),
                const SizedBox(height: 8),
              ],
              if (paired == null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _run(widget.host.windowsRetryDiscovery),
                    child: const Text('重新查找附近电脑'),
                  ),
                ),
            ],
          ),
        );
      }
    }
    return cards;
  }

  String _peerStatus(SyncPeer peer, SyncPeer paired, bool? reachable) {
    final active = peer.id == paired.id;
    if (active && reachable == true) return '正在同步';
    if (active) return '当前选用 · 暂未连通';
    if (reachable == true) return '可连接';
    if (reachable == false) return '不在当前网络';
    return '已记住';
  }

  Widget _buildDeviceHostCard(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: '让其他手机或平板连接本机',
      code: 'MODULE // HOST',
      children: [
        RheinmetallSwitchTile(
          title: const Text('允许其他设备连接'),
          subtitle: const Text('同一 Wi-Fi 下的手机、平板直接同步复制的文字'),
          semanticLabel: '允许其他设备连接',
          value: data.hostEnabled,
          onChanged: (value) => _run(
            () => widget.host.setDeviceHostEnabled(value),
            failureMessage: '保存失败，请重试',
          ),
        ),
        if (data.hostEnabled) ...[
          const SizedBox(height: 10),
          if (data.hostStatus.isNotEmpty) ...[
            Text(
              data.hostStatus,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () async {
                try {
                  final offer = await widget.host.deviceHostOpenOffer();
                  if (!mounted) return;
                  if (offer != null && offer.isNotEmpty) {
                    _offerDialogOpen = true;
                    await _showQrDialog(
                      title: '扫码连接 ${data.deviceName}',
                      text: offer,
                      caption: '120 秒内有效，只能使用一次',
                      countdownSeconds: 120,
                      onClosed: () => widget.host.deviceHostCloseOffer(),
                    );
                    _offerDialogOpen = false;
                    await _refresh();
                  }
                } catch (_) {
                  _offerDialogOpen = false;
                  _showMessage('无法显示连接二维码');
                }
              },
              child: const Text('显示连接二维码'),
            ),
          ),
          const SizedBox(height: 8),
          const RheinmetallInfoNote(
            text: '在另一台设备的剪贴板同步页点击「扫码连接」并扫描二维码。两台设备需连接同一 Wi-Fi。',
          ),
          for (final device in data.hostDevices)
            RheinmetallSettingRow(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              title: Text(device.name),
              trailing: TextButton(
                onPressed: () => _run(
                  () => widget.host.deviceHostRemove(device.deviceId),
                  failureMessage: '移除失败，请重试',
                ),
                child: const Text('移除'),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildRelayCard(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    final switchOn = data.relayEnabled || _editingRelay;
    return RheinmetallCard(
      title: '跨网络同步',
      code: 'MODULE // RELAY',
      children: [
        RheinmetallSwitchTile(
          title: const Text('通过网盘同步'),
          subtitle: const Text('不在同一个 Wi-Fi 时，经你自己的网盘（WebDAV）同步，内容加密后才上传。'),
          semanticLabel: '通过网盘同步',
          value: switchOn,
          onChanged: (value) => _toggleRelay(value, data),
        ),
        if (_editingRelay && !data.accountReady) ...[
          const SizedBox(height: 10),
          Text(
            '请先在「WebDAV 同步与备份」中填写网盘地址、账号和应用密码，无需重复填写。',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _openWebDav,
                  child: const Text('去填网盘账号'),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => setState(() {
                  _editingRelay = false;
                  _relayError = null;
                  _relayCode.clear();
                }),
                child: const Text('取消'),
              ),
            ],
          ),
        ] else if (_editingRelay) ...[
          const SizedBox(height: 10),
          Text(
            '网盘：${data.accountUser} · ${data.accountHost}',
            style: const TextStyle(fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _relayCode,
            enabled: !_relaySaving,
            decoration: const InputDecoration(
              labelText: '同步码（可选）',
              helperText: '加入已有同步时，在另一台设备上点击「显示同步码」，然后扫码或粘贴同步码。留空则新建同步。',
              helperMaxLines: 3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _relaySaving ? null : _saveRelay,
                  child: Text(_relaySaving ? '正在连接网盘…' : '保存并连接'),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _relaySaving
                    ? null
                    : () => setState(() {
                        _editingRelay = false;
                        _relayError = null;
                        _relayCode.clear();
                      }),
                child: const Text('取消'),
              ),
            ],
          ),
          if (_relayError != null) ...[
            const SizedBox(height: 8),
            Text(
              _relayError!,
              style: TextStyle(fontSize: 11.5, color: cs.error),
            ),
          ],
        ] else if (data.relayEnabled) ...[
          const SizedBox(height: 10),
          Text(
            data.relayStatus,
            style: TextStyle(
              fontSize: 12.5,
              color: data.relayFailed ? cs.error : cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          RheinmetallInfoNote(text: '打开键盘时取一次，键盘开着时每 30 秒取一次；复制时上传。'),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              TextButton(onPressed: _showRelayCode, child: const Text('显示同步码')),
              TextButton(onPressed: _openWebDav, child: const Text('修改网盘账号')),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildAdvanced(ClipboardSyncData data) {
    final cs = Theme.of(context).colorScheme;
    final activeId = data.activePluginId;
    final activePlugin = data.plugins
        .where((plugin) => plugin.id == activeId)
        .firstOrNull;
    final showPluginSync = activeId.isNotEmpty && activeId != _windowsPluginId;
    final intervalChoices = data.pullIntervalChoices.isEmpty
        ? const [5, 10, 30, 60]
        : data.pullIntervalChoices;
    final intervals = {...intervalChoices, data.pullIntervalSeconds}.toList()
      ..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 10, left: 4, right: 4),
          child: RheinmetallInfoNote(text: '连电脑、手机或平板，用上面的「扫码连接」。'),
        ),
        RheinmetallCard(
          title: '同步服务',
          code: 'MODULE // SERVICES',
          children: [
            if (data.plugins.isEmpty)
              Text(
                '正在准备同步服务…',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            for (final plugin in data.plugins) ...[
              RheinmetallSettingRow(
                contentPadding: const EdgeInsets.symmetric(vertical: 5),
                title: Text(plugin.name),
                subtitle: Text(plugin.description),
                note: _pluginError != null && plugin.id == activeId
                    ? _pluginError
                    : null,
                onTap: plugin.id == activeId
                    ? null
                    : () async {
                        setState(() {
                          _pluginError = null;
                        });
                        try {
                          await widget.host.selectClipboardSyncPlugin(
                            plugin.id,
                          );
                        } catch (error) {
                          if (!mounted) return;
                          setState(() {
                            _pluginError = error is PlatformException
                                ? (error.message ?? '无法启用服务')
                                : '无法启用服务';
                          });
                        }
                        await _refresh();
                      },
                trailing: plugin.id == activeId
                    ? const RheinmetallStatusTag(label: '当前')
                    : null,
              ),
              if (plugin != data.plugins.last) const RheinmetallRuleDivider(),
            ],
            if (showPluginSync && activePlugin != null) ...[
              const RheinmetallRuleDivider(),
              RheinmetallSettingRow(
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                title: const Text('配置所选服务'),
                subtitle: Text(activePlugin.name),
                onTap: () => _run(
                  () => widget.host.openPluginConfig(activePlugin.id),
                  failureMessage: '无法打开服务配置',
                ),
              ),
            ],
            if (_pluginError != null) ...[
              const SizedBox(height: 6),
              Text(
                _pluginError!,
                style: TextStyle(fontSize: 11.5, color: cs.error),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: 'WebDAV',
          code: 'MODULE // STORAGE',
          children: [
            RheinmetallSettingRow(
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
              title: const Text('WebDAV 同步与备份'),
              subtitle: const Text('网盘账户用于跨网络同步和云端备份'),
              onTap: _openWebDav,
              trailing: RheinmetallStatusTag(
                label: data.webdavConfigured ? '已填' : '未填',
              ),
            ),
          ],
        ),
        if (showPluginSync) ...[
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '同步开关',
            code: 'MODULE // TOGGLE',
            children: [
              RheinmetallSwitchTile(
                title: const Text('启用所选服务'),
                subtitle: const Text('开启后剪贴板文字会发送到所选服务'),
                semanticLabel: '启用所选服务',
                value: data.syncEnabled,
                onChanged: (value) => _run(
                  () => widget.host.setClipboardSyncEnabled(value),
                  failureMessage: '保存失败，请重试',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '自动拉取',
            code: 'MODULE // POLLING',
            children: [
              const RheinmetallSettingRow(
                contentPadding: EdgeInsets.symmetric(vertical: 4),
                title: Text('拉取间隔'),
                subtitle: Text('打开键盘时，离上次同步超过这么久就重新拉取'),
              ),
              const SizedBox(height: 6),
              RheinmetallSegmented<int>(
                values: intervals,
                selected: data.pullIntervalSeconds,
                labelOf: (value) => '$value 秒',
                onSelected: (value) => _run(
                  () => widget.host.setClipboardSyncPullInterval(value),
                  failureMessage: '保存失败，请重试',
                ),
              ),
              const RheinmetallRuleDivider(),
              RheinmetallSwitchTile(
                title: const Text('键盘开着时一直拉取'),
                subtitle: const Text('按上面的间隔反复拉，请求会变多'),
                semanticLabel: '键盘开着时一直拉取',
                value: data.keepPulling,
                onChanged: (value) => _run(
                  () => widget.host.setClipboardSyncKeepPulling(value),
                  failureMessage: '保存失败，请重试',
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _QrCodeDialog extends StatefulWidget {
  const _QrCodeDialog({
    required this.host,
    required this.title,
    required this.text,
    required this.caption,
    required this.showText,
    required this.countdownSeconds,
    required this.onClosed,
  });

  final SettingsHost host;
  final String title;
  final String text;
  final String caption;
  final bool showText;
  final int? countdownSeconds;
  final Future<void> Function()? onClosed;

  @override
  State<_QrCodeDialog> createState() => _QrCodeDialogState();
}

class _QrCodeDialogState extends State<_QrCodeDialog> {
  List<String>? _rows;
  Object? _error;
  Timer? _timer;
  late int _remaining;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _remaining = widget.countdownSeconds ?? 0;
    _loadQr();
    if (widget.countdownSeconds != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_remaining <= 1) {
          _timer?.cancel();
          _close(expired: true);
        } else {
          setState(() => _remaining--);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadQr() async {
    try {
      final rows = await widget.host.getQrMatrix(widget.text);
      if (!mounted) return;
      setState(() => _rows = rows);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  Future<void> _close({bool expired = false}) async {
    if (_closing) return;
    _closing = true;
    _timer?.cancel();
    if (expired || widget.countdownSeconds != null) {
      try {
        await widget.onClosed?.call();
      } catch (_) {
        // Ignore close failures; dialog still closes.
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.countdownSeconds == null
        ? widget.caption
        : '$_remaining 秒内有效，只能使用一次';
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 230,
                height: 230,
                color: Colors.white,
                padding: const EdgeInsets.all(6),
                child: _rows != null
                    ? CustomPaint(
                        painter: _QrPainter(_rows!),
                        child: const SizedBox.expand(),
                      )
                    : Center(
                        child: _error != null
                            ? const Icon(
                                Icons.error_outline,
                                color: Colors.black,
                              )
                            : const CircularProgressIndicator(strokeWidth: 2),
                      ),
              ),
              const SizedBox(height: 10),
              Text(
                caption,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5),
              ),
              if (widget.showText) ...[
                const SizedBox(height: 8),
                SelectableText(
                  widget.text,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => _close(), child: const Text('关闭'))],
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.rows);

  final List<String> rows;

  @override
  void paint(Canvas canvas, Size size) {
    if (rows.isEmpty) return;
    final cols = rows.first.length;
    if (cols == 0) return;
    final cell = size.width / cols;
    final paint = Paint()..color = Colors.black;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length && x < cols; x++) {
        if (row[x] == '1') {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.rows != rows;
}
