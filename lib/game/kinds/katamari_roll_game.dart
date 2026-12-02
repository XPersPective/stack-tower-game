/// KATAMARİ ROLL — Büyüme (PB-043, DESIGN-20GAMES #11: Katamari).
///
/// Katamari/Agar DNA'sı tek dokunuşla: top yuvarlanır; DOKUNDUĞUN YARIM
/// (sol/sağ) yöne hız kazanır.
///
/// PB-049 — tek kural: **YUVARLAN**. Yem yalnız hızlı yuvarlanırken toplanır
/// (yavaş top yemi ezer geçer); kendinden büyük "kaya" blokları hızlı top
/// tarafından EZİLİR, yavaş top dokunursa kalkan gider. Böylece oyuncu
/// yalnız durmamaya çalışır: ritmi tutmak = büyümek = hedefe ulaşmak.
///
/// Arena ekrandan geniş — kamera topu takip eder. Hedef: def.target yutma.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Arena bloğu — 1..5 boyut; top boyundan küçükse yutulur.
class RollBlock {
  double x, y;
  final int size;
  final int hue;
  double wob;
  RollBlock(this.x, this.y, this.size, this.hue) : wob = 0;
}

class KatamariRollGame implements MiniGame {
  @override
  GameKind get kind => GameKind.katamariRoll;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  // top
  double x = 0, y = 0, vx = 0;
  double ballR = 14;
  int facing = 1; // 1 sağ, -1 sol (yuvarlanma yönü görseli)
  double rollA = 0;

  // arena
  double arenaW = 0;
  double camX = 0;

  final List<RollBlock> blocks = [];
  final List<RollPop> pops = [];
  double _lastFoodT = -99;

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1, _eaten = 0;
  bool _over = false;
  bool _reached = false;
  double time = 0, flash = 0, shake = 0, invuln = 0;
  /// PB-049: oyun RNG'si BÖLÜME GÖRE TOHUMLANIR → aynı bölüm her zaman
  /// aynı düzeni üretir. Bölümler tekrarlanabilir ve ölçülebilir olur
  /// (kalite kapıları tekrarlanabilir ölçüm yapar).
  math.Random _rnd = math.Random();

  int get ballSize => 1 + (_eaten / 4).floor().clamp(0, 4);

  /// PB-049 "yuvarlanıp büyü": yem yalnız HIZLI yuvarlanırken toplanır.
  /// Tek dokunuşun verdiği itki (190) bu eşiğin altında → oyuncu topu
  /// "yuvarlanır" tutmak zorunda. Rastgele dokunuş yuvarlama ritmini
  /// bozduğu için yem toplayamaz (beceri kapısı).
  static const double kRollGate = 375;

  /// Top yeterince hızlı mı (yem toplanır / kaya ezilir)?
  bool get isRolling => vx.abs() >= kRollGate * scale;

  /// Bir bloğun çarpışma yarıçapı (test botları da kullanır).
  double blockRadius(int size) => 8.0 + size * 5.5 * scale;

  /// Topun çarpışma yarıçapı (görselden %15 küçük — cömertlik).
  double get hitRadius => ballR * 0.85;

