/// Görsel denetim yakalayıcısı (yalnız KANIT üretir — ürün koduna dokunmaz).
///
/// Her GameKind için türün ilk geçtiği bölümle oyunu kurar ve İKİ GERÇEK kare
/// üretir: `_1.png` = açılış (start sonrası ilk kare), `_2.png` = parmakla
/// oynanmış ~1.5 s sonraki "hareket hâlinde" kare (isOver olmadan önceki son
/// kare). Çıktı: `.project-brain/evidence/audit-visual/<tür>_{1,2}.png`
///
/// Yol: sıradan test() + PictureRecorder + Canvas + Picture.toImage
/// (testWidgets/RepaintBoundary yolu bu projede zaman aşımına düşüyor).
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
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
import 'package:stack_tower_game/screens/play_screen.dart';

const double kW = 392, kH = 844;
const Size kSize = Size(kW, kH);
const String kOutDir = '.project-brain/evidence/audit-visual';
const double kDt = 1 / 60;
final double kScale = math.min(kW / 460, kH / 780).clamp(0.6, 1.6);
const Offset kTap = Offset.zero;

/// Oyun başına "parmak" senaryosu: her tikten sonra çağrılır.
typedef FingerStep = void Function(MiniGame g, double t);

class _Host implements MiniGameHost, HapticPatternHost {
  int sounds = 0, haptics = 0;
  @override
  void playSound(String name, {int combo = 1}) => sounds++;
  @override
  void haptic(int ms) => haptics++;
  @override
  void hapticPattern(List<int> onsetsMs) => haptics++;
  @override
  void onEvent(String name, {Map<String, dynamic>? data}) {}
}

/// Gerçek Inter fontu — aksi hâlde flutter_test Ahem kutuları çizer.
Future<bool> _loadFonts() async {
  var ok = true;
  const fonts = [('Inter.ttf', 'Inter'), ('Inter-Latin.ttf', 'InterLatin')];
  for (final (file, family) in fonts) {
    try {
      final data = await rootBundle.load('assets/fonts/$file');
      final loader = FontLoader(family)..addFont(Future.value(data));
      await loader.load();
    } catch (e) {
      ok = false;
      debugPrint('[audit-visual] font yüklenemedi: $file ($e)');
    }
  }
  return ok;
}

int _firstIndexOf(GameKind kind) {
  for (var i = 0; i < kLevelCount; i++) {
    if (kindFor(i) == kind) return i;
  }
  fail('$kind türünü içeren bölüm bulunamadı');
}

ui.Picture _record(MiniGame g) {
  final recorder = ui.PictureRecorder();
  g.render(Canvas(recorder), kSize);
  return recorder.endRecording();
}

Future<int> _write(ui.Picture pic, String name) async {
  final img = await pic.toImage((kW * 2).round(), (kH * 2).round());
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    expect(data, isNotNull, reason: '$name PNG bayt üretmedi');
    final bytes =
        data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final file = File('$kOutDir/$name.png');
    await file.writeAsBytes(bytes, flush: true);
    return file.lengthSync() ~/ 1024;
  } finally {
    img.dispose();
    pic.dispose();
  }
}

/// [play] = parmak; [seconds] = kare 2 için oynanış süresi.
Future<void> _capture(GameKind kind, FingerStep play, {double seconds = 1.5}) async {
  final i = _firstIndexOf(kind);
  final def = levelDef(i);
  final host = _Host();
  final g = createMiniGame(kind);
  g.resize(kW, kH);
  g.start(def, host: host);

  // kare 1 — açılış: oyuncunun gördüğü ilk kare
  final kb1 = await _write(_record(g), '${kind.name}_1');

  // kare 2 — oynanış: isOver olunan kare DEĞİL, ondan bir önceki canlı kare
  ui.Picture? alive;
  var frames = 0;
  final steps = (seconds / kDt).round();
  for (var s = 0; s < steps; s++) {
    g.tick(kDt);
    if (g.isOver) break;
    play(g, s * kDt);
    if (g.isOver) break;
    final p = _record(g);
    alive?.dispose();
    alive = p;
    frames++;
  }
  final kb2 = await _write(alive ?? _record(g), '${kind.name}_2');
  g.stop();
  debugPrint('[audit-visual] ${kind.name}: bölüm ${i + 1} '
      '(${def.theme.name}) kare1=${kb1}KB kare2=${kb2}KB '
      't=${(frames * kDt).toStringAsFixed(2)}s over=${g.isOver} '
      'ses=${host.sounds} skor=${g.score}/${g.target}');
  expect(kb1, greaterThan(5), reason: '${kind.name}_1.png boş kare');
  expect(kb2, greaterThan(5), reason: '${kind.name}_2.png boş kare');
}

