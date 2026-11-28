/// SALT-ÖLÇÜM denetimi — oyunları KIRMAZ, rapor üretir (kritik expect yok).
///
/// Her GameKind için motor doğrudan kurulur (PlayScreen'e gerek yok):
/// `resize(392, 844)` → `levelDef(i)` (türün ilk görüldüğü bölüm; ilk 5 bölüm
/// için i=0..4) → sahte host ile `start`. Sonra:
///  - PASİF: girdi yok, 60 sn (3600 tik) ya da isOver. 20 tekrar (oyunların
///    kendi RNG'si tohumsuz olduğundan tek koşu temsil etmez).
///  - RASTGELE: sabit tohumlu Random(tohum) ile her 20 tikte bir rastgele
///    noktaya girdi (HoldGame: onHoldStart → 1..8 tik sonra onRelease;
///    diğerleri onTap). 20 koşu (tohum 0..19), en fazla 60 sn.
///  - SON: aynı ölçüm türün son görüldüğü bölümde (hedef ölçeklenmesi için).
///  - BOT: basit beceri botlarıyla "ustalaşmış oyuncu" süresi (hedef ölçüsü).
///  - PROBE: yıkım en iyi durum, ışık huzmesi tek dokunuş, kalkan davranışı.
///  - PAIRS: benzersizlik matrisi (kod okuyarak etiketlendi, mekanik eşleşme).
/// Sonuçlar `AUDIT|...` satırlarıyla basılır.
// ignore_for_file: avoid_print
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/balance_game.dart';
import 'package:stack_tower_game/game/kinds/catcher_game.dart';
import 'package:stack_tower_game/game/kinds/color_gate_game.dart';
import 'package:stack_tower_game/game/kinds/crystal_cut_game.dart';
import 'package:stack_tower_game/game/kinds/dark_hole_game.dart';
import 'package:stack_tower_game/game/kinds/defend_game.dart';
import 'package:stack_tower_game/game/kinds/echo_game.dart';
import 'package:stack_tower_game/game/kinds/flow_link_game.dart';
import 'package:stack_tower_game/game/kinds/gravity_flip_game.dart';
import 'package:stack_tower_game/game/kinds/hexa_merge_game.dart';
import 'package:stack_tower_game/game/kinds/katamari_roll_game.dart';
import 'package:stack_tower_game/game/kinds/launch_game.dart';
import 'package:stack_tower_game/game/kinds/light_beam_game.dart';
import 'package:stack_tower_game/game/kinds/merge_game.dart';
import 'package:stack_tower_game/game/kinds/mirror_twins_game.dart';
import 'package:stack_tower_game/game/kinds/neon_clean_game.dart';
import 'package:stack_tower_game/game/kinds/path_game.dart';
import 'package:stack_tower_game/game/kinds/pin_route_game.dart';
import 'package:stack_tower_game/game/kinds/rhythm_game.dart';
import 'package:stack_tower_game/game/kinds/ring_game.dart';
import 'package:stack_tower_game/game/kinds/sort_game.dart';
import 'package:stack_tower_game/game/kinds/stack_game.dart';
import 'package:stack_tower_game/game/kinds/time_freeze_game.dart';
import 'package:stack_tower_game/game/kinds/untangle_game.dart';
import 'package:stack_tower_game/game/kinds/wrecking_crew_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

const double kDt = 1 / 60;
const int kMaxTicks = 3600; // 60 sn
const int kRuns = 20;
const double kW = 392, kH = 844;
const _tap = Offset(kW / 2, kH / 2); // tek düğme oyunlarında konum önemsiz

