/// IŞIK HUZMESİ — Light Beam (PB-045, DESIGN-20GAMES #15).
///
/// Monument Valley prestiji, tek dokunuş: kaynak ışık huzmesi sağa akar;
/// AYNALARA dokun → yön değiştir (/ ⇄ \); huzmeyi HEDEF KRİSTALINE ulaştır.
/// Düzenler ÇÖZÜLEBİLİR üretilir (çözüm yolu önce oymulur, aynalar tam
/// yerleştirilir, kalanı süs aynası). Dokunma bütçesi bitince kayıp.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

class Mirror {
  final int cell; // r*cols+c
  bool slash; // true: /  false: \
  Mirror(this.cell, this.slash);
}

class LightBeamGame implements MiniGame {
  @override
  GameKind get kind => GameKind.lightBeam;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  int rows = 5, cols = 6;
  late List<Mirror> mirrors;
  int sourceCell = 0; // sol kenar hücresi
  int targetCell = 0;
  final List<int> beamCells = []; // canlı huzme yolu (render)

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1, _budget = 0;
  int _stage = 0;
  int _refill = 8; // sahnenin hamle bütçesi (kalkan yeniler)
  bool _over = false;
  bool _reached = false;
  double time = 0, flash = 0, shake = 0;

  @override
  int get score => _score;
  @override
  int get target => _def.target;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  /// Tahta oyun bandında (HUD ↔ ufuk) ortalanır; soldaki kaynak prizmasına pay.
  double get cell => math.min((w - 64 * scale) / cols, (h - 250 * scale) / rows);
  double get boardX => (w - cols * cell) / 2 + 8 * scale;
  double get boardY => 100 * scale + math.max(0.0, (h - 260 * scale - rows * cell) / 2);

  @override
  void resize(double vw, double vh) {
    w = math.max(300, vw);
    h = math.max(480, vh);
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
  }

