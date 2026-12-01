/// ÇEVRELE — Sürükleyerek Kuşatma (PB-048).
///
/// Uzamsal kuşatma oyunu — antolojide başka yok. 3 renkte parlayan noktalar
/// alanda süzülür. Parmakla KAPALI bir çember çiz (bitiş başlangıca yakın):
/// çemberin içindeki noktalar yakalanır. Hepsi AYNI renkteyse skor = sayı,
/// kombo büyür; KARIŞIK renk → kombo kırılır, 1 kaçırma sayılır (3 kaçırmada
/// kayıp; kalkan bir kaçırmayı affeder). Kapanmamış ya da boş çizim cezasız.
/// Çizerken içindeki noktalar canlı renklendirilir (tek renk = yeşil,
/// karışık = kırmızı): 3 saniyede öğrenilir.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

class EncircleDot {
  Offset pos;
  Offset vel;
  final int hue;
  bool alive = true;
  double born = 0; // doğum animasyonu 0..1
  EncircleDot(this.pos, this.vel, this.hue);
}

class EncirclePuff {
  final Offset at;
  final int hue;
  double life;
  EncirclePuff(this.at, this.hue) : life = 0;
}

/// Çokgenin alanı (ayakkabı bağı formülü).
double _area(List<Offset> poly) {
  var a = 0.0;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    a += poly[j].dx * poly[i].dy - poly[i].dx * poly[j].dy;
  }
  return a.abs() / 2;
}

/// Işın gönderme: [p] çokgenin içinde mi.
bool pointInPolygon(Offset p, List<Offset> poly) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i], b = poly[j];
    if ((a.dy > p.dy) != (b.dy > p.dy) &&
        p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
  }
  return inside;
}

class EncircleGame implements MiniGame, DragGame {
  @override
  GameKind get kind => GameKind.encircle;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  final List<EncircleDot> dots = [];
  final List<Offset> stroke = []; // sürükleme izi (alan içine kırpılmış)
  bool drawing = false;
  List<Offset>? lastLoop; // kapanan son çember (sönme animasyonu)
  double loopT = 9, loopOk = 0; // loopOk: 1 başarılı, −1 karışık, 0 boş
  final List<EncirclePuff> puffs = [];
  int misses = 0;
  double time = 0, flash = 0, shake = 0;
  final math.Random _rnd = math.Random();

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  bool _over = false, _reached = false;

  @override
  int get score => _score;
  /// Puan birimi "yakalanan nokta": ortak bölüm hedefi (ilk bölümde 11) birkaç
  /// çembere denk düştüğü için rastgele çember çizen biri bile hedefi
  /// yakalıyordu (G2). Hedef çember ölçeğine ölçeklenir (~7 çember).
  static const int kEncircleScale = 2;
  @override
  int get target => _def.target * kEncircleScale;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  List<int> get hues {
    final t = _def.theme.hues;
    return [t[0], t[t.length > 1 ? 1 : 0], t[t.length > 2 ? 2 : 0]];
  }

