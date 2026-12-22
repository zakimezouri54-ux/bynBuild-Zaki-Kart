// ignore_for_file: deprecated_member_use
// material.dart مقصود للتوافق مع إصدارات Flutter الأقدم لدى المستخدم.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'track.dart';

class _Proj {
  _Proj(this.segment);
  final TrackSegment segment;
  double x1 = 0, y1 = 0, w1 = 0, x2 = 0, y2 = 0, w2 = 0;
  double scale = 0, clipY = 0, fog = 0;
  bool visible = false;
}

/// رسّام المضمار الصحراوي بأسلوب pseudo-3D.
class RacePainter extends CustomPainter {
  RacePainter(this.engine, {required Listenable repaint})
    : super(repaint: repaint);

  final RaceEngine engine;

  static const _skyTop = Color(0xFF3E7CB1);
  static const _skyMid = Color(0xFFF2C078);
  static const _skyLow = Color(0xFFF7DCA8);
  static const _sandLight = Color(0xFFE8C07A);
  static const _sandDark = Color(0xFFDDA95E);
  static const _roadLight = Color(0xFF8A7A66);
  static const _roadDark = Color(0xFF7D6E5B);
  static const _rumbleLight = Color(0xFFF3E9D2);
  static const _rumbleDark = Color(0xFFB8543F);