/// Benzersizlik matrisi: çekirdek fiil | girdi modeli | zafer koşulu türü.
/// Etiketler kod okuyarak (inceleme) kondu; eşleşme mekanik yapılır.
const Map<GameKind, (String, String, String)> kMatrix = {
  GameKind.stack: ('hizalı bırak', 'tek düğme', 'sayı'),
  GameKind.catcher: ('topla-kaç', 'tek düğme', 'sayı'),
  GameKind.ring: ('işaretçiyi dilimde durdur', 'tek düğme', 'sayı'),
  GameKind.launch: ('nişanla fırlat', 'tek düğme', 'sayı'),
  GameKind.merge: ('eşitleri katla', 'seç-koy', 'sayı'),
  GameKind.path: ('çizgileri tek tur gez', 'hedefli dokunuş', 'bulmaca'),
  GameKind.sort: ('renkleri ayır', 'seç-koy', 'bulmaca'),
  GameKind.balance: ('tart', 'sol-sağ', 'süre'),
  GameKind.defend: ('geleni menzilde kes', 'tek düğme', 'sayı'),
  GameKind.rhythm: ('notayı çizgide vur', 'tek düğme', 'sayı'),
  GameKind.colorGate: ('zıpla-geç', 'tek düğme', 'sayı'),
  GameKind.neonClean: ('yerleştir-patlat', 'seç-koy', 'sayı'),
  GameKind.darkHole: ('topla-kaç', 'hedef nokta', 'sayı'),
  GameKind.hexaMerge: ('eşitleri katla', 'hedef nokta', 'sayı'),
  GameKind.pinRoute: ('topları yönlendir', 'hedefli dokunuş', 'sayı'),
  GameKind.flowLink: ('uçları bağla', 'seç-koy', 'bulmaca'),
  GameKind.timeFreeze: ('dondur-süzül', 'bas-tut', 'sayı'),
  GameKind.gravityFlip: ('yerçekimini çevir', 'tek düğme', 'sayı'),
  GameKind.katamariRoll: ('topla-kaç', 'sol-sağ', 'sayı'),
  GameKind.crystalCut: ('işaretçiyi dilimde durdur', 'tek düğme', 'sayı'),
  GameKind.wreckingCrew: ('nişanla fırlat', 'tek düğme', 'sayı'),
  GameKind.untangle: ('çözeleştir', 'seç-koy', 'bulmaca'),
  GameKind.echo: ('hatırla-yankıla', 'hedefli dokunuş', 'sayı'),
  GameKind.lightBeam: ('aynayı çevir', 'hedefli dokunuş', 'bulmaca'),
  GameKind.mirrorTwins: ('simetrik yürüt', 'sol-sağ', 'bulmaca'),
};

/// Zihinsel görev ailesi (ne zaman / nereye / neyi / neyi hatırla).
const Map<GameKind, String> kFamily = {
  GameKind.stack: 'zamanlama',
  GameKind.catcher: 'yönlendirme',
  GameKind.ring: 'zamanlama',
  GameKind.launch: 'zamanlama',
  GameKind.merge: 'bulmaca',
  GameKind.path: 'bulmaca',
  GameKind.sort: 'bulmaca',
  GameKind.balance: 'yönlendirme',
  GameKind.defend: 'zamanlama',
  GameKind.rhythm: 'zamanlama',
  GameKind.colorGate: 'zamanlama',
  GameKind.neonClean: 'bulmaca',
  GameKind.darkHole: 'yönlendirme',
  GameKind.hexaMerge: 'yönlendirme',
  GameKind.pinRoute: 'bulmaca',
  GameKind.flowLink: 'bulmaca',
  GameKind.timeFreeze: 'yönlendirme',
  GameKind.gravityFlip: 'zamanlama',
  GameKind.katamariRoll: 'yönlendirme',
  GameKind.crystalCut: 'zamanlama',
  GameKind.wreckingCrew: 'zamanlama',
  GameKind.untangle: 'bulmaca',
  GameKind.echo: 'hafıza',
  GameKind.lightBeam: 'bulmaca',
  GameKind.mirrorTwins: 'bulmaca',
};

class _Host implements MiniGameHost {
  @override
  void playSound(String name, {int combo = 1}) {}
  @override
  void haptic(int ms) {}
  @override
  void onEvent(String name, {Map<String, dynamic>? data}) {}
}

