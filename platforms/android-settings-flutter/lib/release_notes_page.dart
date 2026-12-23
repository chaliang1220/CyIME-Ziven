import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/settings_overview.dart';
import 'widgets/release_note_markdown.dart';

class ReleaseNotesPage extends StatefulWidget {
  const ReleaseNotesPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<ReleaseNotesPage> createState() => _ReleaseNotesPageState();
}

class _ReleaseNotesPageState extends State<ReleaseNotesPage> {
  ReleaseNotesData? _data;
  Object? _loadError;
  bool _loading = true;
  Set<String> _expandedAtOpen = {};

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
      final data = await widget.host.getReleaseNotes();
      final expanded = expandedReleaseVersions(
        data.notes.map((note) => note.version).toList(),
        data.currentVersion,
        data.seenVersion,
      );
      try {
        await widget.host.markReleaseNotesSeen();
      } catch (_) {
        // Marking seen is best-effort; the page still renders the bundled notes.
      }
      if (!mounted) return;
      setState(() {
        _data = data;
        _expandedAtOpen = expanded;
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

  Future<void> _setPromptEnabled(bool enabled) async {
    final previous = _data;
    if (previous == null) return;
    setState(() => _data = previous.copyWith(promptEnabled: enabled));
    try {
      await widget.host.setReleaseNotesPromptEnabled(enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _openReleasePage() async {
    try {
      await widget.host.openReleasePage();
    } catch (_) {
      _showMessage('无法打开链接');
    }
  }

  Future<void> _openExternal(String url) async {
    try {
      await widget.host.openExternalUrl(url);
    } catch (_) {
      _showMessage('无法打开链接');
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
    final cs = Theme.of(context).colorScheme;
    return RheinmetallPageScaffold(
      title: '更新内容',
      code: 'ZIME // RELEASE NOTES',
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context, cs),
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme cs) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null) {
      return RheinmetallLoadError(message: '加载更新内容失败', onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (data.supported) ...[
          RheinmetallCard(
            title: '提示设置',
            code: 'MODULE // NOTIFY',
            children: [
              RheinmetallSwitchTile(
                key: const ValueKey('release-prompt-toggle'),
                secondary: Icon(
                  Icons.new_releases_outlined,
                  size: 19,
                  color: cs.onSurfaceVariant,
                ),
                title: const Text('更新后提示更新内容'),
                subtitle: const Text('更新后在设置首页提示一次'),
                semanticLabel: '更新后提示更新内容',
                value: data.promptEnabled,
                onChanged: _setPromptEnabled,
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (!data.notes.any((note) => note.version == data.currentVersion)) ...[
          RheinmetallCard(
            title: 'ZIME ${data.currentVersion}',
            code: 'VERSION // CURRENT',
            children: [
              _LinkRow(
                title: '这一版的说明没有带在安装包里',
                subtitle: '前往发布页查看',
                onTap: _openReleasePage,
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        for (final note in data.notes) ...[
          _ReleaseNoteCard(
            note: note,
            current: data.currentVersion,
            initiallyExpanded: _expandedAtOpen.contains(note.version),
            onOpenLink: _openExternal,
          ),
          const SizedBox(height: 14),
        ],
        RheinmetallCard(
          title: '更早的版本',
          code: 'MODULE // ARCHIVE',
          children: [
            _LinkRow(
              title: '发布页',
              subtitle: '全部版本的说明和安装包',
              onTap: _openReleasePage,
            ),
          ],
        ),
      ],
    );
  }
}

class _ReleaseNoteCard extends StatefulWidget {
  const _ReleaseNoteCard({
    required this.note,
    required this.current,
    required this.initiallyExpanded,
    required this.onOpenLink,
  });

  final ReleaseNoteEntry note;
  final String current;
  final bool initiallyExpanded;
  final ValueChanged<String> onOpenLink;

  @override
  State<_ReleaseNoteCard> createState() => _ReleaseNoteCardState();
}

class _ReleaseNoteCardState extends State<_ReleaseNoteCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  void didUpdateWidget(covariant _ReleaseNoteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.version != widget.note.version) {
      _expanded = widget.initiallyExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final note = widget.note;
    final isCurrent = note.version == widget.current;
    final newer = isNewerVersion(note.version, widget.current);
    final code = isCurrent
        ? 'VERSION // CURRENT'
        : (newer ? 'VERSION // NEWER' : 'VERSION // RELEASE');
    final summary = releaseNoteSummary(note.markdown);
    return RheinmetallCard(
      key: ValueKey('release-note:${note.version}'),
      title: 'ZIME ${note.version}',
      code: code,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(2),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isCurrent || newer)
                        Text(
                          isCurrent ? '当前版本' : '比当前版本新',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                      if (!_expanded && summary.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  color: cs.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ReleaseNoteMarkdown(
              note.markdown,
              onOpenLink: widget.onOpenLink,
            ),
          ),
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.open_in_new, size: 18, color: cs.onSurfaceVariant),
      onTap: onTap,
    );
  }
}