/* ---------------------------- parmak senaryoları ---------------------------- */

/// CATCH: sepet en alçaktaeki yıldızın x'ine yönelir (dokun = yön değiştir).
FingerStep catcherStep() => (g, t) {
      final c = g as CatcherGame;
      FallingItem? target;
      for (final it in c.items) {
        if (it.bomb || it.y < kH * 0.3) continue;
        if (target == null || it.y > target.y) target = it;
      }
      if (target == null) return;
      final want = target.x > c.basketX ? 1 : -1;
      if (c.dir != want && (target.x - c.basketX).abs() > 6) c.onTap(kTap);
    };

/// RING: işaretçi hedef dilimin merkezindeyken dokun.
FingerStep ringStep() => (g, t) {
      final r = g as RingGame;
      const tau = 2 * math.pi;
      final a = r.angle % tau;
      final ts = r.targetStart % tau;
      var d = (a - (ts + r.targetWidth / 2)) % tau;
      if (d < 0) d += tau;
      if (d > math.pi) d = tau - d;
      if (d <= r.targetWidth * 0.14) r.onTap(kTap);
    };

/// STACK: süzülen blok üst blokla hizalanınca bırak.
FingerStep stackStep() => (g, t) {
      final s = g as StackGame;
      if (!s.acceptsInput) return;
      final m = s.engine.moving;
      if (m == null) return;
      final target = s.engine.blocks.last.x;
      if ((m.x - target).abs() < 4) s.onTap(kTap);
    };

/// LAUNCH (HoldGame): nişan hedefe gelmeden bas → ~0.6 s şarj → bırak.
FingerStep launchStep() {
  var holding = false, held = 0, cd = 0, need = 36, prevAim = double.nan;
  return (g, t) {
    final l = g as LaunchGame;
    final vel = prevAim.isNaN ? 0.0 : (l.aim - prevAim) * 60;
    prevAim = l.aim;
    if (holding) {
      if (++held >= need) {
        l.onRelease(kTap);
        holding = false;
        cd = 30;
      }
      return;
    }
    if (cd > 0) {
      cd--;
      return;
    }
    if (vel.abs() < 1e-4) return;
    for (final tg in l.targetsForTest) {
      if (tg.hit) continue;
      final ang = math.atan2(tg.y - (kH - 110 * kScale), tg.x - kW / 2);
      final ahead = (ang - l.aim) * vel.sign;
      if (ahead > 0.30 && ahead < 0.44) {
        // şarj süresince nişan ~0.68 rad/s sapar: sapmayı önden öde
        need = (ahead * 88).round();
        l.onHoldStart(Offset(tg.x, tg.y));
        holding = true;
        held = 0;
        return;
      }
    }
  };
}

Offset _mergeCell(int i) {
  final s = math.min(kW * 0.86, kH * 0.52);
  final cw = s / 4;
  return Offset((kW - s) / 2 + (i % 4 + 0.5) * cw,
      kH * 0.24 + (i ~/ 4 + 0.5) * cw);
}

