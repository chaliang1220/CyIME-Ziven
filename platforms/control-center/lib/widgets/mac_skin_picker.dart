import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/mac_skin.dart';
import 'skin_controls.dart';

class MacSkinPicker extends StatefulWidget {
  final SkinLibrary library;
  final MacSkin? active;
  final ValueChanged<MacSkin?> onApply;
  final VoidCallback cycle;
  const MacSkinPicker({
    super.key,
    required this.library,
    required this.active,
    required this.onApply,
    required this.cycle,
  });

  @override
  State<MacSkinPicker> createState() => _MacSkinPickerState();
}

class _MacSkinPickerState extends State<MacSkinPicker> {
  final forms = <String, String>{};
  String selectedForm(MacSkin skin) {
    final active = widget.active;
    final current = active?.id == skin.id ? active?.form : null;
    return forms[skin.id] ??
        (['inferno', 'rounded', 'hexagon'].contains(current)
            ? current!
            : skin.form!);
  }

  final overrides = <String, bool>{};
  bool floats(MacSkin skin) =>
      overrides[skin.id] ??
      (widget.active?.id == skin.id && widget.active?.supportsCandidate == true
          ? widget.active!.floating
          : skin.floating);
  final skins = <MacSkin>[];
  final errors = <String>[];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final builtIn = await Future.wait([
      for (final name in ['ember', 'wildblocks'])
        rootBundle.loadString('assets/skins/$name.json'),
    ]);
    if (!mounted) return;
    skins.clear();
    errors.clear();
    try {
      skins.addAll(builtIn.map(MacSkin.parse));
      final dir = widget.library.folder;
      if (dir.existsSync()) {
        final files =
            dir
                .listSync(followLinks: false)
                .where(
                  (f) =>
                      (f is File && f.path.endsWith('.json')) ||
                      (f is Directory && f.path.endsWith('.zimeskin')),
                )
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path));
        for (final file in files) {
          try {
            final skin = file is Directory
                ? widget.library.readPackage(file)
                : widget.library.read(file as File);
            if (skins.any((s) => s.id == skin.id)) {
              throw const FormatException('ID 重复');
            }
            skins.add(skin);
          } on Exception catch (e) {
            errors.add('${file.path.split('/').last} · $e');
          }
        }
      }
    } on Exception catch (e) {
      errors.add('$e');
    }
    setState(() {});
  }

  void apply(MacSkin? skin) {
    try {
      if (skin != null && skin.supportsCandidate) {
        skin = skin.withFloating(floats(skin));
      }
      if (skin != null && skin.v3) skin = skin.withForm(selectedForm(skin));
      widget.library.apply(skin);
      widget.onApply(skin);
      Navigator.pop(context);
    } on Exception catch (e) {
      setState(() => errors.insert(0, '无法保存 · $e'));
    }
  }

  Widget preview(MacSkin skin) {
    final c = skin.color;
    final badge = skin.image('left');
    final selected = skin.image('selection');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c('canvas'),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: c('edge')),
        ),
        child: InkWell(
          onTap: () => apply(skin),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (badge != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Image.memory(
                          badge,
                          width: 28,
                          height: 34,
                          filterQuality: FilterQuality.none,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        '${skin.gothic ? "◆ " : ""}${skin.name}  ·  ${skin.author}',
                        style: TextStyle(
                          color: c('gold'),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (widget.active?.id == skin.id)
                      Icon(Icons.check, color: c('gold')),
                  ],
                ),
                if (skin.v3)
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      for (final entry in <String, String>{
                        if (![
                          'inferno',
                          'rounded',
                          'hexagon',
                        ].contains(skin.form))
                          skin.form!: skin.pixel ? '方块' : '原始轮廓',
                        'inferno': '魔角',
                        'rounded': '圆角',
                        'hexagon': '六边形',
                      }.entries)
                        SkinChoice(
                          skin: skin,
                          label: entry.value,
                          selected: selectedForm(skin) == entry.key,
                          onTap: () =>
                              setState(() => forms[skin.id] = entry.key),
                        ),
                    ],
                  ),
                if (skin.supportsCandidate)
                  SkinToggle(
                    skin: skin,
                    value: floats(skin),
                    onChanged: (v) => setState(() => overrides[skin.id] = v),
                  ),
                if (skin.supportsCandidate && floats(skin))
                  Text('shu ru fa ▏', style: TextStyle(color: c('gold'))),
                Divider(color: c('border')),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  children: [
                    if (!skin.supportsCandidate || !floats(skin))
                      Text('shu ru fa', style: TextStyle(color: c('gold'))),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        image: selected == null
                            ? null
                            : DecorationImage(
                                image: MemoryImage(selected),
                                fit: BoxFit.fill,
                                onError: (_, _) {},
                              ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [c('selection'), c('selectionEnd')],
                        ),
                        border: Border.all(color: c('edge')),
                      ),
                      child: Text(
                        '1  输入法',
                        style: TextStyle(
                          color: c('selectedInk'),
                          fontFamily: skin.gothic ? 'Songti SC' : null,
                        ),
                      ),
                    ),
                    Text('2  输入', style: TextStyle(color: c('ink'))),
                    Text('3  书', style: TextStyle(color: c('muted'))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('皮肤 · HUB 与候选窗'),
    content: SizedBox(
      width: 430,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('选好外形后点击卡片应用，下次输入时查看效果。'),
            const SizedBox(height: 12),
            ...skins.map(preview),
            const Text('将 JSON 或 .zimeskin 文件夹放入皮肤目录，再点重新加载。'),
            for (final error in errors)
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () async {
          try {
            final dir = widget.library.folder..createSync(recursive: true);
            final result = await Process.run('/usr/bin/open', [dir.path]);
            if (result.exitCode != 0) throw Exception(result.stderr);
          } on Exception catch (e) {
            if (mounted) setState(() => errors.add('$e'));
          }
        },
        child: const Text('皮肤目录'),
      ),
      TextButton(onPressed: load, child: const Text('重新加载')),
      TextButton(
        onPressed: () {
          apply(null);
        },
        child: const Text('恢复默认'),
      ),
      if (widget.active == null)
        TextButton(
          onPressed: () {
            widget.cycle();
            Navigator.pop(context);
          },
          child: const Text('切换明暗'),
        ),
    ],
  );
}
