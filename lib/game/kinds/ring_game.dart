/// RING — Halka (DESIGN-V2 §3.1 tür 3, release/timing fiili).
/// Tek dokunuş: dönen işaretçiyi hedef dilimde durdur.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

class RingHitFx {
  double life;
  bool good;
  RingHitFx(this.good) : life = 0;
}

class RingGame implements MiniGame {
  @override
  GameKind get kind => GameKind.ring;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;
  double angle = 0; // işaretçi açısı
  double spin = 1.6; // rad/s
  int dirSign = 1;
  double targetStart = 0; // hedef dilim başlangıcı
  double targetWidth = 1.0; // rad
  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  bool _over = false, _reached = false;
  double time = 0, shake = 0, flash = 0, hitStop = 0;
  final List<RingHitFx> fxs = [];
  final math.Random _rnd = math.Random();

  /// Test kancaları (üretimde kullanılmaz).
  @visibleForTesting
  double get spinForTest => spin;
  @visibleForTesting
  int get dirSignForTest => dirSign;
  @visibleForTesting
  double get angleForTest => angle;
  @visibleForTesting
  void setTargetForTest(double start, double width) {
    targetStart = start;
    targetWidth = width;
  }

  @override
  int get score => _score;
  @override
  int get target => _def.target;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  @override
  void resize(double vw, double vh) {
    w = math.max(320, vw);
    h = math.max(400, vh);
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
  }

