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
];

/// Konum önemsiz türlerde dokunma noktası (ekran ortası).
const Offset _tap = Offset(196, 422);

/// [level] bölümünün hızıyla kurulan bot (YILDIZ AVCISI sepet hızını kullanır).
SkillBot? skillBotFor(GameKind kind, {int level = 0}) => switch (kind) {
      GameKind.catcher => _catcherBot(levelDef(level).speed),
      GameKind.ring => _ringBot,
      GameKind.rhythm => _rhythmBot,
      GameKind.defend => _defendBot,
      _ => null,
    };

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
