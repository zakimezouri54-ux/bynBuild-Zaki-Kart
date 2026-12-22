import 'dart:math' as math;

import 'track.dart';

class InputState {
  bool left = false;
  bool right = false;
  bool gas = false;
  bool brake = false;
  bool nitro = false;
  bool drift = false;

  /// -1 يسار، +1 يمين. اليمين موجب دائماً = يمين الشاشة.
  double get steer => (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0);
}

enum RacePhase { countdown, racing, finished }

class Racer {
  Racer({
    required this.id,
    required this.name,
    required this.colorValue,
    this.isPlayer = false,
    this.isRemote = false,
    this.skill = 0.95,
  });

  final String id;
  String name;
  int colorValue;
  final bool isPlayer;
  final bool isRemote;
  final double skill;

  /// التقدم الكلي على المضمار بوحدات العالم (يشمل اللفات).
  double progress = 0;

  /// الإزاحة الجانبية: -1 حافة يسار، +1 حافة يمين.
  double offset = 0;
  double speed = 0;
  double jumpY = 0;
  double jumpV = 0;
  bool finished = false;
  double? finishTime;
  double steerVisual = 0;
  bool braking = false;
  bool nitroOn = false;
  int prevSegmentIndex = 0;

  // حالة مستهدفة للاعب البعيد (لعب جماعي) للاستيفاء.
  double remoteProgress = 0;
  double remoteOffset = 0;
  double remoteSpeed = 0;
  double remoteJumpY = 0;
  double remoteAge = 99;

  int lapOf(double trackLength) =>
      (progress / trackLength).floor().clamp(0, Track.totalLaps - 1) + 1;
}

class DustParticle {
  DustParticle(this.x, this.y, this.vx, this.vy, this.life, this.size);
  double x, y, vx, vy, life, size;
}

/// محرك السباق: فيزياء وذكاء اصطناعي ولفات ومراكز. نقي وقابل للاختبار.
class RaceEngine {
  RaceEngine({required this.track, required List<Racer> racers})
    : racers = racers,
      player = racers.firstWhere((r) => r.isPlayer);

  final Track track;
  final List<Racer> racers;
  final Racer player;

  static const double maxSpeed = Track.segmentLength * 27; // 5400 وحدة/ث
  static const double nitroMaxSpeed = maxSpeed * 1.28;
  static const double accel = maxSpeed / 4.6;
  static const double braking = -maxSpeed / 1.15;
  static const double decel = -maxSpeed / 7;
  static const double offRoadDecel = -maxSpeed / 1.6;
  static const double offRoadLimit = maxSpeed * 0.32;
  static const double centrifugal = 0.31;
  static const double gravity = 2700;

  RacePhase phase = RacePhase.countdown;
  double countdown = 3.999;
  double raceTime = 0;
  double nitro = 0.55;
  double driftAmount = 0;
  double skyOffset = 0;
  double hillOffset = 0;
  double shake = 0;
  double wheelAngle = 0;
  bool remoteConnected = true;

  final List<double> lapTimes = [];
  double _lapStartTime = 0;
  int _lapsCompleted = 0;
  final List<DustParticle> dust = [];
  final math.Random _rng = math.Random(7);

  /// هل يتحكم المضيف بالذكاء الاصطناعي؟ الضيف يستقبل حالته من الشبكة.
  bool simulateAi = true;

  double get speedKmh => player.speed / maxSpeed * 238;
  double get speedPercent => (player.speed / maxSpeed).clamp(0.0, 1.3);
  int get currentLap => player.lapOf(track.length);
  double? get bestLap => lapTimes.isEmpty ? null : lapTimes.reduce(math.min);
  double get currentLapTime => raceTime - _lapStartTime;

  int get playerPosition {
    final sorted = [...racers]
      ..sort((a, b) => b.progress.compareTo(a.progress));
    return sorted.indexOf(player) + 1;
  }

  List<Racer> get standings {
    final sorted = [...racers]
      ..sort((a, b) {
        if (a.finished && b.finished) {
          return (a.finishTime ?? 0).compareTo(b.finishTime ?? 0);
        }
        if (a.finished) return -1;
        if (b.finished) return 1;
        return b.progress.compareTo(a.progress);
      });
    return sorted;
  }

