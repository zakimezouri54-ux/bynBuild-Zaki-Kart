import 'dart:math' as math;
import 'dart:ui';

/// أنواع عناصر الزينة على جانبي المضمار.
enum SpriteKind { cactus, palm, rock, sign, oasis, bones }

class TrackSprite {
  const TrackSprite(this.kind, this.offset, this.scale);
  final SpriteKind kind;

  /// الإزاحة الجانبية بوحدات نصف عرض الطريق (1 = حافة الطريق).
  final double offset;
  final double scale;
}

class TrackSegment {
  TrackSegment({
    required this.index,
    required this.curve,
    required this.y1,
    required this.y2,
    required this.alt,
  });

  final int index;

  /// موجب = منعطف لليمين، سالب = منعطف لليسار.
  final double curve;
  final double y1;
  final double y2;

  /// لون متناوب لشرائط الطريق والأرض.
  final bool alt;

  bool ramp = false;
  TrackSprite? sprite;

  /// عائق على حافة الطريق (إزاحته الجانبية) إن وجد.
  double? obstacleOffset;
}

/// مضمار صحراوي ملتوي بأسلوب pseudo-3D (مقاطع متتالية).
class Track {
  Track._(this.segments, this.rampIndices, this.minimapPoints);

  static const double segmentLength = 200;
  static const double roadWidth = 2000; // نصف عرض الطريق بوحدات العالم
  static const double cameraHeight = 1050;
  static const double cameraDepth = 0.84;
  static const double playerZ = cameraHeight * cameraDepth;
  static const int drawDistance = 170;
  static const int totalLaps = 3;

  final List<TrackSegment> segments;
  final List<int> rampIndices;

  /// نقاط مخطط المضمار للخريطة المصغرة (مُطبَّعة داخل 0..1).
  final List<Offset> minimapPoints;

  int get segmentCount => segments.length;
  double get length => segmentCount * segmentLength;

  TrackSegment segmentAt(double z) {
    final i = ((z / segmentLength).floor()) % segmentCount;
    return segments[i < 0 ? i + segmentCount : i];
  }

  static double _easeInOut(double a, double b, double t) =>
      a + (b - a) * (-math.cos(t * math.pi) / 2 + 0.5);
  static double _easeIn(double a, double b, double t) => a + (b - a) * t * t;
  static double _easeOut(double a, double b, double t) =>
      a + (b - a) * (1 - (1 - t) * (1 - t));

