/// DÖNDÜR-GEÇ — PB-048: zihinsel döndürme (sol-sağ dokunuş; antolojide yok).
///
/// Küçük ızgaradan oluşan bir kristal biçim (L / T / S / Z ailesi, 3–4 hücre)
/// ekranın üstünden aşağı süzülür; alttan katmanlı neon bir DUVAR yükselir.
/// Duvarda aynı biçimin RASTGELE bir 90° katı döndürülmüş DELİĞİ vardır —
/// delik hiçbir zaman biçimin doğuş yöneliminde değildir (en az 1 dokunuş).
/// SOL yarıya dokun = 90° sola, SAĞ yarı = 90° sağa döner. Biçim duvara
/// vardığında yönelimi deliğe uyuyorsa GEÇER (+1 puan; 4'lük seriden sonra
/// +2), uymuyorsa ÇARPAR: kalkan varsa bir çarpmayı affeder, yoksa 1 can
/// gider (3 can). Hedef: geçilen duvar ≥ def.target.
///
/// İmza görsel: katmanlı neon levha, içten aydınlık delik, fasetli kristal
/// biçim, geçişte delik kenarından sıçrayan kıvılcımlar.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Biçim: 3×3 kutuda dolu hücreler (sütun, satır). Dört yönelimi de ayrık
/// (90° döndürmede kendine eşit olmayan L / T / S / Z ailesi) — böylece
/// "delik hiçbir zaman doğuş yöneliminde değil" kuralı her biçimde kurulur.
class FitShape {
  const FitShape(this.name, this.cells);
  final String name;
  final List<(int, int)> cells;

  /// Saat yönünde 90° döndürülmüş kopya: 3×3 kutuda (c, r) → (2 − r, c).
  FitShape rotated() =>
      FitShape(name, [for (final (c, r) in cells) (2 - r, c)]);

  FitShape rotatedBy(int quarterTurns) {
    var s = this;
    final n = ((quarterTurns % 4) + 4) % 4;
    for (var i = 0; i < n; i++) {
      s = s.rotated();
    }
    return s;
  }
}

/// Biçim kataloğu: 3 hücreli köşe (L), T, 4 hücreli L, J (ok köşesi), S, Z.
const List<FitShape> kFitShapes = [
  FitShape('L', [(0, 0), (1, 0), (0, 1)]),
  FitShape('T', [(0, 0), (1, 0), (2, 0), (1, 1)]),
  FitShape('L', [(0, 0), (0, 1), (0, 2), (1, 2)]),
  FitShape('J', [(2, 0), (2, 1), (2, 2), (1, 2)]),
  FitShape('S', [(1, 0), (2, 0), (0, 1), (1, 1)]),
  FitShape('Z', [(0, 0), (1, 0), (1, 1), (2, 1)]),
];

/// Duvar döngüsü: yaklaş → geç / çarp → sonraki duvar.
enum FitPhase { approach, passing, crashing, over }

/// Kıvılcım / kristal kırıntısı.
class FitBit {
  FitBit(this.x, this.y, this.vx, this.vy, this.life, this.hue, this.size)
      : max = life;
  double x, y, vx, vy, life, hue, size;
  final double max;
}

class FloatText {
  FloatText(this.x, this.y, this.text, this.color, this.size);
  final double x, y, size;
  final String text;
  final Color color;
  double t = 0;
}

class RotFitGame implements MiniGame {
  RotFitGame();

  /* --------------------------- MiniGame --------------------------- */

  @override
  GameKind get kind => GameKind.rotFit;

  LevelDef? _def;
  LevelDef get _lv => _def!;

  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;
  bool _sized = false, _started = false;
  final math.Random _rnd = math.Random();

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  bool _over = false, _reached = false;

  // parça durumu (bot/test okur)
  FitShape shape = kFitShapes[0];
  int turns = 0; // toplam çeyrek dönüş (saat yönü +)
  int holeRot = 1; // deliğin yönelimi 1..3 (hiçbir zaman 0)
  double _holeFx = 0; // delik merkez x oranı sapması (−0.14..0.14)
  double u = 0; // yaklaşma ilerlemesi 0..1
  FitPhase phase = FitPhase.approach;
  int wallNo = 0; // duvar sırası (yeni parça sinyali)
  int lives = 3;
  int streak = 0; // kesintisiz geçiş serisi
  int taps = 0; // bu duvardaki dokunuş sayısı
  double fall = 3; // bu duvarın yaklaşma süresi (sn)
  double angle = 0, angleTarget = 0; // görsel açı (rad, sürekli)
  double pulse = 0, sideGlow = 0, rimFlash = 0, shieldFx = 0;
  int sideDir = 1;
  double phaseT = 0, outT = 0; // faz yaşı, giden duvar animasyonu
  bool shattered = false, _recover = false;
  double _baseFall = 3;
  double _btnT = 0;