MiniGame _create(GameKind k) => switch (k) {
      GameKind.stack => StackGame(),
      GameKind.catcher => CatcherGame(),
      GameKind.ring => RingGame(),
      GameKind.launch => LaunchGame(),
      GameKind.merge => MergeGame(),
      GameKind.path => PathGame(),
      GameKind.sort => SortGame(),
      GameKind.balance => BalanceGame(),
      GameKind.defend => DefendGame(),
      GameKind.rhythm => RhythmGame(),
      GameKind.colorGate => ColorGateGame(),
      GameKind.neonClean => NeonCleanGame(),
      GameKind.darkHole => DarkHoleGame(),
      GameKind.hexaMerge => HexaMergeGame(),
      GameKind.pinRoute => PinRouteGame(),
      GameKind.flowLink => FlowLinkGame(),
      GameKind.timeFreeze => TimeFreezeGame(),
      GameKind.gravityFlip => GravityFlipGame(),
      GameKind.katamariRoll => KatamariRollGame(),
      GameKind.crystalCut => CrystalCutGame(),
      GameKind.wreckingCrew => WreckingCrewGame(),
      GameKind.untangle => UntangleGame(),
      GameKind.echo => EchoGame(),
      GameKind.lightBeam => LightBeamGame(),
      GameKind.mirrorTwins => MirrorTwinsGame(),
    };

List<int> _levelsOf(GameKind kind) =>
    [for (var i = 0; i < kLevelCount; i++) if (kindFor(i) == kind) i];

MiniGame _fresh(GameKind kind, int i) {
  final g = _create(kind);
  g.resize(kW, kH);
  g.start(levelDef(i), host: _Host());
  return g;
}

class _Outcome {
  _Outcome(this.over, this.reached, this.ticks, this.score);
  final bool over;
  final bool reached;
  final int ticks;
  final int score;
  double get sec => ticks * kDt;
}

typedef _Bot = void Function(MiniGame g, int tick);

_Outcome _simulate(MiniGame g, {_Bot? bot}) {
  var n = 0;
  for (var t = 0; t < kMaxTicks && !g.isOver; t++) {
    bot?.call(g, t);
    g.tick(kDt);
    n++;
  }
  g.stop();
  final r = g.result();
  return _Outcome(g.isOver, r.reached, n, r.points);
}

_Bot _randomBot(math.Random rnd) {
  Offset? heldAt;
  var releaseAt = -1;
  return (g, t) {
    if (heldAt != null && t >= releaseAt) {
      (g as HoldGame).onRelease(heldAt!);
      heldAt = null;
    }
    if (t % 20 != 0 || g.isOver) return;
    final p = Offset(rnd.nextDouble() * kW, rnd.nextDouble() * kH);
    if (g is HoldGame) {
      (g as HoldGame).onHoldStart(p);
      heldAt = p;
      releaseAt = t + 1 + rnd.nextInt(8);
    } else {
      g.onTap(p);
    }
  };
}

void _auditLevel(GameKind kind, int i, String tag) {
  final def = levelDef(i);
  var pWin = 0, pLose = 0, pTime = 0, rWin = 0, rLose = 0, rTime = 0;
  var pSec = 0.0, rSec = 0.0, rScore = 0.0;
  for (var run = 0; run < kRuns; run++) {
    final p = _simulate(_fresh(kind, i));
    if (p.reached) {
      pWin++;
    } else if (p.over) {
      pLose++;
    } else {
      pTime++;
    }
    pSec += p.sec;

    final r = _simulate(_fresh(kind, i), bot: _randomBot(math.Random(run)));
    if (r.reached) {
      rWin++;
    } else if (r.over) {
      rLose++;
    } else {
      rTime++;
    }
    rSec += r.sec;
    rScore += r.score;
  }
  print('AUDIT|$tag|${kind.name}|passive=$pWin/$pLose/$pTime'
      '|passiveSec=${(pSec / kRuns).toStringAsFixed(1)}'
      '|randWin=$rWin|randLose=$rLose|randTimeout=$rTime'
      '|randSec=${(rSec / kRuns).toStringAsFixed(1)}'
      '|randScore=${(rScore / kRuns).toStringAsFixed(1)}'
      '|level=$i|target=${def.target}|speed=${def.speed.toStringAsFixed(2)}');
}

/* --------------------------- beceri botları --------------------------- */

double _angDist(double a, double b) {
  var d = (a - b).abs() % (2 * math.pi);
  if (d > math.pi) d = 2 * math.pi - d;
  return d;
}

