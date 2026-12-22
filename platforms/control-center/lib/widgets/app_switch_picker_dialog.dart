import 'package:material_ui/material_ui.dart';

import '../core/app_auto_switch.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

typedef AppSwitchAppsLoader =
    Future<List<AppSwitchApp>> Function(bool forceRefresh);

class AppSwitchPickerDialog extends StatefulWidget {
  final AppSwitchAppsLoader loadApps;

  const AppSwitchPickerDialog({super.key, required this.loadApps});

  @override
  State<AppSwitchPickerDialog> createState() => _AppSwitchPickerDialogState();
}

class _AppSwitchPickerDialogState extends State<AppSwitchPickerDialog> {
  final _searchCtrl = TextEditingController();
  final _manualCtrl = TextEditingController();
  List<AppSwitchApp> _apps = const [];
  bool _loading = true;
  String _loadError = '';
  String _mode = 'chinese';
  String _query = '';
  String _manualError = '';

  @override
  void initState() {
    super.initState();
    _loadApps(false);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadApps(bool forceRefresh) async {
    setState(() {
      _loading = true;
      _loadError = '';
    });
    try {
      final apps = await widget.loadApps(forceRefresh);
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final text = e.toString();
      setState(() {
        _apps = const [];
        _loading = false;
        _loadError = text.startsWith('Exception: ')
            ? text.substring('Exception: '.length)
            : text;
      });
    }
  }

  void _pickApp(AppSwitchApp app) {
    Navigator.of(
      context,
    ).pop(AppSwitchRule(bundleId: app.bundleId, name: app.name, mode: _mode));
  }

  void _submitManual() {
    final id = _manualCtrl.text.trim();
    if (!isValidAppSwitchBundleId(id)) {
      setState(() => _manualError = '请输入不含空格的 Bundle ID');
      return;
    }
    final known = _apps.where((app) => app.bundleId == id);
    final name = known.isNotEmpty ? known.first.name : id;
    Navigator.of(
      context,
    ).pop(AppSwitchRule(bundleId: id, name: name, mode: _mode));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final screen = MediaQuery.sizeOf(context);
    final width = (screen.width - 48).clamp(360.0, 560.0);
    final height = (screen.height * 0.82).clamp(380.0, 640.0);
    final filtered = filterAppSwitchApps(_apps, _query);

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: tokens.panelTop,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: cs.outlineVariant, width: 0.9),
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, cs, tokens),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '切到该应用时使用',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurface,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '点击应用即添加为「${_mode == 'english' ? '英文' : '中文'}」模式',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _buildModeSelector(cs),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const ValueKey('appswitch-search'),
                      controller: _searchCtrl,
                      onChanged: (value) => setState(() => _query = value),
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: '搜索应用名称或 Bundle ID',
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(left: 10, right: 6),
                          child: Icon(Icons.search_rounded, size: 17),
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: '清空搜索',
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 15,
                                ),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _buildListArea(cs, tokens, filtered),
                    ),
                    const SizedBox(height: 8),
                    _buildManualEntry(cs),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ColorScheme cs,
    RheinmetallTokens tokens,
  ) {
    return Container(
      height: 36,
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: tokens.chassis,
        border: Border(
          bottom: BorderSide(color: tokens.chassisBorder, width: 0.8),
        ),
      ),
      child: Row(
        children: [
          Container(width: 3, height: 12, color: tokens.amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'APP SWITCH // 添加应用规则',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: tokens.chassisInk,
              ),
            ),
          ),
          IconButton(
            tooltip: '关闭',
            onPressed: () => Navigator.of(context).pop(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: tokens.chassisInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector(ColorScheme cs) {
    Widget segment(String mode, String label) {
      final selected = _mode == mode;
      return Expanded(
        child: Material(
          color: selected ? cs.primary : Colors.transparent,
          child: InkWell(
            key: ValueKey('appswitch-mode-$mode'),
            onTap: () => setState(() => _mode = mode),
            child: SizedBox(
              height: 30,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: 156,
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant, width: 0.9),
        borderRadius: BorderRadius.circular(2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          segment('chinese', '中文'),
          Container(width: 0.7, height: 30, color: cs.outlineVariant),
          segment('english', '英文'),
        ],
      ),
    );
  }

  Widget _buildListArea(
    ColorScheme cs,
    RheinmetallTokens tokens,
    List<AppSwitchApp> filtered,
  ) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '正在读取本机应用列表…',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    if (_loadError.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.link_off_rounded,
                size: 26,
                color: cs.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                '无法读取本机应用列表',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _loadError,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _loadApps(true),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('重试', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    }
    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            _apps.isEmpty
                ? '未发现可配置的应用，可在下方手动输入 Bundle ID'
                : '没有匹配的应用，可调整搜索词或在下方手动输入 Bundle ID',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.8),
          width: 0.8,
        ),
      ),
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: filtered.length,
        separatorBuilder: (_, _) => Divider(
          height: 1,
          thickness: 0.5,
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
        itemBuilder: (context, index) {
          final app = filtered[index];
          final initial = app.name.isEmpty
              ? '?'
              : String.fromCharCode(app.name.runes.first).toUpperCase();
          return Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('appswitch-app-${app.bundleId}'),
              onTap: () => _pickApp(app),
              hoverColor: cs.primary.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(
                          color: cs.outlineVariant.withValues(alpha: 0.9),
                          width: 0.7,
                        ),
                      ),
                      child: Text(
                        initial,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            app.bundleId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (app.running) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          '运行中',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.success,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildManualEntry(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('appswitch-manual-bundle'),
                controller: _manualCtrl,
                onSubmitted: (_) => _submitManual(),
                onChanged: (_) {
                  if (_manualError.isNotEmpty) {
                    setState(() => _manualError = '');
                  }
                },
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: '手动输入 Bundle ID，如 com.apple.Terminal',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(left: 10, right: 6),
                    child: Icon(Icons.keyboard_alt_outlined, size: 16),
                  ),
                  prefixIconConstraints: BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              key: const ValueKey('appswitch-manual-add'),
              onPressed: _submitManual,
              child: const Text('添加', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        if (_manualError.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              _manualError,
              style: TextStyle(fontSize: 11, color: cs.error),
            ),
          ),
      ],
    );
  }
}