/// MERGE: eşit iki parçayı seç → birleştir.
FingerStep mergeStep() {
  var cd = 6;
  var queue = <Offset>[];
  return (g, t) {
    final m = g as MergeGame;
    if (queue.isNotEmpty) {
      m.onTap(queue.removeAt(0));
      return;
    }
    if (cd-- > 0) return;
    cd = 10;
    for (var a = 0; a < m.grid.length; a++) {
      final va = m.grid[a];
      if (va == null) continue;
      for (var b = a + 1; b < m.grid.length; b++) {
        if (m.grid[b] != va) continue;
        queue = [
          if (m.selected == a)
            _mergeCell(b)
          else if (m.selected == b)
            _mergeCell(a)
          else ...[
            _mergeCell(a),
            _mergeCell(b),
          ],
        ];
        return;
      }
    }
  };
}

/// PATH: çözüm yolunun sıradaki düğümüne dokun.
FingerStep pathStep() {
  var next = 0, cd = 12;
  return (g, t) {
    final p = g as PathGame;
    if (cd-- > 0) return;
    final sol = p.solutionForTest;
    if (next >= sol.length) return;
    final n = p.nodesForTest[sol[next]];
    p.onTap(Offset(n.x, n.y));
    next++;
    cd = 16;
  };
}

Offset _sortColumn(int c, int columns) =>
    Offset((kW - kW * 0.86) / 2 + (c + 0.5) * (kW * 0.86 / columns), kH * 0.49);

/// SORT: geçerli bir hamle bul → kaynak sütuna, sonra hedefe dokun.
FingerStep sortStep() {
  var cd = 16;
  var queue = <Offset>[];
  return (g, t) {
    final s = g as SortGame;
    if (queue.isNotEmpty) {
      s.onTap(queue.removeAt(0));
      return;
    }
    if (cd-- > 0) return;
    cd = 10;
    final st = s.stacksForTest;
    const cap = 4;
    for (var f = 0; f < st.length; f++) {
      if (st[f].isEmpty) continue;
      final ball = st[f].last;
      final mono = st[f].every((e) => e == ball);
      if (mono && st[f].length == cap) continue;
      for (var to = 0; to < st.length; to++) {
        if (to == f || st[to].length >= cap) continue;
        if (st[to].isEmpty ? mono : st[to].last != ball) continue;
        queue = [
          if (s.selectedForTest != f) _sortColumn(f, st.length),
          _sortColumn(to, st.length),
        ];
        return;
      }
    }
  };
}

/// BALANCE: düşme yönünün tersine dokun.
FingerStep balanceStep() => (g, t) {
      final b = g as BalanceGame;
      if (b.tilt > 0.14) {
        b.onTap(Offset(kW * 0.25, kH * 0.5));
      } else if (b.tilt < -0.14) {
        b.onTap(Offset(kW * 0.75, kH * 0.5));
      }
    };

/// DEFEND: dalga kesiş halkasına girince kalkan; önce iki deneme vuruşu.
FingerStep defendStep() {
  var taps = 0;
  return (g, t) {
    final d = g as DefendGame;
    var near = false;
    for (final wv in d.waves) {
      final dist = (Offset(wv.x, wv.y) - Offset(d.coreX, d.coreY)).distance;
      if (dist <= d.cutR * 0.92 && dist > d.coreR + 30) near = true;
    }
    if (near) {
      d.onTap(Offset(d.coreX, d.coreY));
      return;
    }
    if (taps < 2 && t >= 0.4 + taps * 0.6) {
      taps++;
      d.onTap(Offset(d.coreX, d.coreY));
    }
  };
}

/// RHYTHM: nota çizgiye gelince dokun; önce iki erken vuruş.
FingerStep rhythmStep() {
  var taps = 0;
  return (g, t) {
    final r = g as RhythmGame;
    RhythmNote? best;
    var bestD = 1e9;
    for (final n in r.notes) {
      final d = (n.y - r.lineY).abs();
      if (d < bestD) {
        bestD = d;
        best = n;
      }
    }
    if (best != null && bestD <= r.tolY * 0.4) {
      r.onTap(Offset(best.x, r.lineY));
      return;
    }
    if (taps < 2 && t >= 0.5 + taps * 0.4) {
      taps++;
      r.onTap(Offset(kW / 2, r.lineY));
    }
  };
}

