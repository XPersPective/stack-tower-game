/// RENK LABI — Renk Karıştırma (PB-048).
///
/// Nicel tahmin oyunu — antolojide başka yok. Üstte HEDEF renk kartı,
/// ortada cam şişe (mevcut karışım), altta 4 kaynak (camgöbeği, macenta,
/// sarı, beyaz). Kaynağa dokun → şişeye bir damla düşer; şişedeki renk
/// damlaların ortalamasıdır. Şişeye dokun → KONTROL: hedefle fark tolerans
/// içindeyse tur çözülür (kalan damla bonusu), yoksa kombo kırılır. Son
/// damla düşünce kontrol otomatik yapılır. Damla bittiği halde skor hedefin
/// altındaysa kalkan yarım şişe daha verir, yoksa kayıp. Her hedef 2–3
/// damlayla birebir elde edilebilir renkten seçilir.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Kaynak damlalar: camgöbeği, macenta, sarı, beyaz.
const List<Color> kMixSources = [
  Color(0xFF1FB6E0),
  Color(0xFFE24CC6),
  Color(0xFFEFC93A),
  Color(0xFFF4F4F8),
];

/// 0..1 normalize öklid renk uzaklığı.
double colorDistance(Color a, Color b) {
  final dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b;
  return math.sqrt(dr * dr + dg * dg + db * db) / math.sqrt(3);
}

Color _mix(List<int> idx) {
  var r = 0.0, g = 0.0, b = 0.0;
  for (final i in idx) {
    final c = kMixSources[i];
    r += c.r;
    g += c.g;
    b += c.b;
  }
  final n = idx.length;
  return Color.from(alpha: 1, red: r / n, green: g / n, blue: b / n);
}

class ColorMixGame implements MiniGame {
  @override
  GameKind get kind => GameKind.colorMix;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  Color goal = const Color(0xFF000000);
  final List<int> drops = []; // şişedeki damlaların kaynak indeksi
  int dropsMax = 8; // şişe kapasitesi (kalkan genişletir)
  int rounds = 0; // çözülen tur
  double tol = 0.1;
  double time = 0, flash = 0, shake = 0, dropFx = 9, solveFx = 9, missFx = 9;
  int dropFrom = 0;
  double _autoAt = -1; // son damladan sonra otomatik kontrol sayacı
  final math.Random _rnd = math.Random();

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  bool _over = false, _reached = false;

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

  /// Şişedeki renk (damla yoksa null).
  Color? get current => drops.isEmpty ? null : _mix(drops);
  int get dropsLeft => dropsMax - drops.length;

  /// Hedefe yakınlık 0..1 (1 = tolerans içinde).
  double get closeness {
    final cur = current;
    if (cur == null) return 0;
    return (1 - colorDistance(cur, goal) / tol).clamp(0.0, 1.0);
  }

