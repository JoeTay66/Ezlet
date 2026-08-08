// wise_painter.dart — 完整替换
import 'package:flutter/material.dart';

class WisePainter extends CustomPainter {
  final List<double> data;
  final double currentRate;
  final Color color;
  final int? selectedIndex;   // 拖拽时高亮的点
  final bool isDragging;

  WisePainter({
    required this.data,
    required this.currentRate,
    this.color = const Color(0xFFFF007A),
    this.selectedIndex,
    this.isDragging = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    double mid = currentRate;
    double top = mid * 1.012;
    double bottom = mid * 0.988;
    double range = top - bottom;

    Offset getOffset(int i) {
      double x = data.length > 1
          ? (i / (data.length - 1)) * size.width
          : size.width;
      double y = size.height - ((data[i] - bottom) / range) * size.height;
      return Offset(x, y.clamp(0.0, size.height));
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    if (data.length > 1) {
      final path = Path();
      path.moveTo(getOffset(0).dx, getOffset(0).dy);

      for (int i = 0; i < data.length - 1; i++) {
        var p0 = getOffset(i);
        var p1 = getOffset(i + 1);
        double controlX = p0.dx + (p1.dx - p0.dx) / 2;
        path.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
      }

      final fillPath = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withOpacity(0.15), Colors.transparent],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );

      canvas.drawPath(path, paint);
    }

    // 末尾常驻点（今天）
    final lastPoint = getOffset(data.length - 1);
    canvas.drawCircle(lastPoint, 10, Paint()..color = color.withOpacity(0.1));
    canvas.drawCircle(lastPoint, 4, Paint()..color = color..style = PaintingStyle.fill);

    // ── 拖拽时：竖线 + 高亮点 + tooltip ──
    if (isDragging && selectedIndex != null && selectedIndex! < data.length) {
      final selPoint = getOffset(selectedIndex!);

      // 竖线
      canvas.drawLine(
        Offset(selPoint.dx, 0),
        Offset(selPoint.dx, size.height),
        Paint()
          ..color = color.withOpacity(0.5)
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );

      // 高亮圆点
      canvas.drawCircle(selPoint, 14, Paint()..color = color.withOpacity(0.12));
      canvas.drawCircle(selPoint, 6, Paint()..color = color..style = PaintingStyle.fill);

      // Tooltip 背景 + 文字
      final rate = data[selectedIndex!];
      final label = rate.toStringAsFixed(4);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      const padding = 8.0;
      final tooltipW = tp.width + padding * 2;
      final tooltipH = tp.height + padding * 2;
      double tooltipX = selPoint.dx - tooltipW / 2;
      double tooltipY = selPoint.dy - tooltipH - 12;

      // 不超出左右边界
      tooltipX = tooltipX.clamp(0, size.width - tooltipW);
      if (tooltipY < 0) tooltipY = selPoint.dy + 12;

      final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(tooltipX, tooltipY, tooltipW, tooltipH),
        const Radius.circular(8),
      );
      canvas.drawRRect(rr, Paint()..color = color);
      tp.paint(canvas, Offset(tooltipX + padding, tooltipY + padding));
    }
  }

  @override
  bool shouldRepaint(WisePainter old) =>
      old.selectedIndex != selectedIndex ||
      old.isDragging != isDragging ||
      old.data != data;
}