/// Becerili oyuncu botları (G3 kazanılabilirlik): "ustalaşmış oyuncu" her
/// karede çağrılır ve oyunun kendi kazanç koşulunu gerçek girdiyle sağlar.
///
/// Bir türe bot eklemek onu G3 kapısına alır: `kSkillBotKinds` üzerinden
/// kalite kapıları testi botu olan her türde "bot ilk ve son bölümde kazanır"
/// bekler. Botlar yalnız oyunun public durumunu okur, iç durumu kurcalamaz.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart' show Color, Offset, Rect;
import 'package:stack_tower_game/game/kinds/catcher_game.dart';
import 'package:stack_tower_game/game/kinds/chain_game.dart';
import 'package:stack_tower_game/game/kinds/color_gate_game.dart';
import 'package:stack_tower_game/game/kinds/color_mix_game.dart';
import 'package:stack_tower_game/game/kinds/defend_game.dart';
import 'package:stack_tower_game/game/kinds/encircle_game.dart';
import 'package:stack_tower_game/game/kinds/launch_game.dart';
import 'package:stack_tower_game/game/kinds/merge_game.dart';
import 'package:stack_tower_game/game/kinds/rot_fit_game.dart';
import 'package:stack_tower_game/game/kinds/rhythm_game.dart';
import 'package:stack_tower_game/game/kinds/stack_game.dart';
import 'package:stack_tower_game/game/kinds/wrecking_crew_game.dart';
import 'package:stack_tower_game/game/kinds/ring_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

typedef SkillBot = void Function(MiniGame g, int tick);

/// Botu olan türler (G3 kapısı bunlar için bağlayıcı).
const List<GameKind> kSkillBotKinds = [
  GameKind.catcher,
  GameKind.ring,
  GameKind.rhythm,
  GameKind.defend,
  GameKind.colorGate,
  GameKind.launch,
  GameKind.merge,
  GameKind.chain,
  GameKind.colorMix,
  GameKind.encircle,
  GameKind.rotFit,
  GameKind.wreckingCrew,
  GameKind.stack,
];

/// Konum önemsiz türlerde dokunma noktası (ekran ortası).
const Offset _tap = Offset(196, 422);

const double _dt = 1 / 60;

/// [level] bölümünün hızıyla kurulan bot (YILDIZ AVCISI sepet hızını,
/// FIRLAT nişan hızını kullanır).
SkillBot? skillBotFor(GameKind kind, {int level = 0}) => switch (kind) {
      GameKind.catcher => _catcherBot(levelDef(level).speed),
      GameKind.ring => _ringBot,
      GameKind.rhythm => _rhythmBot,
      GameKind.defend => _defendBot,
      GameKind.colorGate => _colorGateBot(),
      GameKind.launch => _launchBot(levelDef(level).speed),
      GameKind.merge => _mergeBot,
      GameKind.chain => _chainBot,
      GameKind.colorMix => _mixBot,
      GameKind.encircle => _encircleBot,
      GameKind.rotFit => _fitBot,
      GameKind.wreckingCrew => _wreckBot,
      GameKind.stack => _stackBot(),
      _ => null,
    };

/// BİRLEŞTİR: değerce eşit iki karoyu GERÇEK hücre koordinatına dokunarak
/// birleştirir (tahta yerleşimini oyunun `boardRect`'inden okur).
void _mergeBot(MiniGame g0, int tick) {
  final r = g0 as MergeGame;
  if (r.isOver || tick % 6 != 0) return;
  Offset center(int i) {
    final b = r.boardRect;
    final cw = b.width / MergeGame.cols, ch = b.height / MergeGame.rows;
    return Offset(b.left + (i % MergeGame.cols + 0.5) * cw,
        b.top + (i ~/ MergeGame.cols + 0.5) * ch);
  }

  final sel = r.selectedForTest;
  if (sel != null) {
    r.onTap(center(sel)); // seçimi bırak
    return;
  }
  final grid = r.gridForTest;
  for (var a = 0; a < grid.length; a++) {
    for (var b = a + 1; b < grid.length; b++) {
      final v = grid[a];
      if (v == null || v != grid[b]) continue;
      r.onTap(center(a));
      r.onTap(center(b));
      return;
    }
  }
}