  @override
  void paint(Canvas canvas, Size size) {
    final track = engine.track;
    final player = engine.player;
    final w = size.width, h = size.height;
    final shakeX = engine.shake > 0
        ? math.sin(engine.raceTime * 71) * engine.shake * 4
        : 0.0;
    final shakeY = engine.shake > 0
        ? math.cos(engine.raceTime * 83) * engine.shake * 3
        : 0.0;
    canvas.save();
    canvas.translate(shakeX, shakeY);

    _drawSky(canvas, size);

    // إسقاط المقاطع القادمة (من الأقرب إلى الأبعد).
    final position = player.progress;
    final baseSegment = track.segmentAt(position);
    final basePercent = (position % Track.segmentLength) / Track.segmentLength;
    final playerSegment = track.segmentAt(position + Track.playerZ);
    final playerPercent =
        ((position + Track.playerZ) % Track.segmentLength) /
        Track.segmentLength;
    final playerY =
        playerSegment.y1 +
        (playerSegment.y2 - playerSegment.y1) * playerPercent;
    final cameraY = playerY + Track.cameraHeight + player.jumpY * 0.55;

    final projs = <_Proj>[];
    var x = 0.0;
    var dx = -(baseSegment.curve * basePercent);
    var maxY = h;
    for (var n = 0; n < Track.drawDistance; n++) {
      final seg = track.segments[(baseSegment.index + n) % track.segmentCount];
      final looped = seg.index < baseSegment.index;
      final zBase = looped ? track.length : 0.0;
      final p = _Proj(seg);
      p.clipY = maxY;
      p.fog = 1 - math.exp(-math.pow(n / Track.drawDistance, 2) * 4.2);
      _project(
        p,
        true,
        (player.offset * Track.roadWidth) - x,
        cameraY,
        position - zBase,
        size,
      );
      _project(
        p,
        false,
        (player.offset * Track.roadWidth) - x - dx,
        cameraY,
        position - zBase,
        size,
      );
      x += dx;
      dx += seg.curve;
      if (p.y2 >= p.y1 || p.y2 >= maxY) {
        projs.add(p);
        continue;
      }
      p.visible = true;
      maxY = p.y1;
      projs.add(p);
    }

    // رسم من الأبعد إلى الأقرب.
    for (var i = projs.length - 1; i >= 0; i--) {
      final p = projs[i];
      if (!p.visible) continue;
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-50, 0, w + 50, p.clipY));
      _drawSegment(canvas, size, p);
      canvas.restore();
    }
    // العناصر والسيارات من الأبعد إلى الأقرب.
    for (var i = projs.length - 1; i >= 0; i--) {
      final p = projs[i];
      if (!p.visible) continue;
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-50, 0, w + 50, p.clipY));
      if (p.segment.sprite != null) _drawSprite(canvas, size, p);
      _drawCarsInSegment(canvas, size, p);
      canvas.restore();
    }

    _drawPlayerCar(canvas, size);
    _drawDust(canvas, size);
    canvas.restore();
  }

  void _project(
    _Proj p,
    bool first,
    double cameraX,
    double cameraY,
    double cameraZ,
    Size size,
  ) {
    final seg = p.segment;
    final worldY = first ? seg.y1 : seg.y2;
    final worldZ = (seg.index + (first ? 0 : 1)) * Track.segmentLength;
    final camZ = worldZ - cameraZ;
    final scale = Track.cameraDepth / math.max(1.0, camZ);
    final sx = size.width / 2 + scale * (0 - cameraX) * size.width / 2;
    final sy = size.height / 2 - scale * (worldY - cameraY) * size.height / 2;
    final sw = scale * Track.roadWidth * size.width / 2;
    if (first) {
      p.x1 = sx;
      p.y1 = sy;
      p.w1 = sw;
      p.scale = scale;
    } else {
      p.x2 = sx;
      p.y2 = sy;
      p.w2 = sw;
    }
  }

  void _poly(Canvas canvas, List<Offset> pts, Color color) {
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawSegment(Canvas canvas, Size size, _Proj p) {
    final seg = p.segment;
    final w = size.width;
    // الأرض الرملية.
    canvas.drawRect(
      Rect.fromLTRB(0, p.y2, w, p.y1),
      Paint()..color = seg.alt ? _sandLight : _sandDark,
    );
    final r1 = p.w1 * 1.14, r2 = p.w2 * 1.14;
    // حواف الطريق.
    _poly(canvas, [
      Offset(p.x1 - r1, p.y1),
      Offset(p.x1 + r1, p.y1),
      Offset(p.x2 + r2, p.y2),
      Offset(p.x2 - r2, p.y2),
    ], seg.alt ? _rumbleLight : _rumbleDark);
    // سطح الطريق الترابي المضغوط.
    _poly(canvas, [
      Offset(p.x1 - p.w1, p.y1),
      Offset(p.x1 + p.w1, p.y1),
      Offset(p.x2 + p.w2, p.y2),
      Offset(p.x2 - p.w2, p.y2),
    ], seg.alt ? _roadLight : _roadDark);
    // خطوط المسارات.
    if (seg.alt) {
      for (final lane in const [-1 / 3, 1 / 3]) {
        final lw1 = math.max(1.0, p.w1 * 0.012);
        final lw2 = math.max(1.0, p.w2 * 0.012);
        _poly(canvas, [
          Offset(p.x1 + lane * p.w1 - lw1, p.y1),
          Offset(p.x1 + lane * p.w1 + lw1, p.y1),
          Offset(p.x2 + lane * p.w2 + lw2, p.y2),
          Offset(p.x2 + lane * p.w2 - lw2, p.y2),
        ], const Color(0xFFF7EFCE));
      }
    }
    // خط البداية/النهاية.
    if (seg.index == 0) {
      const cols = 8;
      for (var c = 0; c < cols; c++) {
        final t0 = -1 + 2 * c / cols;
        final t1 = -1 + 2 * (c + 1) / cols;
        _poly(canvas, [
          Offset(p.x1 + t0 * p.w1, p.y1),
          Offset(p.x1 + t1 * p.w1, p.y1),
          Offset(p.x2 + t1 * p.w2, p.y2),
          Offset(p.x2 + t0 * p.w2, p.y2),
        ], c.isEven ? Colors.black87 : Colors.white);
      }
    }
    if (seg.ramp) _drawRamp(canvas, p);
    // ضباب المسافة.
    if (p.fog > 0.02) {
      canvas.drawRect(
        Rect.fromLTRB(0, p.y2, w, p.y1),
        Paint()..color = _skyLow.withValues(alpha: p.fog * 0.55),
      );
    }
  }

  void _drawRamp(Canvas canvas, _Proj p) {
    // منصة قفز خشبية بعرض وسط الطريق.
    final half = 0.62;
    final baseY = p.y1;
    final topY = p.y2 - (p.y1 - p.y2) * 1.9 - p.w2 * 0.16;
    final wood = Paint()..color = const Color(0xFF9A6B3F);
    final woodDark = Paint()..color = const Color(0xFF7A5230);
    // دعامات جانبية.
    _poly(canvas, [
      Offset(p.x1 - half * p.w1, baseY),
      Offset(p.x2 - half * p.w2, topY),
      Offset(p.x2 - half * p.w2, p.y2),
    ], woodDark.color);
    _poly(canvas, [
      Offset(p.x1 + half * p.w1, baseY),
      Offset(p.x2 + half * p.w2, topY),
      Offset(p.x2 + half * p.w2, p.y2),
    ], woodDark.color);
    // سطح الألواح.
    final surface = Path()
      ..moveTo(p.x1 - half * p.w1, baseY)
      ..lineTo(p.x1 + half * p.w1, baseY)
      ..lineTo(p.x2 + half * p.w2, topY)
      ..lineTo(p.x2 - half * p.w2, topY)
      ..close();
    canvas.drawPath(surface, wood);
    // خطوط الألواح وأسهم صفراء.
    final linePaint = Paint()
      ..color = const Color(0xFF6E4A28)
      ..strokeWidth = math.max(1, p.w1 * 0.01);
    for (var i = 1; i < 5; i++) {
      final t = i / 5;
      final yA = baseY + (topY - baseY) * t;
      final xL =
          (p.x1 - half * p.w1) +
          ((p.x2 - half * p.w2) - (p.x1 - half * p.w1)) * t;
      final xR =
          (p.x1 + half * p.w1) +
          ((p.x2 + half * p.w2) - (p.x1 + half * p.w1)) * t;
      canvas.drawLine(Offset(xL, yA), Offset(xR, yA), linePaint);
    }
    final chevron = Paint()
      ..color = const Color(0xFFFFC61A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, p.w1 * 0.03);
    final midY = baseY + (topY - baseY) * 0.55;
    final midX = (p.x1 + p.x2) / 2;
    final cw = p.w1 * 0.28;
    canvas.drawPath(
      Path()
        ..moveTo(midX - cw, midY + cw * 0.35)
        ..lineTo(midX, midY - cw * 0.35)
        ..lineTo(midX + cw, midY + cw * 0.35),
      chevron,
    );
  }

  void _drawSprite(Canvas canvas, Size size, _Proj p) {
    final sprite = p.segment.sprite!;
    final destX = p.x1 + sprite.offset * p.w1;
    final baseY = p.y1;
    final unit = p.w1 * 0.5 * sprite.scale; // وحدة حجم تقريبية
    if (unit < 1.5) return;
    switch (sprite.kind) {
      case SpriteKind.cactus:
        _drawCactus(canvas, destX, baseY, unit);
      case SpriteKind.palm:
        _drawPalm(canvas, destX, baseY, unit);
      case SpriteKind.rock:
        _drawRock(canvas, destX, baseY, unit);
      case SpriteKind.sign:
        _drawSign(canvas, destX, baseY, unit, p.segment.curve > 0 ? 1 : -1);
      case SpriteKind.oasis:
        _drawOasis(canvas, destX, baseY, unit);
      case SpriteKind.bones:
        _drawBones(canvas, destX, baseY, unit);
    }
  }

  void _drawCactus(Canvas canvas, double x, double y, double u) {
    final paint = Paint()..color = const Color(0xFF3E7D44);
    final dark = Paint()..color = const Color(0xFF2F6136);
    final trunk = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - u * 0.14, y - u * 1.5, x + u * 0.14, y),
      Radius.circular(u * 0.14),
    );
    canvas.drawRRect(trunk, paint);
    // ذراعان.
    for (final s in const [-1.0, 1.0]) {
      final armY = y - u * (s < 0 ? 0.95 : 0.75);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            math.min(x, x + s * u * 0.42),
            armY - u * 0.09,
            math.max(x, x + s * u * 0.42),
            armY + u * 0.09,
          ),
          Radius.circular(u * 0.09),
        ),
        dark,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            x + s * u * 0.42 - u * 0.09,
            armY - u * 0.42,
            x + s * u * 0.42 + u * 0.09,
            armY + u * 0.09,
          ),
          Radius.circular(u * 0.09),
        ),
        paint,
      );
    }
  }

  void _drawPalm(Canvas canvas, double x, double y, double u) {
    final trunkPaint = Paint()
      ..color = const Color(0xFF8A6238)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, u * 0.13)
      ..strokeCap = StrokeCap.round;
    final top = Offset(x + u * 0.35, y - u * 1.9);
    canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + u * 0.05, y - u * 1.1, top.dx, top.dy),
      trunkPaint,
    );
    final frond = Paint()
      ..color = const Color(0xFF2E7D4F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, u * 0.09)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 7; i++) {
      final ang = math.pi * (0.05 + i * 0.15);
      final end = Offset(
        top.dx + math.cos(ang) * u * 0.95,
        top.dy - math.sin(ang) * u * 0.55 + u * 0.28,
      );
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(
            top.dx + math.cos(ang) * u * 0.6,
            top.dy - math.sin(ang) * u * 0.62,
            end.dx,
            end.dy,
          ),
        frond,
      );
    }
    canvas.drawCircle(top, u * 0.11, Paint()..color = const Color(0xFF6E4A28));
  }

  void _drawRock(Canvas canvas, double x, double y, double u) {
    _poly(canvas, [
      Offset(x - u * 0.55, y),
      Offset(x - u * 0.38, y - u * 0.5),
      Offset(x - u * 0.05, y - u * 0.72),
      Offset(x + u * 0.34, y - u * 0.55),
      Offset(x + u * 0.55, y),
    ], const Color(0xFF9C7B5A));
    _poly(canvas, [
      Offset(x - u * 0.05, y - u * 0.72),
      Offset(x + u * 0.34, y - u * 0.55),
      Offset(x + u * 0.55, y),
      Offset(x + u * 0.05, y),
    ], const Color(0xFF82664A));
  }

  void _drawSign(Canvas canvas, double x, double y, double u, int dir) {
    canvas.drawRect(
      Rect.fromLTRB(x - u * 0.05, y - u * 1.05, x + u * 0.05, y),
      Paint()..color = const Color(0xFF6E4A28),
    );
    final board = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - u * 0.42, y - u * 1.45, x + u * 0.42, y - u * 0.95),
      Radius.circular(u * 0.08),
    );
    canvas.drawRRect(board, Paint()..color = const Color(0xFFFFC61A));
    final arrow = Paint()
      ..color = Colors.black87
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, u * 0.09)
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(x - dir * u * 0.22, y - u * 1.2)
        ..lineTo(x + dir * u * 0.22, y - u * 1.2)
        ..moveTo(x + dir * u * 0.05, y - u * 1.36)
        ..lineTo(x + dir * u * 0.24, y - u * 1.2)
        ..lineTo(x + dir * u * 0.05, y - u * 1.04),
      arrow,
    );
  }

  void _drawOasis(Canvas canvas, double x, double y, double u) {
    canvas.drawOval(
      Rect.fromLTRB(x - u * 1.5, y - u * 0.32, x + u * 1.5, y),
      Paint()..color = const Color(0xFF3FA7C4),
    );
    canvas.drawOval(
      Rect.fromLTRB(x - u * 1.15, y - u * 0.26, x + u * 0.4, y - u * 0.05),
      Paint()..color = const Color(0xFF7CCBDD),
    );
    _drawPalm(canvas, x - u * 1.25, y - u * 0.1, u * 0.85);
    _drawPalm(canvas, x + u * 1.3, y - u * 0.08, u * 0.7);
    _drawPalm(canvas, x + u * 0.55, y - u * 0.16, u * 0.55);
  }

  void _drawBones(Canvas canvas, double x, double y, double u) {
    final paint = Paint()
      ..color = const Color(0xFFF1E8D2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, u * 0.08)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final bx = x - u * 0.4 + i * u * 0.26;
      canvas.drawPath(
        Path()
          ..moveTo(bx, y)
          ..quadraticBezierTo(
            bx + u * 0.05,
            y - u * 0.5,
            bx + u * 0.22,
            y - u * (0.45 - i * 0.05),
          ),
        paint,
      );
    }
  }

  void _drawCarsInSegment(Canvas canvas, Size size, _Proj p) {
    for (final r in engine.racers) {
      if (r.isPlayer) continue;
      final segIndex = engine.track.segmentAt(r.progress).index;
      if (segIndex != p.segment.index) continue;
      // تجاهل من خلف اللاعب بمسافة كبيرة (خارج مجال الرسم أصلاً).
      final rel = (r.progress - engine.player.progress) % engine.track.length;
      if (rel > Track.drawDistance * Track.segmentLength) continue;
      final percent = (r.progress % Track.segmentLength) / Track.segmentLength;
      final scale = p.scale;
      final destX =
          p.x1 +
          (p.x2 - p.x1) * percent +
          r.offset * (p.w1 + (p.w2 - p.w1) * percent);
      final destY = p.y1 + (p.y2 - p.y1) * percent;
      final carW = (p.w1 + (p.w2 - p.w1) * percent) * 0.52;
      if (carW < 4) continue;
      final jumpPx = r.jumpY * scale * size.height / 2;
      drawCar(
        canvas,
        centerX: destX,
        bottomY: destY - jumpPx,
        width: carW,
        color: Color(r.colorValue),
        tilt: r.steerVisual * 0.05,
        braking: r.braking,
        nitro: r.nitroOn,
        shadowY: destY,
        shadowScale: (1 - (r.jumpY / 900)).clamp(0.35, 1.0),
      );
    }
  }

  void _drawPlayerCar(Canvas canvas, Size size) {
    final player = engine.player;
    final w = size.width, h = size.height;
    final carW = math.min(w * 0.46, 340.0);
    final bounce = player.speed > 100
        ? math.sin(engine.raceTime * 26) * 1.6 * engine.speedPercent
        : 0.0;
    final jumpPx = player.jumpY * 0.16;
    final bottomY = h * 0.985 - jumpPx + bounce;
    final tilt =
        player.steerVisual * 0.045 +
        engine.driftAmount * player.steerVisual * 0.09;
    drawCar(
      canvas,
      centerX: w / 2 + player.steerVisual * w * 0.012,
      bottomY: bottomY,
      width: carW,
      color: Color(player.colorValue),
      tilt: tilt,
      braking: player.braking,
      nitro: player.nitroOn,
      shadowY: h * 0.985,
      shadowScale: (1 - player.jumpY / 1100).clamp(0.4, 1.0),
      detailed: true,
    );
  }

  /// نموذج سيارة نظيف مرسوم بالكود (منظر خلفي).
  static void drawCar(
    Canvas canvas, {
    required double centerX,
    required double bottomY,
    required double width,
    required Color color,
    double tilt = 0,
    bool braking = false,
    bool nitro = false,
    double? shadowY,
    double shadowScale = 1,
    bool detailed = false,
  }) {
    final u = width / 100; // وحدة
    // الظل.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, (shadowY ?? bottomY) - u * 2),
        width: width * 1.02 * shadowScale,
        height: u * 9 * shadowScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.28 * shadowScale),
    );

    canvas.save();
    canvas.translate(centerX, bottomY);
    canvas.rotate(tilt);
    canvas.translate(-centerX, -bottomY);

    final x = centerX, y = bottomY;
    final dark = Color.lerp(color, Colors.black, 0.35)!;
    final light = Color.lerp(color, Colors.white, 0.28)!;

    // لهب النيترو.
    if (nitro) {
      for (final s in const [-1.0, 1.0]) {
        final flame = Path()
          ..moveTo(x + s * u * 26 - u * 5, y - u * 7)
          ..lineTo(x + s * u * 26, y + u * 16)
          ..lineTo(x + s * u * 26 + u * 5, y - u * 7)
          ..close();
        canvas.drawPath(flame, Paint()..color = const Color(0xFF39C2FF));
        final inner = Path()
          ..moveTo(x + s * u * 26 - u * 2.4, y - u * 7)
          ..lineTo(x + s * u * 26, y + u * 8)
          ..lineTo(x + s * u * 26 + u * 2.4, y - u * 7)
          ..close();
        canvas.drawPath(inner, Paint()..color = Colors.white);
      }
    }

    // العجلات.
    final tire = Paint()..color = const Color(0xFF1B1B1F);
    final hub = Paint()..color = const Color(0xFFC9CDD4);
    for (final s in const [-1.0, 1.0]) {
      final wheel = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x + s * u * 50 - u * 11,
          y - u * 26,
          x + s * u * 50 + u * 11,
          y,
        ),
        Radius.circular(u * 6),
      );
      canvas.drawRRect(wheel, tire);
      canvas.drawCircle(Offset(x + s * u * 50, y - u * 13), u * 5.2, hub);
      canvas.drawCircle(Offset(x + s * u * 50, y - u * 13), u * 2.2, tire);
    }

    // الهيكل السفلي.
    final body = Path()
      ..moveTo(x - u * 50, y - u * 8)
      ..lineTo(x - u * 50, y - u * 30)
      ..quadraticBezierTo(x - u * 50, y - u * 42, x - u * 38, y - u * 44)
      ..lineTo(x + u * 38, y - u * 44)
      ..quadraticBezierTo(x + u * 50, y - u * 42, x + u * 50, y - u * 30)
      ..lineTo(x + u * 50, y - u * 8)
      ..quadraticBezierTo(x + u * 50, y - u * 2, x + u * 42, y - u * 2)
      ..lineTo(x - u * 42, y - u * 2)
      ..quadraticBezierTo(x - u * 50, y - u * 2, x - u * 50, y - u * 8)
      ..close();
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [light, color, dark],
      ).createShader(Rect.fromLTRB(x - u * 50, y - u * 44, x + u * 50, y));
    canvas.drawPath(body, bodyPaint);

    // المقصورة والزجاج الخلفي.
    final cabin = Path()
      ..moveTo(x - u * 36, y - u * 43)
      ..lineTo(x - u * 27, y - u * 66)
      ..quadraticBezierTo(x - u * 24, y - u * 71, x - u * 16, y - u * 71)
      ..lineTo(x + u * 16, y - u * 71)
      ..quadraticBezierTo(x + u * 24, y - u * 71, x + u * 27, y - u * 66)
      ..lineTo(x + u * 36, y - u * 43)
      ..close();
    canvas.drawPath(cabin, Paint()..color = dark);
    final glass = Path()
      ..moveTo(x - u * 30, y - u * 45)
      ..lineTo(x - u * 22, y - u * 64)
      ..quadraticBezierTo(x - u * 20, y - u * 67, x - u * 14, y - u * 67)
      ..lineTo(x + u * 14, y - u * 67)
      ..quadraticBezierTo(x + u * 20, y - u * 67, x + u * 22, y - u * 64)
      ..lineTo(x + u * 30, y - u * 45)
      ..close();
    final glassPaint = Paint()
      ..shader =
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFBFE3F2), Color(0xFF2C4A5E), Color(0xFF16262F)],
          ).createShader(
            Rect.fromLTRB(x - u * 30, y - u * 67, x + u * 30, y - u * 45),
          );
    canvas.drawPath(glass, glassPaint);

    // الجناح الخلفي.
    canvas.drawRect(
      Rect.fromLTRB(x - u * 30, y - u * 52, x - u * 24, y - u * 42),
      Paint()..color = dark,
    );
    canvas.drawRect(
      Rect.fromLTRB(x + u * 24, y - u * 52, x + u * 30, y - u * 42),
      Paint()..color = dark,
    );
    final spoiler = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - u * 44, y - u * 58, x + u * 44, y - u * 51),
      Radius.circular(u * 3),
    );
    canvas.drawRRect(spoiler, Paint()..color = const Color(0xFF22252B));

    // شريط رياضي وسطي.
    canvas.drawRect(
      Rect.fromLTRB(x - u * 6, y - u * 44, x + u * 6, y - u * 4),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // الأضواء الخلفية.
    final lightColor = braking
        ? const Color(0xFFFF2A1A)
        : const Color(0xFFC0271B);
    for (final s in const [-1.0, 1.0]) {
      final lamp = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x + s * u * 44 - u * 11,
          y - u * 38,
          x + s * u * 44 + u * 11,
          y - u * 29,
        ),
        Radius.circular(u * 3.5),
      );
      if (braking) {
        canvas.drawRRect(
          lamp.inflate(u * 3),
          Paint()..color = const Color(0xFFFF2A1A).withValues(alpha: 0.35),
        );
      }
      canvas.drawRRect(lamp, Paint()..color = lightColor);
      canvas.drawRect(
        Rect.fromLTRB(
          x + s * u * 44 - u * 11,
          y - u * 33.5,
          x + s * u * 44 + u * 11,
          y - u * 31.5,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.75),
      );
    }

    // المصد والعادم ولوحة الرقم.
    canvas.drawRect(
      Rect.fromLTRB(x - u * 46, y - u * 15, x + u * 46, y - u * 6),
      Paint()..color = const Color(0xFF22252B).withValues(alpha: 0.55),
    );
    for (final s in const [-1.0, 1.0]) {
      canvas.drawCircle(
        Offset(x + s * u * 26, y - u * 8),
        u * 4.6,
        Paint()..color = const Color(0xFF3A3F47),
      );
      canvas.drawCircle(
        Offset(x + s * u * 26, y - u * 8),
        u * 2.6,
        Paint()..color = const Color(0xFF101216),
      );
    }
    if (detailed) {
      final plate = RRect.fromRectAndRadius(
        Rect.fromLTRB(x - u * 13, y - u * 27, x + u * 13, y - u * 17),
        Radius.circular(u * 2),
      );
      canvas.drawRRect(plate, Paint()..color = Colors.white);
      final tp = TextPainter(
        text: TextSpan(
          text: 'ZAKI',
          style: TextStyle(
            color: Colors.black87,
            fontSize: u * 7.5,
            fontWeight: FontWeight.w800,
            letterSpacing: u * 0.6,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, y - u * 26.2));
    }
    canvas.restore();
  }

  void _drawDust(Canvas canvas, Size size) {
    for (final p in engine.dust) {
      final alpha = (p.life).clamp(0.0, 0.5);
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        p.size,
        Paint()..color = const Color(0xFFE4C48C).withValues(alpha: alpha),
      );
    }
  }

  void _drawSky(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h * 0.5;
    final skyRect = Rect.fromLTRB(0, 0, w, horizon + h * 0.08);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_skyTop, _skyMid, _skyLow],
          stops: [0, 0.62, 1],
        ).createShader(skyRect),
    );
    // الشمس وهالتها.
    final sunX = w * 0.78 - (engine.skyOffset % 1) * w * 0.1;
    final sunY = h * 0.16;
    canvas.drawCircle(
      Offset(sunX, sunY),
      h * 0.11,
      Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      Offset(sunX, sunY),
      h * 0.055,
      Paint()..color = const Color(0xFFFFF3C4),
    );
    // غيوم خفيفة.
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.75);
    for (var i = 0; i < 5; i++) {
      final cx = ((i * 0.27 + 0.08 - engine.skyOffset * 0.35) % 1.2) * w;
      final cy = h * (0.07 + (i % 3) * 0.055);
      final cw = w * 0.09;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: cw, height: cw * 0.32),
        cloudPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + cw * 0.3, cy + cw * 0.05),
          width: cw * 0.7,
          height: cw * 0.26,
        ),
        cloudPaint,
      );
    }
    // جبال مسطحة بعيدة (mesas) مع اختلاف منظر.
    _drawDuneLayer(
      canvas,
      size,
      horizon,
      h * 0.16,
      const Color(0xFFC98A52),
      engine.hillOffset * 0.6,
      0.9,
    );
    _drawDuneLayer(
      canvas,
      size,
      horizon + h * 0.015,
      h * 0.10,
      const Color(0xFFDCA75F),
      engine.hillOffset,
      1.7,
    );
    // أرضية رملية أساسية تحت الأفق.
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, w, h),
      Paint()..color = _sandDark,
    );
  }

  void _drawDuneLayer(
    Canvas canvas,
    Size size,
    double baseY,
    double amp,
    Color color,
    double offset,
    double freq,
  ) {
    final w = size.width;
    final path = Path()..moveTo(0, baseY);
    for (var px = 0.0; px <= w; px += 8) {
      final t = px / w;
      final y =
          baseY -
          amp *
              (0.45 +
                  0.35 * math.sin((t * freq + offset) * math.pi * 2) +
                  0.2 *
                      math.sin((t * freq * 2.7 + offset * 1.6) * math.pi * 2));
      path.lineTo(px, y);
    }
    path
      ..lineTo(w, baseY + 2)
      ..lineTo(0, baseY + 2)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant RacePainter oldDelegate) =>
      oldDelegate.engine != engine;
}

/// خريطة مصغرة للمضمار مع مواضع المتسابقين.
class MinimapPainter extends CustomPainter {
  MinimapPainter(this.engine, {required Listenable repaint})
    : super(repaint: repaint);
  final RaceEngine engine;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = engine.track.minimapPoints;
    if (pts.length < 2) return;
    Offset map(Offset p) =>
        Offset(6 + p.dx * (size.width - 12), 6 + p.dy * (size.height - 12));
    final path = Path()..moveTo(map(pts.first).dx, map(pts.first).dy);
    for (final p in pts.skip(1)) {
      path.lineTo(map(p).dx, map(p).dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );
    for (final r in engine.racers) {
      final frac = ((r.progress % engine.track.length) / engine.track.length)
          .clamp(0.0, 0.9999);
      final idx = (frac * pts.length).floor();
      final pos = map(pts[idx]);
      canvas.drawCircle(
        pos,
        r.isPlayer ? 5 : 4,
        Paint()..color = r.isPlayer ? Colors.white : Color(r.colorValue),
      );
      canvas.drawCircle(
        pos,
        r.isPlayer ? 5 : 4,
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => false;
}
