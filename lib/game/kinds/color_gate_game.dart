/// RENK KAPI — Renk Geçidi (PB-041, DESIGN-20GAMES #4: Color Gate).
///
/// Color Switch DNA'sının tek-dokunuş uyarlaması: top ekranın altında durur
/// (x sabit), dokun → zıpla (C-022). Kapılar iner ve yatay salınır; her
/// kapıda yalnız TOPLA AYNI renkteki açıklıktan geçilir — başka renkli
/// açıklık (aldatıcı) ve duvarlar öldürür. Kapılar arasındaki RENK PERDESİ
/// topun rengini değiştirir: her kapıda rengi yeniden oku. Beceri = renk
/// okuma + zamanlama. Hedef: kapı sayısı.
///
/// PB-053 — rastgele direnç: eski akışta top zeminde kendiliğinden sekiyor
/// ve kapılar topa kadar iniyordu; salınan pencere topun sütununu zamanın
/// ~%61'inde kapsıyordu → dokunmayan oyuncu ilk bölümde her koşuda ~%5
/// kazanıyordu, "renk" ise yalnız süstü (geçilebilir pencere her zaman
/// topun rengiydi); beceri botu 20 koşunun 17'sini (ilk bölüm) ve 18'ini
/// (son bölüm) alıyordu ve kapı eşikleri bu tür için gevşetilmişti.
/// Şimdi üç yürürlükteki yasa var:
///  1. top zeminde DURUR — dokunmadan hiçbir kapıya ulaşamaz;
///  2. ZAMANLAMA YASASI: her kapının penceresi, kapı topun zıplama
///     yüksekliğine indiği AN topun sütununda olur (o anda zıpla); top
///     yerde beklerse pencere çoktan geçmiştir → kapı duvarı vurur;
///  3. her kapıda topun rengindeki pencerenin yanında başka renkli bir
///     ALDATICI açıklık vardır — "açıklıktan geç" yetmez, renk okunur.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Canlı 6'lı palet — her kapıda en az 3 ayrı renk okunur.
const List<int> kGatePalette = [0, 40, 130, 200, 280, 330];

/// İnen ve yatay salınan kapı — duvar | pencere | ayraç | aldatıcı | duvar.
class Gate {
  final double y; // dünya-y (yukarı = azalır)
  double baseX; // pencere taban x (salınım merkezi)
  double winW; // pencere genişliği (topun rengi)
  double amp; // salınım genliği
  double omega; // salınım açısal hızı
  double phase;
  final int winHue; // GEÇİLEBİLİR renk (topun varış hue'su)
  final int leftHue, rightHue;
  final int decoyHue; // başka renkli açıklık: ölümcül tuzak
  final int decoySide; // +1: pencerenin sağında, −1: solunda
  final double decoyGap; // pencere ile aldatıcı arasındaki ayraç (px)
  bool passed = false;
  double passedAt = -10;
  Gate(this.y, this.baseX, this.winW, this.amp, this.omega, this.phase,
      this.winHue, this.leftHue, this.rightHue,
      {this.decoyHue = 0, this.decoySide = 1, this.decoyGap = 0});

  /// Anlık yatay öteleme — render ve çarpışma AYNI fonksiyonu kullanır.
  double offset(double t) => amp * math.sin(omega * t + phase);

  /// Pencerenin (topun rengi) anlık mutlak aralığı — salınımla kayar.
  (double, double) windowRange(double t) {
    final ox = offset(t);
    return (baseX + ox, baseX + ox + winW);
  }

  /// Aldatıcı açıklığın anlık mutlak aralığı.
  (double, double) decoyRange(double t) {
    final (a0, a1) = windowRange(t);
    return decoySide > 0
        ? (a1 + decoyGap, a1 + decoyGap + winW)
        : (a0 - decoyGap - winW, a0 - decoyGap);
  }
}

/// Renk perdesi — tam genişlik bant; geçen top bu renge boyanır.
class HueBand {
  final double y;
  final int newHue;
  bool used = false;
  HueBand(this.y, this.newHue);
}

/// Zıplama/olay parıltısı.
class GateBurst {
  double x, y, life;
  GateBurst(this.x, this.y) : life = 0;
}

