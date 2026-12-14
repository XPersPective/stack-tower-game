/// ZAMAN KIRICI — Zaman Donma (PB-043, DESIGN-20GAMES #9: Time Freeze).
///
/// SUPERHOT prensibinin bas-tut hâli: gemi yukarı süzülür; önüne yana kayan
/// KRİSTAL DUVARLAR iner. Her duvarın tek bir GEDİĞİ vardır ve gedik geminin
/// bulunduğu yerden uzağa açılır — durmak her duvarda vurulmaktır.
/// BASILI TUT = zaman kristal buz gibi donar (kıymıklar %4 hızla sürünür) ve
/// gemi parmakla yana süzülür — MATRİX KAÇIŞI: izle → dondur → gediğe süzül →
/// bırak → duvar aksın. Bırak = zaman akar. Donma enerjisi sınırlı (2.5 sn)
/// ve bırakınca şarj olur. Duvara değince kayıp (kalkan: bir sonraki duvar
/// geçene dek dokunulmazlık). Skor = atlatılan duvar sayısı.
///
/// PB-052 — rastgele direnç: önceden kıymıklar geminin O ANKİ x'ine nişanlanıp
/// 2,5–5 sn'de geliyordu; gemi donmuş zamanda bile gerçek zamanlı hareket
/// ettiği için rastgele dokunup duran oyuncu ilk bölümde 20 koşunun 5'ini
/// kazanıyordu (denetim ölçümü, CI run 47028519458). Tam genişlik + tek gedik
/// ile şansla atlatma duvar başına ~%22'ye düşer: rastgele oyuncu hedefe
/// ulaşamaz, beceri = gediği okuyup orada durmak.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Kristal kıymık — duvarın tek sütunu (ya da serbest bir kıymık).
class Shard {
  double x, y, vx, r;
  int hue;

  /// Kıymık geminin hizasını geçti mi? (duvar puanı bir kez sayılır)
  bool passed = false;

  /// PB-052: ait olduğu duvar (−1 = serbest kıymık). Aynı duvarın kıymıkları
  /// aynı hizada doğar ve aynı [`gapX`] değerini taşır.
  final int wave;

  /// Duvarın GEDİĞİNİN merkez x'i — duvar gemi hizasına ulaştığı andaki konum
  /// (duvar yana kayar; bu değer sabittir). Beceri botu buradan okur.
  final double? gapX;

  /// Duvarın sol uç kıymığı: gemi hizasını geçince duvar "atlatıldı" sayılır.
  final bool lead;

  Shard(
    this.x,
    this.y,
    this.vx,
    this.r,
    this.hue, {
    this.wave = -1,
    this.gapX,
    this.lead = false,
  });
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
  double invuln = 0; // kalkan dokunulmazlık (oyun-saniye)

  final List<Shard> shards = [];
  final List<FrostFlake> frosts = [];
  double scroll = 0; // mesafe
  double spawnT = 0;

  /// İmza anı (PB-052): bir duvar atlatılınca gemiden yayılan buz nabzı.
  double dodgePulse = 0;

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  bool _over = false;
  bool _reached = false;
  double time = 0, flash = 0, shake = 0;

  /// PB-049: oyun RNG'si BÖLÜME GÖRE TOHUMLANIR → aynı bölüm her zaman
  /// aynı düzeni üretir. Bölümler tekrarlanabilir ve ölçülebilir olur
  /// (kalite kapıları tekrarlanabilir ölçüm yapar).
  math.Random _rnd = math.Random();
  int _waveSeq = 0; // doğan duvar sayacı
  final Set<int> _hitWaves = <int>{}; // gemine değen duvarlar (puan almaz)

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
  void start(
    LevelDef def, {
    required MiniGameHost host,
    int shields = 1,
    int hue = 200,
  }) {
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
    dodgePulse = 0;
    _waveSeq = 0;
    _hitWaves.clear();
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

  /// Gedik: bu kadar sütun genişliğinde boşluk bırakılır.
  static const int _gapCols = 5;

  double get _colGap => 22 * scale; // kıymıklar arası sütun aralığı
  double get _shardR => 7 * scale; // duvar kıymığı yarıçapı
  double get _gapHalf => (_gapCols + 1) * _colGap / 2; // kenar sütundan gediğe

  /// Geçen duvar geminin altında bu mesafede erir.
  double get _fadeDist => 90 * scale;

  double get _timeScale =>
      (holding && freezeEnergy > 0) || _shortFreeze > 0 ? 0.04 : 1.0;

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 55);
    dodgePulse = math.max(0, dodgePulse - dt * 2.4);
    _shortFreeze = math.max(0, _shortFreeze - dt);
    // Dokunulmazluk ZAMANLA akar (PB-052): kalkan yandıktan sonra oyuncu
    // dondurursa bir sonraki duvar gerçek zamanda gecikir ve koruma boşa
    // akardı — donmuş zamanda koruma da donar.
    invuln = math.max(0, invuln - dt * _timeScale);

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

