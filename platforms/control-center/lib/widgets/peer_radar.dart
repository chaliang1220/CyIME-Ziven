import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/localsend_client.dart';

class PeerRadar extends StatelessWidget {
  const PeerRadar({
    super.key,
    required this.peers,
    required this.running,
    required this.scan,
  });
  final List<DiscoveredLocalSendPeer> peers;
  final bool running;
  final int scan;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final active = running ? peers : const <DiscoveredLocalSendPeer>[];
    final color = running ? cs.primary : cs.outline;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              key: ValueKey((scan, running)),
              tween: Tween(begin: 0, end: 1),
              duration: running && !MediaQuery.disableAnimationsOf(context)
                  ? const Duration(seconds: 4)
                  : Duration.zero,
              builder: (_, t, child) => CustomPaint(
                painter: _RadarPainter(color, active.length, t),
                child: child,
              ),
              child: SizedBox.square(
                dimension: 116,
                child: Icon(Icons.wifi_tethering, size: 18, color: color),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  !running
                      ? '发现服务未启动'
                      : active.isEmpty
                      ? '暂未发现附近设备'
                      : '发现 ${active.length} 台附近设备',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                if (active.isEmpty)
                  Text(
                    running
                        ? '在同一局域网打开 ZIME 或 LocalSend，然后点击扫描。'
                        : '启动服务后即可发现附近设备。',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in active)
                        Tooltip(
                          message: '${p.ip}:${p.port}',
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  p.deviceType == 'desktop'
                                      ? Icons.computer
                                      : Icons.smartphone,
                                  size: 15,
                                  color: cs.onPrimaryContainer,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    p.alias.isEmpty ? p.ip : p.alias,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(this.color, this.count, this.progress);
  final Color color;
  final int count;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    final paint = Paint()..color = color.withValues(alpha: .06);
    canvas.drawCircle(center, radius, paint);
    paint
      ..style = PaintingStyle.stroke
      ..color = color.withValues(alpha: .28);
    for (final scale in [.38, .69, 1.0]) {
      canvas.drawCircle(center, radius * scale, paint);
    }
    final bounds = Rect.fromCircle(center: center, radius: radius);
    if (progress < 1) {
      final angle = progress * 4 * math.pi;
      canvas.drawArc(
        bounds,
        angle - 1.4,
        1.4,
        true,
        Paint()
          ..shader = SweepGradient(
            colors: [color.withValues(alpha: 0), color.withValues(alpha: .4)],
            endAngle: 1.4,
            transform: GradientRotation(angle - 1.4),
          ).createShader(bounds),
      );
    }
    // Symbolic positions only. The adjacent list includes every device.
    for (var i = 0; i < math.min(count, 24); i++) {
      final point =
          center +
          Offset.fromDirection(i * 2.4 - .75, radius * (.48 + .19 * (i % 3)));
      canvas.drawCircle(
        point,
        7,
        Paint()..color = color.withValues(alpha: .18),
      );
      canvas.drawCircle(point, 3.6, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.color != color || old.count != count || old.progress != progress;
}
