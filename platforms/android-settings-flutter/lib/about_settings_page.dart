import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'about_document_pages.dart';
import 'backup_settings_page.dart';
import 'bridge/settings_host.dart';
import 'log_viewer_page.dart';
import 'models/about_settings.dart';
import 'release_notes_page.dart';
import 'storage_space_page.dart';

const _repoUrl = 'https://github.com/chaliang1220/CyIME-Ziven';

class AboutSettingsPage extends StatefulWidget {
  const AboutSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<AboutSettingsPage> createState() => _AboutSettingsPageState();
}

class _AboutSettingsPageState extends State<AboutSettingsPage> {
  AboutSettingsData? _data;
  Object? _loadError;
  bool _loading = true;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final data = await widget.host.getAboutSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      _syncUpdatePolling();
    } catch (error) {
      if (!mounted) return;
      if (silent) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  void _syncUpdatePolling() {
    final state = _data?.update?.state;
    final active = state == 'checking' || state == 'downloading';
    if (!active) {
      _updateTimer?.cancel();
      _updateTimer = null;
      return;
    }
    _updateTimer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => _load(silent: true),
    );
  }

  void _showError([String message = '保存失败，请重试']) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _runUpdateAction(Future<void> Function() action) async {
    try {
      await action();
      await _load(silent: true);
    } catch (_) {
      _showError('操作失败，请重试');
    }
  }

  Future<void> _handleUpdateTap(AppUpdateInfo update) async {
    switch (update.state) {
      case 'checking':
        return;
      case 'downloading':
        await _runUpdateAction(widget.host.cancelAppUpdate);
      case 'ready':
        await _runUpdateAction(widget.host.installAppUpdate);
      case 'available':
      case 'failed':
        if (update.hasAsset) {
          await _runUpdateAction(widget.host.startAppUpdate);
        } else {
          await _runUpdateAction(widget.host.openUpdatePage);
        }
      default:
        await _runUpdateAction(widget.host.checkAppUpdate);
    }
  }

  Future<void> _setAutoCheck(bool enabled) async {
    final previous = _data;
    if (previous?.update == null) return;
    setState(() {
      _data = previous!.copyWith(
        update: previous.update!.copyWith(autoCheck: enabled),
      );
    });
    try {
      await widget.host.setAppUpdateAutoCheck(enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = previous);
      _showError();
    }
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _openUrl(String url) async {
    try {
      await widget.host.openExternalUrl(url);
    } catch (_) {
      _showError('无法打开链接');
    }
  }

  static String _megabytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(mb >= 100 ? 0 : 1)} MB';
  }

  static String _updateSubtitle(AppUpdateInfo update) {
    final release = update.releaseVersion ?? '';
    switch (update.state) {
      case 'checking':
        return '正在检查…';
      case 'upToDate':
        final latest = update.latest;
        return latest == null
            ? '暂无正式版，当前版本 ${update.currentVersion}'
            : '已是最新版本。当前版本 ${update.currentVersion}，最新正式版 $latest';
      case 'available':
        return update.hasAsset
            ? '$release 有可用更新，点击下载'
            : '$release 暂无适用于此设备的安装包，点击查看发布页';
      case 'downloading':
        final total = update.total > 0 ? ' / ${_megabytes(update.total)}' : '';
        return '正在下载 $release：${_megabytes(update.downloaded)}$total，点击暂停';
      case 'ready':
        return '$release 已下载，点击安装';
      case 'failed':
        return '${update.message ?? '下载失败'}，点击重试';
      default:
        return '当前版本 ${update.currentVersion}，点击检查更新';
    }
  }

  static String? _updateStatus(AppUpdateInfo update) {
    switch (update.state) {
      case 'checking':
        return '检查中';
      case 'upToDate':
        return '已是最新';
      case 'available':
        return '新版本';
      case 'downloading':
        if (update.total > 0) {
          final percent = (update.downloaded * 100 ~/ update.total).clamp(
            0,
            100,
          );
          return '$percent%';
        }
        return '下载中';
      case 'ready':
        return '可安装';
      case 'failed':
        return '失败';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '关于',
      code: 'ZIME // ABOUT',
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null) {
      return RheinmetallLoadError(message: '加载关于信息失败', onRetry: _load);
    }
    final update = data.update;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _AboutHero(data: data),
        if (update != null) ...[
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '版本更新',
            code: 'MODULE // UPDATE',
            children: [
              RheinmetallSettingRow(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                title: const Text('检查更新'),
                subtitle: Text(_updateSubtitle(update)),
                trailing: switch (_updateStatus(update)) {
                  final status? => RheinmetallStatusTag(label: status),
                  null => Icon(
                    Icons.system_update_alt,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                },
                onTap: () => _handleUpdateTap(update),
              ),
              const RheinmetallRuleDivider(),
              RheinmetallSwitchTile(
                title: const Text('自动检查更新'),
                subtitle: const Text('有新版本时提示，不自动下载'),
                semanticLabel: '自动检查更新',
                value: update.autoCheck,
                onChanged: _setAutoCheck,
              ),
              const RheinmetallRuleDivider(),
              RheinmetallSettingRow(
                key: const ValueKey('about-release-notes'),
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                title: const Text('更新内容'),
                subtitle: const Text('查看安装包里各版本的更新说明'),
                trailing: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                onTap: () => _push(ReleaseNotesPage(host: widget.host)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '项目与源码',
          code: 'MODULE // SOURCE',
          children: [
            RheinmetallSettingRow(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              title: const Text('ZIME 开源仓库'),
              subtitle: const Text(
                'chaliang1220/CyIME-Ziven · macOS & Android 多端源码',
              ),
              trailing: Icon(
                Icons.open_in_new,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: () => _openUrl(_repoUrl),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '本机诊断与维护',
          code: 'MODULE // DIAGNOSTICS',
          children: [
            _AboutRouteRow(
              icon: Icons.backup_outlined,
              title: '备份与恢复',
              subtitle: '导出或恢复本地 ZIP、按键与跨端 JSON 备份',
              onTap: () => _push(BackupSettingsPage(host: widget.host)),
            ),
            const RheinmetallRuleDivider(),
            _AboutRouteRow(
              icon: Icons.storage_rounded,
              title: '存储空间',
              subtitle: '查看词库、模型与本地缓存占用并按项清理',
              onTap: () => _push(StorageSpacePage(host: widget.host)),
            ),
            const RheinmetallRuleDivider(),
            _AboutRouteRow(
              icon: Icons.bug_report_outlined,
              title: '日志查看器',
              subtitle: '查看或导出本机运行与崩溃日志',
              onTap: () => _push(LogViewerPage(host: widget.host)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '许可与致谢',
          code: 'MODULE // LICENSES',
          children: [
            _AboutRouteRow(
              icon: Icons.privacy_tip_outlined,
              title: '隐私说明',
              subtitle: '本地离线边界、可选在线语音与多端同步说明',
              onTap: () => _push(const PrivacySettingsPage()),
            ),
            const RheinmetallRuleDivider(),
            _AboutRouteRow(
              icon: Icons.description_outlined,
              title: '开源许可证',
              subtitle: 'GNU GPLv3 · 含上游 CyIME / Xime / Rime 许可清单',
              onTap: () => _push(LicensesSettingsPage(host: widget.host)),
            ),
            const RheinmetallRuleDivider(),
            _AboutRouteRow(
              icon: Icons.favorite_border,
              title: '开源鸣谢',
              subtitle: '致谢 Rime、雾凇拼音、CyIME 与开源社区',
              onTap: () => _push(CreditsSettingsPage(host: widget.host)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '设备信息',
          code: 'MODULE // DEVICE',
          children: [
            RheinmetallSettingRow(
              title: const Text('系统版本'),
              trailing: Text(
                data.androidVersion,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSettingRow(
              title: const Text('设备型号'),
              trailing: Text(
                data.deviceModel,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSettingRow(
              title: const Text('设备标识'),
              trailing: Text(
                data.deviceId,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AboutHero extends StatelessWidget {
  const _AboutHero({required this.data});

  final AboutSettingsData data;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.panelWell,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.75),
          width: 0.85,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.45),
                    width: 0.8,
                  ),
                ),
                child: Icon(Icons.keyboard_alt_outlined, color: cs.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ZIME',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _Tag(label: '多端协同输入法', color: cs.primary),
                        const SizedBox(width: 6),
                        _Tag(
                          label: 'GNU GPLv3',
                          color: cs.onSurfaceVariant,
                          background: cs.surfaceContainerHigh,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '基于 Rime 引擎与雾凇词库打造的多端协同输入法，覆盖 Android 与 macOS。'
            '支持局域网与 WebDAV N 端无冲突同步词频记忆、短语与输入统计，可选接入在线语音大模型与 AI 实时润色；'
            '核心打字完全本地离线运行。',
            style: TextStyle(
              fontSize: 12,
              height: 1.55,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.5),
                width: 0.6,
              ),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'v${data.versionName} (${data.versionCode}) · ${data.gitHash}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                Text(
                  data.deviceId,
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
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, this.background});

  final String label;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(2),
        border: background == null
            ? Border.all(color: color.withValues(alpha: 0.35), width: 0.6)
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _AboutRouteRow extends StatelessWidget {
  const _AboutRouteRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      secondary: Icon(icon, size: 19, color: cs.onSurfaceVariant),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
      onTap: onTap,
    );
  }
}
