/// Becerili oyuncu botları (G3 kazanılabilirlik): "ustalaşmış oyuncu" her
/// karede çağrılır ve oyunun kendi kazanç koşulunu gerçek girdiyle sağlar.
///
/// Bir türe bot eklemek onu G3 kapısına alır: `kSkillBotKinds` üzerinden
/// kalite kapıları testi botu olan her türde "bot ilk ve son bölümde kazanır"
/// bekler. Botlar yalnız oyunun public durumunu okur, iç durumu kurcalamaz.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart' show Offset;
import 'package:stack_tower_game/game/kinds/catcher_game.dart';
import 'package:stack_tower_game/game/kinds/color_gate_game.dart';
import 'package:stack_tower_game/game/kinds/defend_game.dart';
import 'package:stack_tower_game/game/kinds/rhythm_game.dart';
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
];

/// Konum önemsiz türlerde dokunma noktası (ekran ortası).
const Offset _tap = Offset(196, 422);

const double _dt = 1 / 60;

/// [level] bölümünün hızıyla kurulan bot (YILDIZ AVCISI sepet hızını kullanır).
SkillBot? skillBotFor(GameKind kind, {int level = 0}) => switch (kind) {
      GameKind.catcher => _catcherBot(levelDef(level).speed),
      GameKind.ring => _ringBot,
      GameKind.rhythm => _rhythmBot,
      GameKind.defend => _defendBot,
      GameKind.colorGate => _colorGateBot(),
      _ => null,
    };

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
    const bandLow = 400.0;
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
          if (!g.ballXOverlap(target.baseX + ox, target.baseX + ox + target.winW)) {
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
    for (var wait = 0; wait <= 48; wait += 2) {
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