  final List<FitBit> bits = [];
  final List<FloatText> floats = [];

  double time = 0, flash = 0, shake = 0;
  Color flashColor = Colors.white;

  @override
  int get score => _score;
  @override
  int get target => _def?.target ?? 0;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  /* ----------------------- test/bot arayüzü ----------------------- */

  /// Biçimin anlık yönelimi (0..3; 0 = doğuş).
  int get rot => ((turns % 4) + 4) % 4;

  /// Bu duvar için en az kaç dokunuş gerekir (1 ya da 2).
  int get minTaps => math.min(holeRot, 4 - holeRot);

  bool get acceptsInput => _started && !_over && phase == FitPhase.approach;

  void setLivesForTest(int n) => lives = n;
  void setShieldsForTest(int n) => _shields = n;

  /// Deliğin merkez x'i (biçim de bu eksende düşer).
  double get holeX => w * (0.5 + _holeFx);

  /// Sol/sağ dokunuş merkezleri (bot için).
  Offset get leftTap => Offset(w * 0.2, h * 0.5);
  Offset get rightTap => Offset(w * 0.8, h * 0.5);

  /// Sayısal durum NaN/sonsuz içermiyor mu (G5).
  bool get stateIsFinite =>
      time.isFinite &&
      u.isFinite &&
      angle.isFinite &&
      angleTarget.isFinite &&
      fall.isFinite &&
      holeX.isFinite &&
      bits.every((b) => b.x.isFinite && b.y.isFinite) &&
      floats.every((f) => f.t.isFinite);

  /* --------------------------- yaşam döngüsü --------------------------- */

  @override
  void resize(double vw, double vh) {
    if (vw <= 0 || vh <= 0) return;
    final nw = math.max(1.0, vw), nh = math.max(1.0, vh);
    if (_sized && nw == w && nh == h) return;
    w = nw;
    h = nh;
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    _sized = true;
  }

