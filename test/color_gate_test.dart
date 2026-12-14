/// PB-041 / PB-053 — RENK KAPI motor testleri: çözülebilirlik yasası, zıplama
/// fiziği, zamanlama yasası (pencere zıplama yüksekliğinde ortalanır), renk
/// perdesi, aldatıcı açıklık, kalkan, gerçek girdiyle kazanma, rastgele direnç.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/color_gate_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_kit.dart' show firstLevelOf, lastLevelOf;

/// Test mantık genişliği (resize(400, 800) ile eşli).
const double kW = 400;

/// Ses/olayları kaydeden test sahtesi.
class _FakeHost implements MiniGameHost {
  final List<String> sounds = [];
  final List<String> events = [];
  int haptics = 0;
  @override
  void playSound(String name, {int combo = 1}) => sounds.add(name);
  @override
  void haptic(int ms) => haptics++;
  @override
  void onEvent(String name, {Map<String, dynamic>? data}) => events.add(name);
}

(ColorGateGame, _FakeHost) _game() {
  final host = _FakeHost();
  final g = ColorGateGame();
  g.resize(kW, 800);
  g.start(levelDef(0), host: host); // hedef 8
  // salınımı nötrle: pencere baseX'te sabit (deterministik test)
  for (final gate in g.gates) {
    gate.amp = 0;
  }
  return (g, host);
}

/// Gerçek (salınımlı) kurulum: türün ilk ve son bölümü.
final List<int> _levels = [firstLevelOf(GameKind.colorGate), lastLevelOf(GameKind.colorGate)];

ColorGateGame _live(int level, _FakeHost host) {
  final g = ColorGateGame();
  g.resize(kW, 800);
  g.start(levelDef(level), host: host);
  return g;
}

/// Beceri botunun aynısı (gerçek girdi): top yerde dururken "şimdi dokunsam
/// geçiş güvenli mi" sorusunu oyunun fiziğiyle ileri tarar; ilk güvenli
/// karede dokunur.
void _hop(ColorGateGame g) {
  final floor = g.floorY;
  if (g.vy != 0 || g.ballY < floor) return; // havada: bekle
  Gate? gate;
  for (final x in g.gates) {
    if (!x.passed) {
      gate = x;
      break;
    }
  }
  final target = gate;
  if (target == null) return;
  final grav = g.gravityAccel, climb = g.climbSpeed;
  final band = g.ballR + 7 + 0.6;
  final edge = target.winW / 2 + 0.7 * g.ballR - 6;
  var y = floor, v = -g.jumpSpeed;
  var sy = target.y - g.scroll, t = g.time;
  var sawBand = false, crossed = false, crossH = 0.0;
  for (var k = 0; k < 90; k++) {
    t += 1 / 60;
    sy += climb / 60;
    v += grav / 60;
    y += v / 60;
    if (y > floor) break;
    if (y < sy) {
      crossed = true;
      break;
    }
    if ((sy - y).abs() <= band) {
      final (x0, x1) = target.windowRange(t);
      if (((x0 + x1) / 2 - g.w / 2).abs() > edge) return;
      sawBand = true;
      crossH = floor - sy;
    } else if (sawBand) {
      break;
    }
  }
  if (crossed && sawBand && crossH >= 18 * g.scale) {
    g.onTap(const Offset(200, 400));
  }
}