    // duvar saati OYUN ZAMANINDA akar (PB-052): zaman donunca yeni duvar da
    // doğmaz — dünya tümüyle durur, oyuncu yalnız gediği okuyup süzülür.
    spawnT -= dt * _timeScale;
    if (spawnT <= 0) {
      spawnT = math.max(0.68, 1.2 - _def.speed * 0.09);
      _spawnWall();
    }

    // kıymıklar — zaman ölçeğiyle. Yatay ve dikey AYNI ölçekle hareket
    // eder (PB-049): dondurma bir "yavaş hareket" olur, gediğin gemi
    // hizasındaki varış konumu değişmez — oyuncu tepki verebilir.
    for (var i = shards.length - 1; i >= 0; i--) {
      final s = shards[i];
      s.x += s.vx * dt * _timeScale;
      s.y += _shipRise * dt * _timeScale;
      // duvar gemi hizasını geçti: atlatıldıysa +1 (değen duvar sayılmaz)
      if (!s.passed && s.y > shipY + s.r + shipR * 0.7) {
        s.passed = true;
        if (s.lead && !_hitWaves.contains(s.wave)) {
          _score++;
          _combo++;
          dodgePulse = 1;
          _host?.playSound('coin', combo: _combo);
          _host?.haptic(6);
          if (_def.target > 0 && _score >= _def.target) {
            _win();
            return;
          }
        }
      }
      // geçen duvar geminin altında erir
      if (s.y > shipY + _fadeDist) {
        shards.removeAt(i);
        continue;
      }
      // çarpışma — cömertlik: geminin yarıçapı görselinden %30 küçük
      // (oyuncu "değdi" dediğinde gerçekten değmiş olur)
      final d = math.sqrt(
        (s.x - shipX) * (s.x - shipX) + (s.y - shipY) * (s.y - shipY),
      );
      if (d < s.r + shipR * 0.65 && invuln <= 0) {
        _hitWaves.add(s.wave);
        _hit();
        return;
      }
    }

