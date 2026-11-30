/// YIKIM EKİBİ — Sapanla Kule Yıkma (PB-048'de baştan yazıldı).
///
/// Yıkım fiziği — sürükle-bırak. Eski sürüm ("dönen nişanlayıcıya dokun")
/// hem FIRLAT'ın kopyasıydı hem de matematiksel olarak kazanılamazdı.
/// Yenisi: parmağın bastığın yerden GERİYE çek; çekme vektörü ters yönde
/// fırlatma hızı verir (yön + güç). Gülle yerçekimiyle uçar, kuleye çarptığı
/// bloğu iter; itilen blok komşularına çarpar, altından dayanak kalkan bloklar
/// düşer — zincirleme çöküş. Kazanma: devrilen blok ≥ gerekli (kulenin yarısı).
/// Mermi bitince kalkan 2 mermi verir, yoksa kayıp. Sürükleme olmadan hiçbir
/// şey olmaz (pasif ve rastgele dokunuş kazandıramaz).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Çekme mesafesi (px) → fırlatma hızı (px/s) katsayısı.
const double kWreckPullK = 7;

class TowerBlock {
  double x, y; // merkez
  final double w, h;
  final int hue;
  double vx = 0, vy = 0, rot = 0, vr = 0;
  bool falling = false; // hareket hâlinde
  bool gone = false; // ekrandan çıktı
  bool counted = false; // devrildi olarak sayıldı
  TowerBlock(this.x, this.y, this.w, this.h, this.hue);
  bool get still => !falling && !gone;
  Rect get rect => Rect.fromCenter(center: Offset(x, y), width: w, height: h);
}

class WreckBall {
  double x, y, vx, vy;
  WreckBall(this.x, this.y, this.vx, this.vy);
}

class WreckDust {
  double x, y, vx, vy, life;
  final int hue;
  WreckDust(this.x, this.y, this.vx, this.vy, this.hue) : life = 0;
}

class WreckingCrewGame implements MiniGame, DragGame {
  @override
  GameKind get kind => GameKind.wreckingCrew;

  static const double _gravity = 1500; // px/s² (scale ile çarpılır)
  static const double _vMax = 950; // hız tavanı (scale ile)

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  final List<TowerBlock> blocks = [];
  WreckBall? ball;
  final List<WreckDust> dusts = [];
  Offset? dragStart, dragNow;
  int shots = 3, required = 1, toppled = 0;
  double time = 0, flash = 0, shake = 0;
  double _winAt = -1, _lastHit = -9;
  int _perfects = 0, _combo = 0, _shields = 1, _chain = 0;
  bool _over = false, _reached = false;
  final math.Random _rnd = math.Random();

  @override
  int get score => toppled;
  @override
  int get target => required;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  double get groundY => h * 0.8;
  Offset get anchor => Offset(w * 0.16, groundY - 56 * scale);
  double get blockW => math.min(w * 0.115, 46 * scale);
  double get towerX => w * 0.68;

  /// Atış yok, sürükleme yok, her blok yerinde (ya da gitmiş).
  bool get settled =>
      ball == null && dragStart == null && blocks.every((b) => b.still || b.gone);

  @override
  void resize(double vw, double vh) {
    w = math.max(300, vw);
    h = math.max(480, vh);
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
  }

