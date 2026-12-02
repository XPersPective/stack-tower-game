/// ZAMAN KIRICI — Zaman Donma (PB-043, DESIGN-20GAMES #9: Time Freeze).
///
/// SUPERHOT prensibinin tek dokunuş hâli: gemi yukarı süzülür, mermiler
/// enine uçar. BASILI TUT = zaman kristal buz gibi donar (mermiler %4
/// hızla sürünür) ve gemi parmakla yana süzülür — MATRİS KAÇIŞI. Bırak =
/// zaman akar. Donma enerjisi sınırlı (2.5 sn) ve bırakınca şarj olur.
/// Mermi değince kayıp (kalkan: 1 sn dokunulmazlık). Skor = mesafe.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Enine mermi — süzülen kristal kıymık.
class Shard {
  double x, y, vx, r;
  int hue;

  /// PB-049: mermi geminin hizasını geçti mi? (kaçırma puanı bir kez sayılır)
  bool passed = false;
  Shard(this.x, this.y, this.vx, this.r, this.hue);
}

/// Donma sisi parçacığı.
class FrostFlake {
  double x, y, life, r;
  FrostFlake(this.x, this.y, this.r) : life = 0;
}

class TimeFreezeGame implements MiniGame, HoldGame {
  @override
  GameKind get kind => GameKind.timeFreeze;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  // gemi
  double shipX = 0, shipY = 0, targetX = 0;
  double shipR = 12;
  bool holding = false;
  double freezeEnergy = 1; // 0..1
  double invuln = 0; // kalkan dokunulmazlık

