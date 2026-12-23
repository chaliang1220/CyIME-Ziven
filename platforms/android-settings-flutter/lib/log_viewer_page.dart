import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/log_viewer.dart';

class LogViewerPage extends StatefulWidget {
  const LogViewerPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<LogViewerPage> createState() => _LogViewerPageState();
}

class _LogViewerPageState extends State<LogViewerPage> {
  LogViewerData? _data;
  Object? _loadError;
  bool _loading = true;
  LogFileInfo? _selected;
  LogFileContent? _content;
  Object? _contentError;
  bool _loadingContent = false;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getLogFiles();
      if (!mounted) return;
      final selectedStillExists =
          _selected == null ||
          data.files.any((file) => file.name == _selected!.name);
      setState(() {
        _data = data;
        _loading = false;
        if (!selectedStillExists) {
          _selected = null;
          _content = null;
          _contentError = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  Future<void> _openFile(LogFileInfo file) async {
    setState(() {
      _selected = file;
      _content = null;
      _contentError = null;
      _loadingContent = true;
    });
    try {
      final content = await widget.host.readLogFile(file.name);
      if (!mounted || _selected?.name != file.name) return;
      setState(() {
        _content = content;
        _loadingContent = false;
      });
    } catch (error) {
      if (!mounted || _selected?.name != file.name) return;
      setState(() {
        _loadingContent = false;
        _contentError = error;
      });
    }
  }

  void _backToList() {
    setState(() {
      _selected = null;
      _content = null;
      _contentError = null;
      _loadingContent = false;
    });
  }

  Future<void> _deleteFile(LogFileInfo file) async {
    final wasSelected = _selected?.name == file.name;
    try {
      await widget.host.deleteLogFile(file.name);
      if (!mounted) return;
      final data = await widget.host.getLogFiles();
      if (!mounted) return;
      setState(() {
        _data = data;
        if (wasSelected) {
          _selected = null;
          _content = null;
          _contentError = null;
        }
      });
      if (wasSelected && data.files.isNotEmpty) {
        await _openFile(data.files.first);
      }
    } catch (error) {
      if (!mounted) return;
      _showFailure(error, '删除日志失败');
    }
  }

  Future<void> _clearAllLogs() async {
    try {
      await widget.host.clearAllLogs();
      if (!mounted) return;
      setState(() {
        _selected = null;
        _content = null;
        _contentError = null;
      });
      await _loadFiles();
    } catch (error) {
      if (!mounted) return;
      _showFailure(error, '清空日志失败');
    }
  }

  Future<void> _shareFile(LogFileInfo file) async {
    try {
      await widget.host.shareLogFile(file.name);
    } catch (error) {
      if (!mounted) return;
      _showFailure(error, '分享失败');
    }
  }

  Future<void> _saveFile(LogFileInfo file) async {
    try {
      final path = await widget.host.saveLogFile(file.name);
      if (!mounted) return;
      _showMessage('已保存到 $path');
    } catch (error) {
      if (!mounted) return;
      _showFailure(error, '保存失败');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _showFailure(Object error, String fallback) {
    final message = error is PlatformException
        ? (error.message?.isNotEmpty == true ? error.message! : fallback)
        : fallback;
    _showMessage(message);
  }

  String _errorMessage(Object error, String fallback) {
    if (error is PlatformException && error.message?.isNotEmpty == true) {
      return error.message!;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final files = _data?.files ?? const <LogFileInfo>[];
    final target = _selected ?? (files.isNotEmpty ? files.first : null);
    return RheinmetallPageScaffold(
      title: '日志查看器',
      code: 'ZIME // LOG VIEWER',
      onBack: () => Navigator.of(context).pop(),
      trailing: _buildActions(context, files, target),
      child: _buildBody(context),
    );
  }

  Widget? _buildActions(
    BuildContext context,
    List<LogFileInfo> files,
    LogFileInfo? target,
  ) {
    if (_loading || _loadError != null) return null;
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (target != null) ...[
          IconButton(
            tooltip: '分享日志',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            onPressed: () => _shareFile(target),
            icon: const Icon(Icons.share_outlined, size: 19),
          ),
          TextButton(
            onPressed: () => _saveFile(target),
            child: const Text('保存'),
          ),
        ],
        IconButton(
          tooltip: '刷新',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          onPressed: _loadFiles,
          icon: const Icon(Icons.refresh, size: 20),
        ),
        if (files.isNotEmpty)
          IconButton(
            tooltip: '清空所有日志',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            onPressed: _clearAllLogs,
            icon: Icon(Icons.delete_outline, size: 20, color: cs.error),
          ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (_loadError != null) {
      return RheinmetallLoadError(message: '加载日志失败', onRetry: _loadFiles);
    }
    final selected = _selected;
    if (selected != null) {
      if (_loadingContent) {
        return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
      }
      return _buildContent(context, selected);
    }
    final data = _data;
    if (data == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    return _buildFilesList(context, data);
  }

  Widget _buildContent(BuildContext context, LogFileInfo selected) {
    final cs = Theme.of(context).colorScheme;
    final contentError = _contentError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selected.name,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(onPressed: _backToList, child: const Text('返回列表')),
                  TextButton(
                    onPressed: () => _saveFile(selected),
                    child: const Text('保存'),
                  ),
                  IconButton(
                    tooltip: '分享',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    onPressed: () => _shareFile(selected),
                    icon: Icon(
                      Icons.share_outlined,
                      size: 19,
                      color: cs.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: '删除此日志',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    onPressed: () => _deleteFile(selected),
                    icon: Icon(Icons.delete_outline, size: 20, color: cs.error),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: RheinmetallRuleDivider(),
        ),
        Expanded(
          child: contentError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _errorMessage(contentError, '读取日志失败'),
                        style: TextStyle(color: cs.error, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _openFile(selected),
                        child: const Text('重新加载'),
                      ),
                    ],
                  ),
                )
              : _buildLines(context, _content),
        ),
      ],
    );
  }

  Widget _buildLines(BuildContext context, LogFileContent? content) {
    final cs = Theme.of(context).colorScheme;
    final lines = content?.lines ?? const <String>[];
    if (lines.every((line) => line.isEmpty)) {
      return const Center(
        child: Text('日志文件为空', style: TextStyle(fontSize: 13)),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        if (content?.truncated == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '日志较大，这里只显示最后 512 KB；完整内容请分享或保存',
              style: TextStyle(fontSize: 11.5, color: cs.primary),
            ),
          ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              line,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: _lineColor(line, cs),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFilesList(BuildContext context, LogViewerData data) {
    final cs = Theme.of(context).colorScheme;
    if (data.files.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 72, 16, 32),
        children: [
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.description_outlined,
                  size: 48,
                  color: cs.onSurfaceVariant.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 10),
                Text(
                  '暂无日志文件',
                  style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Text(
                  '应用运行正常，没有 WARNING 或 ERROR 日志',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '日志目录: ${data.directory}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '日志文件 (${data.files.length})',
          code: 'MODULE // LOG FILES',
          children: [
            for (var i = 0; i < data.files.length; i++) ...[
              if (i > 0) const RheinmetallRuleDivider(),
              _buildFileRow(context, data.files[i]),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '日志位置: ${data.directory}',
            style: TextStyle(
              fontSize: 11.5,
              color: cs.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFileRow(BuildContext context, LogFileInfo file) {
    final cs = Theme.of(context).colorScheme;
    final type = _logType(file.name);
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      title: Text(file.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 3),
          Text(
            '${_formatFileSize(file.sizeBytes)} • ${_formatTimestamp(file.modifiedAt)}',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 3),
          Text(
            type,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _logTypeColor(type, cs),
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            key: ValueKey('log-save-${file.name}'),
            onPressed: () => _saveFile(file),
            child: const Text('保存'),
          ),
          IconButton(
            key: ValueKey('log-share-${file.name}'),
            tooltip: '分享',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            onPressed: () => _shareFile(file),
            icon: Icon(Icons.share_outlined, size: 18, color: cs.primary),
          ),
          IconButton(
            key: ValueKey('log-delete-${file.name}'),
            tooltip: '删除',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            onPressed: () => _deleteFile(file),
            icon: Icon(Icons.delete_outline, size: 19, color: cs.error),
          ),
        ],
      ),
      onTap: () => _openFile(file),
    );
  }
}

String _logType(String name) {
  if (name.contains('WARNING')) return 'WARNING';
  if (name.contains('ERROR')) return 'ERROR';
  if (name.contains('FATAL')) return 'FATAL';
  if (name.startsWith('kime_')) return 'APP日志';
  if (name.contains('rime.kime')) return 'RIME日志';
  return 'LOG';
}

Color _logTypeColor(String type, ColorScheme cs) {
  switch (type) {
    case 'ERROR':
      return cs.error;
    case 'WARNING':
      return cs.secondary;
    case 'FATAL':
      return cs.error.withValues(alpha: 0.8);
    case 'APP日志':
      return cs.primary;
    case 'RIME日志':
      return cs.tertiary;
    default:
      return cs.onSurfaceVariant;
  }
}

Color _lineColor(String line, ColorScheme cs) {
  if (line.contains(' [E] ') || line.contains('ERROR')) return cs.error;
  if (line.contains(' [W] ') || line.contains('WARNING')) return cs.secondary;
  if (line.contains(' [F] ') || line.contains('FATAL')) {
    return cs.error.withValues(alpha: 0.8);
  }
  return cs.onSurfaceVariant;
}

String _formatFileSize(int size) {
  if (size < 1024) return '$size B';
  if (size < 1024 * 1024) return '${size ~/ 1024} KB';
  return '${size ~/ (1024 * 1024)} MB';
}

String _formatTimestamp(int millis) {
  final time = DateTime.fromMillisecondsSinceEpoch(millis);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
}