  @override
  void start(LevelDef def,
      {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    _host = host;
    _shields = shields;
    _perfects = 0;
    _combo = 0;
    _chain = 0;
    _over = false;
    _reached = false;
    time = 0;
    flash = 0;
    shake = 0;
    _winAt = -1;
    _lastHit = -9;
    toppled = 0;
    dragStart = null;
    dragNow = null;
    ball = null;
    blocks.clear();
    dusts.clear();
    // kule ve mermi: hedefe ULAŞILABİLİR ölçek (eski sürümde 3 mermiyle en
    // fazla 9–11 blok devriliyordu, hedef 12–29'du)
    final rows = (4 + def.stage).clamp(4, 7);
    shots = 3 + ((def.target - 10) ~/ 7).clamp(0, 3);
    final bw = blockW;
    final hues = def.theme.hues;
    for (var r = 0; r < rows; r++) {
      final off = r.isOdd ? bw / 2 : 0.0;
      for (var c = -1; c <= 1; c++) {
        blocks.add(TowerBlock(towerX + c * bw + off, groundY - bw / 2 - r * bw,
            bw - 1.5, bw - 1.5, hues[(r + c + hues.length) % hues.length]));
      }
    }
    required = (blocks.length * 0.5).round();
    host.playSound('start');
  }

  /* ------------------------- DragGame ------------------------- */

  @override
  void onDragStart(Offset local) {
    if (_over || ball != null || shots <= 0) return;
    dragStart = local;
    dragNow = local;
    _host?.haptic(4);
  }

  @override
  void onDragMove(Offset local) {
    if (dragStart != null) dragNow = local;
  }

  @override
  void onDragEnd() {
    final s = dragStart, e = dragNow;
    dragStart = null;
    dragNow = null;
    if (_over || s == null || e == null) return;
    final pull = s - e;
    if (pull.distance < 14) return; // çok kısa çekme: atış iptal
    var v = pull * kWreckPullK;
    final cap = _vMax * scale;
    if (v.distance > cap) v = v * (cap / v.distance);
    ball = WreckBall(anchor.dx, anchor.dy, v.dx, v.dy);
    shots--;
    _chain = 0;
    _combo = 0;
    _host?.playSound('place');
    _host?.haptic(10);
  }

  /// Kısa dokunuş: sürükleme yok, bir şey olmaz.
  @override
  void onTap(Offset local) {}

  /* ------------------------- tick ------------------------- */

  void _topple(TowerBlock b, double vx, double vy) {
    if (!b.still || b.counted) return;
    b.counted = true;
    b.falling = true;
    b.vx = vx;
    b.vy = vy;
    b.vr = (vx == 0 ? (_rnd.nextBool() ? 1 : -1) * 1.5 : vx * 0.004) + (_rnd.nextDouble() - .5);
    toppled++;
    _chain++;
    _combo = math.max(_combo, _chain);
    _dust(b.x, b.y, b.hue, 4);
    shake = math.max(shake, 7);
    if (time - _lastHit > 0.05) {
      _lastHit = time;
      _host?.playSound('crit');
      _host?.haptic(8);
    }
    if (toppled >= required && _winAt < 0) {
      // çöküşü izlet: 1.1 sn sonra kazanma
      _winAt = time + 1.1;
      if (shots > 0) _perfects++;
      flash = 0.2;
    }
  }

  void _dust(double x, double y, int hue, int n) {
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * 2 * math.pi;
      final sp = (40 + _rnd.nextDouble() * 120) * scale;
      dusts.add(WreckDust(x, y, math.cos(a) * sp, math.sin(a) * sp - 60 * scale, hue));
    }
  }

  /// Altında dayanak (yer ya da duran blok) var mı.
  bool _supported(TowerBlock b) {
    if (b.y + b.h / 2 >= groundY - 2) return true;
    for (final o in blocks) {
      if (o == b || !o.still) continue;
      final dy = o.y - b.y, dx = (o.x - b.x).abs();
      if (dy > b.h * 0.5 && dy < b.h * 1.6 && dx < b.w * 0.8) return true;
    }
    return false;
  }