/// RENK KAPI: düşerken zıpla; kapı penceresi topun üstünde değilse bekle.
FingerStep colorGateStep() => (g, t) {
      final c = g as ColorGateGame;
      Gate? ahead;
      for (final gate in c.gates) {
        final sy = gate.y - c.scroll;
        if (sy < c.ballY && c.ballY - sy < 150) {
          ahead = gate;
          break;
        }
      }
      if (ahead != null) {
        final x0 = ahead.baseX + ahead.offset(c.time);
        final x1 = x0 + ahead.winW;
        final ok = kW / 2 + c.ballR * 0.7 > x0 && kW / 2 - c.ballR * 0.7 < x1;
        if (!ok) return;
      }
      if (c.vy > 40) c.onTap(kTap);
    };

bool _cleanFits(List<int?> grid, CleanShape s, int r0, int c0) {
  for (final (dr, dc) in s.cells) {
    final r = r0 + dr, c = c0 + dc;
    if (r < 0 || r >= 8 || c < 0 || c >= 8 || grid[r * 8 + c] != null) {
      return false;
    }
  }
  return true;
}

/// NEON TEMİZLİK: eldeki parçayı seç → uyan ilk yere koy.
FingerStep neonCleanStep() {
  var phase = 0, cd = 20, r0 = 0, c0 = 0;
  CleanShape? shape;
  return (g, t) {
    final n = g as NeonCleanGame;
    if (cd-- > 0) return;
    if (phase == 0) {
      HandPiece? piece;
      for (final p in n.hand) {
        if (!p.used) {
          piece = p;
          break;
        }
      }
      if (piece == null) return;
      shape = piece.shape;
      var found = false;
      for (var r = 0; r <= 8 - shape!.rows && !found; r++) {
        for (var c = 0; c <= 8 - shape!.cols && !found; c++) {
          if (_cleanFits(n.grid, shape!, r, c)) {
            r0 = r;
            c0 = c;
            found = true;
          }
        }
      }
      if (!found) return;
      final cardW = (kW - 40 * kScale) / 3;
      final handTop = n.boardY + 8 * n.cs + 14 * kScale;
      final idx = n.hand.indexOf(piece);
      n.onTap(Offset(
          20 * kScale + cardW * idx + cardW / 2, handTop + 40 * kScale));
      phase = 1;
      cd = 6;
      return;
    }
    final sh = shape!;
    n.onTap(Offset(n.boardX + (c0 + sh.cols / 2) * n.cs,
        n.boardY + (r0 + sh.rows / 2) * n.cs));
    phase = 0;
    cd = 6;
  };
}

/// UZUN KARANLIK: deliği en yakın neon parçanın düşüş yoluna süzdür (tekrar dokun).
FingerStep darkHoleStep() {
  var tick = 0;
  return (g, t) {
    final d = g as DarkHoleGame;
    if (tick++ % 5 != 0) return;
    Chunk? best;
    var bestD = 1e9;
    for (final c in d.chunks) {
      if (c.dark || c.eaten || c.y < kH * 0.12) continue;
      final dd = (Offset(c.x, c.y) - Offset(d.hx, d.hy)).distance;
      if (dd < bestD) {
        bestD = dd;
        best = c;
      }
    }
    if (best == null) return;
    d.onTap(Offset(best.x.clamp(d.hr, kW - d.hr),
        (best.y + 40).clamp(d.hr * 1.6, kH - d.hr)));
  };
}

/// HEXA NEON: düşen sayıyı aynı sayılı sütuna (yoksa boş sütuna) düşür.
FingerStep hexaStep() {
  Object? last;
  return (g, t) {
    final x = g as HexaMergeGame;
    final f = x.falling;
    if (f == null || identical(f, last) || f.y < 0.05) return;
    last = f;
    var col = -1;
    for (var c = 0; c < 5; c++) {
      if (x.grid[c][0] != null) continue;
      if (col < 0) col = c;
      if (x.grid[c][5]?.value == f.value) {
        col = c;
        break;
      }
    }
    if (col < 0) return;
    x.onTap(Offset(x.boardX + (col + 0.5) * x.cellW, kH * 0.5));
  };
}

