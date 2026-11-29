/// CEVRELE — PB-048: tam uygulama bekliyor (gecici yer tutucu).
library;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

class EncircleGame implements MiniGame, DragGame {
  @override
  GameKind get kind => GameKind.encircle;
  late LevelDef _def;
  final int _score = 0;
  final bool _over = false;
  final bool _reached = false;
  double time = 0;
  @override
  int get score => _score;
  @override
  int get target => _def.target;
  @override
  int get combo => 0;
  @override
  int get shieldsLeft => 1;
  @override
  bool get isOver => _over;

  @override
  void resize(double w, double h) {}

  @override
  void start(LevelDef def,
      {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    host.playSound('start');
  }

  @override
  void tick(double dt) => time += dt;

  @override
  void onTap(Offset local) {}

  @override
  void onDragStart(Offset local) {}

  @override
  void onDragMove(Offset local) {}

  @override
  void onDragEnd() {}

  @override
  void render(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    SceneKit.backdropFor(canvas, size, def: _def, time: time);
  }

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: 0, reached: _reached);
}
