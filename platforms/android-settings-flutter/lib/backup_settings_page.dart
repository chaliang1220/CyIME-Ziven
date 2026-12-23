import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/backup_settings.dart';
import 'webdav_settings_page.dart';

class BackupSettingsPage extends StatefulWidget {
  const BackupSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<BackupSettingsPage> createState() => _BackupSettingsPageState();
}

class _BackupSettingsPageState extends State<BackupSettingsPage> {
  BackupSettingsData? _data;
  Object? _loadError;
  bool _loading = true;
  String? _busyOp;
  String? _message;
  String? _keyMessage;
  String? _portableMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getBackupSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  Future<void> _reloadSilently() async {
    try {
      final data = await widget.host.getBackupSettings();
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {}
  }

  String _errorText(Object error, String fallback) {
    if (error is PlatformException &&
        error.message != null &&
        error.message!.isNotEmpty) {
      return error.message!;
    }
    return fallback;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _setIncludePersonal(bool enabled) async {
    final previous = _data;
    if (previous == null) return;
    setState(() {
      _data = BackupSettingsData(
        includePersonal: enabled,
        includeClipboardHistory: previous.includeClipboardHistory,
        webdavConfigured: previous.webdavConfigured,
      );
    });
    try {
      final data = await widget.host.setBackupIncludePersonal(enabled);
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _setIncludeClipboardHistory(bool enabled) async {
    final previous = _data;
    if (previous == null) return;
    setState(() {
      _data = BackupSettingsData(
        includePersonal: previous.includePersonal,
        includeClipboardHistory: enabled,
        webdavConfigured: previous.webdavConfigured,
      );
    });
    try {
      final data = await widget.host.setBackupIncludeClipboardHistory(enabled);
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _exportZip() async {
    if (_busyOp != null) return;
    setState(() => _busyOp = 'export');
    try {
      final message = await widget.host.exportBackupZip();
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        if (message != null) _message = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _message = _errorText(error, '导出失败：请检查所选位置后重试');
      });
    }
  }

  Future<void> _importBackup() async {
    if (_busyOp != null) return;
    setState(() => _busyOp = 'import');
    BackupImportResult result;
    try {
      result = await widget.host.importBackupFile();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _message = _errorText(error, '无法导入：请检查文件后重试');
      });
      return;
    }
    if (!mounted) {
      await _discard(result.token);
      return;
    }
    setState(() {
      _busyOp = null;
      if (result.kind != 'none' || result.message != null) {
        _message = result.message;
      }
    });
    if (result.isKeys) {
      await _confirmKeyRestore(result.token!);
    } else if (result.isPortable) {
      await _confirmPortableMerge(result.plan!);
    } else if (result.isZip) {
      await _confirmZipRestore(result.token!);
    }
  }

  Future<void> _confirmZipRestore(String token) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('从备份恢复'),
        content: const Text('备份里的设置和词库会覆盖现在的，剪贴板记录和打字统计会合并。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('backup-zip-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('覆盖并恢复'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      await _discard(token);
      return;
    }
    if (!mounted) {
      await _discard(token);
      return;
    }
    await _applyZip(token);
  }

  Future<void> _applyZip(String token) async {
    setState(() {
      _busyOp = 'import';
      _message = null;
    });
    try {
      final message = await widget.host.applyBackupZip(token);
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _message = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _message = _errorText(error, '恢复失败：请重试');
      });
    }
  }

