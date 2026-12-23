import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';

const _licenseGroups = <_LicenseGroup>[
  _LicenseGroup(
    title: '应用与上游',
    items: [
      _LicenseItem(
        name: 'ZIME（本 fork）',
        license: 'GPL-3.0',
        url: 'https://github.com/chaliang1220/CyIME-Ziven',
      ),
      _LicenseItem(
        name: 'CyIME（上游）',
        license: 'GPL-3.0',
        url: 'https://github.com/Cyletix/CyIME',
      ),
      _LicenseItem(
        name: 'Xime（CyIME 的上游）',
        license: 'GPL-3.0',
        url: 'https://github.com/ximeiorg/Xime',
      ),
    ],
  ),
  _LicenseGroup(
    title: '输入与语言',
    items: [
      _LicenseItem(
        name: 'Rime / librime',
        license: 'BSD-3-Clause',
        url: 'https://github.com/rime/librime',
      ),
      _LicenseItem(
        name: 'OpenCC',
        license: 'Apache-2.0',
        url: 'https://github.com/BYVoid/OpenCC',
      ),
      _LicenseItem(
        name: 'Boost',
        license: 'BSL-1.0',
        url: 'https://www.boost.org',
      ),
      _LicenseItem(
        name: 'KaTeX',
        license: 'MIT',
        url: 'https://github.com/KaTeX/KaTeX',
      ),
      _LicenseItem(
        name: 'azooKey',
        license: 'MIT',
        url: 'https://github.com/azooKey/AzooKeyKanaKanjiConverter',
      ),
      _LicenseItem(
        name: 'slimt（离线翻译）',
        license: 'GPL-2.0',
        url: 'https://github.com/jerinphilip/slimt',
      ),
    ],
  ),
  _LicenseGroup(
    title: '语音与模型',
    items: [
      _LicenseItem(
        name: 'sherpa-onnx',
        license: 'Apache-2.0',
        url: 'https://github.com/k2-fsa/sherpa-onnx',
      ),
      _LicenseItem(
        name: 'ONNX Runtime',
        license: 'MIT',
        url: 'https://github.com/microsoft/onnxruntime',
      ),
      _LicenseItem(
        name: 'SenseVoice 模型',
        license: 'FunASR 模型许可',
        url: 'https://github.com/FunAudioLLM/SenseVoice',
      ),
      _LicenseItem(
        name: 'Paraformer 模型',
        license: 'Apache-2.0',
        url: 'https://github.com/modelscope/FunASR',
      ),
      _LicenseItem(
        name: 'Silero VAD',
        license: 'MIT',
        url: 'https://github.com/snakers4/silero-vad',
      ),
    ],
  ),
  _LicenseGroup(
    title: '字体与资源',
    items: [
      _LicenseItem(
        name: 'Plangothic（ZIME Han Ext 字体）',
        license: 'SIL OFL 1.1',
        url: 'https://github.com/Fitzgerald-Porthmouth-Koenigsegg/Plangothic-Project',
      ),
    ],
  ),
  _LicenseGroup(
    title: '界面与运行库',
    items: [
      _LicenseItem(
        name: 'Kotlin',
        license: 'Apache-2.0',
        url: 'https://kotlinlang.org',
      ),
      _LicenseItem(
        name: 'Jetpack Compose',
        license: 'Apache-2.0',
        url: 'https://developer.android.com/jetpack/compose',
      ),
      _LicenseItem(
        name: 'AndroidX',
        license: 'Apache-2.0',
        url: 'https://developer.android.com/jetpack/androidx',
      ),
      _LicenseItem(
        name: 'Navigation Compose',
        license: 'Apache-2.0',
        url: 'https://developer.android.com/jetpack/compose/navigation',
      ),
      _LicenseItem(
        name: 'Lifecycle',
        license: 'Apache-2.0',
        url:
            'https://developer.android.com/jetpack/androidx/releases/lifecycle',
      ),
      _LicenseItem(
        name: 'Material Design Icons',
        license: 'Apache-2.0',
        url: 'https://fonts.google.com/icons',
      ),
      _LicenseItem(
        name: 'OkHttp',
        license: 'Apache-2.0',
        url: 'https://square.github.io/okhttp/',
      ),
      _LicenseItem(
        name: 'Coil',
        license: 'Apache-2.0',
        url: 'https://github.com/coil-kt/coil',
      ),
      _LicenseItem(
        name: 'ZXing',
        license: 'Apache-2.0',
        url: 'https://github.com/zxing/zxing',
      ),
      _LicenseItem(
        name: 'CameraX',
        license: 'Apache-2.0',
        url: 'https://developer.android.com/jetpack/androidx/releases/camera',
      ),
      _LicenseItem(
        name: 'OpenCV',
        license: 'Apache-2.0',
        url: 'https://github.com/opencv/opencv',
      ),
      _LicenseItem(
        name: 'sora-editor',
        license: 'LGPL-2.1',
        url: 'https://github.com/Rosemoe/sora-editor',
      ),
      _LicenseItem(
        name: 'Apache Commons Compress',
        license: 'Apache-2.0',
        url: 'https://commons.apache.org/proper/commons-compress/',
      ),
    ],
  ),
];

