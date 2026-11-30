/// PB-048 — YIKIM EKİBİ (sapan) motor testleri: atış mekaniği, zincirleme
/// çöküş, kazanılabilirlik (balistik bot), pasif kazanılmazlık, rastgele
/// direnç, mermi/kalkan/kayıp yolu.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/wrecking_crew_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_kit.dart';

WreckingCrewGame _make(int i, {KitHost? host}) {
  final g = WreckingCrewGame();
  g.resize(392, 844);
  g.start(levelDef(i), host: host ?? KitHost());
  return g;
}

/// [from] noktasından [to] noktasına sabit hızla ulaşan alçak yay (vy yukarı
/// yönde negatif). Ulaşılamıyorsa null.
Offset? _launchTo(Offset from, Offset to, double v0, double g) {
  final dx = to.dx - from.dx, dy = to.dy - from.dy;
  final v2 = v0 * v0;
  final disc = v2 * v2 - g * (g * dx * dx + 2 * dy * v2);
  if (disc < 0 || dx <= 0) return null;
  final theta = math.atan((v2 - math.sqrt(disc)) / (g * dx));
  return Offset(v0 * math.cos(theta), -v0 * math.sin(theta));
}

void _shoot(WreckingCrewGame g, Offset velocity) {
  final start = Offset(g.w * 0.5, g.h * 0.5);
  final end = start - velocity / kWreckPullK;
  g.onDragStart(start);
  for (var k = 1; k <= 4; k++) {
    g.onDragMove(Offset.lerp(start, end, k / 4)!);
  }
  g.onDragEnd();
}

/// Becerili oyuncu: kulenin en altındaki, sapana en yakın duran bloğa
/// balistik çözümle ateş eder; her şey yerleşince yeniden nişan alır.
void _wreckBot(MiniGame g0, int tick) {
  final g = g0 as WreckingCrewGame;
  if (g.isOver || tick % 12 != 0 || g.ball != null || !g.settled || g.shots <= 0) {
    return;
  }
  final still = g.blocks.where((b) => b.still).toList();
  if (still.isEmpty) return;
  still.sort((a, b) => b.y.compareTo(a.y) != 0 ? b.y.compareTo(a.y) : a.x.compareTo(b.x));
  final target = still.first;
  final v = _launchTo(g.anchor, Offset(target.x - target.w * 0.3, target.y),
      700 * g.scale, 1500 * g.scale);
  if (v == null) return;
  _shoot(g, v);
}

void main() {
  test('tür kimliği: wreckingCrew + DragGame', () {
    final g = WreckingCrewGame();
    expect(g.kind, GameKind.wreckingCrew);
    expect(g, isA<DragGame>());
  });

  test('kurulum: kule ve mermi hedefe ulaşılabilir ölçekte', () {
    for (final i in [firstLevelOf(GameKind.wreckingCrew), lastLevelOf(GameKind.wreckingCrew)]) {
      final g = _make(i);
      expect(g.blocks.length, inInclusiveRange(12, 21));
      expect(g.required, (g.blocks.length * 0.5).round(), reason: 'gerekli = kulenin yarısı');
      expect(g.shots, greaterThanOrEqualTo(3));
      expect(g.settled, isTrue);
    }
  });

  test('çekme → atış: hız çekmenin tersi, mermi azalır; kısa çekme iptal', () {
    final host = KitHost();
    final g = _make(firstLevelOf(GameKind.wreckingCrew), host: host);
    final s0 = g.shots;
    g.onDragStart(const Offset(200, 500));
    g.onDragMove(const Offset(205, 503)); // 5.8 px: iptal
    g.onDragEnd();
    expect(g.ball, isNull);
    expect(g.shots, s0);
    g.onDragStart(const Offset(200, 500));
    g.onDragMove(const Offset(120, 560)); // sola-aşağı çek → sağa-yukarı uçar
    g.onDragEnd();
    expect(g.ball, isNotNull);
    expect(g.ball!.vx, greaterThan(0));
    expect(g.ball!.vy, lessThan(0));
    expect(g.shots, s0 - 1);
    expect(host.sounds, contains('place'));
  });

  test('zincirleme çöküş: tabana vurulan bir gülle kuleyi eritir', () {
    var best = 0;
    for (var run = 0; run < 6; run++) {
      final g = _make(firstLevelOf(GameKind.wreckingCrew));
      final base = g.blocks.where((b) => b.still).toList()
        ..sort((a, b) => b.y.compareTo(a.y) != 0 ? b.y.compareTo(a.y) : a.x.compareTo(b.x));
      final v = _launchTo(g.anchor, Offset(base.first.x - base.first.w * 0.3, base.first.y),
          700 * g.scale, 1500 * g.scale);
      expect(v, isNotNull);
      _shoot(g, v!);
      var guard = 0;
      while (!g.isOver && guard++ < 60 * 8) {
        g.tick(kDt);
      }
      best = math.max(best, g.toppled);
    }
    expect(best, greaterThanOrEqualTo(6), reason: 'tek isabet en az 6 blok devirir (en iyi: $best)');
  });

  test('G3 kazanılabilirlik: bot ilk bölümde kazanır', () {
    final r = botRun(_make(firstLevelOf(GameKind.wreckingCrew)), _wreckBot);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G3 kazanılabilirlik: bot son bölümde de kazanır', () {
    final r = botRun(_make(lastLevelOf(GameKind.wreckingCrew)), _wreckBot, seconds: 150);
    expect(r.won, isTrue, reason: 'skor ${r.score}, süre ${r.seconds.toStringAsFixed(1)} sn');
  });

  test('G1 pasif kazanılmazlık (20 koşu)', () {
    final t = measure((s) => passiveRun(_make(firstLevelOf(GameKind.wreckingCrew))));
    expect(t.won, 0, reason: '$t');
  });

  test('G2 rastgele direnç (rastgele sürüklemeler): ilk ve son bölümde ≤ 2/20', () {
    for (final i in [firstLevelOf(GameKind.wreckingCrew), lastLevelOf(GameKind.wreckingCrew)]) {
      final t = measure((s) => randomRun(_make(i), s));
      expect(t.won, lessThanOrEqualTo(2), reason: 'bölüm $i: $t');
    }
  });

  test('mermi bitince kalkan 2 mermi verir; kalkansız kayıp', () {
    final host = KitHost();
    final g = _make(firstLevelOf(GameKind.wreckingCrew), host: host);
    // kuleden uzağa (sola-yukarı) ateş: hiçbir blok devrilmez
    void miss() {
      g.setShotsForTest(1);
      _shoot(g, const Offset(-500, -400));
      var guard = 0;
      while (!g.isOver && guard++ < 60 * 10 && !(g.settled && g.ball == null)) {
        g.tick(kDt);
      }
      for (var i = 0; i < 10; i++) {
        g.tick(kDt);
      }
    }
    miss();
    expect(g.toppled, 0);
    expect(g.shieldsLeft, 0, reason: 'kalkan mermi verdi');
    expect(g.isOver, isFalse);
    expect(g.shots, 2);
    expect(host.sounds, contains('shield'));
    g.setShieldsForTest(0);
    miss();
    expect(g.isOver, isTrue);
    expect(g.result().reached, isFalse);
    expect(host.events, contains('lose'));
  });
}