  /// Noktaların yaşadığı alan (üstte HUD, altta silüet payı).
  Rect get field => Rect.fromLTRB(18, 112 * scale, w - 18, h - 104 * scale);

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
    _score = 0;
    _perfects = 0;
    _combo = 0;
    _shields = shields;
    _over = false;
    _reached = false;
    misses = 0;
    time = 0;
    flash = 0;
    shake = 0;
    stroke.clear();
    puffs.clear();
    dots.clear();
    lastLoop = null;
    loopT = 9;
    drawing = false;
    final n = 21 + (def.speed * 3).round();
    for (var i = 0; i < n; i++) {
      dots.add(_spawn(i % 3));
    }
    host.playSound('start');
  }

  /// Yeni nokta: alan içinde, diğerlerinden en az 44 px uzakta bir yer bulur.
  EncircleDot _spawn(int hueIdx) {
    final f = field;
    final hs = hues;
    var p = Offset(f.left + 26, f.top + 26);
    for (var tries = 0; tries < 24; tries++) {
      final cand = Offset(f.left + 26 + _rnd.nextDouble() * (f.width - 52),
          f.top + 26 + _rnd.nextDouble() * (f.height - 52));
      var clear = true;
      for (final d in dots) {
        if (d.alive && (d.pos - cand).distance < 44 * scale) {
          clear = false;
          break;
        }
      }
      p = cand;
      if (clear) break;
    }
    final a = _rnd.nextDouble() * 2 * math.pi;
    final sp = (22 + _rnd.nextDouble() * 22) * scale * (0.8 + _def.speed * 0.2);
    return EncircleDot(p, Offset(math.cos(a), math.sin(a)) * sp, hs[hueIdx % hs.length]);
  }

  /* ------------------------- DragGame ------------------------- */

  Offset _clampToField(Offset p) {
    final f = field;
    return Offset(p.dx.clamp(f.left, f.right), p.dy.clamp(f.top, f.bottom));
  }

  @override
  void onDragStart(Offset local) {
    if (_over || !field.inflate(30).contains(local)) return;
    stroke
      ..clear()
      ..add(_clampToField(local));
    drawing = true;
    lastLoop = null;
  }

  @override
  void onDragMove(Offset local) {
    if (!drawing) return;
    final p = _clampToField(local);
    if ((p - stroke.last).distance < 4 || stroke.length >= 160) return;
    stroke.add(p);
    _host?.haptic(1);
  }

  @override
  void onDragEnd() {
    if (!drawing) return;
    drawing = false;
    final loop = List<Offset>.of(stroke);
    stroke.clear();
    // kapalı: en az 4 nokta, anlamlı alan, bitiş başlangıca yakın
    final closed = loop.length >= 4 &&
        _area(loop) > 2500 * scale * scale &&
        (loop.first - loop.last).distance < 46 * scale;
    lastLoop = loop.length >= 3 ? loop : null;
    loopT = loop.length >= 3 ? 0 : 9;
    loopOk = 0;
    if (!closed) {
      if (lastLoop != null) _host?.playSound('pop');
      return;
    }
    final inside = [for (final d in dots) if (d.alive && pointInPolygon(d.pos, loop)) d];
    if (inside.isEmpty) return; // boş çember: cezasız
    final single = inside.every((d) => d.hue == inside.first.hue);
    for (final d in inside) {
      d.alive = false;
      puffs.add(EncirclePuff(d.pos, d.hue));
    }
    if (single) {
      loopOk = 1;
      _score += inside.length;
      _combo++;
      if (inside.length >= 4) _perfects++;
      flash = 0.16;
      _host?.playSound(_combo >= 3 ? 'perfect' : 'coin', combo: _combo);
      _host?.haptic(14);
      if (_def.target > 0 && _score >= target) _win();
    } else {
      loopOk = -1;
      _combo = 0;
      misses++;
      shake = 14;
      _host?.playSound('lose');
      _host?.haptic(30);
      if (misses >= 3) _missOut();
    }
    // yakalananlar HER DURUMDA yenilenir — karışık yakalamada da alan
    // boş kalmasın (yoksa oyun kaybedilemez hâle gelir)
    for (final d in inside) {
      dots.add(_spawn(hues.indexOf(d.hue)));
    }
  }

  void _missOut() {
    if (_shields > 0) {
      _shields--;
      misses = 2; // kalkan bu kaçırmayı affeder: bir sonraki kaçırmada biter
      flash = 0.3;
      _host?.playSound('shield');
      _host?.haptic(25);
      return;
    }
    _over = true;
    _host?.onEvent('lose', data: {'points': _score});
  }

  void _win() {
    _over = true;
    _reached = true;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  /// Kısa dokunuş (sürükleme değil): bir şey olmaz — oyun sürüklemeyle oynanır.
  @override
  void onTap(Offset local) {}

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  /// Test kancası.
  void setShieldsForTest(int n) => _shields = n;

  /* ------------------------- tick ------------------------- */

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 55);
    loopT = math.min(9, loopT + dt);
    final f = field;
    final r = 13 * scale;
    for (final d in dots) {
      if (!d.alive) continue;
      d.born = math.min(1, d.born + dt * 3);
      d.pos = d.pos + d.vel * dt;
      if (d.pos.dx < f.left + r) {
        d.pos = Offset(f.left + r, d.pos.dy);
        d.vel = Offset(d.vel.dx.abs(), d.vel.dy);
      } else if (d.pos.dx > f.right - r) {
        d.pos = Offset(f.right - r, d.pos.dy);
        d.vel = Offset(-d.vel.dx.abs(), d.vel.dy);
      }
      if (d.pos.dy < f.top + r) {
        d.pos = Offset(d.pos.dx, f.top + r);
        d.vel = Offset(d.vel.dx, d.vel.dy.abs());
      } else if (d.pos.dy > f.bottom - r) {
        d.pos = Offset(d.pos.dx, f.bottom - r);
        d.vel = Offset(d.vel.dx, -d.vel.dy.abs());
      }
    }
    dots.removeWhere((d) => !d.alive);
    for (var i = puffs.length - 1; i >= 0; i--) {
      puffs[i].life += dt;
      if (puffs[i].life > 0.6) puffs.removeAt(i);
    }
  }

  /// Çizim sırasında izin içindeki noktalar (başlangıca kapatılmış sayılır).
  List<EncircleDot> _previewInside() {
    if (stroke.length < 4) return const [];
    return [for (final d in dots) if (pointInPolygon(d.pos, stroke)) d];
  }

  /* ------------------------- render ------------------------- */

  @override
  void render(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.9);

    canvas.save();
    canvas.translate((_rnd.nextDouble() - 0.5) * shake, (_rnd.nextDouble() - 0.5) * shake);

    // alan çerçevesi: köşe çengelleri
    final f = field.inflate(6);
    final corner = Paint()
      ..color = Colors.white.withValues(alpha: .28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const cl = 16.0;
    for (final (cx, cy, sx, sy) in [
      (f.left, f.top, 1.0, 1.0),
      (f.right, f.top, -1.0, 1.0),
      (f.left, f.bottom, 1.0, -1.0),
      (f.right, f.bottom, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(cx, cy), Offset(cx + sx * cl, cy), corner);
      canvas.drawLine(Offset(cx, cy), Offset(cx, cy + sy * cl), corner);
    }

    // canlı önizleme: izin içindeki noktalar işaretlenir
    final preview = drawing ? _previewInside() : const <EncircleDot>[];
    final previewSingle = preview.isNotEmpty && preview.every((d) => d.hue == preview.first.hue);

    // noktalar
    for (final d in dots) {
      final c = d.pos;
      final r = 13 * scale * (0.4 + 0.6 * d.born);
      canvas.drawCircle(
        c,
        r * 2.2,
        Paint()..color = SceneKit.hsl(d.hue, 90, 62, .16),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.3),
            colors: [SceneKit.hsl(d.hue, 100, 82), SceneKit.hsl(d.hue, 92, 52)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
      if (preview.contains(d)) {
        canvas.drawCircle(
          c,
          r + 5 * scale,
          Paint()
            ..color = (previewSingle ? const Color(0xFF7CFFB2) : const Color(0xFFFF6B6B))
                .withValues(alpha: .85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
      }
    }

    // son kapanan çember: sönerek içe çeker
    final loop = lastLoop;
    if (loop != null && loopT < 0.6 && loop.length >= 2) {
      final k = loopT / 0.6;
      final path = Path()..moveTo(loop.first.dx, loop.first.dy);
      for (final p in loop.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      final col = loopOk > 0
          ? const Color(0xFF7CFFB2)
          : loopOk < 0
              ? const Color(0xFFFF6B6B)
              : Colors.white;
      canvas.drawPath(
        path,
        Paint()
          ..color = col.withValues(alpha: (1 - k) * (loopOk == 0 ? .25 : .7))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * (1 - k) + 1,
      );
      if (loopOk > 0) {
        canvas.drawPath(path, Paint()..color = col.withValues(alpha: (1 - k) * .14));
      }
    }

    // sürükleme izi: neon şerit (uca doğru parlar)
    if (stroke.length >= 2) {
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (final p in stroke.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: .18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12 * scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: .92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      // başlangıç mıknatısı: yakınsa büyür
      final near = (stroke.last - stroke.first).distance < 46 * scale;
      canvas.drawCircle(
        stroke.first,
        (near ? 12 : 8) * scale,
        Paint()
          ..color = (near ? const Color(0xFF7CFFB2) : Colors.white).withValues(alpha: .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }

    // yakalama parçacıkları
    for (final p in puffs) {
      final k = p.life / 0.6;
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + p.hue;
        canvas.drawCircle(
          p.at + Offset(math.cos(a), math.sin(a)) * k * 34 * scale,
          (1 - k) * 3.2 * scale + .6,
          Paint()..color = SceneKit.hsl(p.hue, 95, 70, 1 - k),
        );
      }
    }

    // kaçırma göstergesi: 3 çentik (dolanlar kırmızı)
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(w - 22 * scale - i * 22 * scale, 26 * scale),
        5.5 * scale,
        Paint()..color = i < misses ? const Color(0xFFFF6B6B) : Colors.white.withValues(alpha: .14),
      );
    }

    canvas.restore();
    if (flash > 0) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}
