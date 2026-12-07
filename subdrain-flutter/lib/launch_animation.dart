import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Plays once when the app starts; the home screen loads underneath.
class LaunchAnimation extends StatefulWidget {
  const LaunchAnimation({
    super.key,
    required this.child,
    this.firstFrameReady,
  });

  final Widget child;
  // Tests supply a readiness signal because widget tests do not rasterize.
  final Future<void>? firstFrameReady;

  @override
  State<LaunchAnimation> createState() => _LaunchAnimationState();
}

class _LaunchAnimationState extends State<LaunchAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _finished = true);
      }
    });
  bool _started = false;
  bool _finished = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _finished = true;
    } else if (!_started && !_finished) {
      _started = true;
      // Wait until the launch screen is actually visible, including on slow
      // cold starts where the first rasterized frame takes longer to arrive.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await (widget.firstFrameReady ??
            WidgetsBinding.instance.waitUntilFirstFrameRasterized);
        if (mounted && !_finished) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: !_finished,
            child: TickerMode(
              enabled: _finished,
              child: widget.child,
            ),
          ),
          if (!_finished)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final fade = 1 - _phase(_controller.value, 0.90, 1.0);
                  return Opacity(
                    opacity: fade,
                    child: Material(
                      color: const Color(0xfff2f4f6),
                      child: SafeArea(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Semantics(
                                  label: '지갑에서 빠져나온 초록 지폐들이 '
                                      '쓰레기통으로 들어가고 뚜껑이 닫힙니다.',
                                  image: true,
                                  child: ExcludeSemantics(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 380),
                                      child: AspectRatio(
                                        aspectRatio: 1.2,
                                        child: CustomPaint(
                                          painter: _WalletPainter(
                                            _controller.value,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  '서브드레인',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        color: const Color(0xff354d3e),
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '새는 구독료, 이제 한눈에.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xff68796b),
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
}

double _phase(double t, double start, double end) =>
    ((t - start) / (end - start)).clamp(0.0, 1.0);

class _WalletPainter extends CustomPainter {
  _WalletPainter(this.progress);

  final double progress;
  static const _dark = Color(0xff354d3e);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 300);
    final appear = Curves.easeOutBack.transform(_phase(progress, 0, 0.14));
    canvas.translate(180, 170);
    canvas.scale(0.88 + 0.12 * appear);
    canvas.translate(-180, -170);

    final paint = Paint();
    // Soft ground shadows.
    paint.color = _dark.withValues(alpha: 0.08);
    canvas.drawOval(const Rect.fromLTWH(25, 258, 139, 16), paint);
    canvas.drawOval(const Rect.fromLTWH(227, 263, 105, 14), paint);

    // The bin's dark opening sits behind the falling notes.
    paint.color = const Color(0xff293e32);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(228, 175, 94, 19),
        const Radius.circular(8),
      ),
      paint,
    );

    for (var i = 0; i < 12; i++) {
      final start = 0.10 + i * 0.031;
      final flight = _phase(progress, start, start + 0.36);
      if (flight <= 0 || flight >= 1) continue;
      final x = 97 + 177 * flight;
      final y = 166 -
          (132 + (i % 3) * 18) * math.sin(math.pi * flight) +
          52 * flight * flight;
      canvas.save();
      // The front lip masks each banknote as it enters the bin.
      if (flight > 0.70) {
        canvas.clipRect(const Rect.fromLTRB(0, 0, 360, 183));
      }
      canvas.translate(x, y);
      canvas.rotate(
        -0.3 + flight * 2.4 + math.sin(flight * math.pi * 3 + i) * 0.28,
      );
      final scale = 1 - 0.25 * flight;
      canvas.scale(scale);
      _note(canvas, paint, i);
      canvas.restore();
    }

    // Wallet with a recessed opening, stitching, clasp and brass stud.
    canvas.save();
    final shake = math.sin(progress * 95) *
        (1 - _phase(progress, 0.43, 0.66)) *
        _phase(progress, 0.08, 0.15);
    canvas.translate(shake * 2.5, shake);
    paint.color = const Color(0xff604333);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(32, 153, 126, 99),
        const Radius.circular(18),
      ),
      paint,
    );
    paint.color = const Color(0xff392e26);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(42, 156, 107, 12),
        const Radius.circular(6),
      ),
      paint,
    );
    paint.color = const Color(0xffa87750);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(27, 170, 132, 88),
        const Radius.circular(16),
      ),
      paint,
    );
    paint
      ..color = const Color(0xffdab28a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 177, 118, 74),
        const Radius.circular(12),
      ),
      paint,
    );
    paint
      ..style = PaintingStyle.fill
      ..color = const Color(0xff775237);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(119, 197, 47, 31),
        const Radius.circular(9),
      ),
      paint,
    );
    paint.color = const Color(0xffefd39a);
    canvas.drawCircle(const Offset(135, 212), 4, paint);
    canvas.restore();

    // Tapered bin body and subtle vertical ribs.
    final close = Curves.easeOutCubic.transform(_phase(progress, 0.79, 0.87));
    final impact = math.sin(_phase(progress, 0.87, 0.95) * math.pi) * 3;
    canvas.save();
    canvas.translate(0, impact);
    paint.color = const Color(0xff80967f);
    canvas.drawPath(
      Path()
        ..moveTo(232, 184)
        ..lineTo(318, 184)
        ..lineTo(309, 261)
        ..quadraticBezierTo(275, 272, 241, 261)
        ..close(),
      paint,
    );
    paint
      ..color = const Color(0xffa4b49c)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final x in [253.0, 275.0, 297.0]) {
      canvas.drawLine(Offset(x, 201), Offset(x, 249), paint);
    }
    paint.style = PaintingStyle.fill;
    // Hinge at the right: open while the notes fall, then snap shut.
    canvas.translate(319, 180);
    canvas.rotate((1 - close) * 1.02);
    paint.color = const Color(0xff536c59);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-94, -9, 100, 13),
        const Radius.circular(5),
      ),
      paint,
    );
    paint.color = _dark;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-58, -19, 27, 11),
        const Radius.circular(4),
      ),
      paint,
    );
    canvas.restore();

    // A brief, quiet snap accent when the lid lands.
    final snap = _phase(progress, 0.86, 0.94);
    if (snap > 0 && snap < 1) {
      paint
        ..color = _dark.withValues(alpha: 1 - snap)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      for (var i = 0; i < 3; i++) {
        final x = 250.0 + 24 * i;
        canvas.drawLine(
          Offset(x, 160 - snap * 8),
          Offset(x + (i - 1) * 5, 151 - snap * 12),
          paint,
        );
      }
    }
    canvas.restore();
  }

  void _note(Canvas canvas, Paint paint, int index) {
    paint
      ..style = PaintingStyle.fill
      ..color =
          index.isEven ? const Color(0xff65ad73) : const Color(0xff85c780);
    const rect = Rect.fromLTWH(-29, -15, 58, 30);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      paint,
    );
    paint
      ..color = const Color(0xffd0e8b5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(4),
        const Radius.circular(2),
      ),
      paint,
    );
    canvas.drawOval(const Rect.fromLTWH(-7, -10, 14, 20), paint);
    canvas.drawLine(const Offset(-20, 0), const Offset(-13, 0), paint);
    canvas.drawLine(const Offset(13, 0), const Offset(20, 0), paint);
    paint.style = PaintingStyle.fill;
  }

  @override
  bool shouldRepaint(_WalletPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