class ColorGateGame implements MiniGame {
  @override
  GameKind get kind => GameKind.colorGate;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  // top — x sabit (Color Switch DNA'sı; beceri = zamanlama)
  double ballY = 0, vy = 0;
  int ballHue = 200;
  double ballR = 11;
  static const double _gravity = 1500;
  static const double _jumpV = -520;

  double scroll = 0; // kamera: yukarı çıkıldıkça azalır
  double time = 0, flash = 0, shake = 0;
  final List<Gate> gates = [];
  final List<HueBand> bands = [];
  final List<GateBurst> bursts = [];

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1, _airStreak = 0;
  int _skipped = 0; // kalkanın kapattığı kapı sayısı (hedeften düşer)
  bool _over = false;
  bool _reached = false;
  /// PB-053: oyun zarı BÖLÜME GÖRE TOHUMLANIR → aynı bölüm aynı kapı
  /// düzenini verir (diğer türlerdeki PB-049 yasası); kalite kapıları
  /// tekrarlanabilir ölçer.
  math.Random _rnd = math.Random();

  @override
  int get score => _score;
  /// Kalan gerçek geçilecek kapı sayısı: kalkanın kapattığı her kapı hedefi
  /// bir düşürür (HUD "9/9" ile biter; skorla hedef arasında açık kalmaz).
  @override
  int get target => _def.target - _skipped;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  /// Fizik ölçüleri (beceri botu ve testler buradan okur — public durum).
  double get floorY => h - ballR;
  double get jumpSpeed => -_jumpV * scale; // yukarı hız (px/s)
  double get gravityAccel => _gravity * scale;
  double get jumpApex => jumpSpeed * jumpSpeed / (2 * gravityAccel);

  @override
  void resize(double vw, double vh) {
    w = math.max(300, vw);
    h = math.max(420, vh);
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    ballR = 11 * scale;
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
    _skipped = 0;
    // uzun bölüm affı: 10 kapıyı aşan her 8 kapıda bir ek kalkan (28 kapıda
    // tek kalkanla oynanabilirlik kapı başına %98 isterdi)
    _shields = shields + math.max(0, (def.target - 10) ~/ 8);
    _over = false;
    _reached = false;
    _airStreak = 0;
    time = 0;
    flash = 0;
    shake = 0;
    scroll = 0;
    ballHue = 200; // palet içi — ilk kapı penceresi bunu garanti eder
    ballY = h - ballR; // zeminde durur (ilk kapı ~3,5 sn uzakta)
    vy = 0;
    gates.clear();
    bands.clear();
    bursts.clear();
    _buildCourse(math.max(3, def.target));
    host.playSound('start');
  }

  /// Kapı zinciri: pencere rengi = topun varış hue'su (çözülebilirlik yasası).
  /// Kapı k ile k+1 arasına renk perdesi konur; perde rengi bir SONRAKİ
  /// kapının pencere rengidir — duvarlar alternatif (görsel) tuzaktır.
  ///
  /// Geometri yasası (PB-050 onarımı): top x = w/2 sabit olduğu için pencere
  /// her kapıda EKRAN ORTASI etrafında salınmalı.
  ///
  /// Zamanlama yasası (PB-053): kapı `alignH` (zıplama tepesinin %55'i)
  /// yüksekliğine indiği T anında pencere MERKEZİ ekran ortasındadır. T
  /// kurulumda bilinir (kamera sabit hızla akar) → salınım fazı buna
  /// kilitlenir. Yerde duran topu kapı daha sonra, pencere çoktan geçmiş
  /// halde bulur → dokunmayan oyuncu her kapıda vurulur.
  void _buildCourse(int gateCount) {
    final floor = floorY;
    final alignH = jumpApex * 0.55;
    final omega = 2.5 + 0.25 * _def.speed;
    var y = floorY - (150 * scale + 320);
    const spacing = 300.0;
    var hue = ballHue;
    for (var k = 0; k < gateCount; k++) {
      if (k > 0) {
        // perde: mevcut hue'dan FARKLI yeni renk verir
        final idx = kGatePalette.indexOf(hue);
        final next = kGatePalette[(idx + 1 + _rnd.nextInt(kGatePalette.length - 1)) %
            kGatePalette.length];
        bands.add(HueBand(y + spacing * 0.5, next));
        hue = next;
      }
      final winW = (84 - 1.5 * k).clamp(60.0, 84.0) * scale;
      final winHue = hue;
      // duvarlar ve aldatıcı: pencere renginden farklı renkler
      final others =
          kGatePalette.where((c) => c != winHue).toList()..shuffle(_rnd);
      // zamanlama yasası: T anında pencere ortada (salarak sağa ya da sola)
      final t = (floor - y - alignH) / climbSpeed;
      final phase = (_rnd.nextBool() ? 0.0 : math.pi) - omega * t;
      gates.add(Gate(
        y,
        w / 2 - winW / 2, // pencere merkez w/2 + salınım
        winW,
        // salınım genliği: pencere ekrandan taşmaz
        math.min(w * 0.18, w / 2 - winW / 2 - 12 * scale),
        omega,
        phase,
        winHue,
        others[1],
        others[2],
        decoyHue: others[0],
        decoySide: _rnd.nextBool() ? 1 : -1,
        decoyGap: 4 * scale,
      ));
      y -= spacing;
    }
  }

