import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/storage_space.dart';
import 'model_local_settings_page.dart';

class StorageSpacePage extends StatefulWidget {
  const StorageSpacePage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<StorageSpacePage> createState() => _StorageSpacePageState();
}

class _StorageSpacePageState extends State<StorageSpacePage>
    with WidgetsBindingObserver {
  StorageSpaceData? _data;
  Object? _loadError;
  bool _loading = true;
  String? _clearingId;
  bool _releasing = false;
  bool _reloadOnResume = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _data != null) {
      if (_reloadOnResume) {
        _reloadOnResume = false;
        _load();
      } else {
        _refreshMemory();
      }
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getStorageSpace();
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

  Future<void> _refreshMemory() async {
    try {
      final memory = await widget.host.refreshStorageMemory();
      if (!mounted) return;
      final data = _data;
      if (data == null) return;
      setState(() {
        _data = StorageSpaceData(
          categories: data.categories,
          memory: memory ?? data.memory,
        );
      });
    } catch (_) {}
  }

  Future<void> _releaseVoice() async {
    if (_releasing) return;
    setState(() => _releasing = true);
    try {
      final result = await widget.host.releaseVoiceMemory();
      if (!mounted) return;
      final data = _data;
      setState(() {
        _releasing = false;
        if (data != null) {
          _data = StorageSpaceData(
            categories: data.categories,
            memory: result.memory ?? data.memory,
          );
        }
      });
      _showMessage(result.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _releasing = false);
      _showFailure(error, '释放失败，请重试');
    }
  }

  Future<void> _askClear(StorageCategory category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('清理${category.title}'),
        content: Text(_clearConfirmText(category.id)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('storage-clear-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('清理'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _clear(category);
  }

  Future<void> _clear(StorageCategory category) async {
    if (_clearingId != null) return;
    setState(() => _clearingId = category.id);
    try {
      final result = await widget.host.clearStorageCategory(
        category.id,
        category.title,
      );
      if (!mounted) return;
      setState(() {
        _clearingId = null;
        _data = StorageSpaceData(
          categories: result.categories,
          memory: result.memory ?? _data?.memory,
        );
      });
      _showMessage(result.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _clearingId = null);
      _showFailure(error, '${category.title} 清理失败，请重试');
    }
  }

  Future<void> _openModels() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ModelLocalSettingsPage(host: widget.host),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openPlugins() async {
    _reloadOnResume = true;
    try {
      await widget.host.openNativeTool('plugins');
    } catch (error) {
      _reloadOnResume = false;
      _showFailure(error, '无法打开插件管理');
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

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '存储空间',
      code: 'ZIME // STORAGE',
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
      return RheinmetallLoadError(message: '加载存储空间失败', onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _buildMemoryCard(context, data.memory),
        const SizedBox(height: 14),
        _buildStorageCard(context, data),
      ],
    );
  }

  Widget _buildMemoryCard(BuildContext context, StorageMemorySnapshot? memory) {
    final cs = Theme.of(context).colorScheme;
    final children = <Widget>[];
    if (memory == null) {
      children.add(
        Text(
          '正在读取…',
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      );
    } else {
      children.add(
        Text(
          _formatBytes(memory.totalPss),
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: cs.primary,
          ),
        ),
      );
      if (memory.availBytes != null && memory.totalBytes != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '本机可用 ${_formatBytes(memory.availBytes!)} / 共 ${_formatBytes(memory.totalBytes!)}'
              '${memory.lowMemory ? '，内存不足' : ''}',
              style: TextStyle(
                fontSize: 12,
                color: memory.lowMemory ? cs.error : cs.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
      for (final process in memory.processes) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    process.title,
                    style: TextStyle(fontSize: 14, color: cs.onSurface),
                  ),
                ),
                Text(
                  process.pssBytes > 0 ? _formatBytes(process.pssBytes) : '—',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                  ),
                ),
                if (process.isVoice)
                  TextButton(
                    onPressed: _releasing ? null : _releaseVoice,
                    child: _releasing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('释放'),
                  ),
              ],
            ),
          ),
        );
      }
      if (memory.voice == null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '语音模型没在内存里',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
        );
      }
    }
    children.add(const RheinmetallRuleDivider());
    children.add(
      RheinmetallSettingRow(
        contentPadding: const EdgeInsets.symmetric(vertical: 6),
        title: const Text('性能与省电'),
        subtitle: const Text('语音模型空闲多久从内存卸掉'),
        trailing: Icon(
          Icons.chevron_right,
          size: 18,
          color: cs.onSurfaceVariant,
        ),
      ),
    );
    return RheinmetallCard(
      title: '运行内存',
      code: 'MODULE // MEMORY',
      children: children,
    );
  }

  Widget _buildStorageCard(BuildContext context, StorageSpaceData data) {
    final cs = Theme.of(context).colorScheme;
    final total = data.categories.fold<int>(
      0,
      (sum, category) => sum + category.sizeBytes,
    );
    final apkBytes = data.memory?.apkBytes;
    final children = <Widget>[
      Text(
        _formatBytes(total),
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: cs.primary,
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          '不含应用本身${apkBytes != null ? ' · 应用本身另占 ${_formatBytes(apkBytes)}' : ''}',
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ),
      if (total > 0)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _StorageBreakdown(categories: data.categories, total: total),
        ),
    ];
    for (final category in data.categories) {
      children.add(const RheinmetallRuleDivider());
      final showClear =
          category.clearable &&
          (category.sizeBytes > 0 || _clearingId == category.id);
      children.add(
        RheinmetallSettingRow(
          contentPadding: const EdgeInsets.symmetric(vertical: 6),
          secondary: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _categoryIcon(category.id),
              size: 21,
              color: cs.primary,
            ),
          ),
          title: Text(category.title),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(category.description),
              const SizedBox(height: 3),
              Text(
                _formatBytes(category.sizeBytes),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showClear)
                TextButton(
                  key: ValueKey('storage-clear-${category.id}'),
                  onPressed: _clearingId == null
                      ? () => _askClear(category)
                      : null,
                  child: _clearingId == category.id
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('清理'),
                ),
              if (category.navigable)
                Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
            ],
          ),
          onTap: switch (category.id) {
            'models' => _openModels,
            'plugins' => _openPlugins,
            _ => null,
          },
        ),
      );
    }
    return RheinmetallCard(
      title: '本地存储',
      code: 'MODULE // STORAGE',
      children: children,
    );
  }
}