  @override
  void start(LevelDef def,
      {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    _host = host;
    _started = true;
    if (!_sized) {
      w = 392;
      h = 844;
      scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    }
    _score = 0;
    _perfects = 0;
    _combo = 0;
    _shields = shields;
    _over = false;
    _reached = false;
    lives = 3;
    streak = 0;
    wallNo = 0;
    time = 0;
    flash = 0;
    shake = 0;
    phaseT = 0;
    outT = 0;
    pulse = 0;
    sideGlow = 0;
    rimFlash = 0;
    shieldFx = 0;
    _btnT = 0;
    _recover = false;
    bits.clear();
    floats.clear();
    // hız → düşme süresi: ilk bölüm ~3.0 sn, son bölüm ~1.6 sn
    final ds = ((def.speed - 1.5) / 1.5).clamp(0.0, 1.0);
    _baseFall = 3.0 - 1.4 * ds;
    _nextWall();
    host.playSound('start');
  }

  @override
  void stop() {
    bits.clear();
    floats.clear();
  }

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  /* --------------------------- geometri --------------------------- */

  double get cell => 46 * scale;
  double get gateY => h * 0.625; // duvar tepesi temas anında
  double get wallY0 => h * 0.815; // duvar tepesinin başlangıcı
  double get holePad => 12 * scale; // delik üstü boşluk
  double get shapeY0 => h * 0.285; // biçim merkezi başlangıcı
  double get shapeY1 => gateY + holePad + 1.5 * cell; // temas anında biçim merkezi

  double get wallTop => phase == FitPhase.approach ? wallY0 + (gateY - wallY0) * u : gateY;

  double get shapeY {
    var y = shapeY0 + (shapeY1 - shapeY0) * u;
    if (phase == FitPhase.passing) {
      final k = (phaseT / _passDur).clamp(0.0, 1.0);
      y += k * k * cell * 1.35;
    }
    return y;
  }

  static const double _passDur = 0.34;
  static const double _crashDur = 0.85;

  double get _di => (_lv.i / (kLevelCount - 1)).clamp(0.0, 1.0);

  /* --------------------------- döngü --------------------------- */

  FitShape _pickShape() {
    final d = _di;
    // erken bölümler: 3 hücreli köşe ağır; geç bölümler: tüm aile
    final weights = [5 - 4 * d, 3.0, 2 + d, 2 + d, 1 + 2 * d, 1 + 2 * d];
    var sum = 0.0;
    for (final x in weights) {
      sum += x;
    }
    var r = _rnd.nextDouble() * sum;
    for (var i = 0; i < weights.length; i++) {
      r -= weights[i];
      if (r <= 0) return kFitShapes[i];
    }
    return kFitShapes.last;
  }

  /// Yeni duvar + yeni biçim (doğuş yönelimi 0; delik 1..3).
  void _nextWall() {
    wallNo++;
    u = 0;
    phase = FitPhase.approach;
    phaseT = 0;
    taps = 0;
    outT = 0.28;
    shattered = false;
    shape = _pickShape();
    turns = 0;
    angle = 0;
    angleTarget = 0;
    holeRot = 1 + _rnd.nextInt(3);
    _holeFx = (_rnd.nextDouble() - 0.5) * 0.28;
    fall = _baseFall * (_recover ? 1.25 : 1); // kalkan sonrası toparlanma
    _recover = false;
  }

  @override
  void onTap(Offset local) {
    if (!acceptsInput) return;
    if (local.dx.isNaN || local.dy.isNaN) return;
    final cw = local.dx >= w * 0.5;
    turns += cw ? 1 : -1;
    angleTarget += cw ? math.pi / 2 : -math.pi / 2;
    taps++;
    pulse = 1;
    sideGlow = 1;
    sideDir = cw ? 1 : -1;
    _btnT = 1;
    _host?.playSound('pop');
    _host?.haptic(8);
  }

  @override
  void tick(double dt) {
    if (!_started || _over) return;
    dt = dt.clamp(0.0, 0.05);
    time += dt;
    angle += (angleTarget - angle) * math.min(1.0, dt * 20);
    pulse = math.max(0, pulse - dt * 5);
    sideGlow = math.max(0, sideGlow - dt * 5);
    rimFlash = math.max(0, rimFlash - dt * 2.6);
    shieldFx = math.max(0, shieldFx - dt);
    _btnT = math.max(0, _btnT - dt * 5);
    flash = math.max(0, flash - dt * 2.2);
    shake = math.max(0, shake - dt * 26);
    outT = math.max(0, outT - dt);
    switch (phase) {
      case FitPhase.approach:
        u += dt / fall;
        if (u >= 1) {
          u = 1;
          if (rot == holeRot) {
            _pass();
          } else {
            _crash();
          }
        }
      case FitPhase.passing:
        phaseT += dt;
        if (phaseT >= _passDur) {
          if (_score >= target) {
            _win();
          } else {
            _nextWall();
          }
        }
      case FitPhase.crashing:
        phaseT += dt;
        if (phaseT >= _crashDur) {
          if (lives <= 0) {
            _lose();
          } else {
            _nextWall();
          }
        }
      case FitPhase.over:
        break;
    }
    for (final b in bits) {
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.vy += 620 * scale * dt;
      b.vx -= b.vx * 1.6 * dt;
      b.life -= dt;
    }
    bits.removeWhere((b) => b.life <= 0);
    for (final f in floats) {
      f.t += dt;
    }
    floats.removeWhere((f) => f.t > 1.1);
  }

  void _pass() {
    phase = FitPhase.passing;
    phaseT = 0;
    streak++;
    _combo = streak;
    // Ustalık ödülü: deliğin gerektirdiği EN AZ dokunuşla geçiş 2 puan, aksi
    // 1. (Eski kural 4'lü seriye 2 puan veriyordu: rastgele dokunuşlar da
    // seri yakalayıp hedefi dolduruyordu — G2 rastgele direnç.)
    final perfect = taps == minTaps;
    final pts = perfect ? 2 : 1;
    _score += pts;
    if (perfect) _perfects++;
    rimFlash = 1;
    _host?.playSound('perfect', combo: streak.clamp(1, 8));
    if (pts == 2) _host?.playSound('coin');
    _host?.haptic(14);
    // delik kenarından kıvılcımlar
    final c = cell;
    final hx = holeX - 1.5 * c, hy = gateY + holePad;
    for (final (col, row) in shape.rotatedBy(holeRot).cells) {
      final cx = hx + (col + 0.5) * c, cy = hy + (row + 0.5) * c;
      _burst(cx, cy, 5, _accent, 200);
    }
    floats.add(FloatText(
        holeX,
        gateY - 26 * scale,
        perfect ? '+$pts MÜKEMMEL' : '+$pts',
        perfect ? const Color(0xFFFFE27A) : Colors.white,
        perfect ? 15 : 19));
  }

  void _crash() {
    phase = FitPhase.crashing;
    phaseT = 0;
    streak = 0;
    _combo = 0;
    shattered = true;
    shake = 13;
    flash = 0.45;
    flashColor = const Color(0xFFFF4D4D);
    // kristal parçalanır
    final c = cell;
    final sy = shapeY1;
    for (final (col, row) in shape.rotatedBy(rot).cells) {
      final cx = holeX + (col - 1) * c, cy = sy + (row - 1) * c;
      _burst(cx, cy, 7, _shapeHue, 340);
    }
    _host?.playSound('crit');
    _host?.haptic(40);
    if (_shields > 0) {
      // kalkan bir çarpmayı affeder: can gitmez, oyuncu toparlanır
      _shields--;
      _recover = true;
      shieldFx = 1;
      flashColor = const Color(0xFF8CD9FF);
      _host?.playSound('shield');
      _host?.onEvent('shield', data: {'left': _shields});
      floats.add(FloatText(holeX, gateY - 26 * scale, 'KALKAN!', const Color(0xFFBFEAFF), 15));
    } else {
      lives--;
      _host?.onEvent('lifeLost', data: {'left': lives});
    }
  }

  void _burst(double x, double y, int n, int hue, double speed) {
    if (bits.length > 220) return;
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * 2 * math.pi;
      final sp = (0.35 + 0.65 * _rnd.nextDouble()) * speed * scale;
      bits.add(FitBit(x, y, math.cos(a) * sp, math.sin(a) * sp - 60 * scale,
          0.4 + 0.4 * _rnd.nextDouble(), hue.toDouble(), (2 + 3 * _rnd.nextDouble()) * scale));
    }
  }

