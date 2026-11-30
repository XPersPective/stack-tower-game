/// PB-048 — ZİNCİR motor testleri: kazanılabilirlik (bot), pasif kazanılmazlık,
/// rastgele direnç, kıvılcım/kalkan/kayıp yolu.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/chain_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_kit.dart';

ChainGame _make(int i) {
  final g = ChainGame();
  g.resize(392, 844);
  g.start(levelDef(i), host: KitHost());
  return g;
}

/// Becerili oyuncu: küreler kümelenip tordanınca (dolgu ≥ kChainLit) en çok
/// tordanmış komşuya sahip küreye vurur; küme yeterince yoğun değilsa BEKLER
/// (kıvılcımını boşa yakmaz). 45 sn sonra eşiği düşürür.
void _chainBot(MiniGame g0, int tick) {
  final g = g0 as ChainGame;
  if (tick % 4 != 0 || !g.canSpark) return;
  final lit = g.orbs.where((o) => o.alive && o.charge >= kChainLit).toList();
  ChainOrb? best;
  var bestN = 0;
  for (final o in lit) {
    var n = 0;
    for (final p in lit) {
      if ((p.pos - o.pos).distance < 56) n++;
    }
    if (n > bestN) {
      bestN = n;
      best = o;
    }
  }
  if (best != null && bestN >= (g.time < 45 ? 6 : 3)) g.onTap(best.pos);
}

/// Tordanmış küre olana dek akıt (en fazla 30 sn).
void _waitCharged(ChainGame g) {
  var guard = 0;
  while (!g.orbs.any((o) => o.alive && o.charge >= kChainLit) && guard++ < 60 * 30) {
    g.tick(kDt);
  }
}

void main() {
  test('tür kimliği: chain', () {
    expect(ChainGame().kind, GameKind.chain);
  });

  test('kurulum: küreler var, kıvılcım hazır, alan ekran içinde', () {
    final g = _make(firstLevelOf(GameKind.chain));
    expect(g.orbs.length, greaterThanOrEqualTo(12));
    expect(g.sparks, greaterThan(0));
    expect(g.field.left, greaterThanOrEqualTo(0));
    expect(g.field.right, lessThanOrEqualTo(392));
    for (var i = 0; i < 120; i++) {
      g.tick(kDt);
    }
    expect(g.canSpark, isTrue, reason: 'kıvılcım hazır');
  });

  test('G3 kazanılabilirlik: bot ilk bölümde hedefe ulaşır', () {
    final r = botRun(_make(firstLevelOf(GameKind.chain)), _chainBot);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
    expect(r.seconds, lessThan(60));
  });

  test('G3 kazanılabilirlik: bot son bölümde de kazanır', () {
    final r = botRun(_make(lastLevelOf(GameKind.chain)), _chainBot, seconds: 150);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G1 pasif kazanılmazlık (20 koşu)', () {
    final t = measure((s) => passiveRun(_make(firstLevelOf(GameKind.chain))));
    expect(t.won, 0, reason: '$t');
  });

  test('G2 rastgele direnç: ilk ve son bölümde ≤ 2/20', () {
    for (final i in [firstLevelOf(GameKind.chain), lastLevelOf(GameKind.chain)]) {
      final t = measure((s) => randomRun(_make(i), s));
      expect(t.won, lessThanOrEqualTo(2), reason: 'bölüm $i: $t');
    }
  });

  test('kıvılcım: erken vuruş boş (küreler tordanmamış); tordanınca zincir skor üretir', () {
    final g = _make(firstLevelOf(GameKind.chain));
    final s0 = g.sparks;
    g.onTap(g.orbs.first.pos);
    expect(g.sparks, s0 - 1);
    expect(g.chainActive, isTrue);
    var guard = 0;
    while (g.chainActive && guard++ < 60 * 20) {
      g.tick(kDt);
    }
    expect(g.score, 0, reason: 'tordanmamış küre patlamaz (bekleme becerisi)');
    // küme toplanınca: en çok tordanmış komşulu küreye vur
    _waitCharged(g);
    final lit = g.orbs.where((o) => o.alive && o.charge >= kChainLit).toList();
    expect(lit, isNotEmpty, reason: '30 sn içinde küreler tordanır');
    ChainOrb? best;
    var bestN = -1;
    for (final o in lit) {
      var n = 0;
      for (final p in lit) {
        if ((p.pos - o.pos).distance < 56) n++;
      }
      if (n > bestN) {
        bestN = n;
        best = o;
      }
    }
    g.onTap(best!.pos);
    guard = 0;
    while (g.chainActive && guard++ < 60 * 20) {
      g.tick(kDt);
    }
    expect(g.chainActive, isFalse);
    expect(g.score, greaterThan(0), reason: 'tordanmış küme patlar');
  });

  test('kıvılcım bitti + kalkan var → kıvılcım yenilenir; kalkansız → kayıp', () {
    final host = KitHost();
    final g = ChainGame();
    g.resize(392, 844);
    g.start(levelDef(firstLevelOf(GameKind.chain)), host: host);
    for (var i = 0; i < 120; i++) {
      g.tick(kDt);
    }
    // alanın köşesinde küresiz bir nokta: boş kıvılcım
    final f = g.field;
    Offset quiet() {
      Offset best = Offset(f.left + 6, f.top + 6);
      var bestD = -1.0;
      for (var x = 0; x < 8; x++) {
        for (var y = 0; y < 8; y++) {
          final p = Offset(f.left + 6 + x * (f.width - 12) / 7, f.top + 6 + y * (f.height - 12) / 7);
          var d = 1e9;
          for (final o in g.orbs) {
            if (o.alive) d = math.min(d, (o.pos - p).distance);
          }
          if (d > bestD) {
            bestD = d;
            best = p;
          }
        }
      }
      return best;
    }
    void drain() {
      var guard = 0;
      while ((g.chainActive || g.sparks == 0 && !g.isOver && guard < 5) && guard++ < 60 * 20) {
        g.tick(kDt);
      }
      for (var i = 0; i < 30; i++) {
        g.tick(kDt);
      }
    }
    g.setSparksForTest(1);
    g.onTap(quiet());
    drain();
    expect(g.shieldsLeft, 0, reason: 'kalkan kıvılcımı yeniledi');
    expect(g.isOver, isFalse);
    expect(g.sparks, greaterThan(0));
    expect(host.sounds, contains('shield'));
    g.setShieldsForTest(0);
    g.setSparksForTest(1);
    g.onTap(quiet());
    drain();
    expect(g.isOver, isTrue);
    expect(g.result().reached, isFalse);
    expect(host.events, contains('lose'));
  });
}
