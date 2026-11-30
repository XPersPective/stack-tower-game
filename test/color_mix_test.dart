/// PB-048 — RENK LABI motor testleri: hedef elde edilebilirliği, kazanılabilirlik
/// (bot), pasif kazanılmazlık, rastgele direnç, kontrol/kalkan/kayıp yolu.
library;

import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/color_mix_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_kit.dart';

Color _mix(List<int> idx) {
  var r = 0.0, g = 0.0, b = 0.0;
  for (final i in idx) {
    r += kMixSources[i].r;
    g += kMixSources[i].g;
    b += kMixSources[i].b;
  }
  return Color.from(alpha: 1, red: r / idx.length, green: g / idx.length, blue: b / idx.length);
}

ColorMixGame _make(int i, {KitHost? host}) {
  final g = ColorMixGame();
  g.resize(392, 844);
  g.start(levelDef(i), host: host ?? KitHost());
  return g;
}

/// Hedefin en iyi 2–3 damlalı çözümüne uzaklığı.
double _bestDistance(Color goal) {
  var best = 1e9;
  for (var a = 0; a < 4; a++) {
    for (var b = 0; b < 4; b++) {
      best = _min(best, colorDistance(_mix([a, b]), goal));
      for (var c = 0; c < 4; c++) {
        best = _min(best, colorDistance(_mix([a, b, c]), goal));
      }
    }
  }
  return best;
}

double _min(double a, double b) => a < b ? a : b;

/// Becerili oyuncu: şişedeki damlalara en iyi tamamlayıcı diziyi (0–3 damla)
/// kaba kuvvetle bulur, uygular, sonra kontrole basar.
void _mixBot(MiniGame g0, int tick) {
  final g = g0 as ColorMixGame;
  if (tick % 4 != 0 || g.isOver) return;
  final base = List<int>.of(g.drops);
  List<int>? best;
  var bestD = 1e9;
  for (var len = 0; len <= 3 && len <= g.dropsLeft; len++) {
    for (var mask = 0; mask < _pow4(len); mask++) {
      var m = mask;
      final seq = <int>[];
      for (var k = 0; k < len; k++) {
        seq.add(m & 3);
        m >>= 2;
      }
      final d = colorDistance(_mix(base + seq), g.goal);
      if (d < bestD) {
        bestD = d;
        best = seq;
      }
    }
  }
  if (best == null) return;
  if (best.isNotEmpty) {
    g.onTap(g.sourceCenter(best.first));
  } else if (bestD <= g.tol) {
    g.onTap(g.flaskCenter);
  }
}

int _pow4(int n) => [1, 4, 16, 64][n];

void main() {
  test('tür kimliği: colorMix', () {
    expect(ColorMixGame().kind, GameKind.colorMix);
  });

  test('hedefler her zaman 2–3 damlayla birebir elde edilir', () {
    for (var run = 0; run < 30; run++) {
      final g = _make(firstLevelOf(GameKind.colorMix));
      expect(_bestDistance(g.goal), lessThan(1e-6), reason: 'koşu $run');
      expect(g.tol, inInclusiveRange(0.06, 0.12));
      expect(g.dropsMax, greaterThanOrEqualTo(8));
    }
  });

  test('damla ekleme: şişedeki renk damlaların ortalaması', () {
    final g = _make(firstLevelOf(GameKind.colorMix));
    g.onTap(g.sourceCenter(0));
    g.onTap(g.sourceCenter(2));
    expect(g.drops, [0, 2]);
    expect(colorDistance(g.current!, _mix([0, 2])), lessThan(1e-6));
    expect(g.dropsLeft, g.dropsMax - 2);
  });

  test('G3 kazanılabilirlik: bot ilk bölümde hedefe ulaşır', () {
    final r = botRun(_make(firstLevelOf(GameKind.colorMix)), _mixBot);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G3 kazanılabilirlik: bot son bölümde de kazanır', () {
    final r = botRun(_make(lastLevelOf(GameKind.colorMix)), _mixBot, seconds: 150);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G1 pasif kazanılmazlık (20 koşu)', () {
    final t = measure((s) => passiveRun(_make(firstLevelOf(GameKind.colorMix))));
    expect(t.won, 0, reason: '$t');
  });

  test('G2 rastgele direnç: ilk ve son bölümde ≤ 2/20', () {
    for (final i in [firstLevelOf(GameKind.colorMix), lastLevelOf(GameKind.colorMix)]) {
      final t = measure((s) => randomRun(_make(i), s));
      expect(t.won, lessThanOrEqualTo(2), reason: 'bölüm $i: $t');
    }
  });

  test('yanlış kontrol: kombo kırılır; damla bitince kalkan şişeyi genişletir, kalkansız kayıp', () {
    final host = KitHost();
    final g = _make(firstLevelOf(GameKind.colorMix), host: host);
    // hedeften en uzak kaynakla doldur
    var far = 0;
    for (var i = 1; i < 4; i++) {
      if (colorDistance(kMixSources[i], g.goal) > colorDistance(kMixSources[far], g.goal)) {
        far = i;
      }
    }
    g.fillForTest([far, far]);
    expect(colorDistance(g.current!, g.goal), greaterThan(g.tol));
    g.onTap(g.flaskCenter);
    expect(g.combo, 0);
    expect(g.isOver, isFalse, reason: 'damla kaldı: kayıp yok');
    expect(host.sounds, contains('pop'));
    // kapasiteye kadar aynı yanlış damla → otomatik kontrol → kalkan
    g.fillForTest(List.filled(g.dropsMax, far));
    g.onTap(g.flaskCenter); // damla kalmadı + ıskaladı
    expect(g.shieldsLeft, 0, reason: 'kalkan şişeyi genişletti');
    expect(g.isOver, isFalse);
    expect(g.dropsLeft, greaterThan(0));
    expect(host.sounds, contains('shield'));
    // kalkansız: tekrar yanlış doldur → kayıp
    g.setShieldsForTest(0);
    g.fillForTest(List.filled(g.dropsMax, far));
    g.onTap(g.flaskCenter);
    expect(g.isOver, isTrue);
    expect(g.result().reached, isFalse);
    expect(host.events, contains('lose'));
  });
}
