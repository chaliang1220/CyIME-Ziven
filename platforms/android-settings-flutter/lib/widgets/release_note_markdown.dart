import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

List<int> _parseVersion(String text) {
  final match = RegExp(r'^v?(\d+(?:\.\d+)*)').firstMatch(text.trim());
  if (match == null) return const [];
  return match
      .group(1)!
      .split('.')
      .map((part) => int.tryParse(part) ?? 0)
      .toList();
}

int compareVersions(String a, String b) {
  final left = _parseVersion(a);
  final right = _parseVersion(b);
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

bool isNewerVersion(String version, String current) =>
    _parseVersion(version).isNotEmpty && compareVersions(version, current) > 0;

Set<String> expandedReleaseVersions(
  List<String> versions,
  String current,
  String? seen,
) {
  final upToCurrent = versions
      .where((version) => compareVersions(version, current) <= 0)
      .toList();
  final newer = seen == null
      ? const <String>[]
      : upToCurrent.where((version) => isNewerVersion(version, seen)).toList();
  if (newer.isNotEmpty) return newer.toSet();
  return upToCurrent
      .where((version) => compareVersions(version, current) == 0)
      .toSet();
}

sealed class _Block {
  const _Block();
}

class _HeadingBlock extends _Block {
  const _HeadingBlock(this.text, this.level);
  final String text;
  final int level;
}

class _BulletBlock extends _Block {
  const _BulletBlock(this.text, this.depth);
  final String text;
  final int depth;
}

class _ParagraphBlock extends _Block {
  const _ParagraphBlock(this.text);
  final String text;
}

final _headingPattern = RegExp(r'^(#{1,6})\s+(.*)$');
final _bulletPattern = RegExp(r'^(\s*)[-*+]\s+(.*)$');
final _wholeBoldPattern = RegExp(r'^\*\*([^*]+)\*\*$');

List<_Block> _parseBlocks(String markdown) {
  final blocks = <_Block>[];
  final paragraph = StringBuffer();

  void flush() {
    if (paragraph.isNotEmpty) {
      blocks.add(_ParagraphBlock(paragraph.toString()));
      paragraph.clear();
    }
  }

  bool isLatinChar(int codeUnit) =>
      codeUnit < 0x80 &&
      ((codeUnit >= 0x30 && codeUnit <= 0x39) ||
          (codeUnit >= 0x41 && codeUnit <= 0x5a) ||
          (codeUnit >= 0x61 && codeUnit <= 0x7a));

  for (final raw in markdown.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      flush();
      continue;
    }
    final heading = _headingPattern.firstMatch(line);
    if (heading != null) {
      flush();
      final level = heading.group(1)!.length.clamp(1, 3);
      blocks.add(_HeadingBlock(heading.group(2)!.trim(), level));
      continue;
    }
    final bullet = _bulletPattern.firstMatch(line);
    if (bullet != null) {
      flush();
      final depth = bullet.group(1)!.replaceAll('\t', '  ').length ~/ 2;
      blocks.add(_BulletBlock(bullet.group(2)!.trim(), depth));
      continue;
    }
    final wholeBold = _wholeBoldPattern.firstMatch(line.trim());
    if (wholeBold != null) {
      flush();
      blocks.add(_HeadingBlock(wholeBold.group(1)!.trim(), 3));
      continue;
    }
    final next = line.trim();
    if (paragraph.isNotEmpty) {
      final text = paragraph.toString();
      final lastCode = text.codeUnitAt(text.length - 1);
      final firstCode = next.codeUnitAt(0);
      if (isLatinChar(lastCode) || isLatinChar(firstCode)) {
        paragraph.write(' ');
      }
    }
    paragraph.write(next);
  }
  flush();
  return blocks;
}

List<_Block> _withoutTitle(List<_Block> blocks) {
  if (blocks.isNotEmpty &&
      blocks.first is _HeadingBlock &&
      (blocks.first as _HeadingBlock).level == 1) {
    return blocks.sublist(1);
  }
  return blocks;
}

final _inlinePattern = RegExp(
  r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)]\(([^)\s]+)\)',
);

String _plainInline(String text) {
  return text.replaceAllMapped(_inlinePattern, (match) {
    return match.group(1) ?? match.group(2) ?? match.group(3) ?? '';
  });
}

String releaseNoteSummary(String markdown, {int maxChars = 60}) {
  final blocks = _withoutTitle(_parseBlocks(markdown));
  String? text;
  for (final block in blocks) {
    if (block is _HeadingBlock) continue;
    if (block is _BulletBlock) {
      text = block.text;
    } else if (block is _ParagraphBlock) {
      text = block.text;
    }
    break;
  }
  if (text == null) return '';
  final plain = _plainInline(text);
  if (plain.length <= maxChars) return plain;
  return '${plain.substring(0, maxChars).trimRight()}…';
}

class ReleaseNoteMarkdown extends StatefulWidget {
  const ReleaseNoteMarkdown(this.markdown, {super.key, this.onOpenLink});

  final String markdown;
  final ValueChanged<String>? onOpenLink;

  @override
  State<ReleaseNoteMarkdown> createState() => _ReleaseNoteMarkdownState();
}

class _ReleaseNoteMarkdownState extends State<ReleaseNoteMarkdown> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer? _linkRecognizer(String url) {
    final callback = widget.onOpenLink;
    if (callback == null) return null;
    final recognizer = TapGestureRecognizer()..onTap = () => callback(url);
    _recognizers.add(recognizer);
    return recognizer;
  }

  List<InlineSpan> _inlineSpans(String text, TextStyle base, Color linkColor) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in _inlinePattern.allMatches(text)) {
      if (match.start > last) {
        spans.add(
          TextSpan(text: text.substring(last, match.start), style: base),
        );
      }
      final bold = match.group(1);
      final code = match.group(2);
      final linkText = match.group(3);
      final linkUrl = match.group(4);
      spans.add(switch ((bold, code, linkText, linkUrl)) {
        (final b?, _, _, _) => TextSpan(
          text: b,
          style: base.copyWith(fontWeight: FontWeight.w700),
        ),
        (_, final c?, _, _) => TextSpan(
          text: c,
          style: base.copyWith(fontFamily: 'monospace'),
        ),
        (_, _, final l?, final u?) => TextSpan(
          text: l,
          style: base.copyWith(
            color: linkColor,
            decoration: TextDecoration.underline,
          ),
          recognizer: _linkRecognizer(u),
        ),
        _ => const TextSpan(text: ''),
      });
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
    final blocks = _withoutTitle(_parseBlocks(widget.markdown));
    final children = <Widget>[];
    for (final block in blocks) {
      switch (block) {
        case _HeadingBlock(:final text, :final level):
          final style = level <= 2
              ? base.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                )
              : base.copyWith(fontWeight: FontWeight.w700);
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 5),
              child: RichText(
                text: TextSpan(children: _inlineSpans(text, style, cs.primary)),
              ),
            ),
          );
        case _BulletBlock(:final text, :final depth):
          children.add(
            Padding(
              padding: EdgeInsets.only(left: depth * 12.0, bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(depth == 0 ? '•  ' : '◦  ', style: base),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        children: _inlineSpans(text, base, cs.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        case _ParagraphBlock(:final text):
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: RichText(
                text: TextSpan(
                  children: _inlineSpans(
                    text,
                    base.copyWith(color: cs.onSurfaceVariant),
                    cs.primary,
                  ),
                ),
              ),
            ),
          );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}
