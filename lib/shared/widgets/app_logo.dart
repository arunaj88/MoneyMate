import 'package:flutter/material.dart';

/// The MoneyMate mark: the same soft green wallet on forest as the launcher
/// icon
/// (drawn from the coordinates in `assets/branding/app_icon.svg`).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'MoneyMate logo',
    child: CustomPaint(size: Size.square(size), painter: const _LogoPainter()),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  /// The icon's artwork is centred on (54, 54) and 91.5 units wide.
  static const _origin = 8.237;
  static const _extent = 91.525;

  @override
  void paint(Canvas canvas, Size size) {
    const tile = Rect.fromLTWH(0, 0, _extent, _extent);
    canvas
      ..save()
      ..scale(size.width / _extent);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tile, const Radius.circular(26)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF377154), Color(0xFF2A5C43)],
        ).createShader(tile),
    );
    canvas.translate(-_origin, -_origin);

    // The note sticking out of the wallet.
    canvas
      ..save()
      ..translate(53, 41)
      ..rotate(-7 * 3.1415926535 / 180)
      ..translate(-53, -41)
      ..drawRRect(
        RRect.fromLTRBR(33, 30, 73, 52, const Radius.circular(4)),
        Paint()..color = const Color(0xFFF7F0E2),
      )
      ..restore();

    const body = Rect.fromLTRB(27, 40, 81, 77);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(9)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC3E8BE), Color(0xFF7FB585)],
        ).createShader(body),
    );

    // Rising bars, the clasp and its gold coin.
    final forest = Paint()..color = const Color(0xFF143425);
    for (final (x, top) in [(35.0, 62.0), (43.0, 56.5), (51.0, 50.5)]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, top, x + 5, 70, const Radius.circular(2.5)),
        forest,
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(62, 50, 86, 67, const Radius.circular(8.5)),
        forest,
      )
      ..drawCircle(
        const Offset(73.5, 58.5),
        4.2,
        Paint()..color = const Color(0xFFF7B940),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