    // donma sisi
    if (frozen && _rnd.nextDouble() < dt * 22) {
      frosts.add(
        FrostFlake(
          _rnd.nextDouble() * w,
          _rnd.nextDouble() * h,
          3 + _rnd.nextDouble() * 7,
        ),
      );
    }
    for (var i = frosts.length - 1; i >= 0; i--) {
      frosts[i].life += dt;
      if (frosts[i].life > 0.9) frosts.removeAt(i);
    }
  }

  /// KRİSTAL DUVAR (PB-052): tam genişlikte, yana kayan tek sıra kıymık.
  ///
  /// Duvar `eta` oyun-saniye sonra gemi hizasına ulaşır; her kıymık o andaki
  /// VARIŞ x'ine göre doğar (duvar kayarken gedik de kayar — oyuncu varış
  /// konumunu okumalı). GEDİK `_gapCols` sütun genişliğindedir ve ASLA
  /// geminin bulunduğu yerde açılmaz: her duvar bir yer değiştirme ister,
  /// dokunmayan gemi ilk duvarda vurulur.
  void _spawnWall() {
    final speed = _def.speed;
    final fromLeft = _rnd.nextBool();
    final vx =
        (fromLeft ? 1 : -1) *
        (72 + _rnd.nextDouble() * 24 + speed * 12) *
        scale;
    // hız arttıkça duvar daha yakın doğar (tepki süresi kısalır)
    final eta = math.min(2.8, math.max(2.0, 3.2 - 0.4 * speed));
    final gap = _colGap;
    final cols = (w / gap).round() + 2;
    final x0 = (w - (cols - 1) * gap) / 2;
    final half = _gapCols ~/ 2;
    // gedik merkez adayları: iki kenar sütun da var olsun, gedik ekranda kalsın
    final cands = <int>[];
    for (var mid = half + 1; mid + half + 1 < cols; mid++) {
      final cx = x0 + mid * gap;
      if (cx - _gapHalf < 8 * scale || cx + _gapHalf > w - 8 * scale) continue;
      cands.add(mid);
    }
    if (cands.isEmpty) return; // olamaz: en dar ekranda bile gedik sığar
    final away = <int>[
      for (final m in cands)
        if ((x0 + m * gap - shipX).abs() > _gapHalf + 14 * scale) m,
    ];
    final pool = away.isEmpty ? cands : away;
    final mid = pool[_rnd.nextInt(pool.length)];
    final first = mid - half;
    final wave = _waveSeq++;
    final y = shipY - _shipRise * eta;
    final hue = _def.theme.hues[_rnd.nextInt(_def.theme.hues.length)];
    final gapX = x0 + mid * gap;
    for (var i = 0; i < cols; i++) {
      if (i >= first && i < first + _gapCols) continue;
      shards.add(
        Shard(
          x0 + i * gap - vx * eta, // varış x'inden geriye: kayarak ulaşır
          y,
          vx,
          _shardR,
          hue,
          wave: wave,
          gapX: gapX,
          lead: i == 0,
        ),
      );
    }
  }

  void _hit() {
    if (_shields > 0) {
      _shields--;
      invuln = 1.2; // bir sonraki duvar geçene dek (oyun-saniye)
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

  /// Geçen duvar geminin altında `_fadeDist` boyunca erir: 1 → 0.
  double _fadeOf(double y) =>
      y > shipY ? math.max(0.0, 1 - (y - shipY) / _fadeDist) : 1.0;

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

    // kristal duvarlar — kıymıklar, izleri ve neon raylar (PB-052)
    _drawWalls(canvas);

    // gemi — burun yukarı ışık mekiği + motor alevi (çarpışma dairesinden
    // görünürde biraz büyük: oyuncu lehine tolerans)
    final sc = Offset(shipX, shipY);
    final R = shipR * 1.35;
    // imza anı (PB-052): duvar atlatma nabzı — gediğe oturan gemiden
    // yayılan buz halkası (skorun tek görsel kaynağı)
    if (dodgePulse > 0) {
      canvas.drawCircle(
        sc,
        R * (1.5 + 2.4 * (1 - dodgePulse)),
        Paint()
          ..color = const Color(0xFFD8F6FF).withValues(alpha: dodgePulse * .6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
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

  /// Kristal duvarlar (PB-052): bitişik kıymıklar DOLU birer cam bar çizer
  /// (gedik barı ikiye böler); her sütunda ince bir dilim ayrımı ve elmas
  /// cephe, üstünde geldiği yönün tersine ince ışık izi. Gedikten yumuşak
  /// bir ışık sütunu süzülür (L1: güvenli geçit ilk bakışta okunur).
  /// Bulanık yalnız barların dış parıltısında — kare bütçesi korunur.
  void _drawWalls(Canvas canvas) {
    final byWave = <int, List<Shard>>{};
    for (final s in shards) {
      (byWave[s.wave] ??= <Shard>[]).add(s);
    }
    for (final part in byWave.values) {
      part.sort((a, b) => a.x.compareTo(b.x));
      final lead = part.first;
      final fade = _fadeOf(lead.y);
      if (fade <= 0) continue;
      if (lead.wave < 0) {
        // serbest kıymık: yalnız iz + elmas cephe
        for (final s in part) {
          _drawTrail(canvas, s, fade);
          _drawDiamond(canvas, s.x, s.y, s.r * 1.6,
              _hsl(s.hue.toDouble(), 92, 62).withValues(alpha: fade));
        }
        continue;
      }
      final hue = lead.hue.toDouble();
      final tint = _hsl(hue, 92, 62);
      final half = 9 * scale * (0.65 + 0.35 * fade);
      final y = lead.y;
      // bitişik parçalar: sıra sonu ya da sütun aralığından geniş boşluk =
      // gedik → parça biter
      final runs = <(int, int)>[];
      var start = 0;
      for (var i = 1; i <= part.length; i++) {
        if (i == part.length || part[i].x - part[i - 1].x > _colGap * 1.6) {
          runs.add((start, i - 1));
          start = i;
        }
      }
      // gedikten süzülen ışık sütunu: güvenli geçit
      if (runs.length == 2) {
        final lx = part[runs[0].$2].x + _shardR;
        final rx = part[runs[1].$1].x - _shardR;
        final shaft = Rect.fromLTRB(lx, y - 170 * scale, rx, y + 70 * scale);
        canvas.drawRect(
          shaft,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0),
                Colors.white.withValues(alpha: .11 * fade),
                Colors.white.withValues(alpha: 0),
              ],
            ).createShader(shaft),
        );
      }
      for (final (a, b) in runs) {
        final x0 = part[a].x - _shardR, x1 = part[b].x + _shardR;
        final bar = RRect.fromRectAndRadius(
          Rect.fromLTRB(x0, y - half, x1, y + half),
          Radius.circular(half),
        );
        // dış parıltı
        canvas.drawRRect(
          bar.inflate(3 * scale),
          Paint()
            ..color = tint.withValues(alpha: .32 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
        // cam gövde: üstte açık, altta koyu
        canvas.drawRRect(
          bar,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _hsl(hue, 95, 78).withValues(alpha: fade),
                _hsl(hue, 92, 52).withValues(alpha: fade),
                _hsl(hue, 90, 30).withValues(alpha: fade),
              ],
            ).createShader(bar.outerRect),
        );
        // üst iç ışık çizgisi — kristal çubuk hissi
        canvas.drawLine(
          Offset(x0 + half, y - half * 0.42),
          Offset(x1 - half, y - half * 0.42),
          Paint()
            ..color = Colors.white.withValues(alpha: .75 * fade)
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawRRect(
          bar,
          Paint()
            ..color = Colors.white.withValues(alpha: .5 * fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        // kristal dilimleri: sütun ayrımları + elmas cepheler
        final seam = Paint()
          ..color = Colors.black.withValues(alpha: .22 * fade)
          ..strokeWidth = 1;
        for (var i = a; i <= b; i++) {
          final s = part[i];
          canvas.drawLine(Offset(s.x, y - half), Offset(s.x, y + half), seam);
          _drawDiamond(canvas, s.x, y, _shardR * 0.95,
              Colors.white.withValues(alpha: .5 * fade));
        }
      }
      // izler: her kıymık geldiği yönün tersine ince ışık bırakır
      for (final s in part) {
        _drawTrail(canvas, s, fade);
      }
    }
  }

  /// Kıymık izi — hareket vektörünün tersine incelen kısa çizgi.
  void _drawTrail(Canvas canvas, Shard s, double fade) {
    final sp = math.sqrt(s.vx * s.vx + _shipRise * _shipRise);
    final len = s.r * 3.6;
    final top = s.y - 9 * scale;
    canvas.drawLine(
      Offset(s.x, top),
      Offset(s.x - s.vx / sp * len, top - _shipRise / sp * len),
      Paint()
        ..color = _hsl(s.hue.toDouble(), 92, 62).withValues(alpha: .30 * fade)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Elmas cephe — kristal kıymığın parlayan yüzü.
  void _drawDiamond(Canvas canvas, double x, double y, double r, Color color) {
    final p = Path()
      ..moveTo(x, y - r)
      ..lineTo(x + r * 0.8, y)
      ..lineTo(x, y + r)
      ..lineTo(x - r * 0.8, y)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }
}

/// HSL yardımcısı.
Color _hsl(double hue, double sat, double light) =>
    HSLColor.fromAHSL(1, hue % 360, sat / 100, light / 100).toColor();