const _creditGroups = <_CreditGroup>[
  _CreditGroup(
    title: '输入引擎',
    items: [
      _CreditItem(
        name: 'Rime(librime)',
        author: '佛振及 Rime 社区',
        use: '输入引擎',
        license: 'BSD-3-Clause',
        url: 'https://github.com/rime/librime',
      ),
      _CreditItem(
        name: 'OpenCC',
        author: 'BYVoid',
        use: '简繁转换',
        license: 'Apache-2.0',
        url: 'https://github.com/BYVoid/OpenCC',
      ),
      _CreditItem(
        name: 'sherpa-onnx',
        author: 'k2-fsa',
        use: '本地语音识别',
        license: 'Apache-2.0',
        url: 'https://github.com/k2-fsa/sherpa-onnx',
      ),
      _CreditItem(
        name: 'ONNX Runtime',
        author: 'Microsoft',
        use: '手写、识字的模型推理',
        license: 'MIT',
        url: 'https://github.com/microsoft/onnxruntime',
      ),
      _CreditItem(
        name: 'azooKey',
        author: 'Miwa / Ensan',
        use: '日语假名汉字转换',
        license: 'MIT',
        url: 'https://github.com/azooKey/AzooKeyKanaKanjiConverter',
      ),
      _CreditItem(
        name: 'slimt',
        author: 'Jerin Philip；David Ventura',
        use: '离线翻译',
        license: 'GPL-2.0',
        url: 'https://github.com/jerinphilip/slimt',
      ),
    ],
  ),
  _CreditGroup(
    title: '词库与数据',
    items: [
      _CreditItem(
        name: '雾凇拼音',
        author: 'iDvel',
        use: '拼音词库和方案',
        license: 'GPL-3.0',
        url: 'https://github.com/iDvel/rime-ice',
      ),
      _CreditItem(
        name: '万象语言模型',
        author: 'amzxyz',
        use: '九键语法增强',
        license: 'CC BY 4.0',
        url: 'https://github.com/amzxyz/RIME-LMDG',
      ),
      _CreditItem(
        name: 'LCCC 中文对话语料',
        author: '清华大学 CoAI 小组',
        use: '训练整句模型和联想',
        license: 'MIT',
        url: 'https://github.com/thu-coai/CDial-GPT',
      ),
      _CreditItem(
        name: 'azooKey 词典',
        author: 'Miwa / Ensan',
        use: '日语词库',
        license: 'Apache-2.0',
        url: 'https://github.com/azooKey/azooKey_dictionary_storage',
      ),
      _CreditItem(
        name: 'Mozc 词典',
        author: 'Google / IPAdic / 沖縄辞書',
        use: '日语人名地名',
        license: 'BSD-3-Clause',
        url: 'https://github.com/google/mozc',
      ),
      _CreditItem(
        name: 'rime-jaroomaji',
        author: 'lazy fox chan',
        use: '日语方案',
        license: 'Apache-2.0',
        url: 'https://github.com/lazyfoxchan/rime-jaroomaji',
      ),
      _CreditItem(
        name: '倉頡五代',
        author: 'Jackchows',
        use: '仓颉码表',
        license: 'MIT',
        url: 'https://github.com/Jackchows/Cangjie5',
      ),
      _CreditItem(
        name: 'rime-stroke',
        author: 'Rime',
        use: '笔画方案',
        license: 'LGPL-3.0',
        url: 'https://github.com/rime/rime-stroke',
      ),
      _CreditItem(
        name: '小麦注音',
        author: 'OpenVanilla',
        use: '台湾词和读音',
        license: 'MIT',
        url: 'https://github.com/openvanilla/McBopomofo',
      ),
      _CreditItem(
        name: 'ECDICT、CC-CEDICT',
        author: 'skywind3000；MDBG',
        use: '候选中英释义',
        license: 'MIT、CC BY-SA 4.0',
        url: 'https://github.com/skywind3000/ECDICT',
      ),
    ],
  ),
  _CreditGroup(
    title: '模型',
    items: [
      _CreditItem(
        name: 'SenseVoice',
        author: '阿里巴巴 FunAudioLLM',
        use: '语音识别',
        license: 'FunASR 模型许可',
        url: 'https://github.com/FunAudioLLM/SenseVoice',
      ),
      _CreditItem(
        name: 'Paraformer',
        author: '阿里巴巴达摩院 FunASR',
        use: '边说边出字的语音识别',
        license: 'Apache-2.0',
        url: 'https://github.com/modelscope/FunASR',
      ),
      _CreditItem(
        name: 'PP-OCRv5',
        author: 'PaddlePaddle；RapidAI',
        use: '拍照识字',
        license: 'Apache-2.0',
        url: 'https://github.com/PaddlePaddle/PaddleOCR',
      ),
      _CreditItem(
        name: 'ochwpro',
        author: 'bikeand(ModelScope)',
        use: '中文手写识别',
        license: 'MIT',
        url: 'https://www.modelscope.cn/models/bikeand/ochwpro',
      ),
      _CreditItem(
        name: 'Firefox 翻译模型',
        author: 'Mozilla',
        use: '离线翻译（中英互译）',
        license: 'MPL-2.0',
        url: 'https://github.com/mozilla/translations',
      ),
    ],
  ),
  _CreditGroup(
    title: '设计参考',
    items: [
      _CreditItem(
        name: '三星键盘',
        author: 'Samsung',
        use: '键盘交互和外观',
        url: 'https://www.samsung.com/',
      ),
      _CreditItem(
        name: 'Gboard',
        author: 'Google',
        use: '键盘交互和外观',
        url: 'https://play.google.com/store/apps/details?id=com.google.android.inputmethod.latin',
      ),
      _CreditItem(
        name: 'Typewise',
        author: '',
        use: '蜂窝六边形布局',
        url: 'https://www.typewise.app/',
      ),
      _CreditItem(
        name: '首道双拼',
        author: '',
        use: '首道双拼键位',
        url: 'https://sspai.com/post/108949',
      ),
      _CreditItem(
        name: '小鹤双拼',
        author: '小鹤音形',
        use: '小鹤双拼键位',
        url: 'https://flypy.cc/',
      ),
    ],
  ),
  _CreditGroup(
    title: '开发基础',
    items: [
      _CreditItem(
        name: 'CyIME',
        author: 'Cyletix',
        use: '本 fork 的上游',
        license: 'GPL-3.0',
        url: 'https://github.com/Cyletix/CyIME',
      ),
      _CreditItem(
        name: 'Xime',
        author: 'Kingz Cheung',
        use: '上游 CyIME 的基础',
        license: 'GPL-3.0',
        url: 'https://github.com/ximeiorg/Xime',
      ),
    ],
  ),
];