  final List<Shard> shards = [];
  final List<FrostFlake> frosts = [];
  double scroll = 0; // mesafe
  double spawnT = 0;

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  bool _over = false;
  bool _reached = false;
  double time = 0, flash = 0, shake = 0;
  /// PB-049: oyun RNG'si BÖLÜME GÖRE TOHUMLANIR → aynı bölüm her zaman
  /// aynı düzeni üretir. Bölümler tekrarlanabilir ve ölçülebilir olur
  /// (kalite kapıları tekrarlanabilir ölçüm yapar).
  math.Random _rnd = math.Random();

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
    w = math.max(300, vw);
    h = math.max(420, vh);
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    shipR = 12 * scale;
  }

  @override
  void start(LevelDef def,
      {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    _host = host;
    _rnd = math.Random(def.i * 7919 + 104729);
    _score = 0;
    _perfects = 0;
    _combo = 0;
    _shields = shields;
    _over = false;
    _reached = false;
    time = 0;
    flash = 0;
    shake = 0;
    scroll = 0;
    holding = false;
    freezeEnergy = 1;
    invuln = 1; // açılış dokunulmazlığı
    spawnT = 0;
    shipX = w / 2;
    targetX = shipX;
    shipY = h * 0.7;
    shards.clear();
    frosts.clear();
    host.playSound('start');
  }

  /* ------------------------- HoldGame ------------------------- */

  @override
  void onHoldStart(Offset local) {
    if (_over) return;
    holding = true;
    targetX = local.dx.clamp(shipR, w - shipR);
    _host?.playSound('mystery');
  }

  @override
  void onRelease(Offset local) {
    holding = false;
  }

  /// PB-049: basılı tutarken parmak yönlendirir (gemi hedefe sürükler).
  /// Önceden hedef yalnız `onHoldStart` ile bir kez sabitleniyordu: oyuncu
  /// "basılı tut + sürükle" ile gemiyi yönlendiremiyordu.
  @override
  void onHoldMove(Offset local) {
    if (_over) return;
    if (!holding) {
      onHoldStart(local);
      return;
    }
    targetX = local.dx.clamp(shipR, w - shipR);
  }

  @override
  void onHoldCancel() {
    holding = false;
  }

  @override
  void onTap(Offset local) {
    // tek dokunuş = kısa dondurma (HoldGame yoksa host bunu kullanır)
    onHoldStart(local);
    // release host HoldGame arayüzüyle gelir; tek dokunuşta 120ms donma
    _shortFreeze = 0.12;
  }

  double _shortFreeze = 0;

  /* ------------------------- tick ------------------------- */

  static const double _shipRise = 120; // süzülme hızı (px/s)
  double get _timeScale => (holding && freezeEnergy > 0) || _shortFreeze > 0
      ? 0.04
      : 1.0;

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 55);
    invuln = math.max(0, invuln - dt);
    _shortFreeze = math.max(0, _shortFreeze - dt);

    final frozen = _timeScale < 1;
    // enerji: dondururken tüket, akışta şarj
    if (frozen && holding) {
      freezeEnergy = math.max(0, freezeEnergy - dt / 2.5);
      if (freezeEnergy <= 0) holding = false;
    } else {
      freezeEnergy = math.min(1, freezeEnergy + dt / 3.2);
    }

    // gemi: hedefe süzül (zamandan bağımsız — fantazi çekirdeği)
    final dx = targetX - shipX;
    shipX += dx.clamp(-320 * dt, 320 * dt);
    shipY = h * 0.7;

    // dünya akışı (görsel paralaks; skor bundan gelmez)
    final worldDt = dt * (frozen ? 0.15 : 1.0);
    scroll += _shipRise * worldDt;

    // mermi doğumu
    spawnT -= dt;
    if (spawnT <= 0) {
      spawnT = math.max(0.68, 1.2 - _def.speed * 0.09);
      _spawnShard();
    }

    // mermiler — zaman ölçeğiyle. Yatay ve dikey AYNI ölçekle hareket
    // eder (PB-049): böylece dondurma bir "yavaş hareket" olur, merminin
    // geminin hizasından geçeceği x KONUMU değişmez — oyuncu tepki verebilir.
    for (var i = shards.length - 1; i >= 0; i--) {
      final s = shards[i];
      s.x += s.vx * dt * _timeScale;
      s.y += _shipRise * dt * _timeScale;
      // PB-049: puan mermi geminin hizasını GEÇTİĞİ anda sayılır (sahneden
      // çıkmasını beklemeden). Böylece hedef = "kaç kez atlattın" net bir
      // sayaç; ekrandan çıkma beklenmez.
      if (!s.passed && s.y > shipY + s.r + shipR * 0.7) {
        s.passed = true;
        // Puan yalnız GERÇEKTEN kaçınılan mermi için: geminin geçiş
        // noktasından uzakta olması gerekir (şansına yaslanan bir gemi
        // puan kazanamaz → "beceri" ölçütü korunur).
        final xc = s.x + (shipY - s.y) * s.vx / _shipRise;
        if ((shipX - xc).abs() > s.r + shipR * 0.7 + 12) {
          _score++;
        }
        if (_def.target > 0 && _score >= _def.target) {
          _win();
          return;
        }
      }
      if (s.x < -40 || s.x > w + 40 || s.y > h + 40) {
        shards.removeAt(i);
        // mermi sahneden çıktı: gemiye ulaşmadan ayrıldı → kaçırma sayılır
        if (!s.passed) {
          s.passed = true;
          _score++;
          if (_def.target > 0 && _score >= _def.target) {
            _win();
            return;
          }
        }
        continue;
      }
      // çarpışma — cömertlik: geminin yarıçapı görselinden %30 küçük
      // (oyuncu "değdi" dediğinde gerçekten değmiş olur)
      final d = math.sqrt((s.x - shipX) * (s.x - shipX) +
          (s.y - shipY) * (s.y - shipY));
      if (d < s.r + shipR * 0.65 && invuln <= 0) {
        _hit();
        return;
      }
    }

    // donma sisi
    if (frozen && _rnd.nextDouble() < dt * 22) {
      frosts.add(FrostFlake(
          _rnd.nextDouble() * w, _rnd.nextDouble() * h, 3 + _rnd.nextDouble() * 7));
    }
    for (var i = frosts.length - 1; i >= 0; i--) {
      frosts[i].life += dt;
      if (frosts[i].life > 0.9) frosts.removeAt(i);
    }
  }

  /// Gemiye nişanlı mermi: gemi hizasına vardığında dünya akışıyla alçalacağı
  /// kadar yukarıdan doğar (± küçük saçılım) — oyuncu ya yana süzülür ya zamanı
  /// dondurur.
  ///
  /// PB-049 denge: yatay hız ölçeklendirmesiz uygulanıyordu (×2.2) ve
  /// mermi 380 px/s ile geliyordu. Tehdit bandı (geminin ±29 px çevresi)
  /// boyunca mermi ekranın yarısını süpürüyordu — kaçacak yer kalmıyordu.
  /// Artık yatay hız ~160 px/s: tehdit bandı ~60 px, tepki süresi ~1.4 sn.
  void _spawnShard() {
    final fromLeft = _rnd.nextBool();
    final r = (6 + _rnd.nextDouble() * 6) * scale;
    final vx = (fromLeft ? 1 : -1) *
        (68 + _rnd.nextDouble() * 30 + _def.speed * 12) *
        scale;
    final startX = fromLeft ? -30.0 : w + 30;
    final tCross = (shipX - startX).abs() / vx.abs();
    final aimY =
        shipY - _shipRise * tCross + (_rnd.nextDouble() - 0.5) * shipR * 2.4;
    shards.add(Shard(
      startX,
      aimY,
      vx,
      r,
      _def.theme.hues[_rnd.nextInt(_def.theme.hues.length)],
    ));
  }

  void _hit() {
    if (_shields > 0) {
      _shields--;
      invuln = 1.2;
      flash = 0.3;
      shake = 16;
      _combo = 0;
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

  /// Test kancası.
  void setShieldsForTest(int n) => _shields = n;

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
    final bgRect = Offset.zero & size;
    final frozen = _timeScale < 1;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);
    // yıldız akışı
    for (var i = 0; i < 24; i++) {
      final sx = (i * 91.7) % w;
      final sy = ((i * 57.3 + scroll * 0.5) % h + h) % h;
      canvas.drawCircle(Offset(sx, sy), 1.0,
          Paint()..color = Colors.white.withValues(alpha: .14));
    }

    // hız çizgileri: dünya akar (donunca yavaşlar)
    final flow = frozen ? 0.18 : 1.0;
    final streak = Paint()
      ..color = Colors.white.withValues(alpha: .10 + .06 * flow)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 18; i++) {
      final sx = (i * 97.1 + 31) % w;
      final sy = ((i * 149.3 + scroll * 1.6) % h + h) % h;
      canvas.drawLine(Offset(sx, sy), Offset(sx, sy + 26 * flow + 8), streak);
    }

    // donma buz faset overlay'i (L1: durum tek bakışta)
    if (frozen) {
      final ice = Paint()
        ..color = const Color(0xFF9BE8FF).withValues(alpha: .08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      canvas.drawRect(bgRect, ice);
      // köşe buz kristalleri
      final crystal = Paint()
        ..color = const Color(0xFFD8F6FF).withValues(alpha: .55)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (final (cx, sx) in [(0.0, 1.0), (w, -1.0)]) {
        for (var k = 0; k < 3; k++) {
          final y0 = 0.14 * h + k * 0.28 * h;
          canvas.drawLine(Offset(cx, y0), Offset(cx + sx * (34 + k * 14) * scale, y0 + 12 * scale), crystal);
          canvas.drawLine(Offset(cx + sx * 18 * scale, y0 - 10 * scale),
              Offset(cx + sx * 18 * scale, y0 + 22 * scale), crystal);
        }
      }
    }

    // donma enerjisi — ekranın altında geniş çubuk (doldukça parlar)
    final barW = w * 0.66, barH = 8 * scale;
    final bar = Rect.fromLTWH((w - barW) / 2, h - 96 * scale, barW, barH);
    canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(4)),
        Paint()..color = const Color(0xFF0B1220).withValues(alpha: .45));
    canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(4)),
        Paint()
          ..color = Colors.white.withValues(alpha: .22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    final fw = barW * freezeEnergy.clamp(0.0, 1.0);
    if (fw > 0) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, fw, barH), const Radius.circular(4)),
          Paint()
            ..shader = LinearGradient(colors: const [Color(0xFF9BE8FF), Color(0xFFE8FBFF)])
                .createShader(bar)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    }
    // kar tanesi işareti: donma aktifken dolu parlar
    final flake = Offset(bar.left - 20 * scale, bar.center.dy);
    for (var k = 0; k < 6; k++) {
      final a = k * math.pi / 3;
      canvas.drawLine(
          flake,
          flake + Offset(math.cos(a), math.sin(a)) * 9 * scale,
          Paint()
            ..color = (frozen ? Colors.white : const Color(0xFF9BE8FF))
                .withValues(alpha: frozen ? 1 : .6)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round);
    }

    // mermiler — parlak kristal kıymık + iz
    for (final s in shards) {
      canvas.save();
      canvas.translate(s.x, s.y);
      // iz: geldikleri yöne (yukarı) incelen çizgi
      canvas.drawLine(
          Offset.zero,
          Offset(0, -s.r * 4.5),
          Paint()
            ..strokeWidth = s.r * 0.5
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [_hsl(s.hue.toDouble(), 90, 62).withValues(alpha: .45), Colors.transparent],
            ).createShader(Rect.fromCenter(center: Offset(0, -s.r * 2.2), width: 1, height: s.r * 4.5)));
      canvas.rotate(time * 2 + s.x * 0.01);
      final body = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s.r * 2.4, height: s.r * 1.1),
          Radius.circular(s.r * 0.3));
      canvas.drawRRect(body, Paint()
        ..color = _hsl(s.hue.toDouble(), 95, 62).withValues(alpha: .28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      canvas.drawRRect(body, Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_hsl(s.hue.toDouble(), 60, 92), _hsl(s.hue.toDouble(), 92, 58)],
        ).createShader(body.outerRect));
      canvas.drawLine(
          Offset(-s.r * 0.6, -s.r * 0.22), Offset(s.r * 0.6, -s.r * 0.22),
          Paint()
            ..color = Colors.white.withValues(alpha: .8)
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round);
      canvas.restore();
    }

    // gemi — burun yukarı ışık mekiği + motor alevi (çarpışma dairesinden
    // görünürde biraz büyük: oyuncu lehine tolerans)
    final sc = Offset(shipX, shipY);
    final R = shipR * 1.35;
    final flame = (frozen ? 0.35 : 1.0) * (0.8 + 0.2 * math.sin(time * 40));
    final flamePath = Path()
      ..moveTo(sc.dx - R * 0.36, sc.dy + R * 0.9)
      ..lineTo(sc.dx, sc.dy + R * (1.6 + flame))
      ..lineTo(sc.dx + R * 0.36, sc.dy + R * 0.9)
      ..close();
    canvas.drawPath(flamePath, Paint()
      ..color = const Color(0xFF9BE8FF).withValues(alpha: .35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawPath(flamePath, Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFFFFFFF), Color(0xFF57C8F2), Color(0x0057C8F2)],
      ).createShader(flamePath.getBounds()));
    canvas.drawCircle(
        sc,
        R * 1.9,
        Paint()
          ..color = const Color(0xFF9BE8FF).withValues(alpha: frozen ? .24 : .12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    final hull = Path()
      ..moveTo(sc.dx, sc.dy - R * 1.5)
      ..lineTo(sc.dx + R * 0.85, sc.dy + R * 0.9)
      ..lineTo(sc.dx + R * 0.30, sc.dy + R * 0.62)
      ..lineTo(sc.dx - R * 0.30, sc.dy + R * 0.62)
      ..lineTo(sc.dx - R * 0.85, sc.dy + R * 0.9)
      ..close();
    canvas.drawPath(hull, Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFF2FDFF), Color(0xFF9BE8FF), Color(0xFF2E93C4)],
      ).createShader(hull.getBounds()));
    canvas.drawPath(hull, Paint()
      ..color = Colors.white.withValues(alpha: .85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4);
    // kokpit
    canvas.drawOval(
        Rect.fromCenter(center: sc + Offset(0, -R * 0.15), width: R * 0.5, height: R * 0.85),
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.4),
            colors: const [Color(0xFFFFFFFF), Color(0xFF1E5F86)],
          ).createShader(Rect.fromCenter(center: sc, width: R, height: R)));
    if (invuln > 0) {
      canvas.drawCircle(
          sc,
          shipR * 2.2,
          Paint()
            ..color = Colors.white.withValues(alpha: .25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }

    // donma sisi parçacıkları
    for (final f in frosts) {
      final a = (1 - f.life / 0.9).clamp(0.0, 1.0);
      canvas.drawCircle(
          Offset(f.x, f.y),
          f.r,
          Paint()
            ..color = Colors.white.withValues(alpha: a * .12)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    }

    if (flash > 0) {
      canvas.drawRect(bgRect,
          Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}

/// HSL yardımcısı.
Color _hsl(double hue, double sat, double light) =>
    HSLColor.fromAHSL(1, hue % 360, sat / 100, light / 100).toColor();
