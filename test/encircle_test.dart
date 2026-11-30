/// PB-048 — ÇEVRELE motor testleri: çember mekaniği, kazanılabilirlik (bot),
/// pasif kazanılmazlık, rastgele direnç (sürükleme bilinçli rastgele bot),
/// kaçırma / kalkan / kayıp yolu.
library;

import 'package:flutter/material.dart' show Offset, Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/encircle_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_kit.dart';

EncircleGame _make(int i, {KitHost? host}) {
  final g = EncircleGame();
  g.resize(392, 844);
  g.start(levelDef(i), host: host ?? KitHost());
  return g;
}

void _drawLoop(EncircleGame g, List<Offset> pts) {
  g.onDragStart(pts.first);
  for (final p in pts.skip(1)) {
    g.onDragMove(p);
  }
  g.onDragEnd();
}

/// Yalnız kendi rengindeki noktaları içeren en büyük kare çember; yoksa null.
Rect? _pureSquare(EncircleGame g, {int minCount = 1}) {
  final f = g.field;
  Rect? best;
  var bestN = minCount - 1;
  for (final c in g.dots) {
    for (final r in const [32.0, 46.0, 62.0]) { // kenar payı dahil
      final rect = Rect.fromCenter(center: c.pos, width: r * 2, height: r * 2);
      if (!f.contains(rect.topLeft) || !f.contains(rect.bottomRight)) continue;
      var n = 0;
      var pure = true;
      for (final d in g.dots) {
        if (rect.contains(d.pos)) {
          if (d.hue == c.hue) {
            n++;
          } else {
            pure = false;
          }
        }
      }
      if (pure && n > bestN) {
        bestN = n;
        best = rect;
      }
    }
  }
  return best;
}

/// Becerili oyuncu: saf kümeyi bulup çevresine çember çizer.
void _encircleBot(MiniGame g0, int tick) {
  final g = g0 as EncircleGame;
  if (g.isOver || g.drawing || tick % 10 != 0) return;
  final r = _pureSquare(g);
  if (r == null) return;
  _drawLoop(g, [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft, r.topLeft]);
}

void main() {
  test('tür kimliği: encircle + DragGame', () {
    final g = EncircleGame();
    expect(g.kind, GameKind.encircle);
    expect(g, isA<DragGame>());
  });

  test('kurulum: 3 renkte noktalar alan içinde', () {
    final g = _make(firstLevelOf(GameKind.encircle));
    expect(g.dots.length, greaterThanOrEqualTo(20));
    expect(g.dots.map((d) => d.hue).toSet().length, 3);
    for (final d in g.dots) {
      expect(g.field.contains(d.pos), isTrue);
    }
    for (var i = 0; i < 180; i++) {
      g.tick(kDt);
    }
    for (final d in g.dots) {
      expect(g.field.contains(d.pos), isTrue, reason: 'kenarlardan seker');
    }
  });

  test('saf çember: içindeki aynı renk noktalar skor olur, yenileri doğar', () {
    final host = KitHost();
    var g = _make(firstLevelOf(GameKind.encircle), host: host);
    // kümeyi garantilemek için birkaç deneme: saf kare yoksa yeni kurulum
    Rect? sq;
    for (var tries = 0; tries < 40 && sq == null; tries++) {
      g = _make(firstLevelOf(GameKind.encircle), host: host);
      sq = _pureSquare(g, minCount: 2);
    }
    expect(sq, isNotNull, reason: 'saf küme bulunabilmeli');
    final r = sq!;
    final n = g.dots.where((d) => r.contains(d.pos)).length;
    final alive0 = g.dots.length;
    _drawLoop(g, [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft, r.topLeft]);
    expect(g.score, n);
    expect(g.combo, 1);
    for (var i = 0; i < 10; i++) {
      g.tick(kDt);
    }
    expect(g.dots.length, alive0, reason: 'yakalananlar yenilendi');
    expect(host.sounds, contains('coin'));
  });

  test('karışık çember: kombo kırılır, kaçırma sayılır; kapanmamış çizim cezasız', () {
    final host = KitHost();
    final g = _make(firstLevelOf(GameKind.encircle), host: host);
    final f = g.field;
    final n0 = g.dots.length;
    // açık çizim (kapanmaz): hiçbir şey olmaz
    g.onDragStart(f.topLeft + const Offset(10, 10));
    g.onDragMove(f.center);
    g.onDragMove(f.center + const Offset(40, 0));
    g.onDragEnd();
    expect(g.score, 0);
    expect(g.misses, 0);
    expect(g.dots.length, n0);
    // tüm alanı çevrele: 3 renk de içinde → karışık
    _drawLoop(g, [f.topLeft, f.topRight, f.bottomRight, f.bottomLeft, f.topLeft]);
    expect(g.score, 0);
    expect(g.misses, 1);
    expect(g.isOver, isFalse);
    expect(host.sounds, contains('lose'));
  });

  test('3 kaçırmada kalkan affeder; kalkansız kayıp', () {
    final host = KitHost();
    final g = _make(firstLevelOf(GameKind.encircle), host: host);
    final f = g.field;
    void mixed() => _drawLoop(g, [f.topLeft, f.topRight, f.bottomRight, f.bottomLeft, f.topLeft]);
    mixed();
    mixed();
    mixed();
    expect(g.shieldsLeft, 0, reason: 'kalkan üçüncü kaçırmayı affetti');
    expect(g.isOver, isFalse);
    expect(host.sounds, contains('shield'));
    mixed();
    expect(g.isOver, isTrue);
    expect(g.result().reached, isFalse);
    expect(host.events, contains('lose'));
  });

  test('G3 kazanılabilirlik: bot ilk bölümde hedefe ulaşır', () {
    final r = botRun(_make(firstLevelOf(GameKind.encircle)), _encircleBot);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G3 kazanılabilirlik: bot son bölümde de kazanır', () {
    final r = botRun(_make(lastLevelOf(GameKind.encircle)), _encircleBot, seconds: 150);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G1 pasif kazanılmazlık (20 koşu)', () {
    final t = measure((s) => passiveRun(_make(firstLevelOf(GameKind.encircle))));
    expect(t.won, 0, reason: '$t');
  });

  test('G2 rastgele direnç (rastgele çemberler): ilk ve son bölümde ≤ 2/20', () {
    for (final i in [firstLevelOf(GameKind.encircle), lastLevelOf(GameKind.encircle)]) {
      final t = measure((s) => randomRun(_make(i), s));
      expect(t.won, lessThanOrEqualTo(2), reason: 'bölüm $i: $t');
    }
  });
}