/// Beceri tavanı probu: türün geçtiği her bölümde botla oyna, süreyi ölç.
void _probeBot(GameKind kind, _Bot Function(MiniGame g) botOf) {
  for (final i in _levelsOf(kind)) {
    final g = _fresh(kind, i);
    final o = _simulate(g, bot: botOf(g));
    print('AUDIT|BOT|${kind.name}|level=$i|target=${levelDef(i).target}'
        '|reached=${o.reached}|sec=${o.sec.toStringAsFixed(1)}|score=${o.score}');
  }
}

_Bot _ringBot(MiniGame g) {
  final r = g as RingGame;
  return (_, _) {
    final center = r.targetStart + r.targetWidth / 2;
    if (_angDist(r.angle, center) <= r.targetWidth * 0.25) r.onTap(_tap);
  };
}

_Bot _rhythmBot(MiniGame g) {
  final r = g as RhythmGame;
  return (_, _) {
    for (final n in r.notes) {
      if ((n.y - r.lineY).abs() <= r.tolY * 0.4) {
        r.onTap(_tap);
        return;
      }
    }
  };
}

_Bot _defendBot(MiniGame g) {
  final r = g as DefendGame;
  return (_, _) {
    if (r.cd > 0) return;
    for (final wv in r.waves) {
      final d = math.sqrt((wv.x - r.coreX) * (wv.x - r.coreX) +
          (wv.y - r.coreY) * (wv.y - r.coreY));
      if (d <= r.cutR * 0.9) {
        r.onTap(_tap);
        return;
      }
    }
  };
}

_Bot _crystalBot(MiniGame g) {
  final r = g as CrystalCutGame;
  return (_, _) {
    final c = r.crystal;
    if (c == null) return;
    final slice = c.w / c.sliceCount;
    final center = c.x - c.w / 2 + (c.targetAt + 0.5) * slice;
    if ((r.cutX - center).abs() <= slice * 0.2) r.onTap(_tap);
  };
}

_Bot _catcherBot(MiniGame g) {
  final r = g as CatcherGame;
  return (_, _) {
    final top = r.h - 92 * r.scale;
    FallingItem? lowest;
    var bestY = -1.0;
    for (final it in r.items) {
      if (it.y < 0 || it.y > top || it.y <= bestY) continue;
      bestY = it.y;
      lowest = it;
    }
    final t = lowest;
    if (t == null) return;
    final dx = t.x - r.basketX;
    // bomba: sepet altından uzaklaş; yıldız: altına gir
    final want = (t.bomb ? dx < 0 : dx >= 0) ? 1 : -1;
    final margin = r.basketW * 0.8 + t.r;
    if (t.bomb && dx.abs() > margin) return;
    if (!t.bomb && dx.abs() < 4) return;
    if (r.dir != want) r.onTap(_tap);
  };
}

Offset _mergeCellCenter(MergeGame g, int i) {
  final size = math.min(g.w * 0.86, g.h * 0.52); // MergeGame._boardRect
  final left = (g.w - size) / 2, top = g.h * 0.24;
  final cw = size / MergeGame.cols, ch = size / MergeGame.rows;
  return Offset(left + (i % MergeGame.cols + 0.5) * cw,
      top + (i ~/ MergeGame.cols + 0.5) * ch);
}

_Bot _mergeBot(MiniGame g) {
  final r = g as MergeGame;
  return (_, t) {
    if (t % 6 != 0) return;
    final sel = r.selected;
    if (sel != null) {
      r.onTap(_mergeCellCenter(r, sel)); // seçimi bırak
      return;
    }
    for (var a = 0; a < r.grid.length; a++) {
      for (var b = a + 1; b < r.grid.length; b++) {
        final v = r.grid[a];
        if (v == null || v != r.grid[b]) continue;
        r.onTap(_mergeCellCenter(r, a));
        r.onTap(_mergeCellCenter(r, b));
        return;
      }
    }
  };
}