/// FIRLAT: basılı tut (şarj) → bırak. Şarjlıyken her karede "şimdi bırakırsam
/// mermi bir hedefe düşer mi" balistiğini ileri siper (yerçekimi + duvar
/// sekmesi); isabet varsa bırakır. Boşta iken kısa ileri aramayla şarja
/// başlama anını seçer; şanssız süpürüşte şarjı iptal eder (mermi harcamaz).
/// Uçuştaki mermilerin öngörülen isabet hedefleri ayrılır: art arda atış.
SkillBot _launchBot(double speed) {
  var holdFrames = 0;
  final pendingIdx = <int>[]; // uçuştaki mermilerin öngörülen isabet hedefi
  final pendingK = <int>[]; // ve isabete kalan kare
  return (MiniGame g0, int tick) {
    final g = g0 as LaunchGame;
    if (g.isOver || g.shotsLeft <= 0) return;
    for (var i = pendingK.length - 1; i >= 0; i--) {
      if (--pendingK[i] <= 0) {
        pendingK.removeAt(i);
        pendingIdx.removeAt(i);
      }
    }
    if (g.charging) {
      holdFrames++;
      if (_launchHits(g, g.aim, g.power, pendingIdx) case (true, var idx, var k)) {
        pendingIdx.add(idx);
        pendingK.add(k * 3 + 30); // ağır çekim (kombo) mermiyi 2,5× yavaşlatır
        g.onRelease(_tap);
      } else if (holdFrames > 45) {
        g.onHoldCancel();
      }
      return;
    }
    // başlama anı: bundan sonraki karelerde bırakma isabeti var mı?
    // (pahalı ileri arama → 3 karede bir)
    if (tick % 3 != 0) return;
    final base = 0.9 + speed * 0.35; // nişan hızı (şarjda %55)
    var t = g.time, charge = 0.0, aim = g.aim;
    for (var k = 0; k < 45; k++) {
      t += _dt;
      charge = math.min(1, charge + _dt * 1.6);
      aim = -math.pi / 2 + math.sin(t * base * 0.55) * 1.05;
      if (charge >= 0.08 && _launchHits(g, aim, charge, pendingIdx).$1) {
        g.onHoldStart(_tap);
        holdFrames = 0;
        return;
      }
    }
  };
}

/// [aim] yönünde [power] gücüyle atılan mermi vurulmamış bir hedefe düşer mi?
/// Dönen: (isabet, hedef sırası, isabete kadar geçen kare).
(bool, int, int) _launchHits(LaunchGame g, double aim, double power, List<int> skip) {
  final speed = (520 + 620 * power) * g.scale;
  final grav = 900 * g.scale;
  var x = g.w / 2, y = g.h - 110 * g.scale;
  var vx = math.cos(aim) * speed, vy = math.sin(aim) * speed;
  final targets = g.targetsForTest;
  for (var k = 0; k < 240; k++) {
    vy += grav * _dt;
    x += vx * _dt;
    y += vy * _dt;
    if (x < 0) {
      x = -x;
      vx = -vx * 0.72;
    } else if (x > g.w) {
      x = 2 * g.w - x;
      vx = -vx * 0.72;
    }
    if (y > g.h + 60 || x < -80 || x > g.w + 80) break;
    // yalnız MERKEZDEN isabet say: kenardan ısıran atışlar gerçek uçuşun
    // adım farkıyla (ağır çekimde dt değişir) kaçabilir
    for (var i = 0; i < targets.length; i++) {
      final t = targets[i];
      if (t.hit || skip.contains(i)) continue;
      final dx = t.x - x, dy = t.y - y;
      final core = t.r * 0.5;
      if (dx * dx + dy * dy <= core * core) return (true, i, k);
    }
  }
  return (false, -1, 0);
}