/// PİN SIRRI: ilk pimi çek, sonra iki alt kavşağı çevir.
FingerStep pinStep() {
  var done = 0;
  return (g, t) {
    final p = g as PinRouteGame;
    if (done == 0 && t >= 0.25) {
      p.onTap(p.pins.first.pos);
      done = 1;
    } else if (done == 1 && t >= 0.75) {
      p.onTap(p.j2s[0].pos);
      done = 2;
    } else if (done == 2 && t >= 1.15) {
      p.onTap(p.j2s[1].pos);
      done = 3;
    }
  };
}

Offset _flowCenter(FlowLinkGame f, int idx) => Offset(
    f.boardX + (idx % f.cols + 0.5) * f.cell,
    f.boardY + (idx ~/ f.cols + 0.5) * f.cell);

/// NEON AKIŞ: ucu seç → karşı uca doğru boş komşularla ilerle.
FingerStep flowStep() {
  var cd = 12;
  return (g, t) {
    final f = g as FlowLinkGame;
    if (cd-- > 0) return;
    cd = 10;
    var idx = -1;
    for (var i = 0; i < f.pairs.length; i++) {
      if (!f.pairs[i].done) {
        idx = i;
        break;
      }
    }
    if (idx < 0) return;
    final pair = f.pairs[idx];
    if (f.selPair == null) {
      f.onTap(_flowCenter(f, pair.start));
      return;
    }
    if (f.selPair != idx || f.activePath.isEmpty) return;
    final cr = f.activePath.last ~/ f.cols, cc = f.activePath.last % f.cols;
    final er = pair.end ~/ f.cols, ec = pair.end % f.cols;
    var bestIdx = -1, bestD = 1 << 30;
    for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      final r = cr + dr, c = cc + dc;
      if (r < 0 || r >= f.rows || c < 0 || c >= f.cols) continue;
      final cand = r * f.cols + c;
      if (f.grid[cand] != 0 && cand != pair.end) continue;
      final d = (r - er).abs() + (c - ec).abs();
      if (d < bestD) {
        bestD = d;
        bestIdx = cand;
      }
    }
    if (bestIdx >= 0) f.onTap(_flowCenter(f, bestIdx));
  };
}

/// ZAMAN KIRICI (HoldGame): bas → zaman donar, gemi sağa; bırak; tekrar bas.
FingerStep freezeStep() {
  var released = false, reheld = false;
  return (g, t) {
    final x = g as TimeFreezeGame;
    if (t < 0.3) return;
    if (t < 0.95) {
      if (!x.holding) x.onHoldStart(Offset(kW * 0.8, kH * 0.7));
      return;
    }
    if (x.holding) {
      if (!released) {
        x.onRelease(Offset(kW * 0.8, kH * 0.7));
        released = true;
      }
      return;
    }
    if (t >= 1.2 && !reheld) {
      x.onHoldStart(Offset(kW * 0.25, kH * 0.7));
      reheld = true;
    }
  };
}

/// YERÇEKİMİ KAPISI: engel yaklaşınca yerçekimini çevir.
FingerStep gravityStep() {
  var cd = 0;
  return (g, t) {
    final x = g as GravityFlipGame;
    if (cd > 0) {
      cd--;
      return;
    }
    final bx = x.scroll + kW * 0.28;
    for (final o in x.obstaclesForTest) {
      final gap = o.x - bx;
      if (gap < 150 || gap > 230) continue;
      if (o.midColumn ||
          (o.fromFloor && x.grav > 0) ||
          (!o.fromFloor && x.grav < 0)) {
        x.onTap(kTap);
        cd = 36;
      }
      return;
    }
  };
}

