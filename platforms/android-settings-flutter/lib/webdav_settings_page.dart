import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/webdav_settings.dart';

const _jianguoyunUrl = 'https://dav.jianguoyun.com/dav/';
const _defaultFolder = 'ZIME';

class WebDavSettingsPage extends StatefulWidget {
  const WebDavSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<WebDavSettingsPage> createState() => _WebDavSettingsPageState();
}

class _WebDavSettingsPageState extends State<WebDavSettingsPage> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _folder = TextEditingController();
  final _passphrase = TextEditingController();

  bool _loading = true;
  Object? _loadError;
  bool _configured = false;
  bool _includePersonal = false;
  bool _includeClipboardHistory = false;
  String? _busy;
  String? _message;
  List<WebDavBackupEntry>? _backups;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _password.dispose();
    _folder.dispose();
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getWebDavSettings();
      if (!mounted) return;
      _url.text = data.url;
      _user.text = data.user;
      _password.text = data.password;
      _folder.text = data.folder;
      _passphrase.text = data.passphrase;
      setState(() {
        _configured = data.configured;
        _includePersonal = data.includePersonal;
        _includeClipboardHistory = data.includeClipboardHistory;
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

  String _reason(Object error) {
    if (error is PlatformException) {
      final message = error.message;
      if (message != null && message.isNotEmpty) return message;
    }
    return error.toString();
  }

  Future<void> _run(String op, Future<String> Function() action) async {
    setState(() {
      _busy = op;
      _message = null;
    });
    try {
      final result = await action();
      if (!mounted) return;
      setState(() {
        if (result.isNotEmpty) _message = result;
      });
    } catch (error) {
      if (!mounted) return;
      final reason = _reason(error);
      setState(() {
        _message = op == 'merge' ? '未全部合并，已导入的内容会保留。$reason' : reason;
      });
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _saveAndTest() async {
    if (_busy != null) return;
    await _run('test', () async {
      final configured = await widget.host.saveWebDavConfig(
        url: _url.text,
        user: _user.text,
        password: _password.text,
        folder: _folder.text,
        passphrase: _passphrase.text,
      );
      if (mounted) setState(() => _configured = configured);
      return widget.host.testWebDavConnection();
    });
  }

  Future<void> _setOptions({
    bool? includePersonal,
    bool? includeClipboardHistory,
  }) async {
    final previousPersonal = _includePersonal;
    final previousHistory = _includeClipboardHistory;
    final nextPersonal = includePersonal ?? _includePersonal;
    final nextHistory = includeClipboardHistory ?? _includeClipboardHistory;
    setState(() {
      _includePersonal = nextPersonal;
      _includeClipboardHistory = nextHistory;
    });
    try {
      await widget.host.setWebDavBackupOptions(
        includePersonal: nextPersonal,
        includeClipboardHistory: nextHistory,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _includePersonal = previousPersonal;
        _includeClipboardHistory = previousHistory;
      });
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _uploadBackup() async {
    if (_busy != null) return;
    await _run('upload', () async {
      final name = await widget.host.webdavUploadBackup(
        includePersonal: _includePersonal,
        includeClipboardHistory: _includeClipboardHistory,
      );
      if (mounted) setState(() => _backups = null);
      return '已上传「$name」';
    });
  }

  Future<void> _refreshList() async {
    if (_busy != null) return;
    await _run('list', () async {
      final entries = await widget.host.webdavListBackups();
      if (mounted) setState(() => _backups = entries);
      return entries.isEmpty ? '云端还没有备份' : '云端有 ${entries.length} 份备份';
    });
  }

  Future<void> _uploadPortable() async {
    if (_busy != null) return;
    await _run('uploadJson', () async {
      final result = await widget.host.webdavUploadPortable(
        includePersonal: _includePersonal,
      );
      if (mounted) setState(() => _backups = null);
      return result;
    });
  }

  Future<void> _confirmRestore(WebDavBackupEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('从云端恢复'),
        content: Text('「${entry.name}」里的设置和词库会覆盖现在的，剪贴板记录会合并。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('webdav-restore-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('覆盖并恢复'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run('restore', () => widget.host.webdavRestoreBackup(entry.name));
  }

  Future<void> _confirmDelete(WebDavBackupEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除云端备份'),
        content: Text('从网盘上删掉「${entry.name}」，删了找不回来。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('webdav-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run('delete', () async {
      await widget.host.webdavDeleteBackup(entry.name);
      if (mounted) {
        setState(() {
          _backups = _backups
              ?.where((item) => item.name != entry.name)
              .toList();
        });
      }
      return '已删除';
    });
  }

  Future<void> _openPortable(WebDavBackupEntry entry) async {
    if (_busy != null) return;
    setState(() {
      _busy = 'readJson';
      _message = null;
    });
    late final WebDavPortablePlan plan;
    try {
      plan = await widget.host.webdavReadPortable(entry.name);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _message = _reason(error);
      });
      return;
    }
    if (!mounted) return;
    setState(() => _busy = null);
    final selection = await showDialog<_MergeSelection>(
      context: context,
      builder: (_) => _MergeDialog(plan: plan),
    );
    if (!mounted) return;
    if (selection == null) {
      try {
        await widget.host.webdavDiscardPortable(plan.token);
      } catch (_) {}
      return;
    }
    await _run(
      'merge',
      () => widget.host.webdavMergePortable(
        plan.token,
        input: selection.input,
        display: selection.display,
        personal: selection.personal,
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: 'WebDAV 同步与备份',
      code: 'ZIME // WEBDAV',
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (_loadError != null) {
      return RheinmetallLoadError(message: '加载 WebDAV 设置失败', onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _buildServerCard(context),
        const SizedBox(height: 14),
        _buildBackupCard(context),
      ],
    );
  }

  Widget _buildServerCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final disabled = _busy != null;
    return RheinmetallCard(
      title: '服务器',
      code: 'MODULE // SERVER',
      children: [
        Text(
          '坚果云：地址填 $_jianguoyunUrl，账号是登录邮箱，密码在坚果云网页「账户信息 › 安全选项 › 第三方应用管理」里生成，不是登录密码。',
          style: TextStyle(
            fontSize: 12,
            height: 1.45,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('webdav-url'),
          controller: _url,
          enabled: !disabled,
          maxLines: 1,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: '服务器地址'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('webdav-user'),
          controller: _user,
          enabled: !disabled,
          maxLines: 1,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: '账号'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('webdav-password'),
          controller: _password,
          enabled: !disabled,
          maxLines: 1,
          obscureText: true,
          decoration: const InputDecoration(labelText: '应用密码'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('webdav-folder'),
          controller: _folder,
          enabled: !disabled,
          maxLines: 1,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: '网盘里的文件夹'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('webdav-passphrase'),
          controller: _passphrase,
          enabled: !disabled,
          maxLines: 1,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: '同步加密口令（可选 · AES-256-GCM 端到端加密）',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton(
              key: const ValueKey('webdav-save'),
              onPressed: disabled ? null : _saveAndTest,
              child: const Text('保存并测试'),
            ),
          ],
        ),
        if (_busy == 'test') ...[
          const SizedBox(height: 8),
          Text(
            '正在连接…',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _buildBackupCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = _configured && _busy == null;
    final folder = _folder.text.trim().isEmpty
        ? _defaultFolder
        : _folder.text.trim();
    final backups = _backups ?? const <WebDavBackupEntry>[];
    return RheinmetallCard(
      title: '云端备份',
      code: 'MODULE // BACKUP',
      children: [
        RheinmetallSwitchTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          secondary: Icon(
            Icons.person_outline,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('包含词库和学习记录'),
          subtitle: const Text('自造词、词频和个人词库'),
          semanticLabel: '包含词库和学习记录',
          value: _includePersonal,
          onChanged: _busy == null
              ? (value) => _setOptions(includePersonal: value)
              : null,
        ),
        const RheinmetallRuleDivider(),
        RheinmetallSwitchTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          secondary: Icon(
            Icons.content_paste_rounded,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('包含剪贴板历史'),
          subtitle: const Text('没固定的剪贴板记录也备份'),
          semanticLabel: '包含剪贴板历史',
          value: _includeClipboardHistory,
          onChanged: _busy == null
              ? (value) => _setOptions(includeClipboardHistory: value)
              : null,
        ),
        const SizedBox(height: 8),
        Text(
          '手机 ZIP 和跨端 JSON 保存在网盘「$folder/backups」。JSON 不含剪贴板和密码，文件未加密，请妥善保管。',
          style: TextStyle(
            fontSize: 12,
            height: 1.45,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const ValueKey('webdav-upload'),
                onPressed: enabled ? _uploadBackup : null,
                child: const Text('上传 ZIP'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('webdav-list'),
                onPressed: enabled ? _refreshList : null,
                child: const Text('从云端恢复'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const ValueKey('webdav-portable'),
          onPressed: enabled ? _uploadPortable : null,
          child: const Text('上传跨端备份（JSON）'),
        ),
        for (final entry in backups) ...[
          const RheinmetallRuleDivider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _entrySubtitle(entry),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (entry.isPortableJson)
                  TextButton(
                    key: ValueKey('webdav-merge-${entry.name}'),
                    onPressed: _busy == null
                        ? () => _openPortable(entry)
                        : null,
                    child: const Text('合并'),
                  )
                else
                  TextButton(
                    key: ValueKey('webdav-restore-${entry.name}'),
                    onPressed: _busy == null
                        ? () => _confirmRestore(entry)
                        : null,
                    child: const Text('恢复'),
                  ),
                TextButton(
                  key: ValueKey('webdav-delete-${entry.name}'),
                  onPressed: _busy == null ? () => _confirmDelete(entry) : null,
                  child: const Text('删除'),
                ),
              ],
            ),
          ),
        ],
        if (_busy != null && _busy != 'test') ...[
          const SizedBox(height: 8),
          Text(
            '正在处理…',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(
            _message!,
            key: const ValueKey('webdav-message'),
            style: TextStyle(fontSize: 12, color: cs.primary),
          ),
        ],
      ],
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

class _MergeDialog extends StatefulWidget {
  const _MergeDialog({required this.plan});

  final WebDavPortablePlan plan;

  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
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
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.keyboard_outlined,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('输入偏好'),
                subtitle: const Text('应用备份中兼容的输入设置'),
                semanticLabel: '合并输入偏好',
                value: _input,
                onChanged: (value) => setState(() => _input = value),
              ),
            ],
            if (plan.hasDisplay) ...[
              const SizedBox(height: 8),
              RheinmetallSwitchTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.palette_outlined,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('外观与显示'),
                subtitle: const Text('应用兼容的主题和候选样式'),
                semanticLabel: '合并外观与显示',
                value: _display,
                onChanged: (value) => setState(() => _display = value),
              ),
            ],
            if (plan.hasPersonal) ...[
              const SizedBox(height: 8),
              RheinmetallSwitchTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.person_outline,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('个人数据'),
                subtitle: const Text('合并词库、短语和记忆'),
                semanticLabel: '合并个人数据',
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
          key: const ValueKey('webdav-merge-confirm'),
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

String _entrySubtitle(WebDavBackupEntry entry) {
  final parts = <String>[];
  if (entry.modifiedAt > 0) {
    final time = DateTime.fromMillisecondsSinceEpoch(entry.modifiedAt);
    String two(int value) => value.toString().padLeft(2, '0');
    parts.add(
      '${time.year}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}',
    );
  }
  if (entry.size >= 0) parts.add(_formatShortSize(entry.size));
  return parts.join(' · ');
}

String _formatShortSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
}
