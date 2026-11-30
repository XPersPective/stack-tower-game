/// AYNA İKİZ — Mirror (PB-045, DESIGN-20GAMES #8: Ayna simetrisi).
///
/// İki ikiz AYNA-simetrik yürür: sol yarıya dokun → ikisi SOLA adım
/// (ikiz tersine); sağ yarıya dokun → ikisi SAĞA (ikiz tersine). Çukurlar
/// asimetrik — adım sayısı ORTAK olduğu için ikisini de güvende tutan
/// plan gerekir. Faz köprüleri her adımda açılıp kapanır. İkizler de
/// karşılıklı uçlara varınca sahne çözülür. Bütçe bitince kayıp.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Çukur — faz köprüsü: (adım + faz) çift ise sağlam.
class Pit {
  final int cell;
  final int phase;
  Pit(this.cell, this.phase);
}

class MirrorTwinsGame implements MiniGame {
  @override
  GameKind get kind => GameKind.mirrorTwins;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  int L = 13;
  int hero = 0; // sol ikiz konumu
  int twin = 0; // sağ ikiz konumu (ayna: L-1-hero başlangıçta)
  int goalHero = 0, goalTwin = 0;
  final List<Pit> pits = [];
  int steps = 0;
  int budget = 0;
  final List<TwinStepFx> trail = [];

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  int _stage = 0;
  bool _over = false;
  bool _reached = false;
  double time = 0, flash = 0, shake = 0;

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

  double get boardX => 24 * scale;
  /// Koridor oyun bandında (HUD ↔ ufuk) ortalanır.
  double get boardY => h * 0.46 - cellH / 2;
  double get cellW => (w - 48 * scale) / L;
  double get cellH => 78 * scale;

  @override
  void resize(double vw, double vh) {
    w = math.max(320, vw);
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
    time = 0;
    flash = 0;
    shake = 0;
    _stage = 0;
    trail.clear();
    _newStage();
    host.playSound('start');
  }

  /// Çözülebilir sahne: durum uzayında BFS (hero,twin,faz) ile garanti.
  void _newStage() {
    L = math.min(15, 11 + (_stage / 2).floor());
    budget = L * 3;
    final rnd = math.Random(_def.i * 29 + _stage * 71 + 3);
    for (var attempt = 0; attempt < 80; attempt++) {
      pits.clear();
      final pitCount = 2 + rnd.nextInt(2) + (_stage > 2 ? 1 : 0);
      for (var i = 0; i < pitCount; i++) {
        final cell = 2 + rnd.nextInt(L - 4);
        if (pits.any((p) => p.cell == cell)) continue;
        pits.add(Pit(cell, rnd.nextInt(2)));
      }
      hero = 0;
      twin = L - 1;
      goalHero = L - 1;
      goalTwin = 0;
      steps = 0;
      if (_solvable()) return;
    }
    // son çare: çukursuz sahne
    pits.clear();
    hero = 0;
    twin = L - 1;
    goalHero = L - 1;
    goalTwin = 0;
    steps = 0;
  }

  /// BFS: (hero, twin, parity) → hedef ulaşılabilir mi.
  bool _solvable() {
    final start = (hero, twin, 0);
    final seen = <(int, int, int)>{start};
    final queue = <(int, int, int)>[start];
    while (queue.isNotEmpty) {
      final (h, t, par) = queue.removeAt(0);
      if (h == goalHero && t == goalTwin) return true;
      for (final dir in [-1, 1]) {
        final nh = h + dir;
        final nt = t - dir;
        if (nh < 0 || nh >= L || nt < 0 || nt >= L) continue;
        if (_deadly(nh, par)) continue;
        if (_deadly(nt, par)) continue;
        final state = (nh, nt, (par + 1) % 2);
        if (seen.add(state)) queue.add(state);
      }
    }
    return false;
  }

  bool _deadly(int cell, int parity) {
    for (final p in pits) {
      if (p.cell == cell && (parity + p.phase) % 2 != 0) return true;
    }
    return false;
  }

  /// Dokun: sol yarı = ikisi sola (ikiz sağa), sağ yarı = tersi.
  @override
  void onTap(Offset local) {
    if (_over) return;
    final dir = local.dx < w / 2 ? -1 : 1;
    _step(dir);
  }

  void _step(int dir) {
    final nh = hero + dir;
    final nt = twin - dir;
    final parity = steps % 2;
    // kenar: biri çıkarsa adım yok sayılır
    if (nh < 0 || nh >= L || nt < 0 || nt >= L) {
      _host?.haptic(3);
      return;
    }
    steps++;
    budget--;
    // çukur kontrolü (kalkan: o adımı bağışlar)
    if (_deadly(nh, parity) || _deadly(nt, parity)) {
      if (_shields > 0) {
        _shields--;
        shake = 14;
        flash = 0.25;
        _combo = 0;
        _host?.playSound('shield');
        _host?.haptic(25);
        // adım gerçekleşmez — köprü kapalıydı
        steps--;
        budget++;
        return;
      }
      _over = true;
      _combo = 0;
      _host?.playSound('lose');
      _host?.haptic(50);
      _host?.onEvent('lose', data: {'points': _score});
      return;
    }
    hero = nh;
    twin = nt;
    trail.add(TwinStepFx(hero, twin));
    if (trail.length > 10) trail.removeAt(0);
    _host?.haptic(5);
    _host?.playSound('place');
    if (hero == goalHero && twin == goalTwin) {
      _stageClear();
    } else if (budget <= 0) {
      _over = true;
      _combo = 0;
      _host?.playSound('lose');
      _host?.haptic(40);
      _host?.onEvent('lose', data: {'points': _score});
    }
  }