void main() {
  test('tür kimliği: colorGate', () {
    expect(ColorGateGame().kind, GameKind.colorGate);
  });

  test('kurulum: hedef kadar kapı, kapı-1 perde, çözülebilirlik zinciri', () {
    final (g, host) = _game();
    final target = levelDef(0).target;
    expect(g.gates.length, target);
    expect(g.bands.length, target - 1);
    // yasa: kapı 0 penceresi = topun varış hue'su (200)
    expect(g.gates.first.winHue, 200);
    // kapı k (k≥1) pencere rengi = önceki perdenin yeni rengi
    for (var k = 1; k < g.gates.length; k++) {
      expect(g.gates[k].winHue, g.bands[k - 1].newHue,
          reason: 'kapı $k perde ${k - 1} ile çözülebilir olmalı');
      expect(g.bands[k - 1].newHue, isNot(g.gates[k - 1].winHue),
          reason: 'perde rengi DEĞİŞMELİ (aynı hue perde anlamsız)');
    }
    // pencere ekran içinde: baseX ∈ [w*0.18, w*0.82 - winW]
    for (final gate in g.gates) {
      expect(
          gate.baseX, inInclusiveRange(kW * 0.18, kW * 0.82 - gate.winW + .01));
    }
  });

  test('zıplama: dokun → vy negatif; yerçekimi düşürür; zemin sekmesi güvenli',
      () {
    final (g, host) = _game();
    g.onTap(const Offset(200, 400));
    expect(g.vy, lessThan(0));
    final v0 = g.vy;
    for (var i = 0; i < 30; i++) {
      g.tick(1 / 60);
    }
    expect(g.vy, greaterThan(v0));
    // top ekrandan aşağı düşmez (zemin seker)
    expect(g.ballY, lessThanOrEqualTo(800 - 11 + 0.5));
    expect(g.isOver, isFalse, reason: 'zemin ölüm değildir');
  });

  test('kapı geçişi: pencere hizalı → geçiş skoru', () {
    final (g, host) = _game();
    final gate = g.gates.first;
    gate.baseX = kW / 2 - gate.winW / 2; // pencereyi topa hizala
    g.scroll = gate.y - 400; // kapı ekran ortasında
    g.ballY = 460; // kapının altında
    for (var i = 0; i < 120 && !g.gates.first.passed; i++) {
      g.onTap(const Offset(200, 400)); // sürekli zıpla (havlama)
      g.tick(1 / 60);
    }
    expect(g.gates.first.passed, isTrue);
    expect(g.score, 1);
    expect(g.combo, 1);
  });

  test('geometri yasası: pencere her kapıda ekran ortasını salınım içinde kapsar',
      () {
    // salınımsız kurulum değil: gerçek kurulum (salınımla) denetlenir
    final g = ColorGateGame();
    g.resize(kW, 800);
    g.start(levelDef(0), host: _FakeHost());
    for (final gate in g.gates) {
      // pencere merkezi = baseX + winW/2 + salınım = w/2 + salınım
      expect(gate.baseX + gate.winW / 2, closeTo(kW / 2, 0.01),
          reason: 'salınım merkezi ekran ortası olmalı');
      expect(gate.amp, greaterThan(0), reason: 'pencere hareket etmeli');
      expect(gate.amp + gate.winW / 2, lessThanOrEqualTo(kW / 2 - 11),
          reason: 'pencere ekrandan taşmamalı');
    }
  });

  test('kamera kendiliğinden akar: dokunmadan da kapılar gelir', () {
    final (g, _) = _game();
    final first = g.gates.first;
    final d0 = first.y - g.scroll; // dünya konumu
    for (var i = 0; i < 360; i++) {
      g.tick(1 / 60);
    }
    expect(g.scroll, lessThan(d0 - 400), reason: '6 sn\'de en az 400 px tırmanış');
    // pencere bu kurulumda (amp = 0) ortada: kapı süzülüp geçilir
    expect(first.passed, isTrue, reason: 'kapı ekrandan süzülerek geldi');
    expect(g.score, 1);
  });

  test('geçilen kapı bir daha öldürmez', () {
    final (g, host) = _game();
    final gate = g.gates.first;
    gate.baseX = 0; // pencere solda: top x = w/2 duvar üstünde
    gate.passed = true; // geçilmiş (ör. kalkan affıyla)
    g.scroll = gate.y - 400;
    g.ballY = 404;
    g.vy = -300;
    for (var i = 0; i < 6; i++) {
      g.tick(1 / 60);
    }
    expect(g.isOver, isFalse);
    expect(host.sounds, isNot(contains('lose')));
  });

  test('yanlış renk: pencere dışında bant kesişimi → kalkan kapıyı affeder; ikinci kapıda ölüm',
      () {
    final (g, host) = _game();
    final gate = g.gates.first;
    gate.baseX = 0; // pencere solda; top x = w/2 → duvar üstünde
    g.scroll = gate.y - 400;
    g.ballY = 410; // çizginin ALTında, bantta (tek tikte aşmasın)
    g.vy = -300; // yukarı doğru duvara
    g.tick(1 / 60);
    expect(g.shieldsLeft, 0, reason: 'kalkan tüketildi');
    expect(g.isOver, isFalse, reason: 'kalkan sekmesi ölüm değil');
    expect(g.score, 0, reason: 'kalkanla kapanan kapı puan vermez (pasif koşu bedava bitmez)');
    expect(g.target, levelDef(0).target - 1, reason: 'hedef bir düşer: HUD açık kalmaz');
    expect(g.combo, 0);
    expect(gate.passed, isTrue, reason: 'kalkan o kapıyı kapattı');
    // kalkansız: hizasız ikinci kapıya çarpınca ölüm
    final next = g.gates[1];
    next.baseX = 0;
    g.scroll = next.y - 400;
    g.ballY = 410;
    g.vy = -300;
    g.tick(1 / 60);
    expect(g.isOver, isTrue);
    expect(g.result().reached, isFalse);
    expect(host.events, contains('lose'));
  });

  test('pencere içi bant kesişimi güvenli ve geçiş sayılır', () {
    final (g, _) = _game();
    final gate = g.gates.first;
    gate.baseX = kW / 2 - gate.winW / 2;
    g.scroll = gate.y - 400;
    g.ballY = 404; // çizginin altında, pencere hizalı
    g.vy = -300;
    g.tick(1 / 60); // banta girer — güvenli
    expect(g.isOver, isFalse);
    expect(g.shieldsLeft, 1);
    g.tick(1 / 60); // çizgiyi yukarı yönlü geçer
    expect(g.score, 1, reason: 'pencereden geçiş sayıldı');
  });

  test('renk perdesi: banttan geçen top boyanır', () {
    final (g, host) = _game();
    final band = g.bands.first;
    expect(band.newHue, isNot(g.ballHue));
    g.scroll = band.y - 400;
    g.ballY = 400;
    g.vy = -300;
    g.tick(1 / 60);
    expect(g.ballHue, band.newHue);
    expect(band.used, isTrue);
  });

  test('zemin kombo kırar: combo sıfırlanır, oyun sürer', () {
    final (g, host) = _game();
    g.onTap(const Offset(200, 400));
    for (var i = 0; i < 180; i++) {
      g.tick(1 / 60);
    }
    expect(g.combo, 0);
    expect(g.isOver, isFalse);
  });

  test('kazanma: tüm kapılar → isOver + reached + puan', () {
    final (g, host) = _game();
    for (final gate in g.gates) {
      gate.baseX = kW / 2 - gate.winW / 2; // hepsi hizalı
    }
    var guard = 0;
    while (!g.isOver && guard < 20000) {
      guard++;
      g.onTap(const Offset(200, 400));
      g.tick(1 / 60);
    }
    expect(g.isOver, isTrue);
    expect(g.score, g.target);
    final r = g.result();
    expect(r.reached, isTrue);
    expect(r.points, g.target);
    expect(host.events, contains('win'));
  });

  test('top zeminde durur: zıplama bitince kendiliğinden sekmez', () {
    final (g, _) = _game();
    expect(g.ballY, g.floorY);
    g.onTap(const Offset(200, 400));
    for (var i = 0; i < 120; i++) {
      g.tick(1 / 60); // 2 sn: zıplama ~0,7 sn sürer
    }
    expect(g.ballY, g.floorY);
    expect(g.vy, 0, reason: 'yerde duran top hareketsiz kalır');
  });

  test('zamanlama yasası: pencere, kapı zıplama yüksekliğine inince topun sütununda',
      () {
    for (final level in _levels) {
      final g = _live(level, _FakeHost());
      final alignH = g.jumpApex * 0.55;
      expect(g.gates.length, g.target);
      for (final gate in g.gates) {
        expect(gate.decoyHue, isNot(gate.winHue), reason: 'aldatıcı başka renktir');
        // kapı `alignH` yüksekliğine indiği AN: pencere topun sütununda
        final t = (g.floorY - gate.y - alignH) / g.climbSpeed;
        final (x0, x1) = gate.windowRange(t);
        expect((x0 + x1) / 2, closeTo(kW / 2, 0.5),
            reason: 'bölüm $level: pencere zıplama anında ortalanır');
        // kapı zemine indiğinde (top yerde bekledi): pencere çoktan geçmiş
        final (f0, f1) = gate.windowRange((g.floorY - gate.y) / g.climbSpeed);
        final covers = kW / 2 + g.ballR * 0.7 > f0 && kW / 2 - g.ballR * 0.7 < f1;
        expect(covers, isFalse,
            reason: 'bölüm $level: yerde bekleyen top pencereyi yakalayamaz');
      }
    }
  });

  test("dokunmayan top vurulur: salınımlı kapıda 20 koşunun 20'si kayıp", () {
    for (final level in _levels) {
      for (var run = 0; run < 20; run++) {
        final g = _live(level, _FakeHost());
        var ticks = 0;
        while (!g.isOver && ticks < 60 * 60) {
          g.tick(1 / 60);
          ticks++;
        }
        expect(g.isOver, isTrue, reason: 'bölüm $level koşu $run: 60 sn içinde biter');
        expect(g.result().reached, isFalse,
            reason: 'bölüm $level koşu $run: dokunmadan kazanılmaz');
      }
    }
  });

  test('gerçek girdiyle zamanlamayla zıpla: kalkan harcamadan kazanılır', () {
    for (final level in _levels) {
      final host = _FakeHost();
      final g = _live(level, host);
      final shields0 = g.shieldsLeft;
      var ticks = 0;
      while (!g.isOver && ticks < 60 * 150) {
        g.tick(1 / 60);
        _hop(g);
        ticks++;
      }
      expect(g.isOver, isTrue, reason: 'bölüm $level: oyun biter');
      expect(g.result().reached, isTrue, reason: 'bölüm $level: hedefe ulaşılır');
      expect(g.score, g.target);
      expect(g.shieldsLeft, shields0, reason: 'bölüm $level: hiçbir kapıya çarpmadan');
      expect(host.events, contains('win'));
    }
  });

  test('aldatıcı açıklık: başka renkli açıklık topun sütununa gelince vurur', () {
    final (g, _) = _game();
    final gate = g.gates.first;
    // aldatıcıyı topun sütununa getir (salınım kapalı: pencere yerinde durur)
    gate.baseX = gate.decoySide > 0
        ? kW / 2 - gate.winW - gate.decoyGap - gate.winW / 2
        : kW / 2 + gate.decoyGap + gate.winW / 2;
    final (d0, d1) = gate.decoyRange(g.time);
    expect((d0 + d1) / 2, closeTo(kW / 2, 0.5), reason: 'aldatıcı ortada');
    g.scroll = gate.y - 400;
    g.ballY = 410; // çizginin altında, bantta
    g.vy = -300;
    g.tick(1 / 60);
    expect(g.shieldsLeft, 0, reason: 'başka renk: kalkan yanar');
    expect(g.score, 0, reason: 'aldatıcıdan geçiş sayılmaz');
  });

  test('dağıtım: kindFor colorGate üretir, ardışık tekrar yok', () {
    var seen = false;
    for (var i = 5; i < 150; i++) {
      if (kindFor(i) == GameKind.colorGate) seen = true;
      expect(kindFor(i), isNot(kindFor(i - 1)), reason: 'i=$i ardışık tekrar');
    }
    expect(seen, isTrue, reason: 'colorGate döngüde yer almalı');
  });
}