/// KATAMARİ: yutulabilir en yakın bloğa doğru yuvarlan; büyük blok yoldaysa dur.
FingerStep rollStep() {
  var cd = 4;
  return (g, t) {
    final x = g as KatamariRollGame;
    if (cd-- > 0) return;
    cd = 10;
    RollBlock? best;
    var bd = 1e9;
    for (final b in x.blocks) {
      if (b.size > x.ballSize) continue;
      final d = (b.x - x.x).abs() + (b.y - kH * 0.68).abs() * 2;
      if (d < bd) {
        bd = d;
        best = b;
      }
    }
    if (best == null) return;
    final target = best; // kapanış içinde kullanım için sabit kopya
    final dir = target.x >= x.x ? 1 : -1;
    final bigAhead = x.blocks.any((o) =>
        o.size > x.ballSize &&
        (o.y - kH * 0.68).abs() < 40 &&
        (o.x - x.x).sign == dir &&
        (o.x - x.x).abs() < (target.x - x.x).abs());
    if (bigAhead) return;
    x.onTap(Offset(dir > 0 ? kW * 0.8 : kW * 0.2, kH * 0.6));
  };
}

/// KRİSTAL KESİK: ışık kesik hedef dilimin merkezine gelince dokun.
FingerStep crystalStep() => (g, t) {
      final x = g as CrystalCutGame;
      final c = x.crystal;
      if (c == null) return;
      final sw = c.w / c.sliceCount;
      final center = c.x - c.w / 2 + (c.targetAt + 0.5) * sw;
      if ((x.cutX - center).abs() < sw * 0.2) x.onTap(kTap);
    };

/// YIKIM EKİBİ: nişan kuleye dönerken tek gülle at (gerisi izleme).
FingerStep wreckStep() {
  var fired = false;
  return (g, t) {
    final x = g as WreckingCrewGame;
    if (fired || t < 0.3 || x.ball != null || x.shotsForTest <= 0) return;
    if (x.aimAngle > 0.5 && x.aimAngle < 0.8) {
      x.onTap(kTap);
      fired = true;
    }
  };
}

/// DÜĞÜM ÇÖZ: düğümü seç → çözüm çemberindeki yerine taşı.
FingerStep knotStep() {
  var i = 0, phase = 0, cd = 18;
  return (g, t) {
    final u = g as UntangleGame;
    if (cd-- > 0 || i >= u.nodes.length) return;
    cd = 10;
    if (phase == 0) {
      final n = u.nodes[i];
      u.onTap(Offset(n.x, n.y));
      phase = 1;
      return;
    }
    final n = u.nodes.length;
    final r = math.min(u.boardW, u.boardH) / 2 - 20 * kScale;
    final a = -math.pi / 2 + 2 * math.pi * i / n;
    u.onTap(Offset(u.boardX + u.boardW / 2 + math.cos(a) * r,
        u.boardY + u.boardH / 2 + math.sin(a) * r));
    i++;
    phase = 0;
  };
}

/// YANKI: gösterim bitince diziyi aynen tekrarla.
FingerStep echoStep() {
  var cd = 10;
  return (g, t) {
    final e = g as EchoGame;
    if (cd-- > 0 || e.phase != EchoPhase.waiting) return;
    if (e.inputIdx >= e.sequence.length) return;
    final c = e.sequence[e.inputIdx];
    e.onTap(Offset(
        e.boardX + (c % 3) * e.cellW + (e.cellW - 8 * kScale) / 2,
        e.boardY + (c ~/ 3) * e.cellH + (e.cellH - 8 * kScale) / 2));
    cd = 12;
  };
}

/// IŞIK HUZMESİ: huzme yolundaki ilk aynaya, sonra ikinci aynaya dokun.
FingerStep beamStep() {
  var done = 0;
  return (g, t) {
    final b = g as LightBeamGame;
    if ((done == 0 && t < 0.45) || (done == 1 && t < 1.05) || done >= 2) return;
    final onPath =
        b.mirrorsForTest.where((m) => b.beamForTest.contains(m.cell)).toList();
    final list = onPath.isNotEmpty ? onPath : b.mirrorsForTest;
    if (list.isEmpty) return;
    final m = list[done % list.length];
    b.onTap(Offset(b.boardX + (m.cell % b.cols + 0.5) * b.cell,
        b.boardY + (m.cell ~/ b.cols + 0.5) * b.cell));
    done++;
  };
}