  factory Track.build() {
    final segments = <TrackSegment>[];

    double lastY() => segments.isEmpty ? 0 : segments.last.y2;

    void addSegment(double curve, double y) {
      final n = segments.length;
      segments.add(
        TrackSegment(
          index: n,
          curve: curve,
          y1: lastY(),
          y2: y,
          alt: (n ~/ 3) % 2 == 0,
        ),
      );
    }

    /// enter/hold/leave بعدد المقاطع، curve قوة المنعطف،
    /// hill تغيّر الارتفاع بوحدات segmentLength.
    void addRoad(
      int enter,
      int hold,
      int leave,
      double curve,
      double hill, {
      double? endHeight,
    }) {
      final startY = lastY();
      final endY = endHeight ?? startY + hill * segmentLength;
      final total = enter + hold + leave;
      for (var n = 0; n < enter; n++) {
        addSegment(
          _easeIn(0, curve, n / enter),
          _easeInOut(startY, endY, n / total),
        );
      }
      for (var n = 0; n < hold; n++) {
        addSegment(curve, _easeInOut(startY, endY, (enter + n) / total));
      }
      for (var n = 0; n < leave; n++) {
        addSegment(
          _easeOut(curve, 0, n / leave),
          _easeInOut(startY, endY, (enter + hold + n) / total),
        );
      }
    }

    void straight(int n, [double hill = 0]) => addRoad(n, n, n, 0, hill);

    // بناء المضمار: مستقيمات ومنعطفات ومرتفعات متنوعة.
    straight(14); // خط البداية
    addRoad(16, 16, 16, 2, 6); // يمين سهل صعود
    straight(10, -3);
    addRoad(18, 18, 18, -4, 0); // يسار متوسط
    addRoad(15, 15, 15, 6, 9); // يمين حاد صعود
    straight(12, -6);
    addRoad(14, 14, 14, -3, 4); // S يسار
    addRoad(14, 14, 14, 3, -4); // S يمين
    straight(14, -12); // نزول طويل
    addRoad(18, 18, 18, 4, 5); // يمين متوسط
    addRoad(15, 15, 15, -6, 7); // يسار حاد صعود
    straight(10, -4);
    addRoad(16, 16, 16, -2, -5); // يسار سهل نزول
    addRoad(12, 12, 12, 5, 3); // يمين قوي
    // العودة إلى ارتفاع البداية لإغلاق الحلقة بسلاسة.
    addRoad(16, 16, 16, 0, 0, endHeight: 0);

    final count = segments.length;

    // 3 منصات قفز خشبية موزعة على المضمار.
    final ramps = <int>[
      (count * 0.20).round(),
      (count * 0.52).round(),
      (count * 0.83).round(),
    ];
    for (final r in ramps) {
      segments[r].ramp = true;
    }

    // زينة صحراوية حتمية (بذرة ثابتة) على الجانبين.
    final rng = math.Random(20261222);
    for (var i = 8; i < count; i++) {
      final seg = segments[i];
      if (seg.ramp) continue;
      final roll = rng.nextDouble();
      final side = rng.nextBool() ? 1.0 : -1.0;
      if (roll < 0.16) {
        seg.sprite = TrackSprite(
          SpriteKind.cactus,
          side * (1.7 + rng.nextDouble() * 1.6),
          0.8 + rng.nextDouble() * 0.7,
        );
      } else if (roll < 0.24) {
        seg.sprite = TrackSprite(
          SpriteKind.rock,
          side * (1.6 + rng.nextDouble() * 2.2),
          0.7 + rng.nextDouble() * 1.1,
        );
      } else if (roll < 0.30) {
        seg.sprite = TrackSprite(
          SpriteKind.palm,
          side * (1.9 + rng.nextDouble() * 1.8),
          0.9 + rng.nextDouble() * 0.6,
        );
      } else if (roll < 0.33) {
        seg.sprite = TrackSprite(
          SpriteKind.bones,
          side * 1.5,
          0.7 + rng.nextDouble() * 0.4,
        );
      }
      // لافتات تحذير قبل المنعطفات الحادة.
      if (seg.curve.abs() >= 5 && i % 9 == 0) {
        seg.sprite = TrackSprite(
          SpriteKind.sign,
          (seg.curve > 0 ? -1.45 : 1.45),
          1.0,
        );
      }
      // عوائق صخرية نادرة على حافة الطريق.
      if (i % 47 == 23) {
        seg.obstacleOffset = (i % 94 == 23) ? 0.92 : -0.92;
        seg.sprite = TrackSprite(SpriteKind.rock, seg.obstacleOffset!, 0.55);
      }
    }
    // واحة كبيرة في منتصف المضمار تقريباً.
    final oasisIndex = (count * 0.58).round();
    segments[oasisIndex].sprite = const TrackSprite(
      SpriteKind.oasis,
      -3.6,
      1.6,
    );
    segments[oasisIndex + 6].sprite = const TrackSprite(
      SpriteKind.palm,
      2.4,
      1.3,
    );

    // مخطط الخريطة المصغرة من تكامل المنعطفات مع إغلاق الحلقة.
    final raw = <Offset>[];
    var heading = -math.pi / 2;
    var px = 0.0, py = 0.0;
    for (final seg in segments) {
      raw.add(Offset(px, py));
      heading += seg.curve * 0.0019;
      px += math.cos(heading);
      py += math.sin(heading);
    }
    // توزيع خطأ الإغلاق على النقاط حتى تلتقي النهاية بالبداية.
    final errX = px, errY = py;
    final closed = <Offset>[
      for (var i = 0; i < raw.length; i++)
        Offset(
          raw[i].dx - errX * i / raw.length,
          raw[i].dy - errY * i / raw.length,
        ),
    ];
    var minX = double.infinity, maxX = -double.infinity;
    var minY = double.infinity, maxY = -double.infinity;
    for (final p in closed) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    final spanX = math.max(1.0, maxX - minX);
    final spanY = math.max(1.0, maxY - minY);
    final minimap = <Offset>[
      for (final p in closed)
        Offset((p.dx - minX) / spanX, (p.dy - minY) / spanY),
    ];

    return Track._(segments, ramps, minimap);
  }
}
