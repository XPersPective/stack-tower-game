/// Her türden taze oyun kuran fabrika (denetim ve kalite kapıları için).
///
/// Motorlar PlayScreen'e gerek duymadan doğrudan kurulur: `resize` →
/// `start(levelDef(i))` → sahte host. Kapılar antolojinin tamamını aynı
/// kalıpla gezdiği için buradaki switch GameKind.values'i eksiksiz kapsamalı
/// (kapı testi bunu doğrular).
library;

import 'package:stack_tower_game/game/kinds/balance_game.dart';
import 'package:stack_tower_game/game/kinds/catcher_game.dart';
import 'package:stack_tower_game/game/kinds/chain_game.dart';
import 'package:stack_tower_game/game/kinds/color_gate_game.dart';
import 'package:stack_tower_game/game/kinds/color_mix_game.dart';
import 'package:stack_tower_game/game/kinds/defend_game.dart';
import 'package:stack_tower_game/game/kinds/echo_game.dart';
import 'package:stack_tower_game/game/kinds/encircle_game.dart';
import 'package:stack_tower_game/game/kinds/flow_link_game.dart';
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
import 'package:stack_tower_game/game/kinds/rot_fit_game.dart';
import 'package:stack_tower_game/game/kinds/sort_game.dart';
import 'package:stack_tower_game/game/kinds/stack_game.dart';
import 'package:stack_tower_game/game/kinds/time_freeze_game.dart';
import 'package:stack_tower_game/game/kinds/untangle_game.dart';
import 'package:stack_tower_game/game/kinds/wrecking_crew_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'kind_kit.dart';

/// Denetim boyutu (Pixel 7 benzeri): tüm ölçümler bu boyutta yapılır.
const double kGateW = 392, kGateH = 844;

MiniGame createKind(GameKind k) => switch (k) {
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
      GameKind.encircle => EncircleGame(),
      GameKind.chain => ChainGame(),
      GameKind.pinRoute => PinRouteGame(),
      GameKind.flowLink => FlowLinkGame(),
      GameKind.timeFreeze => TimeFreezeGame(),
      GameKind.rotFit => RotFitGame(),
      GameKind.katamariRoll => KatamariRollGame(),
      GameKind.colorMix => ColorMixGame(),
      GameKind.wreckingCrew => WreckingCrewGame(),
      GameKind.untangle => UntangleGame(),
      GameKind.echo => EchoGame(),
      GameKind.lightBeam => LightBeamGame(),
      GameKind.mirrorTwins => MirrorTwinsGame(),
    };

/// Türü [level] bölümünde kurulmuş, oynamaya hazır döndürür.
MiniGame freshKind(GameKind kind, int level,
    {MiniGameHost? host, double w = kGateW, double h = kGateH}) {
  final g = createKind(kind);
  g.resize(w, h);
  g.start(levelDef(level), host: host ?? KitHost());
  return g;
}

/// Türün ilk ve son bölümü: kapılar her ikisinde de ölçülür (hedef
/// ölçeklenmesi son bölümde bozulabilir).
List<(String, int)> endsOf(GameKind kind) => [
      ('ilk', firstLevelOf(kind)),
      ('son', lastLevelOf(kind)),
    ];