/// REN KAPI: kamera kendiliğinden akar; bot sıradaki kapı için "zıplarsam
/// kesişim anında pencere topu kapsıyor mu" sorusunu ileri tarar ve en erken
/// güvenli zıplama anını seçer. Mevcut yörünge zaten güvenliyse dokunmaz.
/// Parametreleri (zıplama hızı, yerçekimi, tırmanış) oyunun public durumundan
/// öğrenir — iç durumu kurcalamaz, yalnız gerçek dokunuşla oynar.
SkillBot _colorGateBot() {
  double? jumpV, grav, climb;
  var lastVy = 0.0, lastScroll = 0.0;
  return (MiniGame g0, int tick) {
    final g = g0 as ColorGateGame;
    if (g.isOver) return;
    // öğrenme: yerçekimi = vy artışı (zıplama/sekmme kareleri hariç), tırmanış = scroll azalışı
    if (tick > 0) {
      final a = (g.vy - lastVy) / _dt;
      if (a > 100 && a < 5000) grav = a;
      final c = (lastScroll - g.scroll) / _dt;
      if (c > 1) climb = c;
    }
    lastVy = g.vy;
    lastScroll = g.scroll;
    if (jumpV == null || grav == null || climb == null) {
      // örnek zıplama: ilk kapı ~4 sn uzakta (güvenli)
      if (tick == 5) {
        g.onTap(_tap);
        jumpV = g.vy;
      }
      return;
    }
    Gate? gate;
    for (final x in g.gates) {
      if (!x.passed) {
        gate = x;
        break;
      }
    }
    final target = gate;
    if (target == null) return;
    final screenY = target.y - g.scroll;
    final floor = g.h - g.ballR, ceil = 96 * g.scale;

    // bir kare fizik adımı (zemin sekmesi ve tavan dahil)
    (double, double) step(double y, double v) {
      v += grav! * _dt;
      y += v * _dt;
      if (y > floor) {
        y = floor;
        v = jumpV! * 0.62; // zemin sekmesi (oyun sabiti)
      }
      if (y < ceil) {
        y = ceil;
        v = 0;
      }
      return (y, v);
    }

    // havada tutma: tepe noktasında (ya da [bandLow] üstünde düşerken) yeniden
    // it → top [bandLow - zıplama, bandLow] bandında asılı kalır
    const bandLow = 320.0;
    void hover() {
      if (g.vy > -120 && (g.ballY > bandLow || g.vy > 0)) g.onTap(_tap);
    }

    // girdisiz sürdürülünce kesişim bandının TAMAMI pencere içinde mi?
    // [t0]: simülasyonun başladığı kare ofseti (bekleme sonrası için).
    bool laneSafe(double y, double v, int t0) {
      var inBand = false;
      for (var k = 0; k < 420; k++) { // 7 sn: asılı banttan bırakınca kesişim zeminde ~5 sn sonra
        (y, v) = step(y, v);
        final t = (t0 + k + 1) * _dt;
        final lineY = screenY + climb! * t;
        if (lineY > g.h + 80) break;
        if ((lineY - y).abs() <= g.ballR + 7) {
          final ox = target.offset(g.time + t);
          // oyunun kesişim kuralından 5 px içeride: kenar vuruşu riski yok
          final c = target.baseX + ox + target.winW / 2;
          if ((c - g.w / 2).abs() > target.winW / 2 + 0.7 * g.ballR - 5) {
            return false;
          }
          inBand = true;
        } else if (inBand) {
          break; // bandı güvenli geçti
        }
      }
      return inBand;
    }

    (double, double) coast(int frames) {
      var y = g.ballY, v = g.vy;
      for (var k = 0; k < frames; k++) {
        (y, v) = step(y, v);
      }
      return (y, v);
    }

    // Her karede: bırakınca (girdisiz) kesişim bandı güvenli mi? Güvenliyse
    // dokunma — top düşer, çizgi onu uygun anda yakalar (zeminde ~5 sn sonra).
    final (cy, cv) = coast(1);
    if (laneSafe(cy, cv, 1)) return;
    // son çare: en erken güvenli zıplama anı
    for (var wait = 0; wait <= 48; wait++) {
      final (y, _) = coast(wait);
      if (laneSafe(y, jumpV!, wait)) {
        if (wait == 0) {
          g.onTap(_tap);
        }
        return;
      }
    }
    // güvenli an yok: havada tut (hazırlık) — çizgi yaklaşana dek bekle; asılı
    // bantta bırakma seçeneği her an hazırdır.
    hover();
  };
}

