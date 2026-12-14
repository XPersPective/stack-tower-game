/// PB-043 / PB-052 — ZAMAN KIRICI motor testleri: dondurma, enerji, kristal
/// duvar (tek gedik), gerçek girdiyle atlatma, çarpışma/kalkan, duvar başına
/// skor, kazanma.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/time_freeze_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

class _FakeHost implements MiniGameHost {
  final List<String> sounds = [];
  final List<String> events = [];
  @override
  void playSound(String name, {int combo = 1}) => sounds.add(name);
  @override
  void haptic(int ms) {}
  @override
  void onEvent(String name, {Map<String, dynamic>? data}) => events.add(name);
}

const double kW = 400, kH = 800;

const double _rise = 120; // dünya akış hızı (px/s)

typedef FreezeBundle = (TimeFreezeGame, _FakeHost);

FreezeBundle makeGame() {
  final host = _FakeHost();
  final g = TimeFreezeGame();
  g.resize(kW, kH);
  g.start(levelDef(0), host: host);
  return (g, host);
}

/// Beceri botunun aynısı (gerçek girdi): geçilmemiş en yakın duvarın gediğine
/// bas-tut ile süzül, gedikte bırak.
void _dodge(TimeFreezeGame g) {
  Shard? wall;
  final limit = g.shipY + 20 * g.scale;
  for (final s in g.shards) {
    if (s.wave < 0 || s.y > limit) continue;
    if (wall == null || s.y > wall.y) wall = s;
  }
  if (wall == null) {
    if (g.holding) g.onRelease(Offset(g.shipX, g.shipY));
    return;
  }
  final want = wall.gapX!;
  if ((want - g.shipX).abs() > 2) {
    final at = Offset(want, g.shipY);
    if (!g.holding) {
      g.onHoldStart(at);
    } else {
      g.onHoldMove(at);
    }
  } else if (g.holding) {
    g.onRelease(Offset(g.shipX, g.shipY));
  }
}

