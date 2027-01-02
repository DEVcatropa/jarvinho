import 'package:material_ui/material_ui.dart';

/// Stylized "jarvinho" lockup: winking robot mark + heavy lowercase
/// lettering in the brand gradient, with the normal dot over the i and
/// no underline. Mirrors docs/brand/jarvinho-wordmark.svg.
class JarvinhoWordmark extends StatelessWidget {
  const JarvinhoWordmark({super.key, this.height = 72});

  final double height;

  static const _gradient = LinearGradient(
    colors: [Color(0xFF0D9488), Color(0xFF2563EB), Color(0xFF4F46E5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @override
  Widget build(BuildContext context) {
    final fontSize = height * 0.62;
    return Semantics(
      label: 'Jarvinho',
      image: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _RobotMark(size: height),
            SizedBox(width: height * 0.16),
            ShaderMask(
              shaderCallback: (bounds) => _gradient.createShader(bounds),
              child: Text(
                'jarvinho',
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -fontSize * 0.03,
                  height: 1,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The winking robot mascot, drawn to match mascote-jarvinho.svg.
class _RobotMark extends StatelessWidget {
  const _RobotMark({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: JarvinhoWordmark._gradient,
        borderRadius: BorderRadius.circular(size * 0.23),
      ),
      child: CustomPaint(painter: _RobotPainter()),
    );
  }
}

class _RobotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    Paint fill(Color c) => Paint()..color = c;
    // Antenna + yellow speech dot.
    canvas.drawLine(
      Offset(256 * s, 58 * s),
      Offset(256 * s, 104 * s),
      Paint()
        ..color = const Color(0xFFF8FAFC)
        ..strokeWidth = 18 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(256 * s, 48 * s),
      24 * s,
      fill(const Color(0xFFFACC15)),
    );
    // Ears and head.
    for (final x in [62.0, 406.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * s, 224 * s, 44 * s, 104 * s),
          Radius.circular(22 * s),
        ),
        fill(const Color(0xFF312E81)),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(96 * s, 104 * s, 320 * s, 300 * s),
        Radius.circular(92 * s),
      ),
      fill(const Color(0xFFF8FAFC)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(132 * s, 140 * s, 248 * s, 228 * s),
        Radius.circular(64 * s),
      ),
      fill(const Color(0xFF0B1226)),
    );
    // Bright eye, wink, smirk.
    canvas.drawCircle(
      Offset(202 * s, 238 * s),
      26 * s,
      fill(const Color(0xFF2DD4BF)),
    );
    canvas.drawCircle(
      Offset(211 * s, 229 * s),
      8 * s,
      fill(const Color(0xFFF0FDFA)),
    );
    final wink = Path()
      ..moveTo(288 * s, 238 * s)
      ..quadraticBezierTo(316 * s, 218 * s, 344 * s, 238 * s);
    canvas.drawPath(
      wink,
      Paint()
        ..color = const Color(0xFF2DD4BF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17 * s
        ..strokeCap = StrokeCap.round,
    );
    final smirk = Path()
      ..moveTo(202 * s, 312 * s)
      ..quadraticBezierTo(262 * s, 344 * s, 322 * s, 300 * s);
    canvas.drawPath(
      smirk,
      Paint()
        ..color = const Color(0xFFA5B4FC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16 * s
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RobotPainter old) => false;
}