_Bot _hexaBot(MiniGame g) {
  final r = g as HexaMergeGame;
  return (_, _) {
    final f = r.falling;
    if (f == null) return;
    var best = -1, bestScore = -1;
    for (var c = 0; c < kHexCols; c++) {
      final col = r.grid[c];
      if (col[0] != null) continue; // dolu sütun
      final filled = col.where((e) => e != null).length;
      var s = kHexRows - filled;
      if (filled > 0 && col[kHexRows - filled]!.value == f.value) s += 100;
      if (s > bestScore) {
        bestScore = s;
        best = c;
      }
    }
    if (best >= 0 && best != f.col) {
      r.onTap(Offset(r.boardX + (best + 0.5) * r.cellW, 100));
    }
  };
}

/* ------------------------------- problar ------------------------------- */

/// YIKIM EKİBİ: 3 gülle için tüm açı üçlüleri (9³) × tohum → dökülebilen
/// azami blok. Maksimum < hedef ise bölüm beceriden bağımsız kazanılamaz.
void _probeWreck() {
  const angles = [0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.05, 1.2, 1.35];
  const seeds = 5;
  for (final i in _levelsOf(GameKind.wreckingCrew)) {
    final target = levelDef(i).target;
    var maxToppled = 0, winRuns = 0, runs = 0;
    for (var seed = 0; seed < seeds; seed++) {
      for (final a1 in angles) {
        for (final a2 in angles) {
          for (final a3 in angles) {
            final g = _fresh(GameKind.wreckingCrew, i) as WreckingCrewGame;
            final plan = [a1, a2, a3];
            var shot = 0, n = 0;
            while (!g.isOver && n < kMaxTicks) {
              final before = g.aimAngle;
              g.tick(kDt);
              n++;
              if (shot < 3 && g.ball == null && g.shots > 0) {
                final after = g.aimAngle;
                if (before != after &&
                    (before - plan[shot]) * (after - plan[shot]) <= 0) {
                  g.onTap(_tap); // nişan hedef açıdan geçerken ateş
                  shot++;
                }
              }
            }
            g.stop();
            runs++;
            if (g.score > maxToppled) maxToppled = g.score;
            if (g.result().reached) winRuns++;
          }
        }
      }
    }
    print('AUDIT|PROBE|wreckingCrew|level=$i|target=$target'
        '|maxToppled=$maxToppled|winRuns=$winRuns/$runs|shots=3');
  }
}

/// IŞIK HUZMESİ: huzme yolunda OLMAYAN ilk aynaya dokun (yoksa yol
/// üstündekine 2 kez) — kazanmaya kaç dokunuş gerekiyor?
void _probeLight() {
  for (final i in _levelsOf(GameKind.lightBeam)) {
    final g = _fresh(GameKind.lightBeam, i) as LightBeamGame;
    var taps = 0, n = 0, solvedAtStart = 0;
    while (!g.isOver && n < kMaxTicks) {
      if (g.beamCells.contains(g.targetCell)) solvedAtStart++;
      final off = g.mirrors.where((m) => !g.beamCells.contains(m.cell));
      final m = off.isNotEmpty ? off.first : g.mirrors.first;
      g.onTap(Offset(g.boardX + (m.cell % g.cols + 0.5) * g.cell,
          g.boardY + (m.cell ~/ g.cols + 0.5) * g.cell));
      taps++;
      g.tick(kDt);
      n++;
    }
    g.stop();
    print('AUDIT|PROBE|lightBeam|level=$i|target=${levelDef(i).target}'
        '|tapsToWin=$taps|reached=${g.result().reached}'
        '|stagesBornSolved=$solvedAtStart');
  }
}