  @override
  void start(LevelDef def, {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    _host = host;
    _score = 0;
    _perfects = 0;
    _combo = 0;
    _shields = shields;
    _over = false;
    _reached = false;
    time = 0;
    angle = -math.pi / 2;
    spin = 1.4 + def.speed * 0.7;
    dirSign = 1;
    fxs.clear();
    _newTarget();
    host.playSound('start');
  }

  void _newTarget() {
    // hedef dilim: seviye ilerledikçe daralır (1.05 rad → 0.34 rad)
    final shrink = math.min(0.7, _score * 0.045);
    targetWidth = math.max(0.34, 1.05 - shrink);
    targetStart = _rnd.nextDouble() * math.pi * 2;
  }

  @override
  void onTap(Offset local) {
    if (_over) return;
    // işaretçi hedef dilimde mi?
    final a = _norm(angle);
    final ts = _norm(targetStart);
    final inTarget = _angleWithin(a, ts, targetWidth);
    if (inTarget) {
      // merkez yakınlığı → mükemmel
      final center = _norm(ts + targetWidth / 2);
      final dist = _angleDist(a, center);
      // mükemmel bandı: pencerenin merkez %28'i (hassasiyet ödülü)
      final perfect = dist <= targetWidth * 0.14;
      _score++;
      _combo++;
      if (perfect) _perfects++;
      fxs.add(RingHitFx(true));
      // imza anı (PB-035 B8): tam merkez geçiş → 120 ms zaman donması + halka şöleni
      hitStop = perfect ? 0.12 : 0.045;
      if (perfect) {
        for (var k = 1; k <= 2; k++) {
          fxs.add(RingHitFx(true)..life = -0.08 * k); // gecikmeli iç içe halkalar
        }
      }
      shake = perfect ? 9 : 5;
      _host?.playSound(perfect ? 'perfect' : 'place', combo: _combo);
      _host?.haptic(perfect ? 16 : 9);
      if (perfect && _combo >= 3) _host?.onEvent('crit', data: {'combo': _combo});
      // sonraki tur: yön değişir, hızlanır, yeni hedef
      dirSign = -dirSign;
      spin = math.min(4.6, spin + 0.09);
      _newTarget();
      if (_def.target > 0 && _score >= _def.target) _win();
    } else {
      _combo = 0;
      if (_shields > 0) {
        _shields--;
        fxs.add(RingHitFx(false));
        shake = 14;
        flash = 0.5;
        _host?.playSound('shield');
        _host?.haptic(38);
        _host?.onEvent('shield', data: {'left': _shields});
        dirSign = -dirSign;
        _newTarget();
      } else {
        _lose();
      }
    }
  }

  void _win() {
    _over = true;
    _reached = true;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  void _lose() {
    _over = true;
    _reached = false;
    shake = 20;
    flash = 0.8;
    _host?.playSound('lose');
    _host?.haptic(60);
    _host?.onEvent('lose', data: {'points': _score});
  }

  @override
  void tick(double dt) {
    if (_over) return;
    var d = dt;
    if (hitStop > 0) {
      final c = math.min(hitStop, dt);
      hitStop -= c;
      d = dt - c;
    }
    time += dt;
    angle = _norm(angle + dirSign * spin * d);
    shake = math.max(0, shake - dt * 55);
    flash = math.max(0, flash - dt * 3);
    for (var i = fxs.length - 1; i >= 0; i--) {
      fxs[i].life += dt;
      if (fxs[i].life > 0.5) fxs.removeAt(i);
    }
  }

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  @override
  void render(Canvas canvas, Size size) {
    final theme = _def.theme;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);
    // kadran: genişliğin %80'i, oyun bandında (HUD ↔ ufuk) ortalanır
    final c = Offset(w / 2, h * 0.46);
    final R = math.min(w * 0.40, h * 0.27);
    final band = R * 0.26;
    final dial = Rect.fromCircle(center: c, radius: R);
    final glow = theme.glow;

    canvas.save();
    if (shake > 0.2) {
      canvas.translate((_rnd.nextDouble() - 0.5) * shake, (_rnd.nextDouble() - 0.5) * shake);
    }

    // kadran çerçevesi: dış çizgi + tikler
    canvas.drawCircle(c, R * 1.17, Paint()
      ..color = hslA(glow, 80, 72, 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4);
    for (var i = 0; i < 48; i++) {
      final a = i * math.pi / 24;
      final long = i % 6 == 0;
      final r1 = R * 1.17, r2 = R * (long ? 1.10 : 1.135);
      canvas.drawLine(
          Offset(c.dx + math.cos(a) * r1, c.dy + math.sin(a) * r1),
          Offset(c.dx + math.cos(a) * r2, c.dy + math.sin(a) * r2),
          Paint()
            ..color = Colors.white.withValues(alpha: long ? 0.45 : 0.16)
            ..strokeWidth = long ? 2 : 1);
    }

    // ray: işaretçinin yolu — hedef dışı koyu (dokunma yok), hedef parlak
    canvas.drawCircle(c, R, Paint()
      ..color = const Color(0xFF0B1220).withValues(alpha: 0.40)
      ..style = PaintingStyle.stroke
      ..strokeWidth = band);
    for (final r in [R - band / 2, R + band / 2]) {
      canvas.drawCircle(c, r, Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    }

    // hedef dilim: dolu yay + iç ışık + uç çizgileri + nabız halesi
    final pulse = 0.5 + 0.5 * math.sin(time * 5);
    canvas.drawArc(dial, targetStart, targetWidth, false, Paint()
      ..color = hslA(glow, 95, 60, 0.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = band);
    canvas.drawArc(dial, targetStart, targetWidth, false, Paint()
      ..color = hslA(glow, 100, 84, 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = band * 0.40);
    canvas.drawArc(dial, targetStart, targetWidth, false, Paint()
      ..color = hslA(glow, 100, 75, 0.35 + pulse * 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = band * 1.12
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 10));
    for (final a in [targetStart, targetStart + targetWidth]) {
      canvas.drawLine(
          Offset(c.dx + math.cos(a) * (R - band / 2), c.dy + math.sin(a) * (R - band / 2)),
          Offset(c.dx + math.cos(a) * (R + band / 2), c.dy + math.sin(a) * (R + band / 2)),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round);
    }

    // merkez çekirdek
    canvas.drawCircle(c, R * 0.36, Paint()
      ..color = hslA(glow, 90, 70, 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
    canvas.drawCircle(c, R * 0.24, Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
    canvas.drawCircle(c, R * 0.15, Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.3),
        colors: [hslA(glow, 90, 86, 1), hslA(glow, 92, 55, 1)],
      ).createShader(Rect.fromCircle(center: c, radius: R * 0.15)));

    // işaretçi: merkezden uca ışın, arkasında incelen kuyruk, uçta çekirdek.
    // Uç, hedef diliminin içindeyken yeşilimsi parlar (doğru an okunur).
    final inTarget = _angleWithin(_norm(angle), _norm(targetStart), targetWidth);
    final tip = c + Offset(math.cos(angle), math.sin(angle)) * R;
    canvas.drawLine(c, tip, Paint()
      ..strokeWidth = 3 * scale
      ..shader = LinearGradient(
        colors: [Colors.white.withValues(alpha: 0.05), Colors.white.withValues(alpha: 0.9)],
      ).createShader(Rect.fromPoints(c, tip)));
    // kuyruk: işaretçinin geldiği yöne doğru üç kademeli yay (incelir, söner)
    const tail = 0.75, seg = tail / 3;
    for (var k = 0; k < 3; k++) {
      final off = tail - seg * k;
      final start = dirSign > 0 ? angle - off : angle + off - seg;
      canvas.drawArc(dial, start, seg, false, Paint()
        ..color = (inTarget ? const Color(0xFFB6FFD9) : const Color(0xFF8FE9FF))
            .withValues(alpha: 0.22 + k * 0.17)
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * (0.22 + k * 0.17)
        ..strokeCap = StrokeCap.butt);
    }
    canvas.drawCircle(tip, 20 * scale, Paint()
      ..color = (inTarget ? const Color(0xFF7CFFB2) : const Color(0xFF46E6FF)).withValues(alpha: 0.30)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
    canvas.drawCircle(tip, 11 * scale, Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.3),
        colors: [Colors.white, inTarget ? const Color(0xFFB6FFD9) : const Color(0xFFBFEFFF)],
      ).createShader(Rect.fromCircle(center: tip, radius: 11 * scale)));
    canvas.drawCircle(tip, 15 * scale, Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4);

    // isabet efektleri (gecikmeli şölen halkaları: negatif life → t 0'da bekler)
    for (final fx in fxs) {
      final t = (fx.life / 0.5).clamp(0.0, 1.0);
      final col = fx.good ? const Color(0xFF7CFFB2) : const Color(0xFFFF5A5A);
      // isabet halkası rayın DIŞINDAN açılır — hedef dilimin üstüne binmez
      canvas.drawCircle(c, R * (1.2 + t * 0.45), Paint()
        ..color = col.withValues(alpha: (1 - t) * 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * (1 - t) + 1);
    }
    canvas.restore();

    if (flash > 0) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFF3B3B).withValues(alpha: flash * 0.3));
    }
  }

  double _norm(double a) => a % (math.pi * 2);
  bool _angleWithin(double a, double start, double width) {
    final d = _angleDist(a, _norm(start + width / 2));
    return d <= width / 2;
  }

  double _angleDist(double a, double b) {
    var d = (a - b).abs() % (math.pi * 2);
    if (d > math.pi) d = math.pi * 2 - d;
    return d;
  }
}

Color hslA(int hue, int s, int l, double a) =>
    HSLColor.fromAHSL(a, (hue % 360).toDouble(), s / 100, l / 100).toColor();
