import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum MeshLink {
  direct('已直连'),
  mesh('同一 Mesh'),
  known('附近已登记'),
  offline('未连接'),
  paused('已暂停'),
  muted('仅接收');

  const MeshLink(this.label);
  final String label;
}

typedef MeshNode = ({String name, MeshLink link, bool mobile});

class MeshTopology extends StatelessWidget {
  const MeshTopology({
    super.key,
    required this.nodes,
    this.mobile = false,
    this.actionFor,
  });
  final Widget? Function(int)? actionFor;
  final List<MeshNode> nodes;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colors = [
      cs.primary,
      cs.tertiary,
      cs.onSurfaceVariant,
      cs.outline,
      Colors.deepOrange,
      Colors.amber.shade700,
    ];
    final scale = MediaQuery.textScalerOf(context).scale(12);
    final step = math.max(60.0, scale * 3.6 + 16);
    final height = math.max(step + 28, step * nodes.length);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MESH  //  本机拓扑',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.4,
              fontWeight: FontWeight.bold,
              color: cs.primary,
            ),
          ),
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              final x = w * .18;
              final end = w * .55;
              final links = nodes.map((n) => n.link).toList();
              return SizedBox(
                height: height,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(nodes.join('|')),
                          tween: Tween(begin: 0, end: 1),
                          duration:
                              nodes.isEmpty ||
                                  MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 3000),
                          builder: (_, t, child) =>
                              CustomPaint(painter: _Links(links, colors, t)),
                        ),
                      ),
                    ),
                    Positioned(
                      left: x - 20,
                      top: height / 2 - 20,
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary,
                        child: Icon(
                          mobile
                              ? Icons.smartphone
                              : Icons.desktop_windows_outlined,
                          size: 21,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      width: x * 2,
                      top: height / 2 + 22,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '本机',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    if (nodes.isEmpty)
                      Positioned.fill(
                        left: w * .4,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '暂无已组网设备',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    for (final (i, node) in nodes.indexed)
                      Positioned(
                        left: end - 15,
                        right: 0,
                        top: i * height / nodes.length,
                        height: height / nodes.length,
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: cs.surface,
                              foregroundColor: colors[node.link.index],
                              child: Icon(
                                node.mobile ? Icons.smartphone : Icons.computer,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Tooltip(
                                    message: node.name,
                                    child: Text(
                                      node.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    node.link.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colors[node.link.index],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (actionFor?.call(i) case final action?) action,
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Links extends CustomPainter {
  _Links(this.links, this.colors, this.t);
  final List<MeshLink> links;
  final List<Color> colors;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final origin = Offset(w * .18, h / 2);
    final paint = Paint()..color = colors.first.withValues(alpha: .13);
    for (double x = 6; x < w; x += 16) {
      for (double y = 8; y < h; y += 16) {
        canvas.drawCircle(Offset(x, y), .8, paint);
      }
    }
    paint.style = PaintingStyle.stroke;
    for (final radius in [26.0, 34.0]) {
      canvas.drawCircle(origin, radius, paint);
    }
    for (final (i, link) in links.indexed) {
      final y = (i + .5) * h / links.length;
      final color = colors[link.index];
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..cubicTo(w * .36, origin.dy, w * .36, y, w * .55, y);
      final metric = path.computeMetrics().first;
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = link == MeshLink.direct ? 2 : 1.2
        ..color = color.withValues(alpha: link == MeshLink.offline ? .35 : .8);
      if (link == MeshLink.direct) {
        canvas.drawPath(path, paint);
        if (t < 1) {
          final pos = metric
              .getTangentForOffset(metric.length * (t * 3 % 1))!
              .position;
          paint.style = PaintingStyle.fill;
          canvas.drawCircle(pos, 7, paint..color = color.withValues(alpha: .2));
          canvas.drawCircle(pos, 3, paint..color = color);
        }
      } else {
        final dash = link == MeshLink.mesh ? 6.0 : 2.0;
        for (double d = 0; d < metric.length; d += dash + 5) {
          canvas.drawPath(metric.extractPath(d, d + dash), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Links old) =>
      old.t != t || old.links != links || old.colors != colors;
}

typedef MeshCommand = Future<void> Function(String action, String id);

Future<bool> confirmMeshChange(
  BuildContext context,
  String label,
  String detail,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    ) ??
    false;

class MeshMemberMenu extends StatelessWidget {
  const MeshMemberMenu({
    super.key,
    required this.id,
    required this.name,
    required this.paused,
    required this.command,
    this.host = false,
  });
  final String id, name;
  final bool paused, host;
  final MeshCommand command;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: '管理 $name',
    icon: const Icon(Icons.more_horiz),
    itemBuilder: (_) => [
      PopupMenuItem(
        value: paused ? 'resume' : 'pause',
        child: Text(paused ? '恢复同步' : '暂停同步'),
      ),
      if (!paused) const PopupMenuItem(value: 'transfer', child: Text('移交主节点')),
      PopupMenuItem(
        value: 'kick',
        child: Text(
          '移出 Mesh',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    ],
    onSelected: (action) async {
      if (action == 'kick' &&
          !await confirmMeshChange(
            context,
            '移出 Mesh',
            host
                ? '「$name」承载局域网服务。移出后所有设备都需要重新配对，本地数据保留。'
                : '撤销「$name」的局域网授权？重新加入需要再次批准。',
          ))
        return;
      if (action == 'transfer' &&
          !await confirmMeshChange(
            context,
            '移交主节点',
            '将管理权交给「$name」？移交后由它管理其他设备，承载局域网服务的电脑仍需在线。',
          ))
        return;
      await command(action, id);
    },
  );
}

class MeshSelfActions extends StatelessWidget {
  const MeshSelfActions({
    super.key,
    required this.paused,
    required this.muted,
    required this.command,
    this.host = false,
  });
  final bool paused, muted, host;
  final MeshCommand command;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        paused
            ? '主节点已暂停本机，恢复后才能交换数据。'
            : muted
            ? '已暂停分享，仍可接收局域网数据。'
            : '仅管理局域网同步，WebDAV 和手动快传独立运行。',
        style: const TextStyle(fontSize: 12),
      ),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: paused
                ? null
                : () => command(muted ? 'unmute' : 'mute', ''),
            icon: Icon(muted ? Icons.play_arrow : Icons.pause, size: 16),
            label: Text(muted ? '恢复分享' : '暂停我的分享'),
          ),
          TextButton(
            onPressed: () async {
              if (await confirmMeshChange(
                context,
                '退出 Mesh',
                host
                    ? '本机承载局域网服务。退出会断开所有设备并清除本机授权，保留本地数据。'
                    : '清除本机的局域网配对，保留词库与历史记录。离线退出时，主机仍需手动移除登记。',
              ))
                await command('leave', '');
            },
            child: Text(
              '退出 Mesh',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    ],
  );
}