double _angDist(double a, double b) {
  var d = (a - b).abs() % (2 * math.pi);
  if (d > math.pi) d = 2 * math.pi - d;
  return d;
}

/// YILDIZ AVCISI: sepet tek boyutta hareket ettiği için her karede iki
/// seçeneği (sürdür / dokun) 1,5 sn ileri simüle etmek kesin öngörü verir.
/// Bot iyisi açıkça daha iyiyse dokunur (titreşimi önlemek için eşik ve soğuma).
SkillBot _catcherBot(double speed) {
  var cooldown = 0;
  return (MiniGame g0, int tick) {
    final g = g0 as CatcherGame;
    if (cooldown > 0) {
      cooldown--;
      return;
    }
    final stay = _catchRollout(g, speed, flip: false);
    final flip = _catchRollout(g, speed, flip: true);
    if (flip > stay + 1.5) {
      g.onTap(_tap);
      cooldown = 5;
    }
  };
}

/// Sepet seçeneğinin 1,5 sn'lik sonucu: yakalanan yıldız +, bomba çarpması −.
double _catchRollout(CatcherGame g, double speed, {required bool flip}) {
  final top = g.h - 92 * g.scale;
  final v = 260 * g.scale * (0.8 + speed * 0.25);
  var x = g.basketX;
  var dir = flip ? -g.dir : g.dir;
  final xs = [for (final it in g.items) it.x];
  final ys = [for (final it in g.items) it.y];
  final vy = [for (final it in g.items) it.vy];
  final rs = [for (final it in g.items) it.r];
  final bombs = [for (final it in g.items) it.bomb];
  const dt = 1 / 60, steps = 90;
  var score = 0.0;
  for (var s = 0; s < steps; s++) {
    x += dir * v * dt;
    if (x > g.w - g.basketW / 2) {
      x = g.w - g.basketW / 2;
      dir = -1;
    } else if (x < g.basketW / 2) {
      x = g.basketW / 2;
      dir = 1;
    }
    for (var i = 0; i < ys.length; i++) {
      if (ys[i].isNaN) continue; // yakalandı
      ys[i] += vy[i] * dt;
      if (ys[i] + rs[i] < top || ys[i] - rs[i] > top + g.basketH) continue;
      final dx = (xs[i] - x).abs();
      if (bombs[i] && dx <= g.basketW / 2 + rs[i] * 0.5) return -1000 + score;
      if (!bombs[i] && dx <= g.basketW / 2 + rs[i] * 0.4) {
        score += 10 + (steps - s) * 0.05; // erken yakalama hafif bonus
        ys[i] = double.nan;
      }
    }
  }
  return score;
}

/// İşaretçi hedef dilimin ortasındayken dokun.
void _ringBot(MiniGame g0, int tick) {
  final r = g0 as RingGame;
  final center = r.targetStart + r.targetWidth / 2;
  if (_angDist(r.angle, center) <= r.targetWidth * 0.25) r.onTap(_tap);
}

/// Bir nota vuruş çizgisinin payında iken dokun.
void _rhythmBot(MiniGame g0, int tick) {
  final r = g0 as RhythmGame;
  for (final n in r.notes) {
    if ((n.y - r.lineY).abs() <= r.tolY * 0.4) {
      r.onTap(_tap);
      return;
    }
  }
}

/// Dalga çekirdeğin menziline girmeden kalkanı kaldır (soğuma varken bekle).
void _defendBot(MiniGame g0, int tick) {
  final r = g0 as DefendGame;
  if (r.cd > 0) return;
  for (final wv in r.waves) {
    final d = math.sqrt((wv.x - r.coreX) * (wv.x - r.coreX) +
        (wv.y - r.coreY) * (wv.y - r.coreY));
    if (d <= r.cutR * 0.9) {
      r.onTap(_tap);
      return;
    }
  }
}