  /// سرعة التوجيه الجانبية. موجب = نحو يمين الشاشة قطعاً.
  static double lateralSpeed(
    double steer,
    double speedPercent, {
    bool drifting = false,
    bool airborne = false,
  }) {
    var rate = 0.55 + 1.45 * speedPercent.clamp(0.0, 1.0);
    if (drifting) rate *= 1.55;
    if (airborne) rate *= 0.35;
    return steer * rate;
  }

  void reset() {
    phase = RacePhase.countdown;
    countdown = 3.999;
    raceTime = 0;
    nitro = 0.55;
    driftAmount = 0;
    lapTimes.clear();
    _lapStartTime = 0;
    _lapsCompleted = 0;
    dust.clear();
    // شبكة انطلاق متدرجة خلف خط البداية.
    for (var i = 0; i < racers.length; i++) {
      final r = racers[i];
      r.progress = -i * Track.segmentLength * 2.2 - Track.playerZ;
      r.offset = (i % 2 == 0) ? -0.42 : 0.42;
      r.speed = 0;
      r.jumpY = 0;
      r.jumpV = 0;
      r.finished = false;
      r.finishTime = null;
      r.remoteProgress = r.progress;
      r.remoteOffset = r.offset;
      r.prevSegmentIndex = track.segmentAt(r.progress).index;
    }
    // اللاعب في الخلف ليطارد المنافسين.
    player.progress =
        -racers.length * Track.segmentLength * 2.2 - Track.playerZ;
    player.offset = 0;
  }

  void update(double dt, InputState input) {
    if (phase == RacePhase.countdown) {
      countdown -= dt;
      if (countdown <= 0) {
        countdown = 0;
        phase = RacePhase.racing;
      }
      _updateDust(dt);
      return;
    }
    if (phase == RacePhase.finished) {
      // تباطؤ تدريجي بعد خط النهاية.
      player.speed = math.max(0, player.speed + decel * dt);
      player.progress += player.speed * dt;
      _updateDust(dt);
      return;
    }

    raceTime += dt;
    final playerSegment = track.segmentAt(player.progress + Track.playerZ);
    final sp = speedPercent;
    final airborne = player.jumpY > 0;

    // --- التوجيه (يمين = يمين) ---
    final steer = input.steer;
    final drifting = input.drift && player.speed > maxSpeed * 0.35 && !airborne;
    driftAmount += ((drifting ? steer.abs() : 0) - driftAmount) * dt * 6;
    player.offset +=
        lateralSpeed(steer, sp, drifting: drifting, airborne: airborne) * dt;
    // قوة الطرد المركزي تدفع عكس اتجاه المنعطف.
    if (!airborne) {
      player.offset -= playerSegment.curve * sp * sp * centrifugal * dt * 2;
    }
    player.offset = player.offset.clamp(-2.4, 2.4);
    player.steerVisual += (steer - player.steerVisual) * dt * 10;

    // --- السرعة ---
    final offRoad = player.offset.abs() > 1.02 && !airborne;
    final wantNitro = input.nitro && nitro > 0.01 && input.gas;
    player.nitroOn = wantNitro;
    if (wantNitro) nitro = math.max(0, nitro - dt * 0.34);
    if (drifting && steer != 0) nitro = math.min(1, nitro + dt * 0.13);
    nitro = math.min(1, nitro + dt * 0.012);

    final topSpeed = wantNitro ? nitroMaxSpeed : maxSpeed;
    if (input.gas) {
      player.speed += accel * (wantNitro ? 1.7 : 1.0) * dt;
    } else if (input.brake) {
      player.speed += braking * dt;
    } else {
      player.speed += decel * dt;
    }
    if (input.brake && player.speed < 1) {
      // رجوع للخلف ببطء.
      player.speed = math.max(
        player.speed + braking * 0.35 * dt,
        -maxSpeed * 0.14,
      );
    }
    if (drifting) player.speed += decel * 0.55 * dt;
    if (offRoad && player.speed > offRoadLimit) {
      player.speed += offRoadDecel * dt;
    }
    player.speed = player.speed.clamp(-maxSpeed * 0.14, topSpeed);
    player.braking = input.brake;
    player.progress += player.speed * dt;
    wheelAngle += player.speed * dt / 90;

    _updateJump(player, dt);
    _checkRamp(player);
    _checkObstacle(player);

    // اهتزاز خارج الطريق وعند السرعة.
    shake = offRoad
        ? math.min(1, player.speed / maxSpeed) * 0.9
        : (wantNitro ? 0.25 : 0);

    // غبار.
    if ((offRoad || drifting) && player.speed > maxSpeed * 0.15) {
      _emitDust(offRoad ? 3 : 2);
    }

    // --- المنافسون ---
    for (final r in racers) {
      if (r.isPlayer) continue;
      if (r.isRemote) {
        _updateRemote(r, dt);
      } else if (simulateAi) {
        _updateAi(r, dt);
      } else {
        _updateRemote(r, dt); // حالة آليين قادمة من المضيف
      }
    }

    _collisions(dt);

    // خلفية متحركة مع المنعطفات.
    skyOffset += playerSegment.curve * sp * dt * 0.012;
    hillOffset += playerSegment.curve * sp * dt * 0.03;

    // --- اللفات والنهاية ---
    final lapsDone = (player.progress / track.length).floor();
    if (lapsDone > _lapsCompleted && player.progress > 0) {
      _lapsCompleted = lapsDone;
      lapTimes.add(raceTime - _lapStartTime);
      _lapStartTime = raceTime;
      if (_lapsCompleted >= Track.totalLaps) {
        player.finished = true;
        player.finishTime = raceTime;
        phase = RacePhase.finished;
      }
    }
    for (final r in racers) {
      if (!r.finished && r.progress >= Track.totalLaps * track.length) {
        r.finished = true;
        r.finishTime ??= raceTime;
      }
    }

    _updateDust(dt);
  }