/// AYNA İKİZ: çukur kapalıysa geri adımla fazı çevir, yoksa ileri.
FingerStep twinsStep() {
  var cd = 16;
  return (g, t) {
    final m = g as MirrorTwinsGame;
    if (cd-- > 0) return;
    cd = 14;
    bool deadly(int cell, int par) =>
        m.pitsForTest.any((p) => p.cell == cell && (par + p.phase) % 2 != 0);
    var dir = 1;
    final par = m.steps % 2;
    if (deadly(m.hero + 1, par) || deadly(m.twin - 1, par)) dir = -1;
    m.onTap(Offset(dir > 0 ? kW * 0.8 : kW * 0.2, kH * 0.5));
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    Directory(kOutDir).createSync(recursive: true);
    final ok = await _loadFonts();
    debugPrint('[audit-visual] Inter fontu yüklendi: $ok');
  });

  test('YILDIZ AVCISI görsel yakalama',
      () => _capture(GameKind.catcher, catcherStep(), seconds: 3));
  test('HALKA görsel yakalama',
      () => _capture(GameKind.ring, ringStep(), seconds: 2));
  test('KULE görsel yakalama', () => _capture(GameKind.stack, stackStep()));
  test('FIRLAT görsel yakalama',
      () => _capture(GameKind.launch, launchStep(), seconds: 2.2));
  test('BİRLEŞTİR görsel yakalama',
      () => _capture(GameKind.merge, mergeStep()));
  test('TEK ÇİZGİ görsel yakalama',
      () => _capture(GameKind.path, pathStep()));
  test('SIRALA görsel yakalama',
      () => _capture(GameKind.sort, sortStep(), seconds: 1.6));
  test('DENGE görsel yakalama',
      () => _capture(GameKind.balance, balanceStep()));
  test('SAVUN görsel yakalama',
      () => _capture(GameKind.defend, defendStep(), seconds: 2.1));
  test('RİTİM görsel yakalama',
      () => _capture(GameKind.rhythm, rhythmStep(), seconds: 2));
  test('RENK KAPI görsel yakalama',
      () => _capture(GameKind.colorGate, colorGateStep(), seconds: 2.2));
  test('NEON TEMİZLİK görsel yakalama',
      () => _capture(GameKind.neonClean, neonCleanStep(), seconds: 1.8));
  test('UZUN KARANLIK görsel yakalama',
      () => _capture(GameKind.darkHole, darkHoleStep(), seconds: 2));
  test('HEXA NEON görsel yakalama',
      () => _capture(GameKind.hexaMerge, hexaStep()));
  test('PİN SIRRI görsel yakalama',
      () => _capture(GameKind.pinRoute, pinStep(), seconds: 1.8));
  test('NEON AKIŞ görsel yakalama',
      () => _capture(GameKind.flowLink, flowStep(), seconds: 1.6));
  test('ZAMAN KIRICI görsel yakalama',
      () => _capture(GameKind.timeFreeze, freezeStep()));
  test('YERÇEKİMİ KAPISI görsel yakalama',
      () => _capture(GameKind.gravityFlip, gravityStep(), seconds: 1.8));
  test('KATAMARİ ROLL görsel yakalama',
      () => _capture(GameKind.katamariRoll, rollStep(), seconds: 2));
  test('KRİSTAL KESİK görsel yakalama',
      () => _capture(GameKind.crystalCut, crystalStep(), seconds: 1.6));
  test('YIKIM EKİBİ görsel yakalama',
      () => _capture(GameKind.wreckingCrew, wreckStep(), seconds: 2.1));
  test('DÜĞÜM ÇÖZ görsel yakalama',
      () => _capture(GameKind.untangle, knotStep(), seconds: 1.6));
  test('YANKI görsel yakalama',
      () => _capture(GameKind.echo, echoStep(), seconds: 2));
  test('IŞIK HUZMESİ görsel yakalama',
      () => _capture(GameKind.lightBeam, beamStep()));
  test('AYNA İKİZ görsel yakalama',
      () => _capture(GameKind.mirrorTwins, twinsStep(), seconds: 1.6));
}