  void _win() {
    phase = FitPhase.over;
    _over = true;
    _reached = true;
    flash = 0.5;
    flashColor = Colors.white;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  void _lose() {
    phase = FitPhase.over;
    _over = true;
    _combo = 0;
    _host?.playSound('lose');
    _host?.haptic(50);
    _host?.onEvent('lose', data: {'points': _score});
  }

  /* --------------------------- çizim --------------------------- */

  int get _accent => _lv.kindSpec.accentHue; // duvar neonu (camgöbeği)
  static const int _shapeHue = 322; // kristal biçim (macenta)

  @override
  void render(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (size.width != w || size.height != h) resize(size.width, size.height);
    final def = _def;
    if (def == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0B1020));
      return;
    }
    SceneKit.backdropFor(canvas, size, def: def, time: time, horizon: 0.86);
    canvas.save();
    if (shake > 0.2) {
      canvas.translate(math.sin(time * 61.0) * shake, math.cos(time * 47.0) * shake * 0.6);
    }
    _drawSideGlow(canvas, size);
    // giden duvar (geçişten sonra aşağı bırakılır)
    if (outT > 0 && phase == FitPhase.approach) {
      final p = 1 - outT / 0.28;
      _drawWall(canvas, gateY + p * p * (h - gateY + 90), false);
    }
    var top = wallTop;
    if (phase == FitPhase.crashing) {
      top = gateY + math.sin(time * 70) * 5 * (1 - phaseT / _crashDur);
    }
    _drawWall(canvas, top, phase == FitPhase.crashing);
    _drawShape(canvas);
    _drawBits(canvas);
    canvas.restore();
    _drawStrip(canvas);
    _drawButtons(canvas);
    _drawFloats(canvas);
    _drawHint(canvas);
    if (shieldFx > 0) _drawShieldFx(canvas);
    if (flash > 0.01) {
      canvas.drawRect(
          Offset.zero & size,
          Paint()..color = flashColor.withValues(alpha: (flash * 0.6).clamp(0.0, 1.0)));
    }
  }

  /// Dokunuş yapılan yarım ekranın yumuşak parlaması (anında görsel yanıt).
  void _drawSideGlow(Canvas canvas, Size size) {
    if (sideGlow < 0.02) return;
    final a = 0.22 * sideGlow;
    final col = SceneKit.hsl(_shapeHue, 100, 70);
    final mid = size.width * 0.5;
    if (sideDir < 0) {
      canvas.drawRect(
          Rect.fromLTWH(0, 0, mid, size.height),
          Paint()
            ..shader = ui.Gradient.linear(
                Offset.zero, Offset(mid, 0), [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    } else {
      canvas.drawRect(
          Rect.fromLTWH(mid, 0, mid, size.height),
          Paint()
            ..shader = ui.Gradient.linear(Offset(size.width, 0), Offset(mid, 0),
                [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    }
  }

  /// Katmanlı neon levha: delik arkası ışık → gövde (delik boş) → katman
  /// detayları → neon üst çizgi → delik içı ışık + çerçeve.
  void _drawWall(Canvas canvas, double top, bool alarm) {
    final c = cell;
    final hx = holeX - 1.5 * c, hy = top + holePad;
    final hole = unionPath(shape.rotatedBy(holeRot).cells.toSet(), c, 5 * scale, Offset(hx, hy));
    final slab = Rect.fromLTRB(0, top, w, h + 90);
    final accent = _accent;
    // 1) delik arkasındaki ışık
    final hc = Offset(holeX, hy + 1.5 * c);
    canvas.drawCircle(
        hc,
        2.7 * c,
        Paint()
          ..shader = ui.Gradient.radial(hc, 2.7 * c, [
            Colors.white.withValues(alpha: 0.50),
            SceneKit.hsl(accent, 100, 70, 0.26),
            SceneKit.hsl(accent, 100, 60, 0),
          ], [
            0.3,
            0.62,
            1
          ]));
    // 2) gövde (delik evenOdd ile boş bırakılır)
    final body = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(slab)
      ..addPath(hole, Offset.zero);
    canvas.drawPath(
        body,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [
            SceneKit.hsl(214, 60, 26),
            SceneKit.hsl(228, 62, 14),
            SceneKit.hsl(232, 66, 8),
          ], [
            0,
            0.45,
            1
          ]));
    // 3) katman detayları (gövdeye kırpılmış)
    canvas.save();
    canvas.clipPath(body);
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..strokeWidth = 1;
    for (var y = top + 16 * scale; y < h; y += 15 * scale) {
      canvas.drawLine(Offset(0, y), Offset(w, y), line);
    }
    for (var i = 1; i < 5; i++) {
      final x = w * i / 5;
      canvas.drawLine(Offset(x, top), Offset(x, h), line);
    }
    final bolt = Paint()..color = SceneKit.hsl(accent, 80, 75, 0.55);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(Offset(w * (i + 0.5) / 5, top + 10 * scale), 1.6 * scale, bolt);
    }
    canvas.restore();
    // 4) üst yüz + neon çizgi + yukarı hale
    canvas.drawRect(
        Rect.fromLTRB(0, top, w, top + 7 * scale),
        Paint()..color = SceneKit.hsl(196, 90, alarm ? 50 : 60, 0.9));
    canvas.drawRect(
        Rect.fromLTRB(0, top - 22 * scale, w, top),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top - 22 * scale), Offset(0, top), [
            SceneKit.hsl(accent, 100, 65, 0),
            SceneKit.hsl(accent, 100, 65, 0.38),
          ]));
    canvas.drawLine(
        Offset(0, top),
        Offset(w, top),
        Paint()
          ..color = (alarm ? const Color(0xFFFFB3A7) : Colors.white).withValues(alpha: 0.95)
          ..strokeWidth = 2);
    // 5) delik: içten aydınlık + çerçeve
    canvas.save();
    canvas.clipPath(hole);
    canvas.drawRect(
        Rect.fromLTRB(hx - c, hy - c, hx + 4 * c, hy + 4 * c),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, hy), Offset(0, hy + 3 * c), [
            Colors.white.withValues(alpha: 0.46 + 0.4 * rimFlash),
            SceneKit.hsl(accent, 100, 70, 0.12 + 0.5 * rimFlash),
          ]));
    canvas.restore();
    canvas.drawPath(
        hole,
        Paint()
          ..color = SceneKit.hsl(alarm ? 8 : accent, 100, 65, 0.32 + 0.4 * rimFlash)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9);
    canvas.drawPath(
        hole,
        Paint()
          ..color = (alarm ? const Color(0xFFFF8A7A) : Colors.white).withValues(alpha: 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
  }

  /// Fasetli kristal biçim: hale → iz → gövde gradyeni → fasetler → kenar.
  void _drawShape(Canvas canvas) {
    if (shattered) return;
    final c = cell;
    var a = 1.0, sc = 1.0;
    if (phase == FitPhase.passing) {
      final k = (phaseT / _passDur).clamp(0.0, 1.0);
      a = 1 - _smooth((k - 0.35) / 0.65);
      sc = 1 - 0.12 * k;
    }
    if (a <= 0.01) return;
    final center = Offset(holeX, shapeY);
    final path = unionPath(shape.cells.toSet(), c, 6 * scale, Offset(-1.5 * c, -1.5 * c));
    final hue = _shapeHue;
    // dış hale
    canvas.drawCircle(
        center,
        2.3 * c,
        Paint()
          ..shader = ui.Gradient.radial(center, 2.3 * c, [
            SceneKit.hsl(hue, 100, 65, 0.34 * a),
            SceneKit.hsl(hue, 100, 60, 0.10 * a),
            SceneKit.hsl(hue, 100, 55, 0),
          ], [
            0.35,
            0.7,
            1
          ]));
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    // iz (düşme hissi)
    for (var g = 1; g <= 2; g++) {
      canvas.save();
      canvas.translate(0, -g * 15 * scale);
      canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.09 * a / g));
      canvas.restore();
    }
    canvas.scale(sc * (1 + 0.10 * pulse), sc * (1 + 0.10 * pulse));
    canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(-c, -c), Offset(c, c), [
            SceneKit.hsl(hue - 10, 100, 76).withValues(alpha: a),
            SceneKit.hsl(hue, 92, 58).withValues(alpha: a),
            SceneKit.hsl(hue + 22, 92, 40).withValues(alpha: a),
          ], [
            0,
            0.5,
            1
          ]));
    // fasetler
    canvas.save();
    canvas.clipPath(path);
    for (final (col, row) in shape.cells) {
      final x = (col - 1.5) * c, y = (row - 1.5) * c;
      final tl = Offset(x, y), tr = Offset(x + c, y), bl = Offset(x, y + c), br = Offset(x + c, y + c);
      canvas.drawPath(
          Path()
            ..moveTo(tl.dx, tl.dy)
            ..lineTo(tr.dx, tr.dy)
            ..lineTo(bl.dx, bl.dy)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: 0.20 * a));
      canvas.drawPath(
          Path()
            ..moveTo(tr.dx, tr.dy)
            ..lineTo(br.dx, br.dy)
            ..lineTo(bl.dx, bl.dy)
            ..close(),
          Paint()..color = Colors.black.withValues(alpha: 0.17 * a));
      canvas.drawRect(
          Rect.fromLTWH(x + 2, y + 2, c - 4, c - 4),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.13 * a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
    }
    canvas.restore();
    canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.92 * a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round);
    canvas.restore();
  }

  void _drawBits(Canvas canvas) {
    for (final b in bits) {
      final k = (b.life / b.max).clamp(0.0, 1.0);
      canvas.drawLine(
          Offset(b.x, b.y),
          Offset(b.x - b.vx * 0.03, b.y - b.vy * 0.03),
          Paint()
            ..color = _mix(SceneKit.hsl(b.hue.round(), 100, 68), Colors.white, k * 0.7)
                .withValues(alpha: k)
            ..strokeWidth = b.size * 0.8
            ..strokeCap = StrokeCap.round);
    }
  }

  void _drawStrip(Canvas canvas) {
    final r = Rect.fromLTRB(14, h * 0.166, w - 14, h * 0.2215);
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(14)),
        Paint()..color = Colors.black.withValues(alpha: 0.30));
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(14)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    final cy = r.top + r.height * 0.63;
    // canlar
    for (var i = 0; i < 3; i++) {
      final on = i < lives;
      _heart(
          canvas,
          Offset(r.left + 22 + i * 24, cy),
          8 * scale + 2,
          on ? const Color(0xFFFF5470) : Colors.white.withValues(alpha: 0.16),
          filled: on);
    }
    _text(canvas, 'CAN', Offset(r.left + 12, r.top + 10), 8.5, Colors.white.withValues(alpha: 0.55),
        align: TextAlign.left, spacing: 1.4);
    // seri
    if (streak > 0) {
      final hot = streak >= 4;
      final col = hot ? SceneKit.hsl(40, 100, 64) : Colors.white;
      _text(canvas, 'SERİ ×$streak${hot ? '  ·2' : ''}', Offset(r.center.dx, cy), 15, col,
          w: FontWeight.w800);
    }
    // kalkan
    if (_shields > 0) {
      _shieldIcon(canvas, Offset(r.right - 22, cy), 9 * scale + 2, const Color(0xFF8CD9FF));
      _text(canvas, 'KALKAN', Offset(r.right - 12, r.top + 10), 8.5,
          const Color(0xFF8CD9FF).withValues(alpha: 0.8),
          align: TextAlign.right, spacing: 1.4);
    }
  }

  /// Sol/sağ döndürme düğmeleri (her yarım ekran dokunuş alanı; düğme ipucu).
  void _drawButtons(Canvas canvas) {
    final br = 30 * scale + 6;
    final by = h * 0.43;
    final left = Offset(br + 24, by), right = Offset(w - br - 24, by);
    for (final cw in [false, true]) {
      final c = cw ? right : left;
      final pressed = _btnT > 0 && sideDir == (cw ? 1 : -1);
      canvas.drawCircle(
          c,
          br + 6 * _btnT * (pressed ? 1 : 0),
          Paint()
            ..color = SceneKit.hsl(_shapeHue, 100, 65, pressed ? 0.30 * _btnT : 0));
      canvas.drawCircle(
          c,
          br,
          Paint()..color = Colors.black.withValues(alpha: 0.34));
      canvas.drawCircle(
          c,
          br,
          Paint()
            ..color = Colors.white.withValues(alpha: pressed ? 0.9 : 0.22)
            ..style = PaintingStyle.stroke
            ..strokeWidth = pressed ? 2.4 : 1.4);
      _rotIcon(
          canvas,
          c,
          13 * scale + 3,
          cw,
          pressed ? SceneKit.hsl(_shapeHue, 100, 78) : Colors.white.withValues(alpha: 0.85));
      _text(canvas, cw ? 'SAĞ' : 'SOL', Offset(c.dx, by + br + 14), 10,
          Colors.white.withValues(alpha: 0.6), spacing: 1.6);
    }
  }

  void _drawFloats(Canvas canvas) {
    for (final f in floats) {
      final k = (f.t / 1.1).clamp(0.0, 1.0);
      final a = k < 0.15 ? k / 0.15 : 1 - _smooth((k - 0.5) / 0.5);
      _text(canvas, f.text, Offset(f.x, f.y - 46 * scale * _ease(k)), f.size,
          f.color.withValues(alpha: a), w: FontWeight.w900, outline: Colors.black);
    }
  }

  void _drawHint(Canvas canvas) {
    if (_over || wallNo > 1) return;
    final msg = 'Sol ya da sağa dokun: şekli deliğe uydur';
    final tp = _layoutText(msg, 12.5, FontWeight.w700, Colors.white);
    final tw = tp.width, th = tp.height;
    tp.dispose();
    final c = Offset(w / 2, h * 0.945);
    const pad = 12.0;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: tw + pad * 2, height: th + pad * 1.3),
            const Radius.circular(12)),
        Paint()..color = Colors.black.withValues(alpha: 0.42));
    _text(canvas, msg, c, 12.5, Colors.white);
  }

  void _drawShieldFx(Canvas canvas) {
    final k = 1 - shieldFx;
    final c = Offset(holeX, shapeY1);
    final rr = (cell + 300 * _ease(k)) * scale;
    canvas.drawCircle(
        c,
        rr,
        Paint()
          ..color = const Color(0xFF8CD9FF).withValues(alpha: (1 - k) * 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * (1 - k) + 1);
  }

  /* --------------------------- yardımcılar --------------------------- */

  static double _ease(double u) => u * u * (3 - 2 * u);
  static double _smooth(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static Color _mix(Color a, Color b, double t) => Color.from(
        alpha: a.a + (b.a - a.a) * t,
        red: a.r + (b.r - a.r) * t,
        green: a.g + (b.g - a.g) * t,
        blue: a.b + (b.b - a.b) * t,
      );

  /// Hücre birleşiminin dış hattı: dışbüker köşeler [rad] ile yuvarlak,
  /// girinti köşeleri hafif yuvarlak. Hücre (c, r) = [c·cell,(c+1)·cell]².
  Path unionPath(Set<(int, int)> cells, double cell, double rad, Offset origin) {
    // yönlü kenarlar (saat yönünün tersi): üst →, sağ ↓, alt ←, sol ↑
    final byStart = <(int, int), (int, int)>{};
    for (final (c, r) in cells) {
      if (!cells.contains((c, r - 1))) byStart[(c, r)] = (c + 1, r);
      if (!cells.contains((c + 1, r))) byStart[(c + 1, r)] = (c + 1, r + 1);
      if (!cells.contains((c, r + 1))) byStart[(c + 1, r + 1)] = (c, r + 1);
      if (!cells.contains((c - 1, r))) byStart[(c, r + 1)] = (c, r);
    }
    final p = Path();
    final visited = <(int, int)>{};
    for (final start in byStart.keys) {
      if (visited.contains(start)) continue;
      final pts = <(int, int)>[];
      var cur = start;
      while (!visited.contains(cur) && byStart.containsKey(cur)) {
        visited.add(cur);
        pts.add(cur);
        cur = byStart[cur]!;
      }
      if (pts.length < 4) continue;
      final n = pts.length;
      var first = true;
      for (var i = 0; i < n; i++) {
        final prev = pts[(i + n - 1) % n], v = pts[i], next = pts[(i + 1) % n];
        final dinX = (v.$1 - prev.$1).sign, dinY = (v.$2 - prev.$2).sign;
        final doutX = (next.$1 - v.$1).sign, doutY = (next.$2 - v.$2).sign;
        if (dinX == doutX && dinY == doutY) continue; // düz devam
        var filled = 0;
        for (final (dc, dr) in const [(-1, -1), (0, -1), (0, 0), (-1, 0)]) {
          if (cells.contains((v.$1 + dc, v.$2 + dr))) filled++;
        }
        final rr = filled == 1 ? rad : rad * 0.45;
        final vx = origin.dx + v.$1 * cell, vy = origin.dy + v.$2 * cell;
        final ax = vx - dinX * rr, ay = vy - dinY * rr;
        final bx = vx + doutX * rr, by = vy + doutY * rr;
        if (first) {
          p.moveTo(ax, ay);
          first = false;
        } else {
          p.lineTo(ax, ay);
        }
        p.quadraticBezierTo(vx, vy, bx, by);
      }
      p.close();
    }
    return p;
  }

  TextPainter _layoutText(String s, double size, FontWeight weight, Color color,
          {double spacing = 0.3}) =>
      TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(
                fontFamily: 'Inter',
                color: color,
                fontSize: size,
                fontWeight: weight,
                letterSpacing: spacing,
                height: 1.05)),
        textDirection: TextDirection.ltr,
      )..layout();

  /// [at] = merkez (align center), sol-üst (left) ya da sağ-üst (right).
  void _text(Canvas canvas, String s, Offset at, double size, Color color,
      {FontWeight w = FontWeight.w700,
      double spacing = 0.3,
      TextAlign align = TextAlign.center,
      Color? outline}) {
    final tp = _layoutText(s, size, w, color, spacing: spacing);
    final dx = switch (align) {
      TextAlign.left => at.dx,
      TextAlign.right => at.dx - tp.width,
      _ => at.dx - tp.width / 2,
    };
    final dy = align == TextAlign.center ? at.dy - tp.height / 2 : at.dy;
    if (outline != null) {
      final o = _layoutText(s, size, w, outline, spacing: spacing);
      const offs = [Offset(-1.6, 0), Offset(1.6, 0), Offset(0, -1.6), Offset(0, 1.6)];
      for (final d in offs) {
        o.paint(canvas, Offset(dx + d.dx, dy + d.dy));
      }
      o.dispose();
    }
    tp.paint(canvas, Offset(dx, dy));
    tp.dispose();
  }

  void _heart(Canvas canvas, Offset c, double s, Color col, {required bool filled}) {
    final p = Path()
      ..moveTo(c.dx, c.dy + s * 0.8)
      ..cubicTo(c.dx - s * 1.35, c.dy - s * 0.15, c.dx - s * 0.65, c.dy - s * 1.05, c.dx,
          c.dy - s * 0.35)
      ..cubicTo(c.dx + s * 0.65, c.dy - s * 1.05, c.dx + s * 1.35, c.dy - s * 0.15, c.dx,
          c.dy + s * 0.8)
      ..close();
    final paint = Paint()..color = col;
    if (!filled) {
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = 1.6;
    }
    canvas.drawPath(p, paint);
  }

  void _shieldIcon(Canvas canvas, Offset c, double s, Color col) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s)
      ..lineTo(c.dx + s * 0.82, c.dy - s * 0.62)
      ..lineTo(c.dx + s * 0.82, c.dy + s * 0.1)
      ..quadraticBezierTo(c.dx + s * 0.7, c.dy + s * 0.72, c.dx, c.dy + s)
      ..quadraticBezierTo(c.dx - s * 0.7, c.dy + s * 0.72, c.dx - s * 0.82, c.dy + s * 0.1)
      ..lineTo(c.dx - s * 0.82, c.dy - s * 0.62)
      ..close();
    canvas.drawPath(p, Paint()..color = col);
  }

  /// Döndürme oku: [cw] = saat yönü (sağ), değilse sola (ayna).
  void _rotIcon(Canvas canvas, Offset c, double r, bool cw, Color col) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    if (!cw) canvas.scale(-1, 1);
    canvas.drawArc(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2),
        -math.pi * 0.25,
        math.pi * 1.35,
        false,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round);
    final a = math.pi * 1.1;
    final tipX = math.cos(a) * r, tipY = math.sin(a) * r;
    final tx = -math.sin(a), ty = math.cos(a); // teğet (saat yönü)
    final nx = math.cos(a), ny = math.sin(a); // dışa normal
    final head = Path()
      ..moveTo(tipX + tx * r * 0.6, tipY + ty * r * 0.6)
      ..lineTo(tipX + nx * r * 0.55 - tx * r * 0.25, tipY + ny * r * 0.55 - ty * r * 0.25)
      ..lineTo(tipX - nx * r * 0.55 - tx * r * 0.25, tipY - ny * r * 0.55 - ty * r * 0.25)
      ..close();
    canvas.drawPath(head, Paint()..color = col);
    canvas.restore();
  }
}