class _StorageBreakdown extends StatelessWidget {
  const _StorageBreakdown({required this.categories, required this.total});

  final List<StorageCategory> categories;
  final int total;

  @override
  Widget build(BuildContext context) {
    final nonZero = categories.where((item) => item.sizeBytes > 0).toList()
      ..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    if (nonZero.isEmpty || total <= 0) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final top = nonZero.take(4).toList();
    final rest = total - top.fold<int>(0, (sum, item) => sum + item.sizeBytes);
    final palette = [
      cs.primary,
      cs.tertiary,
      cs.secondary,
      cs.primary.withValues(alpha: 0.52),
      cs.outlineVariant,
    ];
    final segments = <Widget>[];
    for (var i = 0; i < top.length; i++) {
      segments.add(
        Expanded(
          flex: ((top[i].sizeBytes / total) * 1000)
              .round()
              .clamp(20, 1000)
              .toInt(),
          child: Container(
            height: 8,
            margin: EdgeInsets.only(
              right: i == top.length - 1 && rest <= 0 ? 0 : 1.5,
            ),
            color: palette[i % palette.length],
          ),
        ),
      );
    }
    if (rest > 0) {
      segments.add(
        Expanded(
          flex: ((rest / total) * 1000).round().clamp(20, 1000).toInt(),
          child: Container(height: 8, color: palette.last),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Row(children: segments),
    );
  }
}

IconData _categoryIcon(String id) {
  switch (id) {
    case 'models':
      return Icons.memory;
    case 'speech_tuning':
      return Icons.graphic_eq;
    case 'personal_handwriting':
    case 'handwriting_samples':
      return Icons.draw;
    case 'dev_exports':
      return Icons.folder;
    case 'schema_cache':
      return Icons.cloud_download;
    case 'schemas':
      return Icons.description;
    case 'market_packages':
      return Icons.archive;
    case 'plugins':
      return Icons.extension;
    case 'clipboard':
      return Icons.widgets;
    case 'logs':
      return Icons.schedule;
    case 'cache':
      return Icons.folder;
    default:
      return Icons.data_object;
  }
}

String _clearConfirmText(String id) {
  switch (id) {
    case 'models':
      return '删除已下载的整句、手写和语音模型？重新下载前对应离线功能不可用。';
    case 'speech_tuning':
      return '删除本机保存的全部语音调优录音片段？不影响语音识别功能。';
    case 'personal_handwriting':
      return '删除导入本机的个人手写与公式模型？删除后将回退到内置或已下载模型。';
    case 'handwriting_samples':
      return '删除本机录制的手写训练样本与外置题库？已导出的样本不受影响，日常手写识别不受影响。';
    case 'dev_exports':
      return '清理外部目录中的导出快照与临时数据？不影响当前生效的词库和设置。';
    case 'schema_cache':
      return '清除输入方案编译缓存？不影响词库和自定义配置，下次启动自动重建。';
    case 'market_packages':
      return '删除方案市场缓存的安装包？已安装的方案不受影响。';
    case 'clipboard':
      return '清空剪贴板历史？已固定和已分组的内容会保留，其余删除后无法恢复。';
    case 'logs':
      return '删除历史运行日志与问题反馈录制的日志？当日活跃日志文件会保留。';
    case 'cache':
      return '清除图片与临时文件缓存？';
    default:
      return '确定清理该项数据吗？';
  }
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  if (unit == 0) return '$bytes B';
  final fraction = value < 10
      ? value.toStringAsFixed(1)
      : value.toStringAsFixed(0);
  return '$fraction ${units[unit]}';
}