  bool _hits(WreckBall ball, TowerBlock b) {
    final r = b.rect;
    final nx = ball.x.clamp(r.left, r.right), ny = ball.y.clamp(r.top, r.bottom);
    final dx = ball.x - nx, dy = ball.y - ny;
    return dx * dx + dy * dy < 12 * 12 * scale * scale;
  }

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 55);
    final g = _gravity * scale;

    // gülle
    final b = ball;
    if (b != null) {
      b.vy += g * dt;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      if (b.y >= groundY) {
        _dust(b.x, groundY, _def.theme.glow, 6);
        ball = null;
      } else if (b.x < -60 || b.x > w + 60) {
        ball = null;
      } else {
        for (final blk in blocks) {
          if (!blk.still) continue;
          if (_hits(b, blk)) {
            _topple(blk, b.vx * 0.9, b.vy * 0.4 - 120 * scale);
            _dust(b.x, b.y, _def.theme.glow, 6);
            shake = 18;
            ball = null;
            break;
          }
        }
      }
    }

    // düşen bloklar: yerçekimi + zemin + komşu çarpışması
    for (final blk in blocks) {
      if (!blk.falling || blk.gone) continue;
      blk.vy += g * 0.9 * dt;
      blk.x += blk.vx * dt;
      blk.y += blk.vy * dt;
      blk.rot += blk.vr * dt;
      if (blk.x < -90 || blk.x > w + 90) {
        blk.gone = true;
        continue;
      }
      if (blk.y + blk.h / 2 > groundY) {
        blk.y = groundY - blk.h / 2;
        if (blk.vy > 90) _dust(blk.x, groundY, blk.hue, 2);
        blk.vy = blk.vy.abs() < 60 ? 0 : -blk.vy * 0.22;
        blk.vx *= 0.5;
        blk.vr *= 0.5;
      }
      final speed = math.sqrt(blk.vx * blk.vx + blk.vy * blk.vy);
      if (speed > 90) {
        for (final o in blocks) {
          if (!o.still) continue;
          final dx = o.x - blk.x, dy = o.y - blk.y;
          if (dx * dx + dy * dy < blk.w * blk.w * 1.05) {
            _topple(o, blk.vx * 0.75, blk.vy * 0.3 - 40 * scale);
          }
        }
      } else if (blk.vy == 0 && blk.vx.abs() < 8) {
        blk.vx = 0;
        blk.vr = 0;
        blk.falling = false; // yere yerleşti
      }
    }

    // destek: altından dayanak kalkan duran bloklar düşer (zincirleme çöküş)
    for (final blk in blocks) {
      if (blk.still && !_supported(blk)) _topple(blk, 0, 0);
    }

    if (_winAt >= 0 && time >= _winAt) {
      _win();
      return;
    }
    // mermi bitti ve her şey yerleşti
    if (settled && shots <= 0 && toppled < required) _outOfShots();

    for (var i = dusts.length - 1; i >= 0; i--) {
      final d = dusts[i];
      d.life += dt;
      d.vy += g * 0.5 * dt;
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      if (d.life > 0.7) dusts.removeAt(i);
    }
  }

  void _outOfShots() {
    if (_shields > 0) {
      _shields--;
      shots += 2;
      flash = 0.3;
      _host?.playSound('shield');
      _host?.haptic(25);
      return;
    }
    _over = true;
    _combo = 0;
    _host?.playSound('lose');
    _host?.haptic(50);
    _host?.onEvent('lose', data: {'points': toppled});
  }

  void _win() {
    _over = true;
    _reached = true;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': toppled});
  }

  /// Test kancaları.
  void setShieldsForTest(int n) => _shields = n;
  void setShotsForTest(int n) => shots = n;

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: toppled, perfects: _perfects, reached: _reached);

  /* ------------------------- render ------------------------- */

  @override
  void render(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);

    canvas.save();
    canvas.translate((_rnd.nextDouble() - 0.5) * shake, (_rnd.nextDouble() - 0.5) * shake);

    // zemin
    final gy = groundY;
    canvas.drawRect(
      Rect.fromLTRB(0, gy - h * 0.04, w, gy),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .07)],
        ).createShader(Rect.fromLTRB(0, gy - h * 0.04, w, gy)),
    );
    canvas.drawLine(Offset(0, gy), Offset(w, gy), Paint()..color = Colors.white.withValues(alpha: .55));

    // sapan: gövde + Y çatal + ip; çekilince pozu geriye gider
    final a = anchor;
    final s = dragStart, e = dragNow;
    Offset pouch = a;
    if (s != null && e != null) {
      final pull = s - e;
      var v = pull * kWreckPullK;
      final cap = _vMax * scale;
      if (v.distance > cap) v = v * (cap / v.distance);
      pouch = a - pull * 0.5; // ipin çekildiği uç (geriye)
      // yörünge noktaları
      var px = a.dx, py = a.dy;
      var vx = v.dx, vy = v.dy;
      const stepT = 0.07;
      for (var i = 0; i < 16; i++) {
        vy += _gravity * scale * stepT;
        px += vx * stepT;
        py += vy * stepT;
        if (py > gy) break;
        canvas.drawCircle(
          Offset(px, py),
          (5.5 - i * 0.2) * scale,
          Paint()..color = Colors.white.withValues(alpha: .85 - i * 0.045),
        );
      }
    }
    final joint = a + Offset(0, 6 * scale);
    final forkL = a + Offset(-17 * scale, -12 * scale);
    final forkR = a + Offset(17 * scale, -12 * scale);
    final wood = Paint()
      ..color = const Color(0xFFC79A66)
      ..strokeWidth = 7 * scale
      ..strokeCap = StrokeCap.round;
    final woodShade = Paint()
      ..color = const Color(0xFF7A5232).withValues(alpha: .55)
      ..strokeWidth = 2 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(a.dx, gy), Offset(a.dx, gy + 6 * scale), Paint()
      ..color = Colors.white.withValues(alpha: .5)
      ..strokeWidth = 3 * scale);
    canvas.drawLine(Offset(a.dx, gy), joint, wood);
    canvas.drawLine(joint, forkL, wood);
    canvas.drawLine(joint, forkR, wood);
    canvas.drawLine(Offset(a.dx + 2 * scale, gy), Offset(a.dx + 2 * scale, joint.dy - 4 * scale), woodShade);
    canvas.drawCircle(joint, 5 * scale, Paint()..color = const Color(0xFFEDE6D6));
    // ip: iki çatal ucu ↔ pozu
    final cord = Path()
      ..moveTo(forkL.dx, forkL.dy)
      ..lineTo(pouch.dx, pouch.dy)
      ..lineTo(forkR.dx, forkR.dy);
    canvas.drawPath(cord, Paint()
      ..color = const Color(0xFF2B1D16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4 * scale
      ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(cord, Paint()
      ..color = const Color(0xFFE3D2B4).withValues(alpha: .6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2);
    // pozu: gülle hazır (uçarken boş kese)
    canvas.drawCircle(pouch, 11 * scale, Paint()..color = const Color(0xFF6B4A2E));
    canvas.drawCircle(pouch, 11 * scale, Paint()
      ..color = const Color(0xFFC79A66).withValues(alpha: .8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6);
    if (ball == null && shots > 0) {
      final sway = math.sin(time * 3) * 2 * scale;
      canvas.drawCircle(pouch + Offset(sway, 0), 14 * scale, Paint()
        ..color = const Color(0xFFFFE9A8).withValues(alpha: .18));
      canvas.drawCircle(pouch + Offset(sway, 0), 9 * scale, Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: const [Color(0xFFFFF6D8), Color(0xFFE0A83A)],
        ).createShader(Rect.fromCircle(center: pouch, radius: 9 * scale)));
    }
    // nişan ipucu: sapan → kule yönünde soluk ok (ilk atışa kadar)
    if (toppled == 0 && ball == null && s == null) {
      final from = a + Offset(34 * scale, -30 * scale);
      final to = Offset(towerX - blockW * 1.6, gy - blockW * 1.2);
      canvas.drawLine(from, to, Paint()
        ..color = Colors.white.withValues(alpha: .22 + .12 * math.sin(time * 4))
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round);
      final dir = (to - from) / (to - from).distance;
      final n = Offset(-dir.dy, dir.dx);
      canvas.drawPath(
          Path()
            ..moveTo(to.dx, to.dy)
            ..lineTo(to.dx - dir.dx * 12 * scale + n.dx * 6 * scale,
                to.dy - dir.dy * 12 * scale + n.dy * 6 * scale)
            ..lineTo(to.dx - dir.dx * 12 * scale - n.dx * 6 * scale,
                to.dy - dir.dy * 12 * scale - n.dy * 6 * scale)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: .4));
    }

    // bloklar
    for (final blk in blocks) {
      if (blk.gone) continue;
      canvas.save();
      canvas.translate(blk.x, blk.y);
      canvas.rotate(blk.rot);
      final r = Rect.fromCenter(center: Offset.zero, width: blk.w, height: blk.h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              SceneKit.hsl(blk.hue, 72, blk.still ? 56 : 42),
              SceneKit.hsl(blk.hue, 68, blk.still ? 36 : 26),
            ],
          ).createShader(r),
      );
      canvas.drawLine(
          Offset(r.left + 4, r.top + 2), Offset(r.right - 4, r.top + 2),
          Paint()
            ..color = Colors.white.withValues(alpha: blk.still ? .38 : .2)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        Paint()
          ..color = Colors.white.withValues(alpha: .3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.restore();
    }

    // gülle
    final b = ball;
    if (b != null) {
      canvas.drawCircle(b.toOffset(), 18 * scale,
          Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: .18));
      canvas.drawCircle(
        b.toOffset(),
        10 * scale,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.3),
            colors: const [Color(0xFFFFF6D8), Color(0xFFE0A83A)],
          ).createShader(Rect.fromCircle(center: b.toOffset(), radius: 10 * scale)),
      );
    }

    // toz
    for (final d in dusts) {
      final k = d.life / 0.7;
      canvas.drawCircle(
        Offset(d.x, d.y),
        (1 - k) * 4.5 * scale + 1,
        Paint()..color = SceneKit.hsl(d.hue, 60, 70, (1 - k) * .7),
      );
    }

    // kalan mermiler: sapana yakın, altın gülle ikonları
    for (var i = 0; i < shots; i++) {
      final c = Offset(30 * scale + i * 30 * scale, h - 36 * scale);
      canvas.drawCircle(c, 11 * scale, Paint()
        ..color = const Color(0xFFFFE9A8).withValues(alpha: .16));
      canvas.drawCircle(c, 8 * scale, Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: const [Color(0xFFFFF6D8), Color(0xFFE0A83A)],
        ).createShader(Rect.fromCircle(center: c, radius: 8 * scale)));
    }

    canvas.restore();
    if (flash > 0) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}

extension on WreckBall {
  Offset toOffset() => Offset(x, y);
}