/// KALKAN: kalkan yandıktan hemen sonra aynı tehlike tekrar gelirse oyun
/// yaşıyor mu? (YERÇEKİMİ KAPISI invuln süresini tik'te işlemez.)
void _probeShield() {
  final gi = _levelsOf(GameKind.gravityFlip).first;
  final gf = _fresh(GameKind.gravityFlip, gi) as GravityFlipGame;
  gf.nextObstacleX = 1e9; // engel üretimini sustur
  gf.obstaclesForTest.clear();
  gf.obstaclesForTest.add(Obstacle(gf.ballX(), 120, true));
  gf.tick(kDt);
  final shieldsAfterHit = gf.shieldsLeft;
  var ticks = 1;
  while (!gf.isOver && ticks < 120) {
    gf.tick(kDt);
    ticks++;
  }
  gf.stop();
  print('AUDIT|PROBE|shield|gravityFlip|shieldsAfterHit=$shieldsAfterHit'
      '|lostWithinTicks=${gf.isOver ? ticks : -1}');

  // kontrol: ZAMAN KIRICI'da invuln çalışır mı?
  final ti = _levelsOf(GameKind.timeFreeze).first;
  final tf = _fresh(GameKind.timeFreeze, ti) as TimeFreezeGame;
  for (var k = 0; k < 61; k++) {
    tf.tick(kDt); // açılış dokunulmazlığı biter
  }
  tf.shards.clear();
  tf.shards.add(Shard(tf.shipX, tf.shipY, 0, 8, 200));
  tf.tick(kDt);
  final tfShields = tf.shieldsLeft;
  tf.shards.clear();
  tf.shards.add(Shard(tf.shipX, tf.shipY, 0, 8, 200));
  tf.tick(kDt);
  tf.shards.clear();
  tf.shards.add(Shard(tf.shipX, tf.shipY, 0, 8, 200));
  tf.tick(kDt);
  final aliveAfterSecond = !tf.isOver;
  tf.stop();
  print('AUDIT|PROBE|shield|timeFreeze|shieldsAfterHit=$tfShields'
      '|aliveAfterImmediateSecondHit=$aliveAfterSecond');
}

/// Benzersizlik: 3 alandan ≥2'si aynı olan çiftleri bas.
void _printPairs() {
  final kinds = GameKind.values;
  final byFamily = <String, List<String>>{};
  for (final k in kinds) {
    byFamily.putIfAbsent(kFamily[k]!, () => []).add(k.name);
  }
  for (final e in byFamily.entries) {
    print('AUDIT|FAMILY|${e.key}|n=${e.value.length}|${e.value.join(',')}');
  }
  for (var a = 0; a < kinds.length; a++) {
    for (var b = a + 1; b < kinds.length; b++) {
      final x = kMatrix[kinds[a]]!, y = kMatrix[kinds[b]]!;
      final same = [
        if (x.$1 == y.$1) 'fiil',
        if (x.$2 == y.$2) 'girdi',
        if (x.$3 == y.$3) 'zafer',
      ];
      if (same.length < 2) continue;
      print('AUDIT|PAIR|${kinds[a].name}|${kinds[b].name}'
          '|${same.length == 3 ? 'KOYA' : 'BENZER'}|${same.join('+')}');
    }
  }
}

void main() {
  final long = Timeout(const Duration(minutes: 15));

  test('AUDIT başlık', () {
    print('AUDIT|tag|kind|passive=KAZANDI/KAYBETTI/ZAMAN DOLDU (x20)'
        '|passiveSec|randWin|randLose|randTimeout|randSec|randScore|level|target|speed');
  });

  for (final kind in GameKind.values) {
    final levels = _levelsOf(kind);
    test('AUDIT ${kind.name} — pasif + rastgele (ilk ve son bölüm)', () {
      _auditLevel(kind, levels.first, 'FIRST');
      _auditLevel(kind, levels.last, 'LAST');
    }, timeout: long);
  }

  test('AUDIT BOT — beceri tavanı', () {
    _probeBot(GameKind.catcher, _catcherBot);
    _probeBot(GameKind.ring, _ringBot);
    _probeBot(GameKind.rhythm, _rhythmBot);
    _probeBot(GameKind.defend, _defendBot);
    _probeBot(GameKind.crystalCut, _crystalBot);
    _probeBot(GameKind.merge, _mergeBot);
    _probeBot(GameKind.hexaMerge, _hexaBot);
  }, timeout: long);

  test('AUDIT PROBE — yıkım en iyi durum', _probeWreck, timeout: long);
  test('AUDIT PROBE — ışık huzmesi tek dokunuş', _probeLight, timeout: long);
  test('AUDIT PROBE — kalkan', _probeShield, timeout: long);
  test('AUDIT PAIRS — benzersizlik matrisi', _printPairs, timeout: long);
}