  @override
  void start(LevelDef def,
      {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    _host = host;
    _score = 0;
    _perfects = 0;
    _combo = 0;
    _shields = shields;
    _over = false;
    _reached = false;
    time = 0;
    flash = 0;
    shake = 0;
    _stage = 0;
    _newPuzzle();
    host.playSound('start');
  }

  Offset _rcOf(int cell) => Offset((cell % cols).toDouble(), (cell ~/ cols).toDouble());

  /// Çözülebilir üretim (PB-048'de baştan yazıldı).
  /// 1. Kaynaktan sağa akan bir yol rastgele dönüşlerle oymulur (sağa → dikey →
  ///    sağa ...), dönüş hücrelerine YÖNÜNİ koruyan aynalar konur (en az 2 dönüş).
  /// 2. Yol dışına 2 süs ayna eklenir (tuzak).
  /// 3. KARIŞTIRILIR: en az 2 çözüm aynası çevrilir ve huzmenin hedefe
  ///    ULAŞMADIĞI doğrulanır. Oyun böylece "çözülmüş doğmuyor".
  /// Ayna kuralı: '/' gelen yönü (dx,dy) → (-dy,-dx), '\' (dx,dy) → (dy,dx) yapar.
  void _newPuzzle() {
    rows = _def.speed >= 2.2 ? 6 : 5;
    cols = 6;
    final rnd = math.Random(_def.i * 13 + _stage * 97 + 7);
    List<Mirror>? solution;
    Set<int> pathCells = {};
    for (var attempt = 0; attempt < 120 && solution == null; attempt++) {
      final path = <int>[];
      final turns = <Mirror>[];
      var r = rnd.nextInt(rows), c = 0;
      var dir = const Offset(1, 0);
      path.add(r * cols);
      final maxSteps = cols + rows * 2 + rnd.nextInt(3);
      for (var steps = 0; steps < maxSteps; steps++) {
        final canTurn = steps > 0 && (dir.dx == 1 ? c + 1 < cols : true);
        if (canTurn && rnd.nextDouble() < (dir.dx == 1 ? 0.3 : 0.5)) {
          final Offset d;
          if (dir.dx == 1) {
            final up = r == rows - 1 || (r > 0 && rnd.nextBool());
            d = up ? const Offset(0, -1) : const Offset(0, 1);
          } else {
            d = const Offset(1, 0);
          }
          turns.add(Mirror(r * cols + c, _slashFor(dir, d)));
          dir = d;
        }
        final nr = r + dir.dy.toInt(), nc = c + dir.dx.toInt();
        if (nc < 0 || nc >= cols || nr < 0 || nr >= rows) break;
        r = nr;
        c = nc;
        path.add(r * cols + c);
        if (dir.dx == 1 && c >= cols - 2 && turns.isNotEmpty &&
            rnd.nextDouble() < 0.6) {
          break;
        }
      }
      final cells = path.toSet();
      if (turns.length < 2 || path.length < 5 || cells.length != path.length) {
        continue;
      }
      mirrors = turns;
      sourceCell = path.first;
      targetCell = path.last;
      solution = turns;
      pathCells = cells;
    }
    if (solution == null) {
      // son çare: sabit iki dönüşlü yol (sağa → aşağı → sağa)
      mirrors = [Mirror(cols + 2, false), Mirror(3 * cols + 2, false)];
      sourceCell = cols;
      targetCell = 3 * cols + cols - 1;
      solution = mirrors;
      pathCells = {sourceCell, targetCell, cols + 2, 3 * cols + 2};
    }
    // süs aynaları: yol dışı hücrelere (çözümü etkilemez, tuzak olur)
    for (var d = 0; d < 2; d++) {
      final cell = rnd.nextInt(rows * cols);
      if (pathCells.contains(cell)) continue;
      if (mirrors.any((m) => m.cell == cell)) continue;
      mirrors.add(Mirror(cell, rnd.nextBool()));
    }
    // karıştır
    final solved = [for (final m in solution) m.slash];
    final order = [for (var i = 0; i < solution.length; i++) i]..shuffle(rnd);
    final flips = math.min(
        solution.length, 2 + rnd.nextInt(math.max(1, solution.length - 1)));
    for (var i = 0; i < flips; i++) {
      final m = solution[order[i]];
      m.slash = !m.slash;
    }
    _trace();
    for (var i = 0; i < solution.length && beamCells.contains(targetCell); i++) {
      if (solution[i].slash == solved[i]) solution[i].slash = !solution[i].slash;
      _trace();
    }
    _refill = math.max(8, 4 + flips * 3);
    _budget = _refill;
  }

  /// [v] gelen yönünden [d] yönüne çeviren ayna '/' ise true.
  bool _slashFor(Offset v, Offset d) => d.dy == -v.dx && d.dx == -v.dy;

  /// Huzmeyi simüle et: beamCells'i doldur.
  void _trace() {
    beamCells.clear();
    var pos = _rcOf(sourceCell);
    var dir = const Offset(1, 0);
    for (var step = 0; step < 60; step++) {
      pos += dir;
      if (pos.dx < 0 || pos.dx >= cols || pos.dy < 0 || pos.dy >= rows) break;
      final cell = pos.dy.toInt() * cols + pos.dx.toInt();
      beamCells.add(cell);
      final m = mirrors.where((m) => m.cell == cell).toList();
      if (m.isNotEmpty) {
        final slash = m.first.slash;
        // '/' : (1,0)→(0,-1); '\' : (1,0)→(0,1) ...
        dir = slash
            ? Offset(-dir.dy, -dir.dx)
            : Offset(dir.dy, dir.dx);
      }
      if (cell == targetCell) break;
    }
  }

  @override
  void onTap(Offset local) {
    if (_over) return;
    final cCol = ((local.dx - boardX) / cell).floor();
    final cRow = ((local.dy - boardY) / cell).floor();
    if (cCol < 0 || cCol >= cols || cRow < 0 || cRow >= rows) return;
    // PB-048: tahtadaki HER dokunuş bir hamledir (boş hücre dahil) — boş
    // hücrenin bedava olması rastgele dokunuşla çözmeyi mümkün kılıyordu.
    _budget--;
    final cellIdx = cRow * cols + cCol;
    final m = mirrors.where((mm) => mm.cell == cellIdx).toList();
    _host?.haptic(4);
    if (m.isNotEmpty) {
      m.first.slash = !m.first.slash;
      _host?.playSound('pop');
      _trace();
    }
    if (beamCells.contains(targetCell)) {
      _solved();
    } else if (_budget <= 0) {
      _outOfMoves();
    }
  }

  /// Hamle bitti: kalkan varsa bütçe yenilenir, yoksa kayıp.
  void _outOfMoves() {
    if (_shields > 0) {
      _shields--;
      _budget = _refill;
      flash = 0.3;
      _combo = 0;
      _host?.playSound('shield');
      _host?.haptic(25);
      return;
    }
    _over = true;
    _combo = 0;
    _host?.playSound('lose');
    _host?.haptic(50);
    _host?.onEvent('lose', data: {'points': _score});
  }

  void _solved() {
    _score += 10 + _stage * 2;
    _combo++;
    if (_budget >= 5) _perfects++;
    _stage++;
    flash = 0.25;
    _host?.playSound('perfect', combo: _combo);
    _host?.haptic(15);
    if (_def.target > 0 && _score >= _def.target) {
      _win();
      return;
    }
    _newPuzzle();
  }

  void _win() {
    _over = true;
    _reached = true;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  /// Test kancaları.
  int get budgetForTest => _budget;
  /// Test: aynalar doğrudan değiştirildikten sonra huzmeyi yeniden izle.
  void retraceForTest() => _trace();
  /// Test kancası: kalkan sayısı.
  void setShieldsForTest(int n) => _shields = n;
  int get stageForTest => _stage;
  List<Mirror> get mirrorsForTest => mirrors;
  List<int> get beamForTest => beamCells;

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    flash = math.max(0, flash - dt * 3);
  }

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  /* ----------------------------- render ----------------------------- */

  @override
  void render(Canvas canvas, Size size) {
    // ilk kare resize'tan önce gelebilir — w/h=0 iken çizim NaN üretir
    if (w <= 0 || h <= 0) return;
    final theme = _def.theme;
    final bgRect = Offset.zero & size;
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);

    canvas.save();
    // tahta çerçevesi + ızgara
    final board = Rect.fromLTWH(boardX, boardY, cols * cell, rows * cell);
    canvas.drawRRect(
        RRect.fromRectAndRadius(board.inflate(8 * scale), Radius.circular(14 * scale)),
        Paint()
          ..color = const Color(0xFF0B1220).withValues(alpha: .28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(boardX + c * cell, boardY + r * cell,
            cell - 2, cell - 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.16)),
          Paint()
            ..color = Colors.white.withValues(alpha: .05)
            ..style = PaintingStyle.fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.16)),
          Paint()
            ..color = Colors.white.withValues(alpha: .13)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
      }
    }

    // huzme — canlı neon boru (darbelenen)
    if (beamCells.isNotEmpty) {
      final line = Path();
      final start = Offset(boardX - cell * 0.5,
          boardY + (sourceCell ~/ cols) * cell + cell / 2);
      line.moveTo(start.dx, start.dy);
      for (final cellIdx in beamCells) {
        final p = _rcOf(cellIdx);
        line.lineTo(boardX + p.dx * cell + cell / 2,
            boardY + p.dy * cell + cell / 2);
      }
      final pulse = 0.55 + 0.2 * math.sin(time * 6);
      canvas.drawPath(
          line,
          Paint()
            ..color = _hsl(theme.glow.toDouble(), 95, 65).withValues(alpha: .3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.34
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      canvas.drawPath(
          line,
          Paint()
            ..color = Colors.white.withValues(alpha: pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.12
            ..strokeCap = StrokeCap.round);
    }

    // kaynak prizması: soldan tahtaya ışık veren üçgen
    final src = Offset(boardX - cell * 0.30,
        boardY + (sourceCell ~/ cols) * cell + cell / 2);
    final pr = cell * 0.26;
    final prism = Path()
      ..moveTo(src.dx - pr * 0.9, src.dy - pr)
      ..lineTo(src.dx + pr * 0.8, src.dy)
      ..lineTo(src.dx - pr * 0.9, src.dy + pr)
      ..close();
    canvas.drawPath(prism, Paint()
      ..color = _hsl(theme.glow.toDouble(), 95, 70).withValues(alpha: .35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawPath(prism, Paint()
      ..shader = LinearGradient(
        colors: [Colors.white, _hsl(theme.glow.toDouble(), 90, 62)],
      ).createShader(prism.getBounds()));
    canvas.drawPath(prism, Paint()
      ..color = Colors.white.withValues(alpha: .8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4);

    // aynalar: kalın metal çubuk + topuz
    for (final m in mirrors) {
      final p = _rcOf(m.cell);
      final cx = boardX + p.dx * cell + cell / 2;
      final cy = boardY + p.dy * cell + cell / 2;
      final half = cell * 0.36;
      final a = m.slash ? Offset(cx - half, cy + half) : Offset(cx - half, cy - half);
      final b = m.slash ? Offset(cx + half, cy - half) : Offset(cx + half, cy + half);
      final bar = Rect.fromCircle(center: Offset(cx, cy), radius: half * 1.15);
      canvas.drawLine(a, b, Paint()
        ..color = const Color(0xFF8FD9FF).withValues(alpha: .45)
        ..strokeWidth = cell * 0.16
        ..strokeCap = StrokeCap.round);
      canvas.drawLine(a, b, Paint()
        ..strokeWidth = cell * 0.08
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: const [Color(0xFFE8F7FF), Color(0xFF7FB6E0)])
            .createShader(bar));
      canvas.drawCircle(Offset(cx, cy), cell * 0.05, Paint()..color = Colors.white);
    }

    // hedef kristal — huzme vardığında parlar
    final tp = _rcOf(targetCell);
    final tc = Offset(boardX + tp.dx * cell + cell / 2,
        boardY + tp.dy * cell + cell / 2);
    final lit = beamCells.contains(targetCell);
    final kr = cell * (lit ? 0.32 : 0.26);
    final crystal = Path()
      ..moveTo(tc.dx, tc.dy - kr)
      ..lineTo(tc.dx + kr * 0.7, tc.dy)
      ..lineTo(tc.dx, tc.dy + kr)
      ..lineTo(tc.dx - kr * 0.7, tc.dy)
      ..close();
    canvas.drawPath(crystal, Paint()
      ..color = (lit ? const Color(0xFFB9FFC9) : Colors.white).withValues(alpha: lit ? .5 : .12)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, lit ? 14 : 5));
    canvas.drawPath(crystal, Paint()
      ..shader = RadialGradient(
        colors: lit
            ? const [Color(0xFFFFFFFF), Color(0xFF7CFFB2)]
            : const [Color(0x99FFFFFF), Color(0x33FFFFFF)],
      ).createShader(crystal.getBounds()));
    canvas.drawPath(crystal, Paint()
      ..color = Colors.white.withValues(alpha: lit ? .95 : .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4);

    // dokunma bütçesi
    final maxB = _refill.toDouble();
    final bw = (cols * cell) * (_budget / maxB).clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(boardX, boardY + rows * cell + 12, cols * cell, 5),
          const Radius.circular(3)),
      Paint()..color = Colors.white.withValues(alpha: .1),
    );
    if (bw > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(boardX, boardY + rows * cell + 12, bw, 5),
            const Radius.circular(3)),
        Paint()
          ..color = _hsl(theme.glow.toDouble(), 90, 62)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    canvas.restore();
    if (flash > 0) {
      canvas.drawRect(bgRect,
          Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }
}

/// HSL yardımcısı.
Color _hsl(double hue, double sat, double light) =>
    HSLColor.fromAHSL(1, hue % 360, sat / 100, light / 100).toColor();