  void _stageClear() {
    _score += 10 + _stage * 2;
    _combo++;
    if (budget > L) _perfects++;
    _stage++;
    flash = 0.25;
    _host?.playSound('perfect', combo: _combo);
    _host?.haptic(15);
    if (_def.target > 0 && _score >= _def.target) {
      _win();
      return;
    }
    _newStage();
  }

  void _win() {
    _over = true;
    _reached = true;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  /// Test kancaları.
  int get stageForTest => _stage;
  int get budgetForTest => budget;
  List<Pit> get pitsForTest => pits;
  void setShieldsForTest(int n) => _shields = n;

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    for (var i = trail.length - 1; i >= 0; i--) {
      trail[i].life += dt;
      if (trail[i].life > 0.6) trail.removeAt(i);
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
    // ilk kare resize'tan önce gelebilir — w/h=0 iken çizim NaN üretir
    if (w <= 0 || h <= 0) return;
    final theme = _def.theme;
    final bgRect = Offset.zero & size;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);

    canvas.save();
    final midY = boardY + cellH / 2;
    const heroHue = 200.0, twinHue = 322.0;

    // ayna ekseni — ortada dikey ışık hattı (ikizlik hissi)
    canvas.drawLine(
        Offset(w / 2, boardY - 60 * scale),
        Offset(w / 2, boardY + cellH + 30 * scale),
        Paint()
          ..color = Colors.white.withValues(alpha: .25)
          ..strokeWidth = 1.6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));

