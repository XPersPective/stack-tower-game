/// Antoloji türleri için ortak test araçları (PB-048 kalite kapıları).
///
/// G1 pasif kazanılmazlık, G2 rastgele direnç ve G3 kazanılabilirlik
/// ölçümlerini her türün testinde aynı kalıpla çalıştırır. Rastgele bot
/// HoldGame (bas-tut) ve DragGame (sürükleme) türlerinde de o türün girdi
/// biçimini kullanır — kapı her girdi türü için aynı derecede sıkıdır.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

const double kDt = 1 / 60;
const int kMaxTicks = 60 * 60; // 60 sn

/// Sesleri ve olayları kaydeden konak sahtesi.
class KitHost implements MiniGameHost, HapticPatternHost {
  final List<String> sounds = [];
  final List<String> events = [];
  int haptics = 0;
  @override
  void playSound(String name, {int combo = 1}) => sounds.add(name);
  @override
  void haptic(int ms) => haptics++;
  @override
  void hapticPattern(List<int> onsetsMs) => haptics++;
  @override
  void onEvent(String name, {Map<String, dynamic>? data}) => events.add(name);
}

/// Türün ilk bölümü (kindFor(i) == kind).
int firstLevelOf(GameKind kind) {
  for (var i = 0; i < kLevelCount; i++) {
    if (kindFor(i) == kind) return i;
  }
  fail('$kind türünü içeren bölüm yok');
}

/// Türün son bölümü.
int lastLevelOf(GameKind kind) {
  for (var i = kLevelCount - 1; i >= 0; i--) {
    if (kindFor(i) == kind) return i;
  }
  fail('$kind türünü içeren bölüm yok');
}

/// Tek koşunun sonucu.
class RunResult {
  final bool over, won;
  final int ticks, score;
  const RunResult(this.over, this.won, this.ticks, this.score);
  double get seconds => ticks * kDt;
}

RunResult _finish(MiniGame g, int ticks) =>
    RunResult(g.isOver, g.isOver && g.result().reached, ticks, g.score);

/// G1 — [seconds] boyunca dokunmadan.
RunResult passiveRun(MiniGame g, {int seconds = 60}) {
  final max = 60 * seconds;
  var t = 0;
  while (!g.isOver && t < max) {
    g.tick(kDt);
    t++;
  }
  return _finish(g, t);
}

/// G2 — her 20 karede bir rastgele girdi (tohumlu). [step] ile kare başına
/// ekstra girdi verilebilir (ör. sürükleme adımları).
RunResult randomRun(MiniGame g, int seed,
    {int seconds = 60, void Function(MiniGame g, int tick, math.Random r)? extra}) {
  final r = math.Random(seed);
  final max = 60 * seconds;
  var t = 0;
  Offset? held;
  var dragLeft = 0;
  Offset? dragFrom;
  while (!g.isOver && t < max) {
    g.tick(kDt);
    extra?.call(g, t, r);
    if (g is HoldGame) {
      if (held != null && t % 20 == 7) {
        (g as HoldGame).onRelease(held);
        held = null;
      }
      if (t % 20 == 0) {
        held = Offset(r.nextDouble() * 400, r.nextDouble() * 850);
        (g as HoldGame).onHoldStart(held);
      }
    } else if (g is DragGame) {
      // rastgele küçük çember çiz (kapanma şansı olsun)
      if (dragLeft == 0 && t % 60 == 0) {
        dragFrom = Offset(40 + r.nextDouble() * 312, 120 + r.nextDouble() * 660);
        dragLeft = 24;
        (g as DragGame).onDragStart(dragFrom);
      } else if (dragLeft > 0) {
        dragLeft--;
        final a = dragLeft / 24 * 2 * math.pi;
        (g as DragGame).onDragMove(dragFrom! + Offset(math.cos(a), math.sin(a)) * (30 + r.nextDouble() * 50));
        if (dragLeft == 0) (g as DragGame).onDragEnd();
      }
    } else {
      if (t % 20 == 0) {
        g.onTap(Offset(r.nextDouble() * 392, r.nextDouble() * 844));
      }
    }
    t++;
  }
  return _finish(g, t);
}

/// G3 — [bot] her karede çağrılır; [seconds] içinde kazanılmalı.
RunResult botRun(MiniGame g, void Function(MiniGame g, int tick) bot,
    {int seconds = 90}) {
  final max = 60 * seconds;
  var t = 0;
  while (!g.isOver && t < max) {
    g.tick(kDt);
    bot(g, t);
    t++;
  }
  return _finish(g, t);
}

/// 20 koşunun özeti: kazanılan / kaybedilen / süre dolan.
class Tally {
  int won = 0, lost = 0, timeout = 0;
  final List<int> scores = [];
  void add(RunResult r) {
    if (r.won) {
      won++;
    } else if (r.over) {
      lost++;
    } else {
      timeout++;
    }
    scores.add(r.score);
  }

  @override
  String toString() => 'K/W/T=$won/$lost/$timeout skor=$scores';
}

/// Ortak ölçüm: [make] her koşuda YENİ oyun kurar.
Tally measure(RunResult Function(int seed) run) {
  final t = Tally();
  for (var seed = 0; seed < 20; seed++) {
    t.add(run(seed));
  }
  return t;
}

/// G1 + G2: pasif ve rastgele özetlerini kapı beklenenine uydurur.
void expectGates(Tally passive, Tally random, String kind) {
  expect(passive.won, 0,
      reason: '$kind G1: dokunmadan kazanılmamalı ($passive)');
  expect(random.won, lessThanOrEqualTo(2),
      reason: '$kind G2: rastgele kazanım ≤ 2/20 olmalı ($random)');
}

/// KAPI DENETİMİ (tek doğruluk noktası) — kalite kapılarının hepsi ve
/// negatif test (PB-050) bunun üzerinden geçer. Böylece "kapı gerçekten
/// kırmızıya dönüyor mu?" sorusu ölçülebilir.
void expectGateMax(int value, int limit, {required String label}) {
  expect(value, lessThanOrEqualTo(limit),
      reason: '$label: $value > $limit (kapı ihlali)');
}

/// G3 denetimi: becerili bot kazanmalı.
void expectGateMin(int value, int min, {required String label}) {
  expect(value, greaterThanOrEqualTo(min),
      reason: '$label: $value < $min (beceriyle kazanılamadı)');
}