  /// Kamera tırmanış hızı (px/s): dünya kendiliğinden yukarı akar.
  double get climbSpeed => (110 + _def.speed * 18) * scale;

  @override
  void onTap(Offset local) {
    if (_over) return;
    vy = _jumpV * scale;
    _host?.haptic(4);
    bursts.add(GateBurst(w / 2, ballY + ballR));
  }

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 55);

    // fizik: yerçekimi
    vy += _gravity * scale * dt;
    ballY += vy * dt;

    // zemin: top DURUR (ölüm yok; kombo sıfırlanır). Eski akışta top
    // kendiliğinden sekiyordu ve kapılar topa kadar iniyordu — salınan
    // pencereye denk gelme şansı kapı başına %61'e çıkıyordu (PB-053).
    final floor = floorY;
    if (ballY > floor) {
      ballY = floor;
      vy = 0;
      if (_combo > 0 || _airStreak > 0) {
        _combo = 0;
        _airStreak = 0;
        _host?.onEvent('combo_break');
      }
    }
    // tavan: top HUD'nun altından yukarı çıkamaz
    if (ballY < 96 * scale) {
      ballY = 96 * scale;
      vy = math.max(vy, 0.0);
    }
    // kamera: dünya kendiliğinden yukarı akar (top zıplayarak zamanlamayı seçer)
    scroll -= climbSpeed * dt;
    final worldY = scroll + ballY;

    // kapılar: çarpışma + geçiş (geçilen kapı bir daha öldürmez)
    for (final g in gates) {
      if (g.passed) continue;
      final screenY = g.y - scroll;
      if (screenY < -80 || screenY > h + 80) continue;
      // geçiş skoru: top merkezi kapı çizgisini yukarı yönledi geçti
      if (worldY < g.y) {
        g.passed = true;
        g.passedAt = time;
        _score++;
        _airStreak++;
        if (_airStreak >= 2) _perfects++;
        _combo++;
        _host?.playSound('perfect', combo: _combo);
        _host?.haptic(8);
        bursts.add(GateBurst(w / 2, screenY));
        if (_score >= target) {
          _win();
          return;
        }
        continue;
      }
      // bant çarpışması: |kapıY - topY| < yarıçap+yarıkalınlık
      if ((screenY - ballY).abs() > ballR + 7) continue;
      final (wx0, wx1) = g.windowRange(time);
      // topun kapladığı dilimler: topun RENK penceresiyle kesişiyor mu?
      // aldatıcı açıklık ve duvarlar kesişirse vurur.
      final onWindow = ballXOverlap(wx0, wx1);
      if (!onWindow) {
        _hit(g);
        if (_over) return;
        continue;
      }
    }

    // renk perdeleri: tam genişlik — geçen top boyanır
    for (final b in bands) {
      final screenY = b.y - scroll;
      if (screenY < -40 || screenY > h + 40) continue;
      if ((screenY - ballY).abs() < ballR + 6) {
        if (ballHue != b.newHue) {
          ballHue = b.newHue;
          flash = 0.16;
          _host?.playSound('coin');
          _host?.haptic(6);
        }
        b.used = true;
      }
    }

    // parçacıklar
    for (var i = bursts.length - 1; i >= 0; i--) {
      bursts[i].life += dt;
      bursts[i].y += 70 * dt;
      if (bursts[i].life > 0.6) bursts.removeAt(i);
    }
  }

  /// Top dairesi [x0,x1] aralığıyla kesişiyor mu (%70 tolerans — adil çarpışma).
  bool ballXOverlap(double x0, double x1) {
    const t = 0.7;
    return w / 2 + ballR * t > x0 && w / 2 - ballR * t < x1;
  }

  /// Duvara çarpma. Kalkan varsa: kalkan yanar ve o kapı KAPANIR — puan vermez,
  /// hedefi bir düşürür (skor = gerçek geçişler; pasif koşu kalkanla
  /// "bedava" bitmez). Kalkan son kapıda yanarsa da oyun kilitlenmez.
  void _hit(Gate gate) {
    if (_shields > 0) {
      _shields--;
      gate.passed = true;
      gate.passedAt = time;
      _skipped++;
      vy = 320 * scale; // kalkan: aşağı sektir
      ballY -= 2; // banttan çık
      flash = 0.3;
      shake = 14;
      _combo = 0;
      _airStreak = 0;
      _host?.playSound('shield');
      _host?.haptic(25);
      if (_score >= target) _win();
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

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  @override
  void render(Canvas canvas, Size size) {
    // ilk kare resize'tan önce gelebilir — w/h=0 iken çizim NaN üretir
    if (w <= 0 || h <= 0) return;
    final theme = _def.theme;
    final bgRect = Offset.zero & size;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);
    // yıldız parallax — yükseldikçe aşağı süzülür
    for (var i = 0; i < 26; i++) {
      final sx = (i * 97.3) % w;
      final sy = ((i * 53.7 - scroll * 0.4) % h + h) % h;
      canvas.drawCircle(Offset(sx, sy), 1.0,
          Paint()..color = Colors.white.withValues(alpha: .16));
    }

    canvas.save();
    if (shake > 0.2) {
      canvas.translate((_rnd.nextDouble() - 0.5) * shake,
          (_rnd.nextDouble() - 0.5) * shake);
    }

    // kapılar: duvar | PENCERE (topun rengi) | ayraç | aldatıcı | duvar
    for (final g in gates) {
      final screenY = g.y - scroll;
      if (screenY < -60 || screenY > size.height + 60) continue;
      final (a0, a1) = g.windowRange(time);
      final (b0, b1) = g.decoyRange(time);
      // duvarlar ekranın dışına uzanır; iki açıklık aralarında kayar
      final decoyRight = g.decoySide > 0;
      _drawSegment(canvas, -40, decoyRight ? a0 : b0, screenY, g.leftHue, false);
      _drawSegment(canvas, a0, a1, screenY, g.winHue, true, window: true);
      // ayraç: iki açıklığı ayıran ince kristal direk
      _drawSegment(canvas, decoyRight ? a1 : b1, decoyRight ? b0 : a0,
          screenY, g.leftHue, false);
      _drawSegment(canvas, b0, b1, screenY, g.decoyHue, false,
          window: true, decoy: true);
      _drawSegment(canvas, decoyRight ? b1 : a1, w + 40, screenY, g.rightHue,
          false);
    }

    // renk perdeleri — yeni hue'nun tam genişlik neon bandı
    for (final b in bands) {
      final screenY = b.y - scroll;
      if (screenY < -30 || screenY > size.height + 30) continue;
      final c = _hsl(b.newHue.toDouble(), 95, 62);
      final pulse = b.used ? 0.35 : 0.55 + 0.25 * math.sin(time * 5);
      final band = Rect.fromLTWH(0, screenY - 5, w, 10);
      canvas.drawRect(
        band.inflate(8),
        Paint()
          ..color = c.withValues(alpha: pulse * 0.8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.withValues(alpha: .35), c.withValues(alpha: .95), c.withValues(alpha: .35)],
          ).createShader(band),
      );
      // merkez elmas işareti
      canvas.save();
      canvas.translate(w / 2, screenY);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 13, height: 13),
        Paint()..color = Colors.white.withValues(alpha: .9),
      );
      canvas.restore();
    }

    // top — radial ışık çekirdeği + hale + hız izi (x sabit, dünya akar)
    final bc = Offset(w / 2, ballY);
    final ballPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.3),
        colors: [
          _hsl(ballHue.toDouble(), 100, 80),
          _hsl(ballHue.toDouble(), 95, 50),
        ],
      ).createShader(Rect.fromCircle(center: bc, radius: ballR));
    final trailDir = vy > 0 ? -1.0 : 1.0; // iz hareketin tersine sarkar
    for (var k = 1; k <= 4; k++) {
      canvas.drawCircle(
        Offset(bc.dx, bc.dy + trailDir * k * ballR * 0.75),
        ballR * (1 - k * 0.17),
        Paint()..color = _hsl(ballHue.toDouble(), 95, 62).withValues(alpha: .22 - k * 0.045),
      );
    }
    canvas.drawCircle(bc, ballR * 2.8,
        Paint()..color = _hsl(ballHue.toDouble(), 95, 60).withValues(alpha: .16));
    canvas.drawCircle(bc, ballR, ballPaint);
    canvas.drawCircle(
      bc,
      ballR * 1.55,
      Paint()
        ..color = _hsl(ballHue.toDouble(), 100, 75).withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      bc,
      ballR,
      Paint()
        ..color = Colors.white.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // zıplama parıltıları
    for (final b in bursts) {
      final a = (1 - b.life / 0.6).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(b.x, b.y),
        5 * (1 - b.life / 0.6) + 1.5,
        Paint()
          ..color = Colors.white.withValues(alpha: a * 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.restore();

    // zemin çizgisi — alt neon hat (top burada durur)
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 3, size.width, 3),
      Paint()
        ..color = _hsl(theme.glow.toDouble(), 90, 60).withValues(alpha: .5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // flaş
    if (flash > 0) {
      canvas.drawRect(bgRect,
          Paint()..color = Colors.white.withValues(alpha: flash * 0.4));
    }
  }

  /// Kapı dilimi çizimi — [x0,x1] mutlak aralık; topun rengiyle eşleşen
  /// dilim nabız gibi parlar (L1 okunabilirlik: güvenli yol hep görünür).
  /// [decoy]: başka renkli açıklık — pencere gibi görünür ama karanlık:
  /// "açıklık" değil "renk" belirleyicidir.
  void _drawSegment(Canvas canvas, double x0, double x1, double y, int hue,
      bool matchesBall,
      {bool window = false, bool decoy = false}) {
    final x = math.max(x0, -40.0);
    final xEnd = math.min(x1, w + 40);
    if (xEnd - x <= 0) return;
    final half = 13 * scale;
    final rect = Rect.fromLTWH(x, y - half, xEnd - x, half * 2);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(half));
    final glow = matchesBall ? 0.45 + 0.25 * math.sin(time * 6) : 0.0;
    if (glow > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(4 * scale), Radius.circular(half + 4 * scale)),
        Paint()
          ..color = _hsl(hue.toDouble(), 100, 72).withValues(alpha: glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: window
              ? (decoy
                  ? [_hsl(hue.toDouble(), 90, 40), _hsl(hue.toDouble(), 88, 24), _hsl(hue.toDouble(), 86, 16)]
                  : [_hsl(hue.toDouble(), 100, 86), _hsl(hue.toDouble(), 95, 58), _hsl(hue.toDouble(), 90, 44)])
              : [_hsl(hue.toDouble(), 90, 62), _hsl(hue.toDouble(), 88, 38)],
        ).createShader(rect),
    );
    // iç ışık çizgisi — kristal çubuk hissi (ince ayraçta çizilmez: taşar)
    if (xEnd - x > half * 1.6) {
      canvas.drawLine(
        Offset(x + half * 0.6, y - half * 0.42),
        Offset(xEnd - half * 0.6, y - half * 0.42),
        Paint()
          ..color = Colors.white
              .withValues(alpha: decoy ? .18 : (window ? .85 : .38))
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawRRect(
      shape,
      Paint()
        ..color = Colors.white.withValues(alpha: decoy ? .35 : (window ? .8 : .4))
        ..style = PaintingStyle.stroke
        ..strokeWidth = window ? 1.8 : 1.0,
    );
    if (window && !decoy) {
      // pencere uçları: parlak kapsül noktaları (geçidin kapıları)
      for (final px in [x + half, xEnd - half]) {
        canvas.drawCircle(Offset(px, y), half * 0.42, Paint()..color = Colors.white);
      }
    }
  }
}

/// HSL yardımcısı (kinds katmanı scene_painter'a bağımlı değildir).
Color _hsl(double hue, double sat, double light) =>
    HSLColor.fromAHSL(1, hue % 360, sat / 100, light / 100).toColor();
