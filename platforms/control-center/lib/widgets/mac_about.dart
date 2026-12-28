import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

// Only macOS releases belong here. The host version comes from ZIME.app, not the Flutter helper.
const macReleases = [
  (
    version: '1.20.1',
    date: '2026-12-28',
    title: '快传雷达与跨平台皮肤',
    notes: [
      'LocalSend 快传新增雷达动画，显示附近设备的名称和类型。点击「扫描」可刷新设备列表。',
      'Mac 和 Windows 的 Hub 可使用同一套皮肤包。Mac 端仍可联动候选窗外形、排列方向和悬浮拼音。',
    ],
  ),
  (
    version: '1.20.0',
    date: '2026-12-27',
    title: '本地模型与调用记录',
    notes: ['查看系统听写的本机支持情况、已编译词库及最近使用时间。在线识别与 AI 润色单独列出。'],
  ),
  (
    version: '1.19.0',
    date: '2026-12-26',
    title: '换网自动重连与窗口皮肤',
    notes: [
      '换到家里或公司的 Wi-Fi 后，已配对的 Android 手机可以自动找到这台 Mac。请将两端都升级到 1.19.0，并保持手机同步开启。',
      '候选窗和语音浮窗可以更换皮肤，支持异形候选窗。',
      '新增「关于 ZIME」，可离线查看 Mac 版的更新记录。',
    ],
  ),
  (
    version: '1.18.3',
    date: '2026-12-24',
    title: '实时听写与词库同步',
    notes: ['支持实时语音识别，优化听写浮窗操作。', '改进跨设备词频合并，在控制中心查看同步状态、迁移词典和管理本地词典。'],
  ),
  (
    version: '1.18.0',
    date: '2026-12-22',
    title: '按应用切换中英文与局域网快传',
    notes: [
      '可为不同应用指定默认输入语言，新增模糊音、括号配对和「我的输入记忆」。',
      '支持图片剪贴板、LocalSend 快传和 WebDAV 加密同步。',
    ],
  ),
  (
    version: '1.17.0',
    date: '2026-12-22',
    title: 'Mac 版首次发布',
    notes: ['原生输入法接入 Rime，提供雾凇拼音、双拼、按住说话和 AI 润色。', '手机扫码后可同步剪贴板、短语与个人词频。'],
  ),
];

class MacAbout extends StatelessWidget {
  const MacAbout({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const build = String.fromEnvironment('ZIME_MAC_BUILD');
    const version = String.fromEnvironment('ZIME_MAC_VERSION');
    final current = version.isEmpty ? macReleases.first.version : version;
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: 'ZIME 输入法',
          trailing: const RheinmetallStatusTag(label: 'macOS'),
          children: [
            SelectableText(
              '版本 $current${build.isEmpty ? '' : '  ·  构建 $build'}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        RheinmetallCard(
          title: 'Mac 版更新记录',
          children: [
            for (final release in macReleases) ...[
              if (release != macReleases.first) const RheinmetallRuleDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          release.version,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: cs.primary,
                          ),
                        ),
                        Text(
                          release.date,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        if (release.version == current)
                          const RheinmetallStatusTag(label: '当前版本'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      release.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    for (final note in release.notes)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          note,
                          style: TextStyle(
                            height: 1.5,
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