    // koridor çerçevesi + hücreleri
    final corridor = Rect.fromLTWH(boardX - 4 * scale, boardY - 4 * scale,
        L * cellW + 6 * scale, cellH + 8 * scale);
    canvas.drawRRect(
        RRect.fromRectAndRadius(corridor, Radius.circular(12 * scale)),
        Paint()
          ..color = const Color(0xFF0B1220).withValues(alpha: .30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    for (var i = 0; i < L; i++) {
      final rect = Rect.fromLTWH(boardX + i * cellW, boardY, cellW - 3, cellH);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(6 * scale)),
          Paint()..color = Colors.white.withValues(alpha: .055));
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(6 * scale)),
          Paint()
            ..color = Colors.white.withValues(alpha: .13)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
    }

    // çukur + faz köprüleri
    for (final p in pits) {
      final rect = Rect.fromLTWH(boardX + p.cell * cellW, boardY, cellW - 3, cellH);
      final solid = (steps + p.phase) % 2 == 0;
      if (solid) {
        // köprü: kalın tahta, üst kenarı aydınlık
        canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(2), Radius.circular(5 * scale)),
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _hsl(theme.glow.toDouble(), 60, 58).withValues(alpha: .95),
                  _hsl(theme.glow.toDouble(), 70, 36).withValues(alpha: .95),
                ],
              ).createShader(rect));
        for (var k = 1; k <= 2; k++) {
          final y = rect.top + rect.height * k / 3;
          canvas.drawLine(Offset(rect.left + 5, y), Offset(rect.right - 5, y), Paint()
            ..color = Colors.black.withValues(alpha: .22)
            ..strokeWidth = 1.4);
        }
        canvas.drawLine(Offset(rect.left + 4, rect.top + 2), Offset(rect.right - 4, rect.top + 2),
            Paint()..color = Colors.white.withValues(alpha: .55)..strokeWidth = 1.4);
      } else {
        // açık çukur: kızıl uyarı taraması
        canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(6 * scale)),
            Paint()..color = Colors.redAccent.withValues(alpha: .16));
        for (var k = 0; k < 3; k++) {
          final x0 = rect.left + rect.width * (k + 0.25) / 3;
          canvas.drawLine(
              Offset(x0, rect.bottom - 6 * scale),
              Offset(x0 + 7 * scale, rect.top + 6 * scale),
              Paint()
                ..color = Colors.redAccent.withValues(alpha: .75)
                ..strokeWidth = 2
                ..strokeCap = StrokeCap.round);
        }
        canvas.drawRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(6 * scale)),
            Paint()
              ..color = Colors.redAccent.withValues(alpha: .7)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6);
      }
    }

    // hedefler — karşıt uçlarda, her ikizin kendi renginde ışık kapısı
    for (final (cell, hue) in [(goalHero, heroHue), (goalTwin, twinHue)]) {
      final rect = Rect.fromLTWH(
          boardX + cell * cellW + 3, boardY - 10 * scale, cellW - 9, cellH + 20 * scale);
      final gate = RRect.fromRectAndRadius(rect, Radius.circular(9 * scale));
      canvas.drawRRect(gate, Paint()
        ..color = _hsl(hue, 90, 62).withValues(alpha: .30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      canvas.drawRRect(gate, Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_hsl(hue, 90, 62).withValues(alpha: .42), _hsl(hue, 90, 62).withValues(alpha: .10)],
        ).createShader(rect));
      canvas.drawRRect(gate, Paint()
        ..color = _hsl(hue, 60, 84).withValues(alpha: .9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
    }

    // iz hayaletleri
    for (final t in trail) {
      final a = (1 - t.life / 0.6) * .28;
      for (final cell in [t.hero, t.twin]) {
        canvas.drawCircle(
            Offset(boardX + cell * cellW + cellW / 2 - 1.5, midY),
            12 * scale,
            Paint()..color = Colors.white.withValues(alpha: a));
      }
    }

    // ikizler — ayna simetrik ışık çekirdekleri (altında hedefe doğru ok)
    final tr = math.min(17 * scale, cellW * 0.38);
    for (final (cell, hue, toRight) in [(hero, heroHue, true), (twin, twinHue, false)]) {
      final c = Offset(boardX + cell * cellW + cellW / 2 - 1.5, midY);
      canvas.drawCircle(c, tr * 2.0, Paint()
        ..color = _hsl(hue, 95, 65).withValues(alpha: .26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawCircle(c, tr, Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [_hsl(hue, 100, 82), _hsl(hue, 95, 50)],
        ).createShader(Rect.fromCircle(center: c, radius: tr)));
      canvas.drawCircle(c, tr, Paint()
        ..color = Colors.white.withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4);
      // yön oku: her ikiz kendi kapısına koşar
      final ax = c.dx + (toRight ? tr + 7 * scale : -tr - 7 * scale);
      final arrow = Path()
        ..moveTo(ax + (toRight ? 6 * scale : -6 * scale), c.dy)
        ..lineTo(ax, c.dy - 5 * scale)
        ..lineTo(ax, c.dy + 5 * scale)
        ..close();
      canvas.drawPath(arrow, Paint()..color = _hsl(hue, 80, 80).withValues(alpha: .9));
    }

    // adım bütçesi
    final bw = (L * cellW) * (budget / (L * 3)).clamp(0.0, 1.0);
    final bar = Rect.fromLTWH(boardX, boardY + cellH + 24 * scale, L * cellW, 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, const Radius.circular(3)),
      Paint()..color = Colors.white.withValues(alpha: .12),
    );
    if (bw > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bw, bar.height), const Radius.circular(3)),
        Paint()..color = _hsl(theme.glow.toDouble(), 90, 62),
      );
    }

    // faz işareti: hangi fazda hangi köprü KAPALI — aktif olan parlar
    // (çukurun içindeki işaret: kesik çizgi = şu an açık)
    for (var phase = 0; phase < 2; phase++) {
      final hasPhase = pits.any((p) => p.phase == phase);
      if (!hasPhase) continue;
      final active = steps % 2 == phase;
      final bx = boardX + L * cellW - (2 - phase) * 34 * scale + 6 * scale;
      final badge = Rect.fromLTWH(bx, boardY - 44 * scale, 26 * scale, 20 * scale);
      final solidHere = active; // bu fazın köprüleri kendi adımında katıdır
      canvas.drawRRect(
          RRect.fromRectAndRadius(badge, const Radius.circular(6)),
          Paint()
            ..color = (solidHere ? const Color(0xFF7CFFB2) : const Color(0xFFFF6B6B))
                .withValues(alpha: active ? .22 : .06));
      canvas.drawRRect(
          RRect.fromRectAndRadius(badge, const Radius.circular(6)),
          Paint()
            ..color = Colors.white.withValues(alpha: active ? .8 : .25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
      final my = badge.center.dy;
      final linePaint = Paint()
        ..color = (solidHere ? const Color(0xFF7CFFB2) : const Color(0xFFFF6B6B))
            .withValues(alpha: active ? 1 : .45)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      if (solidHere) {
        canvas.drawLine(Offset(badge.left + 6, my), Offset(badge.right - 6, my), linePaint);
      } else {
        for (var k = 0; k < 3; k++) {
          final x = badge.left + 5 + k * 7 * scale;
          canvas.drawLine(Offset(x, my), Offset(x + 3.5 * scale, my), linePaint);
        }
      }
    }

    canvas.restore();
    if (flash > 0) {
      canvas.drawRect(bgRect,
          Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}

class TwinStepFx {
  final int hero, twin;
  double life;
  TwinStepFx(this.hero, this.twin) : life = 0;
}

/// HSL yardımcısı.
Color _hsl(double hue, double sat, double light) =>
    HSLColor.fromAHSL(1, hue % 360, sat / 100, light / 100).toColor();