  void _updateJump(Racer r, double dt) {
    if (r.jumpY > 0 || r.jumpV > 0) {
      r.jumpV -= gravity * dt;
      r.jumpY += r.jumpV * dt;
      if (r.jumpY <= 0) {
        r.jumpY = 0;
        r.jumpV = 0;
        if (r.isPlayer) {
          shake = 0.8;
          _emitDust(6);
        }
      }
    }
  }

  void _checkRamp(Racer r) {
    final seg = track.segmentAt(r.progress + Track.playerZ);
    if (seg.index != r.prevSegmentIndex) {
      if (seg.ramp &&
          r.jumpY == 0 &&
          r.speed > maxSpeed * 0.34 &&
          r.offset.abs() < 0.62) {
        r.jumpV = 950 + (r.speed / maxSpeed) * 1050;
        r.jumpY = 1;
      }
      r.prevSegmentIndex = seg.index;
    }
  }

  void _checkObstacle(Racer r) {
    if (r.jumpY > 120) return;
    final seg = track.segmentAt(r.progress + Track.playerZ);
    final obs = seg.obstacleOffset;
    if (obs != null && (r.offset - obs).abs() < 0.24 && r.speed > 0) {
      r.speed *= 0.42;
      r.offset += (r.offset < obs ? -0.3 : 0.3);
      if (r.isPlayer) {
        shake = 1;
        _emitDust(8);
      }
    }
  }