  /// Kaya ile yem arasındaki emniyet payı (bölge garantisi ve bot aynı
  /// değeri kullanır — aksi hâlde bot "hücrede yem yok" deyip kilitlenir).
  double get cellPad => ballR * 0.85 + 4;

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
    arenaW = w * 2.6;
    ballR = (14 + _eaten * 1.1) * scale;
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
    _eaten = 0;
    _over = false;
    _reached = false;
    time = 0;
    flash = 0;
    shake = 0;
    invuln = 0.8;
    resize(w, h); // arena genişliği + top yarıçapı blok ekilmeden önce hazır
    x = w * 0.5; // ilk ekranın ortası (kamera 0'da başlar)
    y = h * 0.68;
    vx = 0;
    facing = 1;
    camX = 0;
    blocks.clear();
    pops.clear();
    _lastFoodT = -99;
    // blok SAYISI değil YOĞUNLUK önemlidir: 10 blok ~1.7 ekran → aralarında
    // geçilebilir boşluk kalır (hedef sayısı yenen blokların yenilenmesiyle
    // sağlanır, havuzun şişmesiyle değil).
    _seedBlocks(10);
    host.playSound('start');
  }

  void _seedBlocks(int n) {
    while (blocks.length < n) {
      blocks.add(_newBlock(_spawnX()));
    }
    // Bölge garantisi HER karede çalışır ve YALNIZ topun hücresine yem
    // koyar: (a) oyuncu asla kilitlenmez, (b) her boşluğa yem konması
    // oyunu "yem gelene yol aç" yapıyordu (pasif oyuncu da kazanıyordu).
    _ensureFoodInRegions();
  }

  /// PB-049 oynanabilirlik: yeni blok kameranın çevresindeki geniş bir
  /// pencerede doğar (± 0.5 ekran), böylece oyuncu erişebileceği yem bulur
  /// ama alan ÇOK YOĞUN olmaz (yoğun alanda top bloklara sıkışır).
  double _spawnX() {
    // Yem ARENA'nın her yerinde doğar (kameranın çevresinde değil): yemi
    // aramak oyunun kendisi. Kamera çevresinde doğsaydı yem oyuncuya
    // "gelirdi" ve rastgele oyuncu da hedefe ulaşırdı.
    final lo = 24.0;
    final hi = arenaW - 8.0;
    final x = lo + _rnd.nextDouble() * (hi - lo);
    // topun üstünde doğma (anında çarpışma)
    if ((x - this.x).abs() < ballR + 50) {
      return (x + (x < this.x ? -1 : 1) * 90).clamp(24.0, arenaW - 8.0);
    }
    return x;
  }

  /// Yeni blok: zemin şeridine oturur. Boyut dağılımı hedefin yarısını
  /// "yem" (boy ≤ top boyu) yapar; kalanı kaya (ölümcül duvar).
  ///
  /// KAYA ARALIĞI: iki kaya çok yakın doğarsa aralarına sığmayacak dar bir
  /// cehennem boşluğu kalır ve oyuncu orada sıkışıp hedefe ulaşamaz. Bu
  /// yüzden yeni kaya, en yakın kayadan 70 px uzakta değilse yeme çevrilir.
  RollBlock _newBlock(double x, {bool forceEdible = false}) {
    final maxSize = math.min(5, ballSize + 2);
    var sz = 1 + _rnd.nextInt(maxSize);
    if (!forceEdible && sz > ballSize && _rnd.nextDouble() < 0.55) {
      sz = 1 + _rnd.nextInt(math.max(1, ballSize));
    }
    if (sz > ballSize) {
      final br0 = 8.0 + sz * 5.5 * scale;
      final tooClose = blocks.any((b) =>
          b.size > ballSize &&
          (b.x - x).abs() < br0 + 8.0 + b.size * 5.5 * scale + 70);
      if (tooClose) sz = 1 + _rnd.nextInt(math.max(1, ballSize));
    }
    final br = 8.0 + sz * 5.5 * scale;
    // zemin hattına otur (küpün alt kenarı zemine değsin)
    final lane = y + ballR * 1.1 - br * 0.45;
    final jitter = (_rnd.nextDouble() - 0.5) * (br + ballR) * 0.2;
    // topun tam üstünde doğma: pasif oyuncu bile yem yemesin
    var px = x;
    if ((px - this.x).abs() < br + ballR * 0.85 + 6) {
      px = (px + (px < this.x ? -1 : 1) * (br + ballR + 14))
          .clamp(12.0, arenaW - 12.0);
    }
    return RollBlock(
      px,
      lane + jitter,
      sz,
      _def.theme.hues[_rnd.nextInt(_def.theme.hues.length)],
    );
  }

  /// BÖLGE GARANTİSİ: kaya çarpışma yarıçapı hesaba katılarak, iki kaya
  /// arasındaki ULAŞILABİLİR boşlukta yem kalmazsa ortaya yem doğar.
  /// Aksi hâlde oyuncu iki duvar arasında sıkışır, büyüyemez ve hedefe asla
  /// ulaşamaz (Katamari'nin "büyüyerek duvarı ez" döngüsü bozulur).
  void _ensureFoodInRegions() {
    final deadly = <RollBlock>[];
    for (final b in blocks) {
      if (b.size > ballSize) deadly.add(b);
    }
    deadly.sort((a, b) => a.x.compareTo(b.x));
    final pad = cellPad;
    var lo = 0.0, hi = arenaW;
    for (final d in deadly) {
      final r = blockRadius(d.size) + pad;
      if (d.x < x) {
        if (d.x + r > lo) lo = d.x + r;
      } else if (d.x - r < hi) {
        hi = d.x - r;
      }
    }
    if (hi - lo < 14) return;
    final has = blocks.any((b) =>
        b.size <= ballSize && b.x > lo + 4 && b.x < hi - 4);
    // Yem akıtma hızı sınırlıdır: boş hücreye yem eklemek en fazla 2.4 sn'de
    // bir olur. Böylece oyuncu bir hücrede "ekim" yaparak hedefe ulaşamaz;
    // yemi aramak zorundadır.
    if (has || time - _lastFoodT < 3.2) return;
    _lastFoodT = time;
    blocks.add(_newBlock((lo + hi) / 2, forceEdible: true));
  }

  /// Dokun: sol yarı → sola yuvarlan, sağ yarı → sağa.
  @override
  void onTap(Offset local) {
    if (_over) return;
    final dir = local.dx < w / 2 ? -1 : 1;
    facing = dir;
    vx += dir * 190 * scale;
    vx = vx.clamp(-420 * scale, 420 * scale);
    _host?.haptic(4);
  }

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
    shake = math.max(0, shake - dt * 55);
    invuln = math.max(0, invuln - dt);

    // sürtünme + hareket
    vx *= math.pow(0.16, dt).toDouble();
    x += vx * dt;
    rollA += vx * dt / math.max(6, ballR);
    x = x.clamp(ballR, arenaW - ballR);
    // kamera takibi
    camX = (x - w * 0.42).clamp(0.0, arenaW - w);

    // blok etkileşimi
    for (var i = blocks.length - 1; i >= 0; i--) {
      final b = blocks[i];
      b.wob += dt * 3;
      final br = 8.0 + b.size * 5.5 * scale;
      final d = math.sqrt((b.x - x) * (b.x - x) + (b.y - y) * (b.y - y));
      // Cömertlik: topun çarpışma yarıçapı görselinden %15 küçük (oyuncu
      // "değdi" dediğinde gerçekten değmiş olur).
      if (d < br + ballR * 0.85) {
        if (b.size <= ballSize) {
          // Yalnız HIZLI yuvarlanırken toplanır (yavaş top yemi ezer geçer)
          if (!isRolling) continue;
          // YUT
          blocks.removeAt(i);
          _eaten++;
          _score += b.size <= ballSize - 1 ? 2 : 1; // küçüğü ezme bonusu
          _combo++;
          if (_combo >= 5) _perfects++;
          resize(w, h); // büyüme
          pops.add(RollPop(b.x, b.y, '+${b.size <= ballSize - 1 ? 2 : 1}'));
          _host?.playSound('coin', combo: _combo);
          _host?.haptic(7);
          if (_def.target > 0 && _score >= _def.target) {
            _win();
            return;
          }
        } else if (isRolling) {
          // PB-049: hızlı yuvarlanan top KAYAYI EZER (katamari düşüşü) —
          // yavaş top dokunursa kalkan gider. Tek kural: "yuvarlan".
          blocks.removeAt(i);
          pops.add(RollPop(b.x, b.y, 'EZDİ!'));
          _host?.playSound('perfect', combo: _combo);
          _host?.haptic(9);
        } else if (invuln <= 0) {
          // yavaş top kayaya dokundu: kalkan gider, kaya parçalanır
          blocks.removeAt(i);
          pops.add(RollPop(b.x, b.y, 'PARÇA!'));
          final push = (x < b.x ? -1.0 : 1.0) * (br + ballR * 0.85 + 2);
          x = (x + push).clamp(ballR, arenaW - ballR);
          _hit();
          return;
        }
      }
    }
    // nüfus: yenen blokların yerine yenileri doğar (akış sürer)
    _seedBlocks(10);

    for (var i = pops.length - 1; i >= 0; i--) {
      pops[i].life += dt;
      pops[i].y -= 40 * dt;
      if (pops[i].life > 0.8) pops.removeAt(i);
    }
  }

  void _hit() {
    if (_shields > 0) {
      _shields--;
      invuln = 1.3;
      // sekme: bloğun ters yönüne
      vx = -facing * 260 * scale;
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

  /// Test kancaları.
  void setShieldsForTest(int n) => _shields = n;
  int get eatenForTest => _eaten;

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
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.9);

    canvas.save();
    if (shake > 0.2) {
      canvas.translate(
          (_rnd.nextDouble() - 0.5) * shake, (_rnd.nextDouble() - 0.5) * shake);
    }
    canvas.translate(-camX, 0);

    // arena kenar hatları
    final edge = Paint()
      ..color = _hsl(theme.glow.toDouble(), 90, 60).withValues(alpha: .5)
      ..strokeWidth = 3
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawLine(Offset(0, h * 0.2), Offset(0, h), edge);
    canvas.drawLine(Offset(arenaW, h * 0.2), Offset(arenaW, h), edge);

    // zemin: topun yuvarlandığı yüzey
    final gy = y + ballR * 1.1;
    canvas.drawRect(
        Rect.fromLTRB(-camX, gy, w - camX, gy + h * 0.16),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromLTRB(0, gy, w, gy + h * 0.16)));
    canvas.drawLine(
        Offset(-camX, gy), Offset(w - camX, gy),
        Paint()
          ..color = _hsl(theme.glow.toDouble(), 90, 70).withValues(alpha: .55)
          ..strokeWidth = 2);

    // bloklar — 2.5D küpler; topunkinden büyük olanlar kızıl (tehlike)
    for (final b in blocks) {
      final br = 8.0 + b.size * 5.5 * scale; // çarpışma yarıçapı = görsel yarıçap
      final wobble = math.sin(b.wob) * 0.06;
      final big = b.size > ballSize;
      canvas.save();
      canvas.translate(b.x, b.y);
      canvas.rotate(wobble);
      final s = br, d = br * 0.55;
      final front = big ? const Color(0xFFD64533) : _hsl(b.hue.toDouble(), 85, 54);
      final top = big ? const Color(0xFFFF8A73) : _hsl(b.hue.toDouble(), 80, 74);
      final side = big ? const Color(0xFF8E2A1E) : _hsl(b.hue.toDouble(), 85, 36);
      // ön yüz
      canvas.drawRect(Rect.fromLTWH(-s, -s + d, 2 * s, 2 * s - d), Paint()..color = front);
      // üst yüz (paralelkenar) ve sağ yüz
      canvas.drawPath(
          Path()
            ..moveTo(-s, -s + d)
            ..lineTo(-s + d, -s)
            ..lineTo(s + d, -s)
            ..lineTo(s, -s + d)
            ..close(),
          Paint()..color = top);
      canvas.drawPath(
          Path()
            ..moveTo(s, -s + d)
            ..lineTo(s + d, -s)
            ..lineTo(s + d, s)
            ..lineTo(s, s)
            ..close(),
          Paint()..color = side);
      // kontur
      canvas.drawRect(
          Rect.fromLTWH(-s, -s + d, 2 * s, 2 * s - d),
          Paint()
            ..color = Colors.white.withValues(alpha: big ? .8 : .35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = big ? 1.8 : 1);
      if (big) {
        // tehlike işareti: ön yüzde çapraz çizgiler
        final w = Paint()
          ..color = const Color(0xFFFFE08A)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(-s * 0.45, -s * 0.2 + d), Offset(s * 0.45, s * 0.7), w);
        canvas.drawLine(Offset(s * 0.45, -s * 0.2 + d), Offset(-s * 0.45, s * 0.7), w);
      }
      canvas.restore();
    }

    // top — gölge + katmanlı küre; yutulanlar gövdeye yapışıp yuvarlanır
    final bc = Offset(x, y);
    canvas.drawOval(
        Rect.fromCenter(center: Offset(x, gy), width: ballR * 2.1, height: ballR * 0.55),
        Paint()..color = Colors.black.withValues(alpha: .32));
    canvas.drawCircle(
        bc,
        ballR * 1.7,
        Paint()
          ..color = _hsl(theme.glow.toDouble(), 90, 60).withValues(alpha: .22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    canvas.drawCircle(
        bc,
        ballR,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            colors: const [Color(0xFFFFFFFF), Color(0xFFBDF7EC), Color(0xFF3FB8A6)],
          ).createShader(Rect.fromCircle(center: bc, radius: ballR)));
    // yuvarlanma yayları (rollA ile döner) — hareket hissi
    final rollPaint = Paint()
      ..color = Colors.white.withValues(alpha: .38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, ballR * 0.08)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: bc, radius: ballR * 0.66), rollA, 1.3, false, rollPaint);
    canvas.drawArc(Rect.fromCircle(center: bc, radius: ballR * 0.40), rollA + math.pi, 1.1, false, rollPaint);
    // yutulanlar: yüzeye yapışmış renkli parçalar
    for (var i = 0; i < math.min(_eaten, 14); i++) {
      final a = i * 2.399963 + rollA; // altın açı + yuvarlanma
      final rr = ballR * (0.55 + 0.3 * ((i * 37) % 10) / 10);
      final pr = ballR * (0.13 + 0.03 * (i % 3));
      final pc = bc + Offset(math.cos(a) * rr, math.sin(a) * rr);
      canvas.drawCircle(pc, pr, Paint()..color = _hsl((theme.glow + i * 47) % 360, 85, 58));
      canvas.drawCircle(pc, pr, Paint()
        ..color = Colors.white.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    }
    if (invuln > 0) {
      canvas.drawCircle(
          bc,
          ballR * 1.6,
          Paint()
            ..color = Colors.white.withValues(alpha: .3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }

    // puan pop'ları
    for (final pop in pops) {
      final a = (1 - pop.life / 0.8).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
            text: pop.text,
            style: TextStyle(
                fontSize: 15 * scale,
                fontWeight: FontWeight.w900,
                color: Colors.white.withValues(alpha: a))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pop.x - tp.width / 2, pop.y));
    }

    canvas.restore();
    if (flash > 0) {
      canvas.drawRect(bgRect,
          Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}

class RollPop {
  double x, y, life;
  final String text;
  RollPop(this.x, this.y, this.text) : life = 0;
}

/// HSL yardımcısı.
Color _hsl(double hue, double sat, double light) =>
    HSLColor.fromAHSL(1, hue % 360, sat / 100, light / 100).toColor();
