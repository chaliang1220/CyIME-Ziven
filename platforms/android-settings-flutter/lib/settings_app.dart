import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'about_settings_page.dart';
import 'clipboard_groups_page.dart';
import 'clipboard_sync_settings_page.dart';
import 'dictionary_settings_page.dart';
import 'language_settings_page.dart';
import 'layout_settings_page.dart';
import 'release_notes_page.dart';
import 'speech_settings_page.dart';
import 'theme_settings_page.dart';
import 'typing_stats_page.dart';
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
  String? _rootRoute;

  @override
  void initState() {
    super.initState();
    _host = widget.host ?? MethodChannelSettingsHost();
    _host.setOverviewListener(_handleOverviewChanged);
    _loadOverview(initial: true);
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

  Future<void> _loadOverview({bool initial = false}) async {
    try {
      final routeFuture = initial
          ? _host.getInitialRoute().catchError((_) => null)
          : Future<String?>.value(null);
      final overview = await _host.getSettingsOverview();
      final route = await routeFuture;
      if (!mounted) return;
      final rootRoute = initial && route == 'clipboard_groups' ? route : null;
      setState(() {
        _overview = overview;
        _loadError = null;
        if (initial) _rootRoute = rootRoute;
      });
      if (initial && route != null && route.isNotEmpty && rootRoute == null) {
        await _handleOpenRoute(route);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _closeRootRoute() async {
    try {
      await _host.closeSettings();
    } catch (_) {
      if (!mounted) return;
      setState(() => _rootRoute = null);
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

  Future<void> _handleOpenRoute(String route) async {
    if (route == 'about') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => AboutSettingsPage(host: _host)),
      );
      await _loadOverview();
      return;
    }
    if (route == 'theme') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => ThemeSettingsPage(host: _host)),
      );
      await _loadOverview();
      return;
    }
    if (route == 'clipboard_sync') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ClipboardSyncSettingsPage(host: _host),
        ),
      );
      await _loadOverview();
      return;
    }
    if (route == 'clipboard_groups') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ClipboardGroupsPage(
            host: _host,
            onBack: () => Navigator.of(navigator.context).pop(),
          ),
        ),
      );
      return;
    }
    if (route == 'layout_display') {
      final overview = _overview;
      final navigator = _navigatorKey.currentState;
      if (overview == null || navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              LayoutSettingsPage(host: _host, initial: overview.keyboardLayout),
        ),
      );
      await _loadOverview();
      return;
    }
    if (route == 'typing_stats') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => TypingStatsPage(host: _host)),
      );
      await _loadOverview();
      return;
    }
    if (route == 'languages') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => LanguageSettingsPage(host: _host),
        ),
      );
      await _loadOverview();
      return;
    }
    if (route == 'speech_to_text') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => SpeechSettingsPage(host: _host),
        ),
      );
      await _loadOverview();
      return;
    }
    if (route == 'dictionary') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => DictionarySettingsPage(host: _host),
        ),
      );
      await _loadOverview();
      return;
    }
    if (route == 'release_notes') {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => ReleaseNotesPage(host: _host)),
      );
      await _loadOverview();
      return;
    }
    await _openNativeRoute(route);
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
      _showMessage('操作失败，请重试');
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
                        Text(option.$2, style: const TextStyle(fontSize: 15)),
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
          : _rootRoute == 'clipboard_groups'
          ? ClipboardGroupsPage(host: _host, onBack: _closeRootRoute)
          : _SettingsHome(
              overview: overview,
              onToggleStt: _setSttEnabled,
              onToggleTypingStats: _setTypingStatsEnabled,
              onOpenRoute: _handleOpenRoute,
              onDismissReleaseNotes: _dismissReleaseNotesPrompt,
              onSystemAction: _openSystemAction,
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
    required this.onDismissReleaseNotes,
    required this.onSystemAction,
  });

  final SettingsOverview overview;
  final ValueChanged<bool> onToggleStt;
  final ValueChanged<bool> onToggleTypingStats;
  final ValueChanged<String> onOpenRoute;
  final VoidCallback onDismissReleaseNotes;
  final ValueChanged<String> onSystemAction;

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

    final cs = Theme.of(context).colorScheme;
    return RheinmetallPageScaffold(
      title: '设置',
      code: 'ZIME // ANDROID SETTINGS',
      trailing: TextButton.icon(
        onPressed: () => widget.onOpenRoute('typing_stats'),
        icon: Icon(
          Icons.query_stats_rounded,
          size: 18,
          color: widget.overview.typingStatsEnabled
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
              onToggleStt: widget.onToggleStt,
              onToggleTypingStats: widget.onToggleTypingStats,
            )
          else ...[
            _HeroCard(overview: widget.overview),
            const SizedBox(height: 14),
            if (widget.overview.releaseNotesPrompt) ...[
              _ReleaseNotesPromptCard(
                appVersion: widget.overview.appVersion,
                onOpen: () => widget.onOpenRoute('release_notes'),
                onDismiss: widget.onDismissReleaseNotes,
              ),
              const SizedBox(height: 14),
            ],
            if (!widget.overview.imeActive) ...[
              _EnablePromptCard(onSystemAction: widget.onSystemAction),
              const SizedBox(height: 14),
            ],
            for (final section in sections) ...[
              _SectionCard(
                key: ValueKey('section-${section.title}'),
                section: section,
                overview: widget.overview,
                onOpenRoute: widget.onOpenRoute,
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
  const _HeroCard({required this.overview});

  final SettingsOverview overview;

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
      ],
    );
  }
}

class _ReleaseNotesPromptCard extends StatelessWidget {
  const _ReleaseNotesPromptCard({
    required this.appVersion,
    required this.onOpen,
    required this.onDismiss,
  });

  final String appVersion;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: '更新内容',
      code: 'ALERT // RELEASE NOTES',
      children: [
        Row(
          children: [
            Expanded(
              child: RheinmetallSettingRow(
                key: const ValueKey('release-notes-notice'),
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                secondary: Icon(
                  Icons.new_releases_outlined,
                  size: 19,
                  color: cs.primary,
                ),
                title: Text('已更新到 ZIME $appVersion'),
                subtitle: const Text('查看本次更新内容'),
                trailing: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                onTap: onOpen,
              ),
            ),
            IconButton(
              key: const ValueKey('release-notes-dismiss'),
              tooltip: '不再提示这一版',
              onPressed: onDismiss,
              icon: Icon(Icons.close, size: 18, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ],
    );
  }
}

class _EnablePromptCard extends StatelessWidget {
  const _EnablePromptCard({required this.onSystemAction});

  final ValueChanged<String> onSystemAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget row(String title, String action) {
      return InkWell(
        onTap: () => onSystemAction(action),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(
            children: [
              Icon(Icons.app_settings_alt, size: 18, color: cs.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      );
    }

    return RheinmetallCard(
      title: '启用输入法',
      code: 'SETUP // QUICK',
      children: [
        row('启用 ZIME 输入法', 'input_method_settings'),
        Divider(
          height: 1,
          thickness: 0.6,
          color: cs.outlineVariant.withValues(alpha: 0.45),
        ),
        row('选择 ZIME 为当前输入法', 'input_method_picker'),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.section,
    required this.overview,
    required this.onOpenRoute,
    required this.onToggleStt,
    required this.onToggleTypingStats,
  });

  final _SettingsSection section;
  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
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
    required this.onToggleStt,
    required this.onToggleTypingStats,
  });

  final List<_SettingEntry> results;
  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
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
    required this.onToggleStt,
    required this.onToggleTypingStats,
    this.showSection = false,
  });

  final _SettingEntry entry;
  final SettingsOverview overview;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<bool> onToggleStt;
  final ValueChanged<bool> onToggleTypingStats;
  final bool showSection;

  void _handleTap() {
    final route = entry.route;
    if (route != null) {
      onOpenRoute(route);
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
              RheinmetallStatusTag(label: status),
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
  final String? Function(SettingsOverview overview)? statusOf;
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
      title: 'ZIME',
      code: 'MODULE // CORE',
      entries: [
        _SettingEntry(
          icon: Icons.sync,
          title: '跨端同步与快传',
          subtitle: '局域网扫码、WebDAV 加密同步、节点角色与 LocalSend',
          subtitleOf: (o) => o.syncHost == null
              ? '局域网扫码、WebDAV 加密同步、节点角色与 LocalSend'
              : '局域网同步 · ${o.syncHost}',
          searchKey: '跨端 同步 快传 局域网 扫码 WebDAV 节点角色 LocalSend 剪贴板',
          sectionTitle: 'ZIME',
          route: 'clipboard_sync',
          statusOf: (o) => o.syncBadge,
        ),
        const _SettingEntry(
          icon: Icons.language,
          title: '输入与方案',
          subtitle: '全拼、九键、双拼、模糊音、中英空格与括号配对',
          searchKey: '输入 方案 语言 全拼 九键 双拼 模糊音 中英空格 括号 联想 纠错',
          sectionTitle: 'ZIME',
          route: 'languages',
        ),
        const _SettingEntry(
          icon: Icons.keyboard,
          title: '键盘与手感',
          subtitle: '键盘高度、拼音显示、按键反馈与手势',
          searchKey: '键盘 手感 布局 高度 震动 音效 气泡 候选字号 数字行 手势 滑行 拼音 拼音显示 编码显示 输入框 候选栏 拼音位置 小标签 方块 整行 声调 键帽 字母 大小写 大写 小写',
          sectionTitle: 'ZIME',
          route: 'layout_display',
        ),
        _SettingEntry(
          icon: Icons.palette,
          title: '主题与外观',
          subtitle: '莱茵金属双模与精选主题',
          searchKey: '主题 外观 深浅 浅色 深色 莱茵金属 iOS 渐变 黑白 柔和蓝',
          sectionTitle: 'ZIME',
          route: 'theme',
          statusOf: _themeStatus,
        ),
        const _SettingEntry(
          icon: Icons.graphic_eq,
          title: '语音与 AI 润色',
          subtitle: '在线语音大模型、本地兜底与 AI 润色风格',
          searchKey: '语音 AI 润色 识别 转文字 大模型 本地',
          sectionTitle: 'ZIME',
          route: 'speech_to_text',
          toggle: _EntryToggle.stt,
        ),
        const _SettingEntry(
          icon: Icons.menu_book,
          title: '词库与短语',
          subtitle: '细胞词库、自定义短语与个人词频记忆',
          searchKey: '词库 短语 细胞词库 自定义短语 词频 记忆',
          sectionTitle: 'ZIME',
          route: 'dictionary',
        ),
        _SettingEntry(
          icon: Icons.query_stats_rounded,
          title: '输入统计与热力图',
          subtitle: '多端合并统计与按键热力图',
          searchKey: '输入统计 打字统计 热力图 键盘 字数 速度',
          sectionTitle: 'ZIME',
          route: 'typing_stats',
          statusOf: (o) => o.typingStatsEnabled ? null : '已暂停',
          toggle: _EntryToggle.typingStats,
        ),
        const _SettingEntry(
          icon: Icons.info_outline,
          title: '关于 ZIME',
          subtitle: '版本、存储空间、日志查看器、隐私与开源许可',
          searchKey: '关于 版本 更新 存储空间 日志 隐私 开源许可',
          sectionTitle: 'ZIME',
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

String _themeStatus(SettingsOverview overview) => overview.themeName;