  Rect get card => Rect.fromLTWH(w * 0.25, 100 * scale, w * 0.5, 94 * scale);
  Rect get flask => Rect.fromLTWH(w * 0.27, h * 0.34, w * 0.46, h * 0.29);
  Offset get flaskCenter => flask.center;
  double get sourceR => 34 * scale;
  Offset sourceCenter(int i) => Offset(w * (0.14 + 0.24 * i), h * 0.8);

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
    rounds = 0;
    time = 0;
    flash = 0;
    shake = 0;
    dropFx = 9;
    solveFx = 9;
    missFx = 9;
    _autoAt = -1;
    final s = def.speed;
    tol = (0.115 - s * 0.016).clamp(0.06, 0.115);
    dropsMax = 6 + (s * 2.5).round();
    _newTarget();
    host.playSound('start');
  }

  /// Hedef: 2 ya da 3 damlanın birebir karışımı (her zaman elde edilebilir).
  void _newTarget() {
    drops.clear();
    final n = _rnd.nextBool() ? 2 : 3;
    goal = _mix([for (var i = 0; i < n; i++) _rnd.nextInt(kMixSources.length)]);
  }

  @override
  void onTap(Offset local) {
    if (_over) return;
    for (var i = 0; i < kMixSources.length; i++) {
      if ((sourceCenter(i) - local).distance <= sourceR * 1.25) {
        _addDrop(i);
        return;
      }
    }
    if (flask.inflate(10).contains(local)) _check();
  }

  void _addDrop(int i) {
    if (drops.length >= dropsMax) {
      _host?.haptic(3);
      return;
    }
    drops.add(i);
    dropFrom = i;
    dropFx = 0;
    _host?.playSound('pop');
    _host?.haptic(5);
    if (dropsLeft == 0) _autoAt = 0.35; // son damla: kısa süre sonra kontrol
  }

  void _check() {
    final cur = current;
    if (cur == null) {
      _host?.haptic(3);
      return;
    }
    _autoAt = -1;
    final d = colorDistance(cur, goal);
    if (d <= tol) {
      final used = drops.length;
      _score += 2 + dropsLeft ~/ 3;
      _combo++;
      if (d <= tol * 0.3 && used <= 3) _perfects++;
      rounds++;
      solveFx = 0;
      flash = 0.18;
      _host?.playSound(_combo >= 3 ? 'perfect' : 'coin', combo: _combo);
      _host?.haptic(12);
      if (_def.target > 0 && _score >= _def.target) {
        _win();
        return;
      }
      _newTarget();
    } else {
      _combo = 0;
      missFx = 0;
      shake = 8;
      _host?.playSound('pop');
      _host?.haptic(10);
      if (dropsLeft <= 0) _outOfDrops();
    }
  }

  void _outOfDrops() {
    if (_shields > 0) {
      _shields--;
      // kalkan: şişe kapasitesi yarıya kadar genişler — kalan damlalarla
      // aynı hedef düzeltilebilir
      dropsMax += (dropsMax ~/ 2).clamp(2, 8);
      flash = 0.3;
      _host?.playSound('shield');
      _host?.haptic(25);
      return;
    }
    _over = true;
    _combo = 0;
    _host?.playSound('lose');
    _host?.haptic(50);
    _host?.onEvent('lose', data: {'points': _score});
  }

  void _win() {
    _over = true;
    _reached = true;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  /// Test kancaları.
  void setShieldsForTest(int n) => _shields = n;
  void fillForTest(List<int> idx) {
    drops
      ..clear()
      ..addAll(idx);
    _autoAt = -1;
  }

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 40);
    dropFx = math.min(9, dropFx + dt);
    solveFx = math.min(9, solveFx + dt);
    missFx = math.min(9, missFx + dt);
    if (_autoAt >= 0) {
      _autoAt -= dt;
      if (_autoAt <= 0 && dropsLeft == 0) _check();
    }
  }

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  /* ----------------------------- render ----------------------------- */

  @override
  void render(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.93);

    canvas.save();
    canvas.translate((_rnd.nextDouble() - 0.5) * shake, (_rnd.nextDouble() - 0.5) * shake);

    // hedef kartı
    final c = card;
    final pulse = 0.5 + 0.5 * math.sin(time * 3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(c.inflate(5), const Radius.circular(26)),
      Paint()..color = goal.withValues(alpha: .16 + .1 * pulse),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(c, const Radius.circular(22)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [goal, Color.lerp(goal, Colors.black, .35)!],
        ).createShader(c),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(c, const Radius.circular(22)),
      Paint()
        ..color = Colors.white.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // kartta hedef işareti: dört köşe çengeli
    final hook = Paint()
      ..color = Colors.white.withValues(alpha: .8)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final (dx, dy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      final px = c.center.dx + dx * c.width / 2 * .86;
      final py = c.center.dy + dy * c.height / 2 * .8;
      canvas.drawLine(Offset(px, py), Offset(px - dx * 12, py), hook);
      canvas.drawLine(Offset(px, py), Offset(px, py - dy * 12), hook);
    }

    // yakınlık çubuğu: kırmızı (uzak) → yeşil (tolerans içinde)
    final bar = Rect.fromLTWH(w * 0.18, c.bottom + 14 * scale, w * 0.64, 6 * scale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, const Radius.circular(3)),
      Paint()..color = Colors.white.withValues(alpha: .1),
    );
    final q = closeness;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(bar.left, bar.top, bar.width * q, bar.height),
          const Radius.circular(3)),
      Paint()..color = Color.lerp(const Color(0xFFFF6B6B), const Color(0xFF7CFFB2), q)!,
    );

    // şişe: boyun + gövde; sıvı seviyesi damla sayısıyla orantılı
    final f = flask;
    final bottle = Path()
      ..moveTo(f.center.dx - f.width * .14, f.top)
      ..lineTo(f.center.dx - f.width * .14, f.top + f.height * .22)
      ..quadraticBezierTo(f.left, f.top + f.height * .3, f.left, f.top + f.height * .46)
      ..lineTo(f.left, f.bottom - f.width * .12)
      ..quadraticBezierTo(f.left, f.bottom, f.left + f.width * .12, f.bottom)
      ..lineTo(f.right - f.width * .12, f.bottom)
      ..quadraticBezierTo(f.right, f.bottom, f.right, f.bottom - f.width * .12)
      ..lineTo(f.right, f.top + f.height * .46)
      ..quadraticBezierTo(
          f.right, f.top + f.height * .3, f.center.dx + f.width * .14, f.top + f.height * .22)
      ..lineTo(f.center.dx + f.width * .14, f.top)
      ..close();
    canvas.drawPath(bottle, Paint()..color = Colors.white.withValues(alpha: .07));
    final cur = current;
    if (cur != null) {
      canvas.save();
      canvas.clipPath(bottle);
      final lvl = f.bottom - f.height * .8 * drops.length / dropsMax;
      final liquid = Rect.fromLTRB(f.left, lvl, f.right, f.bottom);
      canvas.drawRect(
        liquid,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [cur.withValues(alpha: .85), Color.lerp(cur, Colors.black, .3)!],
          ).createShader(liquid),
      );
      // sıvı yüzeyi: hafif dalga
      final wave = Path()..moveTo(f.left, lvl);
      for (var x = f.left; x <= f.right; x += 6) {
        wave.lineTo(x, lvl + math.sin(x * 0.12 + time * 4) * 2);
      }
      canvas.drawPath(
        wave,
        Paint()
          ..color = Colors.white.withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.restore();
    }
    // cam parlaması + kontur
    canvas.drawLine(
      Offset(f.left + f.width * .12, f.top + f.height * .5),
      Offset(f.left + f.width * .12, f.bottom - f.height * .1),
      Paint()
        ..color = Colors.white.withValues(alpha: .22)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      bottle,
      Paint()
        ..color = Colors.white.withValues(alpha: .45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // düşen damla animasyonu (kaynaktan şişeye kavis)
    if (dropFx < 0.45) {
      final k = dropFx / 0.45;
      final from = sourceCenter(dropFrom);
      final to = Offset(f.center.dx, f.top + f.height * .1);
      final p = Offset.lerp(from, to, k)! - Offset(0, math.sin(k * math.pi) * 60);
      canvas.drawCircle(p, 7 * scale, Paint()..color = kMixSources[dropFrom]);
    }

    // kaynak düğmeleri
    for (var i = 0; i < kMixSources.length; i++) {
      final c0 = sourceCenter(i);
      final r = sourceR;
      final dim = dropsLeft > 0 ? 1.0 : .35;
      canvas.drawCircle(
        c0,
        r * 1.5,
        Paint()
          ..color = kMixSources[i].withValues(alpha: .12 * dim)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawCircle(c0, r, Paint()..color = kMixSources[i].withValues(alpha: .92 * dim));
      canvas.drawCircle(
        Offset(c0.dx - r * .3, c0.dy - r * .35),
        r * .18,
        Paint()..color = Colors.white.withValues(alpha: .7),
      );
      canvas.drawCircle(
        c0,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: .5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // çözülme halkası / ıskalama çentiği
    if (solveFx < 0.6) {
      final k = solveFx / 0.6;
      canvas.drawCircle(
        c.center,
        40 * scale + k * 150 * scale,
        Paint()
          ..color = Colors.white.withValues(alpha: (1 - k) * .8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - k) + 1,
      );
    }
    if (missFx < 0.4) {
      final k = missFx / 0.4;
      canvas.drawCircle(
        f.center,
        30 * scale + k * 40 * scale,
        Paint()
          ..color = const Color(0xFFFF6B6B).withValues(alpha: (1 - k) * .8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.restore();

    if (flash > 0) {
      canvas.drawRect(
          Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}
