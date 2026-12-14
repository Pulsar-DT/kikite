import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// Lightweight pure-Dart QR code renderer built on `package:qr`.
class QrCodeWidget extends StatelessWidget {
  const QrCodeWidget({
    super.key,
    required this.data,
    this.size = 220,
    this.backgroundColor = Colors.white,
    this.foregroundColor = Colors.black,
    this.quietZoneModules = 2,
    this.errorCorrectLevel = QrErrorCorrectLevel.M,
  });

  final String data;
  final double size;
  final Color backgroundColor;
  final Color foregroundColor;
  final int quietZoneModules;
  final int errorCorrectLevel;

  @override
  Widget build(BuildContext context) {
    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: errorCorrectLevel,
    );
    final qrImage = QrImage(qrCode);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _QrCodePainter(
          qrImage: qrImage,
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          quietZoneModules: quietZoneModules,
        ),
      ),
    );
  }
}

class _QrCodePainter extends CustomPainter {
  const _QrCodePainter({
    required this.qrImage,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.quietZoneModules,
  });

  final QrImage qrImage;
  final Color backgroundColor;
  final Color foregroundColor;
  final int quietZoneModules;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = backgroundColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final count = qrImage.moduleCount;
    if (count <= 0) return;

    final totalModules = count + quietZoneModules * 2;
    final moduleSize = size.shortestSide / totalModules;
    final originX = (size.width - moduleSize * totalModules) / 2;
    final originY = (size.height - moduleSize * totalModules) / 2;

    final fgPaint = Paint()
      ..color = foregroundColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!qrImage.isDark(row, col)) continue;
        final left = originX + (col + quietZoneModules) * moduleSize;
        final top = originY + (row + quietZoneModules) * moduleSize;
        canvas.drawRect(
          Rect.fromLTWH(left, top, moduleSize + 0.15, moduleSize + 0.15),
          fgPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrCodePainter oldDelegate) =>
      oldDelegate.qrImage != qrImage ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.foregroundColor != foregroundColor ||
      oldDelegate.quietZoneModules != quietZoneModules;
}
