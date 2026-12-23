import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

const phraseMaxPlace = 27;
const pinPhrasesGroup = '我的短语';
const pinT9Group = '中文九键';
const pinKey14Group = '中文14键';
const pinLettersOldGroup = '字母键盘（旧）';
const pinFilterAll = '';
const pinFilterCurrent = '\u0000current';

String phrasePinKey(String code) =>
    code.trim().replaceAll(' ', '').replaceAll("'", '');

String wordsCount(int count) {
  if (count >= 10000) {
    final value = (count / 10000).toStringAsFixed(1).replaceFirst(
      RegExp(r'\.0$'),
      '',
    );
    return '约 $value 万词';
  }
  return '约 $count 词';
}

class DictionarySearchField extends StatelessWidget {
  const DictionarySearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.onChanged,
    this.onClear,
    this.rounded = false,
    this.showSearchIcon = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final bool rounded;
  final bool showSearchIcon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(rounded ? 28 : 2);
    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(
        color: cs.outlineVariant.withValues(alpha: 0.85),
        width: 0.85,
      ),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      maxLines: 1,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: showSearchIcon
            ? const Icon(Icons.search, size: 20)
            : null,
        suffixIcon: showSearchIcon && controller.text.isNotEmpty
            ? IconButton(
                tooltip: '清空',
                onPressed: () {
                  controller.clear();
                  onClear?.call();
                  onChanged?.call('');
                },
                icon: const Icon(Icons.clear, size: 18),
              )
            : null,
        border: rounded ? border : null,
        enabledBorder: rounded ? border : null,
        focusedBorder: rounded
            ? OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: cs.primary, width: 1.25),
              )
            : null,
      ),
    );
  }
}

class DictionaryEmptyLine extends StatelessWidget {
  const DictionaryEmptyLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
        ),
      ),
    );
  }
}

class DictionaryInfoText extends StatelessWidget {
  const DictionaryInfoText(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        height: 1.45,
        color: color ?? cs.onSurfaceVariant,
      ),
    );
  }
}

class DictionaryPanel extends StatelessWidget {
  const DictionaryPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tokens.panelTop, tokens.panelBottom],
        ),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.85),
          width: 0.85,
        ),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const RheinmetallRuleDivider(),
            children[i],
          ],
        ],
      ),
    );
  }
}

class DictionaryRow extends StatelessWidget {
  const DictionaryRow({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.titleDecoration,
  });

  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;
  final TextDecoration? titleDecoration;

  @override
  Widget build(BuildContext context) {
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      title: Text(
        title,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: titleColor, decoration: titleDecoration),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(color: subtitleColor)),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

class DictionaryGroupTitle extends StatelessWidget {
  const DictionaryGroupTitle(
    this.text, {
    super.key,
    this.top = 10,
    this.bottom = 6,
  });

  final String text;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: bottom, left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: cs.primary,
        ),
      ),
    );
  }
}

class LookupTag extends StatelessWidget {
  const LookupTag(this.text, {super.key, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, height: 1.2, color: color),
      ),
    );
  }
}

class DictionaryFilterChip extends StatelessWidget {
  const DictionaryFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.semanticKey,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final Key? semanticKey;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: semanticKey,
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
      ),
    );
  }
}

class DictionaryFormField extends StatelessWidget {
  const DictionaryFormField({
    super.key,
    required this.controller,
    required this.label,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String label;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: fieldKey,
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(labelText: label),
    );
  }
}
