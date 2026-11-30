/// PB-048 — DÖNDÜR-GEÇ motor testleri: kazanılabilirlik (bot), pasif
/// kazanılmazlık, rastgele direnç, can/kalkan/kayıp yolu.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/rot_fit_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_kit.dart';

RotFitGame _make(int i, {KitHost? host}) {
  final g = RotFitGame();
  g.resize(392, 844);
  g.start(levelDef(i), host: host ?? KitHost());
  return g;
}

/// Becerili oyuncu: biçim deliğin yöneliminde değilken sağa dokunur.
void _fitBot(MiniGame g0, int tick) {
  final g = g0 as RotFitGame;
  if (tick % 3 != 0 || !g.acceptsInput) return;
  if (g.rot != g.holeRot) g.onTap(g.rightTap);
}

void main() {
  test('tür kimliği: rotFit', () {
    expect(RotFitGame().kind, GameKind.rotFit);
  });

  test('kurulum: delik biçimden farklı yönelimde, girdi açık', () {
    final g = _make(firstLevelOf(GameKind.rotFit));
    expect(g.holeRot, inInclusiveRange(1, 3), reason: 'delik hiçbir zaman 0 (en az 1 dokunuş şart)');
    expect(g.minTaps, inInclusiveRange(1, 2));
    for (var i = 0; i < 10; i++) {
      g.tick(kDt);
    }
    expect(g.acceptsInput, isTrue);
  });

  test('dokunuş biçimi döndürür: sağ +1, sol −1', () {
    final g = _make(firstLevelOf(GameKind.rotFit));
    for (var i = 0; i < 10; i++) {
      g.tick(kDt);
    }
    final r0 = g.rot;
    g.onTap(g.rightTap);
    expect(g.rot, (r0 + 1) % 4);
    g.onTap(g.leftTap);
    expect(g.rot, r0);
  });

  test('G3 kazanılabilirlik: bot ilk bölümde hedefe ulaşır', () {
    final r = botRun(_make(firstLevelOf(GameKind.rotFit)), _fitBot);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G3 kazanılabilirlik: bot son bölümde de kazanır', () {
    final r = botRun(_make(lastLevelOf(GameKind.rotFit)), _fitBot, seconds: 150);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G1 pasif kazanılmazlık (20 koşu)', () {
    final t = measure((s) => passiveRun(_make(firstLevelOf(GameKind.rotFit))));
    expect(t.won, 0, reason: '$t');
  });

  test('G2 rastgele direnç: ilk ve son bölümde ≤ 2/20', () {
    for (final i in [firstLevelOf(GameKind.rotFit), lastLevelOf(GameKind.rotFit)]) {
      final t = measure((s) => randomRun(_make(i), s));
      expect(t.won, lessThanOrEqualTo(2), reason: 'bölüm $i: $t');
    }
  });

  test('yanlış yönelim: çarpma kalkanı tüketir; kalkansız canlar bitince kayıp', () {
    final host = KitHost();
    final g = _make(firstLevelOf(GameKind.rotFit), host: host);
    // hiç dokunma: biçim deliğe uymaz → çarpma
    var guard = 0;
    while (g.shieldsLeft > 0 && guard++ < 60 * 40) {
      g.tick(kDt);
    }
    expect(g.shieldsLeft, 0, reason: 'ilk çarpma kalkanı tüketti');
    expect(g.score, 0, reason: 'dokunmadan geçiş yapılamaz');
    expect(g.isOver, isFalse);
    // kalkansız: son can
    g.setShieldsForTest(0);
    g.setLivesForTest(1);
    guard = 0;
    while (!g.isOver && guard++ < 60 * 60) {
      g.tick(kDt);
    }
    expect(g.isOver, isTrue);
    expect(g.result().reached, isFalse);
    expect(host.events, contains('lose'));
  });
}
