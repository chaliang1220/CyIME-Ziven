import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

// Release history aligned across macOS and Windows desktop builds.
const macReleases = [
  (
    version: '1.21.1',
    date: '2026-12-28',
    title: '传递式自动成网、主从直切与代理绕过修复',
    notes: [
      '支持传递式自动成网（A↔B、A↔C 后 B 与 C 自动通过统一组网密钥与 meshId 免配对互联）。',
      '「根服务器与从节点」卡片新增一键切换主/从节点按钮并即时广播；已组网设备自动收起配对提示，不再重复打扰。',
      '局域网直连同步与 LocalSend 请求强制绕过系统/Clash 代理，彻底修复 HTTP 502 与退出销毁状态回调问题。',
    ],
  ),
  (
    version: '1.21.0',
    date: '2026-12-28',
    title: '三端免扫码互联与电脑直连同步',
    notes: [
      '基于 LocalSend v2.1 自动发现实现 Android / macOS / Windows 统一免扫码配对：发现附近 ZIME 电脑后点击配对，核对 6 位确认码即可一键连通，二维码收起为兜底选项。',
      '支持 Mac 与 Windows 无需手机直接局域网互连同步，实时同步双向剪贴板、短语与打字统计，并在换 IP 后自动重连。',
      '原生 LocalSend 服务新增 6 位码配对审批接口，控制中心任意页面顶部均可实时弹出确认横幅。',
    ],
  ),
  (
    version: '1.20.1',
    date: '2026-12-28',
    title: '快传雷达与跨平台皮肤',
    notes: [
      'LocalSend 快传新增雷达动画，显示附近设备的名称和类型。点击「扫描」可刷新设备列表。',
      'Mac 和 Windows 的 Hub 与候选窗共用同一套皮肤包，均支持候选窗异形外形、横竖排列方向和悬浮拼音联动。',
    ],
  ),
  (
    version: '1.20.0',
    date: '2026-12-27',
    title: '本地模型与调用记录',
    notes: ['查看系统听写/本地引擎状态、已编译词库及最近使用时间。在线识别与 AI 润色单独列出。'],
  ),
  (
    version: '1.19.0',
    date: '2026-12-26',
    title: '换网自动重连与窗口皮肤',
    notes: [
      '换到家里或公司的 Wi-Fi 后，已配对的 Android 手机可以自动找到这台电脑。请将两端都升级到 1.19.0，并保持手机同步开启。',
      '候选窗和语音浮窗可以更换皮肤，支持异形候选窗。',
      '新增「关于 ZIME」，可离线查看桌面版的更新记录。',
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

const winReleases = [
  (
    version: '1.21.1',
    date: '2026-12-28',
    title: '传递式自动成网、主从直切与 18740 监听修复',
    notes: [
      '支持传递式自动成网（A↔B、A↔C 后 B 与 C 自动通过统一组网密钥与 meshId 免配对互联）。',
      '「根服务器与从节点」卡片新增一键切换主/从节点按钮并即时广播；已组网设备自动收起配对提示，不再重复打扰。',
      '局域网直连同步强制绕过系统/Clash 代理解决 HTTP 502，并修复重启 ZIME Hub 后 18740 同步端口未自动监听的问题。',
    ],
  ),
  (
    version: '1.21.0',
    date: '2026-12-28',
    title: '三端免扫码互联与异形皮肤 1:1 对齐',
    notes: [
      '基于 LocalSend v2.1 自动发现支持 Android / macOS / Windows 免扫码 6 位确认码配对；无需手机中转即可与 Mac 直接建立局域网同步（实时剪贴板、短语、打字统计与自动追 IP）。',
      'Windows 同步服务新增 /api/userdb/sync 词库短语同步接口，可作为完整同步主机同时服务 Mac 与 Android。',
      '候选窗升级为 GDI+ 分层异形渲染，1:1 对齐 macOS 全套 8 款皮肤（含 9-slice 贴图、方块旷野像素缩放、烬火圣殿角饰与余烬光晕），并修复 Win+Space 切换与任务栏右键菜单。',
    ],
  ),
  (
    version: '1.20.1',
    date: '2026-12-28',
    title: 'Windows TSF 壳对齐 macOS 1.20.1',
    notes: [
      '采用独立常驻引擎服务（zime_server.exe）+ 超薄 TSF 外壳（zime_tsf.dll）架构，支持 Win+Space 与任务栏中/英右键菜单直达 ZIME Hub。',
      '候选窗完整支持 V1/V2/V3 跨平台皮肤包（异形多边形、装饰边、渐变高亮、横竖排、悬浮拼音）、鼠标选词/翻页/右键删词。',
      '完整对齐 macOS 输入能力：模糊音、细胞词库、OpenCC 简繁切换（Ctrl+Shift+F）、中文标点（Ctrl+.）、括号自动配对与退格成对删除、按应用自动切中英文、内联计算器/日期与打字热力图统计。',
      'ZIME Hub 补全「本地模型」与「关于 ZIME」模块，修改偏好与换肤后即时热重载生效。',
    ],
  ),
  (
    version: '1.20.0',
    date: '2026-12-27',
    title: '本地模型与跨端控制中心',
    notes: ['统一 Windows 端用户数据目录（%APPDATA%\\ZIME），支持已编译词库状态检视、LocalSend 雷达快传与 WebDAV 跨端加密同步。'],
  ),
];

class MacAbout extends StatelessWidget {
  const MacAbout({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isWin = Platform.isWindows;
    final releases = isWin ? winReleases : macReleases;
    const build = String.fromEnvironment('ZIME_MAC_BUILD');
    const version = String.fromEnvironment('ZIME_MAC_VERSION');
    final current = version.isEmpty ? releases.first.version : version;
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: 'ZIME 输入法',
          trailing: RheinmetallStatusTag(label: isWin ? 'Windows' : 'macOS'),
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
          title: isWin ? 'Windows 版更新记录' : 'Mac 版更新记录',
          children: [
            for (final release in releases) ...[
              if (release != releases.first) const RheinmetallRuleDivider(),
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