  Future<void> _exportKeys() async {
    if (_busyOp != null) return;
    setState(() => _busyOp = 'exportKeys');
    try {
      final message = await widget.host.exportBackupKeys();
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        if (message != null) _keyMessage = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _keyMessage = _errorText(error, '导出失败：请检查所选位置后重试');
      });
    }
  }

  Future<void> _importKeys() async {
    if (_busyOp != null) return;
    setState(() => _busyOp = 'readKeys');
    BackupImportResult result;
    try {
      result = await widget.host.readBackupKeys();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _keyMessage = _errorText(error, '无法导入：请检查文件后重试');
      });
      return;
    }
    if (!mounted) {
      await _discard(result.token);
      return;
    }
    setState(() {
      _busyOp = null;
      if (result.isKeys || result.message != null) {
        _keyMessage = result.message;
      }
    });
    if (result.isKeys) await _confirmKeyRestore(result.token!);
  }

  Future<void> _confirmKeyRestore(String token) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('恢复自定义按键'),
        content: const Text('将覆盖当前的自定义按键符号、滑动动作、符号栏及符号预设。词库、主题和其他设置不会改变。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('backup-keys-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('覆盖并恢复'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      await _discard(token);
      return;
    }
    if (!mounted) {
      await _discard(token);
      return;
    }
    await _applyKeys(token);
  }

  Future<void> _applyKeys(String token) async {
    setState(() {
      _busyOp = 'importKeys';
      _keyMessage = null;
    });
    try {
      final message = await widget.host.applyBackupKeys(token);
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _keyMessage = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _keyMessage = _errorText(error, '恢复失败：请重试');
      });
    }
  }

  Future<void> _exportPortable() async {
    if (_busyOp != null) return;
    setState(() => _busyOp = 'writeJson');
    try {
      final message = await widget.host.exportBackupPortable();
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        if (message != null) _portableMessage = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _portableMessage = _errorText(error, '请检查文件后重试');
      });
    }
  }

  Future<void> _importPortable() async {
    if (_busyOp != null) return;
    setState(() => _busyOp = 'readJson');
    BackupImportResult result;
    try {
      result = await widget.host.readBackupPortable();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _portableMessage = _errorText(error, '请检查文件后重试');
      });
      return;
    }
    if (!mounted) {
      await _discard(result.token);
      return;
    }
    setState(() {
      _busyOp = null;
      if (result.isPortable || result.message != null) {
        _portableMessage = result.message;
      }
    });
    if (result.isPortable) await _confirmPortableMerge(result.plan!);
  }

  Future<void> _confirmPortableMerge(BackupPortablePlan plan) async {
    final selection = await showDialog<_MergeSelection>(
      context: context,
      builder: (_) => _BackupPortableMergeDialog(plan: plan),
    );
    if (selection == null) {
      await _discard(plan.token);
      return;
    }
    if (!mounted) {
      await _discard(plan.token);
      return;
    }
    await _mergePortable(plan.token, selection);
  }

  Future<void> _mergePortable(String token, _MergeSelection selection) async {
    setState(() {
      _busyOp = 'merge';
      _portableMessage = null;
    });
    try {
      final message = await widget.host.mergeBackupPortable(
        token,
        input: selection.input,
        display: selection.display,
        personal: selection.personal,
      );
      if (!mounted) return;
      setState(() {
        _busyOp = null;
        _portableMessage = message;
      });
    } catch (error) {
      if (!mounted) return;
      final reason = _errorText(error, '请检查文件后重试');
      setState(() {
        _busyOp = null;
        _portableMessage = '未全部合并，已导入的内容会保留。$reason';
      });
    }
  }

  Future<void> _discard(String? token) async {
    if (token == null) return;
    try {
      await widget.host.discardBackupPlan(token);
    } catch (_) {}
  }

  Future<void> _openKeyEditor() async {
    try {
      await widget.host.openLayoutTool('key_editor');
    } catch (_) {
      _showMessage('无法打开自定义按键');
    }
  }

  Future<void> _openWebDav() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WebDavSettingsPage(host: widget.host),
      ),
    );
    if (mounted) await _reloadSilently();
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '备份与恢复',
      code: 'ZIME // BACKUP & RESTORE',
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
      return RheinmetallLoadError(message: '加载备份设置失败', onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _choicesCard(context, data),
        const SizedBox(height: 14),
        _zipCard(context),
        const SizedBox(height: 14),
        _keysCard(context),
        const SizedBox(height: 14),
        _portableCard(context),
        const SizedBox(height: 14),
        _cloudCard(context, data),
      ],
    );
  }

  Widget _choicesCard(BuildContext context, BackupSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: '备份内容',
      code: 'MODULE // BACKUP SCOPE',
      children: [
        RheinmetallSwitchTile(
          key: const ValueKey('backup-include-personal'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          secondary: Icon(
            Icons.person_outline,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('包含词库和学习记录'),
          subtitle: const Text('自造词、词频和个人词库'),
          semanticLabel: '包含词库和学习记录',
          value: data.includePersonal,
          onChanged: _setIncludePersonal,
        ),
        const SizedBox(height: 6),
        RheinmetallSwitchTile(
          key: const ValueKey('backup-include-clipboard'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          secondary: Icon(
            Icons.content_paste_outlined,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('包含剪贴板历史'),
          subtitle: const Text('没固定的剪贴板记录也备份'),
          semanticLabel: '包含剪贴板历史',
          value: data.includeClipboardHistory,
          onChanged: _setIncludeClipboardHistory,
        ),
        const SizedBox(height: 10),
        _BackupNote('手机 ZIP 备份总会包含设置、主题、布局、打字统计和固定的剪贴板记录。不含插件、模型、图片和密码。'),
      ],
    );
  }

  Widget _zipCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final busy = _busyOp != null;
    return RheinmetallCard(
      title: '手机备份（ZIP）',
      code: 'MODULE // LOCAL ZIP',
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('backup-export-zip'),
                onPressed: busy ? null : _exportZip,
                icon: _busyIcon(_busyOp == 'export', cs),
                label: const Text(
                  '导出备份',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('backup-import-zip'),
                onPressed: busy ? null : _importBackup,
                icon: _busyIcon(
                  _busyOp == 'import',
                  cs,
                  icon: Icons.download_outlined,
                ),
                label: const Text(
                  '从备份恢复',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _BackupNote('备份只存到你选的位置；要传到网盘，用下面的 WebDAV。'),
        if (_message != null) ...[
          const SizedBox(height: 10),
          Text(
            _message!,
            key: const ValueKey('backup-message'),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _keysCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final busy = _busyOp != null;
    return RheinmetallCard(
      title: '自定义按键备份',
      code: 'MODULE // KEY SETTINGS',
      children: [
        Text(
          '单独保存上下角标符号、滑动动作、固定符号栏和符号预设，不影响词库、主题及其他设置。',
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('backup-keys-export'),
                onPressed: busy ? null : _exportKeys,
                icon: _busyIcon(_busyOp == 'exportKeys', cs),
                label: const Text(
                  '导出按键',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('backup-keys-import'),
                onPressed: busy ? null : _importKeys,
                icon: _busyIcon(
                  _busyOp == 'readKeys' || _busyOp == 'importKeys',
                  cs,
                  icon: Icons.download_outlined,
                ),
                label: const Text(
                  '导入按键',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        if (_keyMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            _keyMessage!,
            key: const ValueKey('backup-keys-message'),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 12),
        const RheinmetallRuleDivider(),
        RheinmetallSettingRow(
          key: const ValueKey('backup-key-editor-jump'),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          title: const Text('管理符号预设'),
          subtitle: const Text('在「自定义按键」查看、保存和载入符号预设'),
          trailing: Icon(
            Icons.chevron_right,
            size: 18,
            color: cs.onSurfaceVariant,
          ),
          onTap: _openKeyEditor,
        ),
      ],
    );
  }

  Widget _portableCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final busy = _busyOp != null;
    return RheinmetallCard(
      title: '跨端备份（JSON）',
      code: 'MODULE // PORTABLE JSON',
      children: [
        Text(
          '与其他设备共享输入偏好、配色和候选显示。开启「包含词库和学习记录」后，还会导出拼音词库、短语、联想和兼容的 Rime 选词记录。导入时可分项选择，保留本机布局。',
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const ValueKey('backup-portable-export'),
                onPressed: busy ? null : _exportPortable,
                child: Text(
                  _busyOp == 'writeJson' ? '导出中…' : '导出 JSON',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('backup-portable-import'),
                onPressed: busy ? null : _importPortable,
                child: Text(
                  _busyOp == 'readJson' || _busyOp == 'merge'
                      ? '处理中…'
                      : '导入 JSON',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        if (_portableMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            _portableMessage!,
            key: const ValueKey('backup-portable-message'),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _cloudCard(BuildContext context, BackupSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: '云端',
      code: 'MODULE // CLOUD',
      children: [
        RheinmetallSettingRow(
          key: const ValueKey('backup-webdav'),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          secondary: Icon(
            Icons.sync_outlined,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('WebDAV 云端备份'),
          subtitle: const Text('填一次服务器，备份传到网盘，剪贴板同步也能用'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RheinmetallStatusTag(
                label: data.webdavConfigured ? '已设置' : '未设置',
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
            ],
          ),
          onTap: _openWebDav,
        ),
      ],
    );
  }

  Widget _busyIcon(
    bool busy,
    ColorScheme cs, {
    IconData icon = Icons.upload_outlined,
  }) {
    if (!busy) return Icon(icon, size: 18);
    return SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: cs.onPrimary),
    );
  }
}

class _BackupNote extends StatelessWidget {
  const _BackupNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(fontSize: 12, height: 1.5, color: cs.onSurfaceVariant),
    );
  }
}

class _MergeSelection {
  const _MergeSelection({
    required this.input,
    required this.display,
    required this.personal,
  });

  final bool input;
  final bool display;
  final bool personal;
}

class _BackupPortableMergeDialog extends StatefulWidget {
  const _BackupPortableMergeDialog({required this.plan});

  final BackupPortablePlan plan;

  @override
  State<_BackupPortableMergeDialog> createState() =>
      _BackupPortableMergeDialogState();
}

class _BackupPortableMergeDialogState
    extends State<_BackupPortableMergeDialog> {
  late bool _input;
  late bool _display;
  late bool _personal;

  @override
  void initState() {
    super.initState();
    _input = widget.plan.hasInput;
    _display = widget.plan.hasDisplay;
    _personal = widget.plan.hasPersonal;
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final cs = Theme.of(context).colorScheme;
    final canMerge = _input || _display || _personal;
    return AlertDialog(
      title: const Text('合并跨端备份'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('只更新选中的项目。本机布局、账号和剪贴板保持不变。'),
            if (plan.hasInput) ...[
              const SizedBox(height: 8),
              RheinmetallSwitchTile(
                key: const ValueKey('backup-merge-input'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.keyboard_outlined,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('输入偏好'),
                subtitle: const Text('应用备份中兼容的输入设置'),
                semanticLabel: '备份输入偏好',
                value: _input,
                onChanged: (value) => setState(() => _input = value),
              ),
            ],
            if (plan.hasDisplay) ...[
              const SizedBox(height: 8),
              RheinmetallSwitchTile(
                key: const ValueKey('backup-merge-display'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.palette_outlined,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('外观与显示'),
                subtitle: const Text('应用兼容的主题和候选样式'),
                semanticLabel: '备份外观与显示',
                value: _display,
                onChanged: (value) => setState(() => _display = value),
              ),
            ],
            if (plan.hasPersonal) ...[
              const SizedBox(height: 8),
              RheinmetallSwitchTile(
                key: const ValueKey('backup-merge-personal'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.person_outline,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('个人数据'),
                subtitle: const Text('合并词库、短语和记忆'),
                semanticLabel: '备份个人数据',
                value: _personal,
                onChanged: (value) => setState(() => _personal = value),
              ),
              const SizedBox(height: 6),
              Text(
                '拼音词库 ${plan.cellCount} 个，短语 ${plan.phraseCount} 条，选词库 ${plan.databaseCount} 个。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              if (plan.hasLearning) ...[
                const SizedBox(height: 4),
                Text(
                  '重复的联想记录取较高次数。',
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
              ],
            ],
            if (plan.skipped > 0) ...[
              const SizedBox(height: 6),
              Text(
                '将跳过 ${plan.skipped} 项不兼容或已停用的内容。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          key: const ValueKey('backup-merge-confirm'),
          onPressed: canMerge
              ? () => Navigator.of(context).pop(
                  _MergeSelection(
                    input: _input,
                    display: _display,
                    personal: _personal,
                  ),
                )
              : null,
          child: const Text('合并'),
        ),
      ],
    );
  }
}