/// KULE: süzülen blok, alttaki bloğun tam üstüne gelince dokun (tek düğme).
/// Hız kare başına ~10 px'e çıkabildiği için "adımın yarısından yakın" en
/// yakın karede bırakır (adımı önceki kareden ölçer).
SkillBot _stackBot() {
  Object? prevM;
  var prevX = 0.0;
  return (MiniGame g0, int tick) {
    final g = g0 as StackGame;
    if (g.isOver || !g.acceptsInput) return;
    final e = g.engine;
    final m = e.moving;
    final blocks = e.blocks;
    if (m == null || blocks.isEmpty) return;
    if (!identical(prevM, m)) {
      prevM = m;
      prevX = m.x;
      return;
    }
    final step = (m.x - prevX).abs();
    prevX = m.x;
    final top = blocks.last;
    if ((m.x - top.x).abs() <= step / 2 + 0.5) g.onTap(_tap);
  };
}

/// ZİNCİR: küreler kümelenip tordanınca (dolgu ≥ kChainLit) en çok tordanmış
/// komşuya sahip küreye vurur; küme yeterince yoğun değilse bekler.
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

/// RENK LABI: şişedeki damlalara en iyi tamamlayıcı diziyi (0–3 damla) kaba
/// kuvvetle bulur, uygular, sonra kontrole basar.
Color _mix(List<int> idx) {
  var r = 0.0, g = 0.0, b = 0.0;
  for (final i in idx) {
    r += kMixSources[i].r;
    g += kMixSources[i].g;
    b += kMixSources[i].b;
  }
  return Color.from(alpha: 1, red: r / idx.length, green: g / idx.length, blue: b / idx.length);
}

int _pow4(int n) => const [1, 4, 16, 64][n];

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

/// ÇEVRELE: yalnız kendi rengindeki noktaları içeren en büyük kare çemberi
/// bulup çevresine sürükleyerek çember çizer.
Rect? _pureSquare(EncircleGame g, {int minCount = 1}) {
  final f = g.field;
  Rect? best;
  var bestN = minCount - 1;
  for (final c in g.dots) {
    for (final r in const [32.0, 46.0, 62.0]) {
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

void _encircleBot(MiniGame g0, int tick) {
  final g = g0 as EncircleGame;
  if (g.isOver || g.drawing || tick % 10 != 0) return;
  final r = _pureSquare(g);
  if (r == null) return;
  g.onDragStart(r.topLeft);
  for (final p in [r.topRight, r.bottomRight, r.bottomLeft, r.topLeft]) {
    g.onDragMove(p);
  }
  g.onDragEnd();
}

/// DÖNDÜR-GEÇ: biçim deliğin yöneliminde değilken sağa dokunur.
void _fitBot(MiniGame g0, int tick) {
  final g = g0 as RotFitGame;
  if (tick % 3 != 0 || !g.acceptsInput) return;
  if (g.rot != g.holeRot) g.onTap(g.rightTap);
}

/// YIKIM EKİBİ: kulenin en altındaki, sapana en yakın duran bloğa balistik
/// çözümle ateş eder; her şey yerleşince yeniden nişan alır.
Offset? _launchTo(Offset from, Offset to, double v0, double grav) {
  final dx = to.dx - from.dx, dy = to.dy - from.dy;
  final v2 = v0 * v0;
  final disc = v2 * v2 - grav * (grav * dx * dx + 2 * dy * v2);
  if (disc < 0 || dx <= 0) return null;
  final theta = math.atan((v2 - math.sqrt(disc)) / (grav * dx));
  return Offset(v0 * math.cos(theta), -v0 * math.sin(theta));
}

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
  // geriye çek → bırak (gerçek sürükleme)
  final start = Offset(g.w * 0.5, g.h * 0.5);
  final end = start - v / kWreckPullK;
  g.onDragStart(start);
  for (var k = 1; k <= 4; k++) {
    g.onDragMove(Offset.lerp(start, end, k / 4)!);
  }
  g.onDragEnd();
}