  void _updateAi(Racer r, double dt) {
    // أقصى انحناء قادم لتحديد سرعة آمنة.
    var maxCurve = 0.0;
    final base = track.segmentAt(r.progress).index;
    for (var i = 4; i < 18; i++) {
      final c = track.segments[(base + i) % track.segmentCount].curve.abs();
      if (c > maxCurve) maxCurve = c;
    }
    var target = maxSpeed * r.skill * (1 - math.min(0.46, maxCurve * 0.062));
    // موازنة مطاطية خفيفة لإبقاء السباق مشوقاً.
    final gap = player.progress - r.progress;
    if (gap > track.length * 0.12) target *= 1.045;
    if (gap < -track.length * 0.12) target *= 0.965;

    if (r.speed < target) {
      r.speed = math.min(target, r.speed + accel * 0.82 * dt);
    } else {
      r.speed = math.max(target, r.speed + braking * 0.7 * dt);
    }
    r.braking = r.speed > target + 200;
    r.progress += r.speed * dt;

    // خط قيادة: داخل المنعطف مع تموّج طبيعي وتفادي من أمامه.
    final aheadCurve = track.segments[(base + 10) % track.segmentCount].curve;
    var targetOffset =
        (-aheadCurve * 0.09).clamp(-0.62, 0.62) +
        math.sin(raceTime * 0.55 + r.skill * 40) * 0.22;
    for (final other in racers) {
      if (identical(other, r)) continue;
      final dz = other.progress - r.progress;
      if (dz > 0 &&
          dz < Track.segmentLength * 3 &&
          (other.offset - r.offset).abs() < 0.4) {
        targetOffset = (r.offset <= other.offset ? -0.72 : 0.72);
      }
    }
    final diff = targetOffset - r.offset;
    r.offset += diff.clamp(-1, 1) * dt * 0.85;
    r.steerVisual = diff.clamp(-1, 1).toDouble();
    _updateJump(r, dt);
    _checkRamp(r);
    _checkObstacle(r);
  }

  void _updateRemote(Racer r, double dt) {
    r.remoteAge += dt;
    // تنبؤ بالحركة ثم استيفاء ناعم نحو الحالة المستلمة.
    final predicted = r.remoteProgress + r.remoteSpeed * r.remoteAge;
    final k = 1 - math.exp(-dt * 10);
    r.progress += (predicted - r.progress) * k;
    r.offset += (r.remoteOffset - r.offset) * k;
    r.speed = r.remoteSpeed;
    r.jumpY += (r.remoteJumpY - r.jumpY) * (1 - math.exp(-dt * 14));
  }

  /// تطبيق حالة قادمة من الشبكة على متسابق بعيد أو آلي عند الضيف.
  void applyRemoteState(
    String id,
    double progress,
    double offset,
    double speed,
    double jumpY,
    bool finished,
  ) {
    for (final r in racers) {
      if (r.id == id) {
        r.remoteProgress = progress;
        r.remoteOffset = offset;
        r.remoteSpeed = speed;
        r.remoteJumpY = jumpY;
        r.remoteAge = 0;
        if (finished && !r.finished) {
          r.finished = true;
          r.finishTime ??= raceTime;
        }
      }
    }
  }

  void _collisions(double dt) {
    for (var i = 0; i < racers.length; i++) {
      for (var j = i + 1; j < racers.length; j++) {
        final a = racers[i], b = racers[j];
        if (a.jumpY > 150 || b.jumpY > 150) continue;
        final dz = (a.progress - b.progress).abs();
        final dx = (a.offset - b.offset).abs();
        if (dz < Track.segmentLength * 0.85 && dx < 0.34) {
          final push = (0.34 - dx) * 0.5 + 0.02;
          final dir = a.offset <= b.offset ? -1.0 : 1.0;
          if (!a.isRemote) a.offset += dir * push;
          if (!b.isRemote) b.offset -= dir * push;
          final slower = math.min(a.speed, b.speed);
          if (!a.isRemote && a.speed > slower) {
            a.speed = slower + (a.speed - slower) * 0.35;
          }
          if (!b.isRemote && b.speed > slower) {
            b.speed = slower + (b.speed - slower) * 0.35;
          }
          if (a.isPlayer || b.isPlayer) {
            shake = math.max(shake, 0.65);
            _emitDust(4);
          }
        }
      }
    }
  }

  void _emitDust(int n) {
    for (var i = 0; i < n; i++) {
      if (dust.length > 90) return;
      dust.add(
        DustParticle(
          0.5 + (_rng.nextDouble() - 0.5) * 0.16,
          0.93 + _rng.nextDouble() * 0.03,
          (_rng.nextDouble() - 0.5) * 0.22,
          -0.05 - _rng.nextDouble() * 0.12,
          0.55 + _rng.nextDouble() * 0.5,
          6 + _rng.nextDouble() * 16,
        ),
      );
    }
  }

  void _updateDust(double dt) {
    for (final p in dust) {
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.size += dt * 26;
    }
    dust.removeWhere((p) => p.life <= 0);
  }
}
