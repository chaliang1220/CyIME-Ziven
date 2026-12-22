import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/settings_overview.dart';

class AndroidSettingsApp extends StatefulWidget {
  const AndroidSettingsApp({super.key, this.host});

  final SettingsHost? host;

  @override
  State<AndroidSettingsApp> createState() => _AndroidSettingsAppState();
}

class _AndroidSettingsAppState extends State<AndroidSettingsApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final SettingsHost _host;
  SettingsOverview? _overview;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _host = widget.host ?? MethodChannelSettingsHost();
    _host.setOverviewListener(_handleOverviewChanged);
    _loadOverview();
  }

  @override
  void dispose() {
    _host.setOverviewListener(null);
    super.dispose();
  }

  void _handleOverviewChanged(SettingsOverview overview) {
    if (!mounted) return;
    setState(() => _overview = overview);
  }

  Future<void> _loadOverview() async {
    try {
      final overview = await _host.getSettingsOverview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _setSttEnabled(bool enabled) async {
    final previous = _overview;
    if (previous == null) return;
    setState(() => _overview = previous.copyWith(sttEnabled: enabled));
    try {
      await _host.setSttEnabled(enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _overview = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _setTypingStatsEnabled(bool enabled) async {
    final previous = _overview;
    if (previous == null) return;
    setState(() => _overview = previous.copyWith(typingStatsEnabled: enabled));
    try {
      await _host.setTypingStatsEnabled(enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _overview = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _allowMeteredModelDownload() async {
    try {
      await _host.allowMeteredModelDownload();
    } catch (_) {
      _showMessage('无法开始下载');
    }
  }

  Future<void> _dismissReleaseNotesPrompt() async {
    final previous = _overview;
    if (previous == null) return;
    setState(() => _overview = previous.copyWith(releaseNotesPrompt: false));
    try {
      await _host.dismissReleaseNotesPrompt();
    } catch (_) {
      if (!mounted) return;
      setState(() => _overview = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _skipAppUpdate() async {
    try {
      await _host.skipAppUpdate();
    } catch (_) {
      _showMessage('操作失败，请重试');
    }
  }

  Future<void> _openUpdateNotes(AppUpdateNotice notice) async {
    final overview = _overview;
    final dialogContextRoot = _navigatorKey.currentContext;
    if (dialogContextRoot == null) return;
    final action = await showDialog<String>(
      context: dialogContextRoot,
      builder: (dialogContext) => AlertDialog(
        title: Text('ZIME ${notice.version} 可以更新'),
        content: SizedBox(
          width: 360,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 440),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    notice.notes.length > 1
                        ? '当前版本 ${overview?.appVersion ?? ''}，另有 ${notice.notes.length - 1} 个历史版本。按发布时间倒序排列。'
                        : notice.notes.isNotEmpty
                        ? '当前版本 ${overview?.appVersion ?? ''}，以下为本次更新内容'
                        : '当前版本 ${overview?.appVersion ?? ''}，最新版本 ${notice.version}',
                    style: const TextStyle(fontSize: 14),
                  ),
                  if (notice.hasAsset) ...[
                    const SizedBox(height: 8),
                    Text(
                      '安装包约 ${_formatModelMegabytes(notice.assetBytes)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          dialogContext,
                        ).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (notice.notes.isEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      '无法获取更新说明，点击前往发布页查看',
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(dialogContext).colorScheme.primary,
                      ),
                    ),
                  ],
                  for (final note in notice.notes) ...[
                    const SizedBox(height: 14),
                    Text(
                      'v${note.version}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(dialogContext).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _ReleaseNoteMarkdown(note.markdown),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('skip'),
            child: const Text('跳过此版本'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('稍后'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('update'),
            child: Text(notice.hasAsset ? '更新' : '查看发布页'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'skip') {
      await _skipAppUpdate();
    } else if (action == 'update') {
      await _startAppUpdate(notice);
    }
  }

  Future<void> _startAppUpdate(AppUpdateNotice notice) async {
    if (!notice.hasAsset) {
      try {
        await _host.openUpdatePage();
      } catch (_) {
        _showMessage('无法打开发布页');
      }
      return;
    }
    if (notice.metered) {
      final dialogContextRoot = _navigatorKey.currentContext;
      if (dialogContextRoot == null) return;
      final confirmed = await showDialog<bool>(
        context: dialogContextRoot,
        builder: (dialogContext) => AlertDialog(
          title: const Text('用移动数据下载？'),
          content: Text(
            '当前使用移动数据。${notice.version} 安装包大小约为 ${_formatModelMegabytes(notice.assetBytes)}。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('等 Wi-Fi'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('下载'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      await _host.startAppUpdate();
    } catch (_) {
      _showMessage('无法开始下载更新');
    }
  }

  Future<void> _openNativeRoute(String route) async {
    if (route == 'app_language') {
      await _pickAppLanguage();
      return;
    }
    try {
      await _host.openNativeRoute(route);
    } catch (_) {
      _showMessage('打开设置页失败');
    }
  }

  Future<void> _pickAppLanguage() async {
    final overview = _overview;
    if (overview == null) return;
    if (!overview.appLanguageSupported) {
      await _openSystemAction('locale_settings');
      return;
    }
    final dialogContextRoot = _navigatorKey.currentContext;
    if (dialogContextRoot == null) return;
    final picked = await showDialog<String>(
      context: dialogContextRoot,
      builder: (dialogContext) => AlertDialog(
        title: const Text('界面语言 · Language'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in _appLanguageOptions)
                InkWell(
                  onTap: () => Navigator.of(dialogContext).pop(option.$1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          overview.appLanguage == option.$1
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 20,
                          color: Theme.of(dialogContext).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          option.$2,
                          style: const TextStyle(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'English 已翻译设置各页；繁體中文、日本語目前只翻了原生设置页，Flutter 首页仍显示简体中文。只改界面文字，不影响输入语言和繁体输出。',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
    if (picked == null || picked == overview.appLanguage) return;
    try {
      await _host.setAppLanguage(picked);
      if (!mounted) return;
      setState(() => _overview = overview.copyWith(appLanguage: picked));
    } catch (_) {
      _showMessage('切换界面语言失败');
    }
  }

  Future<void> _openSystemAction(String action) async {
    try {
      await _host.openSystemAction(action);
    } catch (_) {
      _showMessage('无法打开系统设置');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'ZIME 设置',
      debugShowCheckedModeBanner: false,
      theme: buildRheinmetallTheme(Brightness.light),
      darkTheme: buildRheinmetallTheme(Brightness.dark),
      themeMode: overview?.themeMode ?? ThemeMode.system,
      home: overview == null
          ? _LoadingScreen(
              error: _loadError,
              onRetry: () {
                setState(() => _loadError = null);
                _loadOverview();
              },
            )
          : _SettingsHome(
              overview: overview,
              onToggleStt: _setSttEnabled,
              onToggleTypingStats: _setTypingStatsEnabled,
              onOpenRoute: _openNativeRoute,
              onSystemAction: _openSystemAction,
              onAllowMeteredModelDownload: _allowMeteredModelDownload,
              onOpenUpdateNotes: _openUpdateNotes,
              onDismissReleaseNotes: _dismissReleaseNotesPrompt,
            ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RheinmetallBackdrop(
        child: Center(
          child: error == null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '正在读取设置…',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline, color: cs.error, size: 30),
                    const SizedBox(height: 10),
                    Text('读取设置失败', style: TextStyle(color: cs.onSurface)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: onRetry, child: const Text('重试')),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SettingsHome extends StatefulWidget {
  const _SettingsHome({
    required this.overview,
    required this.onToggleStt,
    required this.onToggleTypingStats,
    required this.onOpenRoute,
    required this.onSystemAction,
    required this.onAllowMeteredModelDownload,
    required this.onOpenUpdateNotes,
    required this.onDismissReleaseNotes,
  });

  final SettingsOverview overview;
  final ValueChanged<bool> onToggleStt;
  final ValueChanged<bool> onToggleTypingStats;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onSystemAction;
  final VoidCallback onAllowMeteredModelDownload;
  final ValueChanged<AppUpdateNotice> onOpenUpdateNotes;
  final VoidCallback onDismissReleaseNotes;

  @override
  State<_SettingsHome> createState() => _SettingsHomeState();
}

class _SettingsHomeState extends State<_SettingsHome> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sections = _buildSections(widget.overview);
    final query = _query.trim().toLowerCase();
    final results = query.isEmpty
        ? const <_SettingEntry>[]
        : [
            for (final section in sections)
              for (final entry in section.entries)
                if ('${entry.title} ${entry.subtitle} ${entry.searchKey} ${section.title}'
                    .toLowerCase()
                    .contains(query))
                  entry,
          ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RheinmetallBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(
                overview: widget.overview,
                onOpenStats: () => widget.onOpenRoute('typing_stats'),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      children: [
                        _SearchField(
                          controller: _searchController,
                          onChanged: (value) => setState(() => _query = value),
                          onClear: _clearSearch,
                        ),
                        const SizedBox(height: 14),
                        if (query.isNotEmpty)
                          _SearchResults(
                            results: results,
                            overview: widget.overview,
                            onOpenRoute: widget.onOpenRoute,
                            onSystemAction: widget.onSystemAction,
                            onToggleStt: widget.onToggleStt,
                            onToggleTypingStats: widget.onToggleTypingStats,
                          )
                        else ...[
                          _HeroCard(
                            overview: widget.overview,
                            onOpenTheme: () => widget.onOpenRoute('theme'),
                            onOpenSync: () =>
                                widget.onOpenRoute('clipboard_sync'),
                            onOpenLanguages: () =>
                                widget.onOpenRoute('languages'),
                          ),
                          const SizedBox(height: 14),
                          _ConditionalNotices(
                            overview: widget.overview,
                            onOpenRoute: widget.onOpenRoute,
                            onAllowMeteredModelDownload:
                                widget.onAllowMeteredModelDownload,
                            onOpenUpdateNotes: widget.onOpenUpdateNotes,
                            onDismissReleaseNotes: widget.onDismissReleaseNotes,
                          ),
                          for (final section in sections) ...[
                            _SectionCard(
                              key: ValueKey('section-${section.title}'),
                              section: section,
                              overview: widget.overview,
                              onOpenRoute: widget.onOpenRoute,
                              onSystemAction: widget.onSystemAction,
                              onToggleStt: widget.onToggleStt,
                              onToggleTypingStats: widget.onToggleTypingStats,
                            ),
                            const SizedBox(height: 14),
                          ],
                          Text(
                            'ZIME ANDROID SETTINGS // FLUTTER',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 9,
                              letterSpacing: 1.2,
                              color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ],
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

class _TopBar extends StatelessWidget {
  const _TopBar({required this.overview, required this.onOpenStats});

  final SettingsOverview overview;
  final VoidCallback onOpenStats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '设置',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'ZIME // ANDROID SETTINGS',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onOpenStats,
            icon: Icon(
              Icons.query_stats_rounded,
              size: 18,
              color: overview.typingStatsEnabled
                  ? cs.primary
                  : cs.onSurfaceVariant,
            ),
            label: Text(
              '输入统计',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: TextStyle(fontSize: 14, color: cs.onSurface),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        hintText: '搜索设置项',
        hintStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
        prefixIcon: Icon(Icons.search, size: 20, color: cs.onSurfaceVariant),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                onPressed: onClear,
                icon: Icon(Icons.close, size: 18, color: cs.onSurfaceVariant),
                tooltip: '清除搜索',
              ),
        filled: true,
        fillColor: tokens.panelWell,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(2),
          borderSide: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.8),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(2),
          borderSide: BorderSide(color: cs.primary, width: 1.4),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.overview,
    required this.onOpenTheme,
    required this.onOpenSync,
    required this.onOpenLanguages,
  });

  final SettingsOverview overview;
  final VoidCallback onOpenTheme;
  final VoidCallback onOpenSync;
  final VoidCallback onOpenLanguages;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final active = overview.imeActive;
    return RheinmetallCard(
      title: 'ZIME',
      code: 'RHEINMETALL // ANDROID',
      trailing: const RheinmetallLogoMark(size: 42),
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: active ? tokens.success : cs.error,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (active ? tokens.success : cs.error).withValues(
                      alpha: 0.45,
                    ),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                active ? '已启用 · 当前主题：${overview.themeName}' : '尚未设为默认输入法',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _QuickPill(label: '外观主题', onTap: onOpenTheme),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickPill(label: '跨端同步', onTap: onOpenSync),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickPill(label: '语言方案', onTap: onOpenLanguages),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickPill extends StatelessWidget {
  const _QuickPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.7),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
          ),
        ),
      ),
    );
  }
}

class _ConditionalNotices extends StatelessWidget {
  const _ConditionalNotices({
    required this.overview,
    required this.onOpenRoute,
    required this.onAllowMeteredModelDownload,
    required this.onOpenUpdateNotes,
    required this.onDismissReleaseNotes,
  });

  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
  final VoidCallback onAllowMeteredModelDownload;
  final ValueChanged<AppUpdateNotice> onOpenUpdateNotes;
  final VoidCallback onDismissReleaseNotes;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[];
    final sentenceNotice = overview.sentenceModelNotice;
    if (sentenceNotice != null) {
      cards.add(
        RheinmetallCard(
          title: '模型下载',
          code: 'ALERT // MODEL',
          children: [
            _NoticeRow(
              icon: Icons.cloud_download_outlined,
              title: '整句模型还没装好',
              subtitle: sentenceNotice,
              status: overview.sentenceModelDownloading ? '下载中' : '自动重试',
              onTap: () => onOpenRoute('model_local'),
            ),
          ],
        ),
      );
    }
    if (overview.waitingModelBytes > 0) {
      cards.add(
        RheinmetallCard(
          title: '模型下载',
          code: 'ALERT // MODEL',
          children: [
            _NoticeRow(
              icon: Icons.cloud_download_outlined,
              title: '等连上 Wi-Fi 再下载模型',
              subtitle:
                  '首次默认模型共 ${_formatModelMegabytes(overview.waitingModelBytes)}，当前使用移动数据',
              status: '等 Wi-Fi',
              onTap: onAllowMeteredModelDownload,
            ),
          ],
        ),
      );
    }
    final update = overview.updateNotice;
    if (update != null) {
      cards.add(
        RheinmetallCard(
          title: '版本更新',
          code: 'ALERT // UPDATE',
          children: [
            _NoticeRow(
              icon: Icons.system_update_alt,
              title: 'ZIME ${update.version} 可以更新',
              subtitle: update.subtitle,
              status: '新版本',
              onTap: update.action == 'notes'
                  ? () => onOpenUpdateNotes(update)
                  : () => onOpenRoute('about'),
            ),
          ],
        ),
      );
    }
    if (overview.releaseNotesPrompt) {
      cards.add(
        RheinmetallCard(
          title: '更新内容',
          code: 'ALERT // RELEASE',
          children: [
            _NoticeRow(
              icon: Icons.new_releases_outlined,
              title: '已更新到 ZIME ${overview.appVersion}',
              subtitle: '查看本次更新内容',
              onTap: () => onOpenRoute('release_notes'),
              onDismiss: onDismissReleaseNotes,
            ),
          ],
        ),
      );
    }
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          cards[i],
        ],
        const SizedBox(height: 14),
      ],
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.status,
    this.onDismiss,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? status;
  final VoidCallback onTap;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final content = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tokens.panelWell,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.65),
                  width: 0.8,
                ),
              ),
              child: Icon(icon, size: 19, color: cs.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (status != null) ...[
              const SizedBox(width: 8),
              _StatusTag(label: status!),
            ],
            if (onDismiss == null) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            ],
          ],
        ),
      ),
    );
    if (onDismiss == null) return content;
    return Row(
      children: [
        Expanded(child: content),
        IconButton(
          onPressed: onDismiss,
          tooltip: '不再提示这一版',
          icon: Icon(
            Icons.close,
            size: 18,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ReleaseNoteMarkdown extends StatelessWidget {
  const _ReleaseNoteMarkdown(this.markdown);

  final String markdown;

  static final _heading = RegExp(r'^(#{1,6})\s+(.*)$');
  static final _bullet = RegExp(r'^(\s*)[-*+]\s+(.*)$');
  static final _wholeBold = RegExp(r'^\*\*([^*]+)\*\*$');
  static final _inline = RegExp(
    r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)]\(([^)\s]+)\)',
  );

  List<InlineSpan> _inlineSpans(String text, TextStyle base, Color linkColor) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in _inline.allMatches(text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: text.substring(last, match.start), style: base));
      }
      final bold = match.group(1);
      final code = match.group(2);
      final linkText = match.group(3);
      spans.add(
        switch ((bold, code, linkText)) {
          (final b?, _, _) => TextSpan(
            text: b,
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
          (_, final c?, _) => TextSpan(
            text: c,
            style: base.copyWith(fontFamily: 'monospace'),
          ),
          (_, _, final l?) => TextSpan(
            text: l,
            style: base.copyWith(
              color: linkColor,
              decoration: TextDecoration.underline,
            ),
          ),
          _ => const TextSpan(text: ''),
        },
      );
      last = match.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: base));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurface);
    final widgets = <Widget>[];
    final paragraph = StringBuffer();

    void flushParagraph() {
      if (paragraph.isEmpty) return;
      final text = paragraph.toString();
      paragraph.clear();
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: RichText(
            text: TextSpan(
              children: _inlineSpans(text, base, cs.primary),
            ),
          ),
        ),
      );
    }

    for (final raw in markdown.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        flushParagraph();
        continue;
      }
      final heading = _heading.firstMatch(line);
      if (heading != null) {
        flushParagraph();
        final level = heading.group(1)!.length.clamp(1, 3);
        final size = switch (level) {
          1 => 15.0,
          2 => 14.0,
          _ => 13.5,
        };
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 5),
            child: RichText(
              text: TextSpan(
                children: _inlineSpans(
                  heading.group(2)!.trim(),
                  base.copyWith(fontSize: size, fontWeight: FontWeight.w800),
                  cs.primary,
                ),
              ),
            ),
          ),
        );
        continue;
      }
      final bullet = _bullet.firstMatch(line);
      if (bullet != null) {
        flushParagraph();
        final indent =
            bullet.group(1)!.replaceAll('\t', '  ').length ~/ 2 * 12;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: indent.toDouble(), bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: base),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: _inlineSpans(
                        bullet.group(2)!.trim(),
                        base,
                        cs.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }
      final wholeBold = _wholeBold.firstMatch(line.trim());
      if (wholeBold != null) {
        flushParagraph();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 5),
            child: RichText(
              text: TextSpan(
                children: _inlineSpans(
                  wholeBold.group(1)!.trim(),
                  base.copyWith(fontWeight: FontWeight.w800),
                  cs.primary,
                ),
              ),
            ),
          ),
        );
        continue;
      }
      final next = line.trim();
      if (paragraph.isNotEmpty) {
        final lastChar = paragraph.toString().substring(
          paragraph.length - 1,
        );
        final latin = RegExp(r'^[A-Za-z0-9]$');
        if (latin.hasMatch(lastChar) || latin.hasMatch(next[0])) {
          paragraph.write(' ');
        }
      }
      paragraph.write(next);
    }
    flushParagraph();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }
}

String _formatModelMegabytes(int bytes) => '${(bytes + 524288) ~/ 1048576} MB';

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.section,
    required this.overview,
    required this.onOpenRoute,
    required this.onSystemAction,
    required this.onToggleStt,
    required this.onToggleTypingStats,
  });

  final _SettingsSection section;
  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onSystemAction;
  final ValueChanged<bool> onToggleStt;
  final ValueChanged<bool> onToggleTypingStats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: section.title,
      code: section.code,
      children: [
        for (var i = 0; i < section.entries.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Divider(
                height: 1,
                thickness: 0.6,
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          _EntryRow(
            entry: section.entries[i],
            overview: overview,
            onOpenRoute: onOpenRoute,
            onSystemAction: onSystemAction,
            onToggleStt: onToggleStt,
            onToggleTypingStats: onToggleTypingStats,
          ),
        ],
      ],
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.results,
    required this.overview,
    required this.onOpenRoute,
    required this.onSystemAction,
    required this.onToggleStt,
    required this.onToggleTypingStats,
  });

  final List<_SettingEntry> results;
  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onSystemAction;
  final ValueChanged<bool> onToggleStt;
  final ValueChanged<bool> onToggleTypingStats;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          children: [
            Icon(Icons.search_off, size: 32, color: cs.onSurfaceVariant),
            const SizedBox(height: 10),
            Text('没有找到匹配的设置项', style: TextStyle(color: cs.onSurfaceVariant)),
          ],
        ),
      );
    }
    return RheinmetallCard(
      title: '搜索结果',
      code: '${results.length} RESULTS',
      children: [
        for (var i = 0; i < results.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Divider(
                height: 1,
                thickness: 0.6,
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          _EntryRow(
            entry: results[i],
            overview: overview,
            onOpenRoute: onOpenRoute,
            onSystemAction: onSystemAction,
            onToggleStt: onToggleStt,
            onToggleTypingStats: onToggleTypingStats,
            showSection: true,
          ),
        ],
      ],
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.overview,
    required this.onOpenRoute,
    required this.onSystemAction,
    required this.onToggleStt,
    required this.onToggleTypingStats,
    this.showSection = false,
  });

  final _SettingEntry entry;
  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onSystemAction;
  final ValueChanged<bool> onToggleStt;
  final ValueChanged<bool> onToggleTypingStats;
  final bool showSection;

  void _handleTap() {
    final route = entry.route;
    if (route != null) {
      onOpenRoute(route);
      return;
    }
    final action = entry.systemAction;
    if (action != null) {
      onSystemAction(action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final status = entry.statusOf?.call(overview);
    final subtitle = entry.subtitleOf?.call(overview) ?? entry.subtitle;
    final sttToggle = entry.toggle == _EntryToggle.stt;
    final typingStatsToggle = entry.toggle == _EntryToggle.typingStats;

    return InkWell(
      onTap: _handleTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tokens.panelWell,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.65),
                  width: 0.8,
                ),
              ),
              child: Icon(entry.icon, size: 19, color: cs.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      if (showSection) ...[
                        const SizedBox(width: 6),
                        Text(
                          entry.sectionTitle,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9,
                            letterSpacing: 0.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (status != null) ...[
              const SizedBox(width: 8),
              _StatusTag(label: status),
            ],
            const SizedBox(width: 6),
            if (sttToggle)
              RheinmetallSwitch(
                value: overview.sttEnabled,
                onChanged: onToggleStt,
                semanticLabel: '语音转文本',
              )
            else if (typingStatsToggle)
              RheinmetallSwitch(
                value: overview.typingStatsEnabled,
                onChanged: onToggleTypingStats,
                semanticLabel: '打字统计',
              )
            else
              Icon(
                Icons.chevron_right,
                size: 20,
                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    Color color;
    if (label.contains('未') ||
        label.contains('失败') ||
        label.contains('重试') ||
        label.contains('等 Wi-Fi')) {
      color = tokens.amber;
    } else if (label.contains('已') ||
        label.contains('在线') ||
        label.contains('下载')) {
      color = tokens.success;
    } else {
      color = cs.primary;
    }
    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.7),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

enum _EntryToggle { stt, typingStats }

class _SettingEntry {
  const _SettingEntry({
    required this.icon,
    required this.title,
    required this.searchKey,
    required this.sectionTitle,
    this.subtitle = '',
    this.subtitleOf,
    this.route,
    this.systemAction,
    this.statusOf,
    this.toggle,
  });

  final IconData icon;
  final String title;
  final String searchKey;
  final String sectionTitle;
  final String subtitle;
  final String Function(SettingsOverview overview)? subtitleOf;
  final String? route;
  final String? systemAction;
  final String Function(SettingsOverview overview)? statusOf;
  final _EntryToggle? toggle;
}

class _SettingsSection {
  const _SettingsSection({
    required this.title,
    required this.code,
    required this.entries,
  });

  final String title;
  final String code;
  final List<_SettingEntry> entries;
}

List<_SettingsSection> _buildSections(SettingsOverview overview) {
  return [
    _SettingsSection(
      title: '跨端互联',
      code: 'MODULE // LINK',
      entries: [
        _SettingEntry(
          icon: Icons.sync,
          title: '跨端同步（Mac / 电脑）',
          subtitle: '扫码连接电脑，自动同步剪贴板、词库记忆与输入统计',
          subtitleOf: (o) => o.syncHost == null
              ? '扫码连接电脑，自动同步剪贴板、词库记忆与输入统计'
              : '局域网同步 · ${o.syncHost}（剪贴板 / 词库 / 统计）',
          searchKey: '剪贴板同步 跨端同步 词库同步',
          sectionTitle: '跨端互联',
          route: 'clipboard_sync',
          statusOf: (o) => o.syncBadge,
        ),
      ],
    ),
    if (!overview.imeEnabled || !overview.imeSelected)
      _SettingsSection(
        title: '配置选择',
        code: 'SETUP // REQUIRED',
        entries: [
          _SettingEntry(
            icon: Icons.app_settings_alt,
            title: '启用输入法',
            subtitle: '在系统设置中启用 ZIME',
            searchKey: '启用输入法 配置选择',
            sectionTitle: '配置选择',
            systemAction: 'input_method_settings',
            statusOf: (o) => o.imeEnabled ? '已设置' : '未设置',
          ),
          _SettingEntry(
            icon: Icons.toggle_on,
            title: '选择输入法',
            subtitle: '将 ZIME 设为当前输入法',
            searchKey: '选择输入法 配置选择',
            sectionTitle: '配置选择',
            systemAction: 'input_method_picker',
            statusOf: (o) => o.imeSelected ? '已设置' : '未设置',
          ),
        ],
      ),
    const _SettingsSection(
      title: '输入',
      code: 'MODULE // INPUT',
      entries: [
        _SettingEntry(
          icon: Icons.language,
          title: '语言与方案',
          subtitle: '语言、全拼、双拼、九键、五笔、模糊音',
          searchKey: '语言与方案 方案 模糊音 双拼 五笔',
          sectionTitle: '输入',
          route: 'languages',
        ),
        _SettingEntry(
          icon: Icons.keyboard,
          title: '键盘布局',
          subtitle: '26 键、九键、自定义布局、按键符号、分体',
          searchKey: '键盘布局 26 键 九键 自定义布局',
          sectionTitle: '输入',
          route: 'layout_display',
        ),
        _SettingEntry(
          icon: Icons.swipe,
          title: '按键与手势',
          subtitle: '角标、删除键、长按空格、移动光标',
          searchKey: '按键与手势 手势 长按空格 移动光标',
          sectionTitle: '输入',
          route: 'layout_display?page=gestures',
        ),
        _SettingEntry(
          icon: Icons.auto_awesome,
          title: '智能联想',
          subtitle: '中文联想、英文补全和下一词建议',
          searchKey: '智能联想 联想 英文补全 下一词',
          sectionTitle: '输入',
          route: 'smart_prediction',
        ),
        _SettingEntry(
          icon: Icons.gesture,
          title: '手写',
          subtitle: '停顿识别、公式标记、手写模型',
          searchKey: '手写 手写模型 停顿识别 公式',
          sectionTitle: '输入',
          route: 'handwriting_settings',
        ),
        _SettingEntry(
          icon: Icons.keyboard_alt_outlined,
          title: '物理键盘',
          subtitle: '语言切换快捷键、候选窗与工具栏',
          searchKey: '物理键盘 外接键盘 快捷键',
          sectionTitle: '输入',
          route: 'hardware_keyboard',
        ),
      ],
    ),
    _SettingsSection(
      title: '外观',
      code: 'MODULE // APPEARANCE',
      entries: [
        _SettingEntry(
          icon: Icons.palette,
          title: '主题与外观',
          subtitle: '配色、玻璃、视觉样式、按键字号与角标提示',
          searchKey: '主题与外观 主题 配色 玻璃',
          sectionTitle: '外观',
          route: 'theme',
          statusOf: _themeStatus,
        ),
        _SettingEntry(
          icon: Icons.table_chart,
          title: '候选词',
          subtitle: '字号、候选注释、每页候选数',
          searchKey: '候选词 候选 字号 候选注释',
          sectionTitle: '外观',
          route: 'layout_display?page=candidates',
        ),
        _SettingEntry(
          icon: Icons.vibration,
          title: '按键效果',
          subtitle: '按键音效和振动反馈',
          searchKey: '按键效果 音效 振动',
          sectionTitle: '外观',
          route: 'key_effect',
        ),
      ],
    ),
    _SettingsSection(
      title: '工具与互联',
      code: 'MODULE // TOOLS',
      entries: [
        const _SettingEntry(
          icon: Icons.menu_book,
          title: '词库',
          subtitle: '我的短语、导入的词库、删掉的候选、查词',
          searchKey: '词库 短语 细胞词库 查词',
          sectionTitle: '工具与互联',
          route: 'dictionary',
        ),
        _SettingEntry(
          icon: Icons.query_stats_rounded,
          title: '打字统计',
          subtitleOf: (o) => o.typingStatsEnabled
              ? '只在本机记字数、速度和码长，不记内容'
              : '已暂停统计，只在本机记录，不记内容',
          searchKey: '打字统计 输入统计 字数 速度 纠错',
          sectionTitle: '工具与互联',
          route: 'typing_stats',
          toggle: _EntryToggle.typingStats,
        ),
        const _SettingEntry(
          icon: Icons.graphic_eq,
          title: '语音转文本',
          subtitle: '语音模型、在线语音、标点、纠错',
          searchKey: '语音转文本 语音 识别 标点',
          sectionTitle: '工具与互联',
          route: 'speech_to_text',
          toggle: _EntryToggle.stt,
        ),
        const _SettingEntry(
          icon: Icons.content_paste,
          title: '剪贴板',
          subtitle: '剪贴板历史、常用语与验证码识别',
          searchKey: '剪贴板 常用语 验证码',
          sectionTitle: '工具与互联',
          route: 'clipboard_panel',
        ),
        const _SettingEntry(
          icon: Icons.storefront,
          title: '扩展',
          subtitle: '输入方案、模型和插件：下载、已安装、导入',
          searchKey: '扩展 市场 方案 模型 插件',
          sectionTitle: '工具与互联',
          route: 'market',
        ),
        const _SettingEntry(
          icon: Icons.backup,
          title: '备份与恢复',
          subtitle: '把设置导出为本地文件，或从备份文件恢复',
          searchKey: '备份与恢复 备份 恢复 导出',
          sectionTitle: '工具与互联',
          route: 'backup',
        ),
      ],
    ),
    _SettingsSection(
      title: '系统',
      code: 'MODULE // SYSTEM',
      entries: [
        _SettingEntry(
          icon: Icons.translate,
          title: '界面语言 · Language',
          subtitleOf: (overview) => overview.appLanguageSupported
              ? '设置页的显示语言'
              : '跟随系统语言，点击前往系统设置',
          searchKey: '界面语言 显示语言 语言 中文 英文 English Language',
          sectionTitle: '系统',
          route: 'app_language',
          statusOf: (overview) => _appLanguageLabel(overview.appLanguage),
        ),
        _SettingEntry(
          icon: Icons.tune,
          title: '性能与省电',
          subtitle: '档位、语音模型占用内存',
          searchKey: '性能与省电 性能 省电 内存',
          sectionTitle: '系统',
          route: 'performance',
        ),
        _SettingEntry(
          icon: Icons.info_outline,
          title: '关于 ZIME',
          subtitle: '版本信息、开发者、联系方式',
          searchKey: '关于 ZIME 版本 开发者 联系方式',
          sectionTitle: '系统',
          route: 'about',
        ),
      ],
    ),
  ];
}

const _appLanguageOptions = <(String, String)>[
  ('SYSTEM', '跟随系统'),
  ('SIMPLIFIED_CHINESE', '简体中文'),
  ('TRADITIONAL_CHINESE', '繁體中文'),
  ('ENGLISH', 'English'),
  ('JAPANESE', '日本語'),
];

String _appLanguageLabel(String code) {
  for (final option in _appLanguageOptions) {
    if (option.$1 == code) return option.$2;
  }
  return '跟随系统';
}

String _themeStatus(SettingsOverview overview) => overview.themeName;