class _LicenseItem {
  const _LicenseItem({
    required this.name,
    required this.license,
    required this.url,
  });

  final String name;
  final String license;
  final String url;
}

class _LicenseGroup {
  const _LicenseGroup({required this.title, required this.items});

  final String title;
  final List<_LicenseItem> items;
}

class _CreditItem {
  const _CreditItem({
    required this.name,
    required this.author,
    required this.use,
    this.license,
    required this.url,
  });

  final String name;
  final String author;
  final String use;
  final String? license;
  final String url;
}

class _CreditGroup {
  const _CreditGroup({required this.title, required this.items});

  final String title;
  final List<_CreditItem> items;
}

Future<void> _openUrl(
  BuildContext context,
  SettingsHost host,
  String url,
) async {
  try {
    await host.openExternalUrl(url);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('无法打开链接'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class PrivacySettingsPage extends StatelessWidget {
  const PrivacySettingsPage({super.key});

  static const _sections = <_PrivacySectionData>[
    _PrivacySectionData(
      icon: Icons.storage_rounded,
      title: '本地处理与存储',
      content:
          '日常打字、词库、个人调频、手写识别、滑行输入、离线语音识别与离线翻译均在设备本地运行。'
          '设置、用户词库、短语与剪贴板历史默认仅保存在本机，备份文件仅导出至您手动选择的路径。'
          '您可随时在「存储空间」中查看并按项清理本地数据。',
    ),
    _PrivacySectionData(
      icon: Icons.language,
      title: '可选联网服务',
      content:
          '网络权限用于下载输入方案与模型、检查与下载应用更新，以及您主动开启的联网功能。'
          '使用在线语音识别、AI 文本改写或在线翻译时，相应的音频或待处理文本会发送到您配置的服务接口，'
          '其数据处理遵循对应服务商的隐私政策；未开启时不会向外部发送输入音频或文本。',
    ),
    _PrivacySectionData(
      icon: Icons.sync,
      title: '剪贴板与跨设备同步',
      content:
          '剪贴板历史默认仅存于本机，密码与验证码等敏感记录会按设置自动遮罩或定时清理。'
          '仅当您主动配置剪贴板同步时，数据才会在已配对设备间通过局域网直连传输，'
          '或经端到端加密后写入您自行配置的 WebDAV 网盘，不经过第三方中转服务。',
    ),
    _PrivacySectionData(
      icon: Icons.system_update_alt,
      title: '更新检查与下载源',
      content:
          '仅当您点击「检查更新」或开启「自动检查更新」「自动更新模型」时，'
          '应用才会向 GitHub、魔搭社区（ModelScope）或您配置的下载源查询版本号并下载对应安装包与模型文件，'
          '查询过程不包含任何个人输入内容。',
    ),
    _PrivacySectionData(
      icon: Icons.bug_report_outlined,
      title: '诊断反馈与自愿贡献',
      content:
          '「问题反馈」与日志记录仅在您手动开启时记录运行状态，按键与输入正文在写入前即做脱敏替换；'
          '日志默认仅存于本机，只有在您主动分享诊断文件或跳转提交 GitHub Issue 时才会对外发出。'
          '手写样本、滑行轨迹、词库与错词反馈等贡献均默认关闭，仅在您明确同意并选择条目后上传所选样本，'
          '日常输入原文不会自动上传。',
    ),
    _PrivacySectionData(
      icon: Icons.code,
      title: '开源可审计',
      content:
          'ZIME 基于 CyIME 并以 GNU GPL-3.0 协议开源，完整源代码公开于 GitHub，'
          '任何人都可以通过源码核验上述本地存储与网络传输行为。',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallPageScaffold(
      title: '隐私策略',
      code: 'ZIME // PRIVACY',
      onBack: () => Navigator.of(context).pop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          RheinmetallCard(
            title: 'ZIME 隐私策略',
            code: 'PRIVACY // POLICY',
            subtitle: '更新日期：2026年12月21日',
            children: [
              Text(
                'ZIME 默认在设备本地处理输入，核心打字与本地模型不联网。'
                '只有在您主动开启或触发对应功能时，才会访问网络或上传数据。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: cs.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '数据处理边界',
            code: 'MODULE // PRINCIPLES',
            children: [
              for (var i = 0; i < _sections.length; i++) ...[
                if (i > 0) const RheinmetallRuleDivider(),
                _PrivacySectionBlock(section: _sections[i]),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivacySectionData {
  const _PrivacySectionData({
    required this.icon,
    required this.title,
    required this.content,
  });

  final IconData icon;
  final String title;
  final String content;
}

class _PrivacySectionBlock extends StatelessWidget {
  const _PrivacySectionBlock({required this.section});

  final _PrivacySectionData section;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(section.icon, size: 19, color: cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  section.content,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.6,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LicensesSettingsPage extends StatelessWidget {
  const LicensesSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallPageScaffold(
      title: '开源许可证',
      code: 'ZIME // LICENSES',
      onBack: () => Navigator.of(context).pop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          RheinmetallCard(
            title: '开源许可',
            code: 'GNU GPLv3',
            children: [
              Text(
                'ZIME 以 GNU GPL-3.0 开源。下列组件按各自许可证分发，点击可打开项目主页；'
                '完整清单与版权声明见「鸣谢」与包内 NOTICE。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          for (final group in _licenseGroups) ...[
            const SizedBox(height: 14),
            RheinmetallCard(
              title: group.title,
              children: [
                for (var i = 0; i < group.items.length; i++) ...[
                  if (i > 0) const RheinmetallRuleDivider(),
                  RheinmetallSettingRow(
                    contentPadding: const EdgeInsets.symmetric(vertical: 5),
                    title: Text(group.items[i].name),
                    subtitle: Text(
                      group.items[i].license,
                      style: TextStyle(color: cs.primary),
                    ),
                    trailing: Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                    onTap: () => _openUrl(context, host, group.items[i].url),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '点击组件可打开项目主页。完整清单与版权声明见「鸣谢」与包内 NOTICE。',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CreditsSettingsPage extends StatelessWidget {
  const CreditsSettingsPage({super.key, required this.host});

  final SettingsHost host;

  static const _readmeUrl =
      'https://github.com/chaliang1220/CyIME-Ziven/blob/main/docs/CREDITS.md';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallPageScaffold(
      title: '鸣谢',
      code: 'ZIME // CREDITS',
      onBack: () => Navigator.of(context).pop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          for (final group in _creditGroups) ...[
            RheinmetallCard(
              title: group.title,
              children: [
                for (var i = 0; i < group.items.length; i++) ...[
                  if (i > 0) const RheinmetallRuleDivider(),
                  _buildCreditRow(
                    context,
                    group.items[i],
                    detail: [
                      group.items[i].author,
                      group.items[i].use,
                      group.items[i].license ?? '',
                    ].where((part) => part.trim().isNotEmpty).join(' · '),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
          ],
          RheinmetallCard(
            title: '完整清单',
            children: [
              RheinmetallSettingRow(
                contentPadding: const EdgeInsets.symmetric(vertical: 5),
                title: const Text('GitHub 上的完整鸣谢清单'),
                subtitle: const Text('每个依赖、语料、模型的作者、用途和许可证'),
                trailing: Icon(
                  Icons.open_in_new,
                  size: 16,
                  color: cs.onSurfaceVariant,
                ),
                onTap: () => _openUrl(context, host, _readmeUrl),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '点一项打开它的主页。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreditRow(
    BuildContext context,
    _CreditItem item, {
    required String detail,
  }) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(vertical: 5),
      title: Text(item.name),
      subtitle: Text(detail),
      trailing: Icon(Icons.open_in_new, size: 16, color: cs.onSurfaceVariant),
      onTap: () => _openUrl(context, host, item.url),
    );
  }
}