void main() {
  test('tür kimliği: timeFreeze + HoldGame', () {
    final g = TimeFreezeGame();
    expect(g.kind, GameKind.timeFreeze);
    expect(g, isA<HoldGame>());
  });

  test('basılı tut = zaman donar: mermiler sürünür, mesafe yavaşlar', () {
    final (g, host) = makeGame();
    g.onHoldStart(const Offset(200, 400));
    // mermi koy: sağa hızlı
    g.shards.clear();
    g.shards.add(Shard(50, g.shipY, 300, 8, 200));
    final scroll0 = g.scroll;
    final x0 = g.shards.first.x;
    for (var i = 0; i < 60; i++) {
      g.tick(1 / 60);
    }
    expect(g.shards.first.x - x0, lessThan(30),
        reason: 'donmada mermi %4 hızda sürünür');
    expect(g.scroll - scroll0, greaterThan(0), reason: 'gemi yine de süzülür');
    expect(g.freezeEnergy, lessThan(1), reason: 'enerji tüketildi');
    expect(host.sounds, contains('mystery'));
  });

  test('bırak = zaman akar: mermiler tam hız', () {
    final (g, _) = makeGame();
    g.onRelease(const Offset(200, 400));
    g.shards.clear();
    g.shards.add(Shard(50, g.shipY, 300, 8, 200));
    final x0 = g.shards.first.x;
    for (var i = 0; i < 30; i++) {
      g.tick(1 / 60);
    }
    expect(g.shards.first.x - x0, greaterThan(120), reason: 'tam hız akar');
  });

  test('gemi hedefe süzülür (hold noktası)', () {
    final (g, _) = makeGame();
    g.onHoldStart(const Offset(60, 400));
    for (var i = 0; i < 90; i++) {
      g.tick(1 / 60);
    }
    expect((g.shipX - 60).abs(), lessThan(24), reason: 'hedefe varır');
  });

  test('enerji biterse donma biter (holding false)', () {
    final (g, _) = makeGame();
    g.onHoldStart(const Offset(200, 400));
    var minEnergy = 1.0;
    var holdingAtMin = true;
    for (var i = 0; i < 60 * 3; i++) {
      g.tick(1 / 60); // 3 sn — enerji 2.5 sn'de biter
      if (g.freezeEnergy < minEnergy) {
        minEnergy = g.freezeEnergy;
        holdingAtMin = g.holding;
      }
    }
    expect(minEnergy, lessThan(0.05), reason: 'enerji tükenir');
    expect(holdingAtMin, isFalse, reason: 'enerji boşalınca donma biter');
    expect(g.freezeEnergy, greaterThan(minEnergy),
        reason: 'bırakınca şarj olur');
  });

  test('donmuş zamanda dokunulmazlık akmaz; zaman akınca akar', () {
    final (g, _) = makeGame();
    g.invuln = 1.2;
    g.onHoldStart(Offset(g.shipX, g.shipY));
    for (var i = 0; i < 30; i++) {
      g.tick(1 / 60); // 0.5 sn donmuş
    }
    expect(g.invuln, greaterThan(1.15), reason: 'donan koruma boşa akmaz');
    g.onRelease(Offset(g.shipX, g.shipY));
    for (var i = 0; i < 30; i++) {
      g.tick(1 / 60); // 0.5 sn akar
    }
    expect(g.invuln, lessThan(0.75), reason: 'zaman akınca koruma tükenir');
  });

  test('kristal duvar: tek sıra, tam genişlik, tek gedik', () {
    final (g, _) = makeGame();
    g.tick(1 / 60); // ilk duvar doğar
    final wall = g.shards.where((s) => s.wave == 0).toList();
    expect(wall.length, greaterThan(10), reason: 'duvar en az 10 kıymık');
    expect(wall.map((s) => s.y).toSet().length, 1, reason: 'tek hizada doğar');
    expect(wall.where((s) => s.lead).length, 1, reason: 'tek uç kıymık sayar');
    expect(wall.map((s) => s.gapX).toSet().length, 1, reason: 'tek gedik');
    // gemi hizasındaki varış x'leri: düzenli sütunlar + tek büyük boşluk
    final ax = wall
        .map((s) => s.x + s.vx * (g.shipY - s.y) / _rise)
        .toList()
      ..sort();
    expect(ax.first, lessThan(0), reason: 'sol uç ekran dışına taşar');
    expect(ax.last, greaterThan(g.w), reason: 'sağ uç ekran dışına taşar');
    final gaps = [for (var i = 1; i < ax.length; i++) ax[i] - ax[i - 1]]
      ..sort();
    expect(gaps.last, greaterThan(gaps[gaps.length - 2] * 2),
        reason: 'yalnız bir gedik vardır');
    expect(gaps.first, greaterThan(0), reason: 'sütunlar üst üste binmez');
    // gedik girişi (kenar sütun merkezleri arası) gemiye yeter
    expect(gaps.last, greaterThan(90), reason: 'gedik en az 90 px');
  });

  test('gerçek girdiyle her duvar gediğinden atlatılır; yeni duvarın gediği '
      'gemiden uzakta doğar', () {
    final (g, _) = makeGame();
    var checked = 0;
    var ticks = 0;
    while (!g.isOver && ticks < 60 * 60) {
      g.tick(1 / 60);
      ticks++;
      // yeni duvar doğdu mu? — gediği geminin ŞU ANKİ yerinden uzakta olmalı
      final fresh = g.shards.where((s) => s.wave == checked);
      if (fresh.isNotEmpty) {
        final gapX = fresh.first.gapX!;
        expect((gapX - g.shipX).abs(), greaterThan(60 * g.scale),
            reason: 'duvar $checked: gedik geminin üstünde açıldı');
        expect(gapX, greaterThan(40), reason: 'gedik ekranda kalır (sol)');
        expect(gapX, lessThan(g.w - 40), reason: 'gedik ekranda kalır (sağ)');
        checked++;
      }
      _dodge(g);
    }
    expect(g.isOver, isTrue, reason: 'oyun biter');
    expect(g.result().reached, isTrue, reason: 'hedefe ulaşılır');
    expect(g.score, g.target);
    expect(checked, greaterThanOrEqualTo(g.target),
        reason: 'hedef = atlatılan duvar sayısı');
    expect(g.shieldsLeft, 1, reason: 'temiz oyun: hiç duvar değmez');
  });

  test('skor duvar başına: gemi hizasını geçen her duvar 1 puan; hedefe '
      'ulaşınca kazanılır', () {
    final (g, host) = makeGame();
    g.spawnT = 1e9; // gerçek duvar doğmasın: yalnız sayılan serbest duvar
    var guard = 0;
    while (!g.isOver && guard < 60 * 20) {
      if (g.shards.every((s) => s.passed)) {
        g.shards.clear();
        // gemiden uzakta, hizada olmayan tek kıymıklık duvar (uç kıymık)
        g.shards.add(Shard(g.shipX + 150, g.shipY - 40, 0, 8, 200,
            wave: 1000 + guard, lead: true));
      }
      g.tick(1 / 60);
      guard++;
    }
    expect(g.isOver, isTrue);
    expect(g.result().reached, isTrue);
    expect(g.score, g.target);
    expect(host.events, contains('win'));
  });

  test('gemiye değen duvar atlatılmış sayılmaz', () {
    final (g, _) = makeGame();
    g.spawnT = 1e9;
    g.invuln = 0;
    g.shards.add(Shard(g.shipX, g.shipY - 2, 0, 8, 200, wave: 5, lead: true));
    for (var i = 0; i < 30; i++) {
      g.tick(1 / 60);
    }
    expect(g.shieldsLeft, 0, reason: 'kalkan yandı');
    expect(g.score, 0, reason: 'değen duvar puan vermez');
    expect(g.isOver, isFalse);
  });

  test('pasif oyun kazanılamaz: dokunmadan gemi vurulur (20 koşu)', () {
    for (var run = 0; run < 20; run++) {
      final (g, _) = makeGame();
      var ticks = 0;
      while (!g.isOver && ticks < 60 * 60) {
        g.tick(1 / 60);
        ticks++;
      }
      expect(g.isOver, isTrue, reason: 'koşu $run: 60 sn içinde biter');
      expect(g.result().reached, isFalse,
          reason: 'koşu $run: dokunmadan hedefe ulaşılmaz (skor=${g.score})');
    }
  });

  test('mermi çarpması: kalkan → dokunulmazlık; kalkansız → kayıp', () {
    final (g, host) = makeGame();
    g.invuln = 0; // açılış dokunulmazlığını kapat
    // mermiyi geminin üstüne koy
    g.shards.add(Shard(g.shipX, g.shipY, 0, 8, 200));
    g.tick(1 / 60);
    expect(g.shieldsLeft, 0);
    expect(g.isOver, isFalse);
    expect(g.invuln, greaterThan(0), reason: 'dokunulmazlık penceresi');
    // dokunulmazlıkta çarpma ölümcül değil
    g.shards.add(Shard(g.shipX, g.shipY, 0, 8, 200));
    g.tick(1 / 60);
    expect(g.isOver, isFalse);
    // dokunulmazlık bitsin, tekrar çarpma → kayıp
    g.setShieldsForTest(0);
    g.invuln = 0;
    g.shards.add(Shard(g.shipX, g.shipY, 0, 8, 200));
    g.tick(1 / 60);
    expect(g.isOver, isTrue);
    expect(host.events, contains('lose'));
  });
}
