/// NEON AKIŞ — Akış Bağlama (PB-042, DESIGN-20GAMES #14: Flow Free).
///
/// Flow Free DNA'sı tek-dokunuşla: renkli uç noktaya dokun (seç) → komşu
/// hücrelere dokunarak yolu uzat → karşı uç noktaya varınca kilitlenir.
/// Kesişme/hata: yol reddedilir (parmak izi neon akar). Hamle bütçesi
/// bitince kayıp; tüm çiftler bağlanınca kazanma. Bölmeler üretimde
/// ÇÖZÜLEBİLİR inşa edilir (gizli rastgele yol ilk önce oymulur).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

class FlowPair {
  final int color; // hue
  final int start, end; // hücre indeksleri (r*cols+c)
  bool done = false;
  FlowPair(this.color, this.start, this.end);
}

class FlowLinkGame implements MiniGame {
  @override
  GameKind get kind => GameKind.flowLink;

  late LevelDef _def;
  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;

  int rows = 5, cols = 5;
  late List<int> grid; // 0 boş; 1..N renk işgali
  late List<FlowPair> pairs;
  int? selPair; // seçili çift (yol aktif)
  final List<int> activePath = [];
  final List<List<int>> donePaths = [];

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1, _budget = 0;
  bool _over = false;
  bool _reached = false;
  double time = 0, shake = 0, flash = 0;

  // geometri
  double boardX = 0, boardY = 0, cell = 0;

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

  @override
  void resize(double vw, double vh) {
    w = math.max(300, vw);
    h = math.max(480, vh);
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    // Görsel yerleşim (kurallar aynı): tahta genişliğin %88'i, oyun bandında
    // (HUD altı ↔ ufuk çizgisi) DİKEY ORTALANIR; altında bütçe şeridi.
    final size = math.min(w * 0.88, h - 220 * scale);
    cell = size / cols;
    boardX = (w - size) / 2;
    final bandH = h * 0.8 - kBandTop;
    final groupH = size + 44 * scale;
    boardY = kBandTop + math.max(0.0, (bandH - groupH) / 2);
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
    shake = 0;
    flash = 0;
    selPair = null;
    activePath.clear();
    donePaths.clear();
    rows = cols = def.speed >= 2.2 ? 6 : 5;
    _budget = rows * cols * 3;
    _generate(def);
    resize(w, h);
    host.playSound('start');
  }

  bool _inb(int r, int c) => r >= 0 && r < rows && c >= 0 && c < cols;

  /// Çözülebilir üretim: her çift için rastgele kesintisiz yol OYULUR;
  /// uçlar yolun iki ucu olur → oyulan yol garantisi çözümü taşır.
  void _generate(LevelDef def) {
    final pairCount = (2 + def.speed).round().clamp(2, 4);
    final rnd = math.Random(def.i * 7 + def.stage * 131 + def.idx);
    for (var attempt = 0; attempt < 80; attempt++) {
      grid = List.filled(rows * cols, 0);
      final reserved = List.filled(rows * cols, 0); // çözüm rezervi (gizli)
      final ok = <FlowPair>[];
      var success = true;
      for (var p = 0; p < pairCount && success; p++) {
        final hueBase = (p * 87 + 10) % 360;
        final path = _carvePath(rnd, occupied: reserved);
        if (path == null || path.length < 3) {
          success = false;
          break;
        }
        for (final idx in path) {
          reserved[idx] = p + 1;
        }
        // grid: yalnız UÇLAR işaretli (çözüm yolu oyuncuya açık kalır)
        grid[path.first] = p + 1;
        grid[path.last] = p + 1;
        ok.add(FlowPair(hueBase, path.first, path.last));
      }
      if (success && ok.isNotEmpty) {
        pairs = ok;
        return;
      }
    }
    // son çare: 2 kısa sabit çift (çözülebilir — komşu satırlar)
    grid = List.filled(rows * cols, 0);
    pairs = [
      FlowPair(10, 0, 1),
      FlowPair(190, rows * cols - 2, rows * cols - 1),
    ];
    grid[0] = 1;
    grid[1] = 1;
    grid[rows * cols - 2] = 2;
    grid[rows * cols - 1] = 2;
  }

  /// Serbest hücrelerden rastgele kendi-kendi-kesişmeyen yol.
  List<int>? _carvePath(math.Random rnd, {required List<int> occupied}) {
    for (var tryStart = 0; tryStart < 24; tryStart++) {
      var r = rnd.nextInt(rows), c = rnd.nextInt(cols);
      if (occupied[r * cols + c] != 0) continue;
      final path = <int>[r * cols + c];
      final steps = 3 + rnd.nextInt(4);
      for (var s = 0; s < steps; s++) {
        final dirs = [
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ]..shuffle(rnd);
        var moved = false;
        for (final d in dirs) {
          final nr = r + d[0], nc = c + d[1];
          if (!_inb(nr, nc)) continue;
          final idx = nr * cols + nc;
          if (occupied[idx] != 0 || path.contains(idx)) continue;
          path.add(idx);
          r = nr;
          c = nc;
          moved = true;
          break;
        }
        if (!moved) break;
      }
      if (path.length >= 3) return path;
    }
    return null;
  }

  int _cellAt(Offset local) {
    final c = ((local.dx - boardX) / cell).floor();
    final r = ((local.dy - boardY) / cell).floor();
    if (!_inb(r, c)) return -1;
    return r * cols + c;
  }

  bool _isEndpointOf(int pairIdx, int cellIdx) =>
      pairs[pairIdx].start == cellIdx || pairs[pairIdx].end == cellIdx;

  bool _adjacent(int a, int b) {
    final ra = a ~/ cols, ca = a % cols, rb = b ~/ cols, cb = b % cols;
    return (ra - rb).abs() + (ca - cb).abs() == 1;
  }

  @override
  void onTap(Offset local) {
    if (_over) return;
    final idx = _cellAt(local);
    if (idx < 0) return;

    // seçiliyken mi dokunuldu?
    if (selPair != null) {
      // geri alma: yolun sondan bir önceki hücresi
      if (activePath.length >= 2 && idx == activePath[activePath.length - 2]) {
        final removed = activePath.removeLast();
        grid[removed] = 0;
        _host?.haptic(3);
        return;
      }
      // tamamlama: karşı uç komşuysa
      final pair = pairs[selPair!];
      if (!pair.done &&
          _adjacent(idx, activePath.last) &&
          _isEndpointOf(selPair!, idx) &&
          idx != activePath.first) {
        activePath.add(idx);
        grid[idx] = pair.color + 1;
        _finishPair();
        return;
      }
      // uzatma: boş komşu hücre
      if (_adjacent(idx, activePath.last) && grid[idx] == 0) {
        activePath.add(idx);
        grid[idx] = pair.color + 1;
        _budget--;
        _host?.haptic(3);
        _host?.playSound('place');
        _checkBudget();
        return;
      }
      // geçersiz: başka hücreye dokundu → seçim değiştirme denensin
    }

    // seçim: tamamlanmamış çiftin ucuna dokunma
    for (var p = 0; p < pairs.length; p++) {
      if (pairs[p].done) continue;
      if (_isEndpointOf(p, idx)) {
        selPair = p;
        // aktif yolu geri al (önceki seçim varsa)
        _abandonActive();
        activePath.add(idx);
        grid[idx] = pairs[p].color + 1;
        _host?.haptic(4);
        return;
      }
    }
  }

  void _abandonActive() {
    // uç (ilk hücre) işgal kalsın; ara + son hücreler boşalsın
    for (var i = 1; i < activePath.length; i++) {
      grid[activePath[i]] = 0;
    }
    activePath.clear();
  }

  void _finishPair() {
    final pair = pairs[selPair!];
    pair.done = true;
    donePaths.add(List.of(activePath));
    _score += activePath.length;
    _combo++;
    if (_combo >= 3) _perfects++;
    _budget--;
    selPair = null;
    activePath.clear();
    _host?.playSound('perfect', combo: _combo);
    _host?.haptic(12);
    flash = 0.16;
    if (pairs.every((p) => p.done)) {
      _win();
      return;
    }
    _checkBudget();
  }

  void _checkBudget() {
    if (_budget <= 0 && !pairs.every((p) => p.done)) {
      _over = true;
      _combo = 0;
      _host?.playSound('lose');
      _host?.haptic(50);
      _host?.onEvent('lose', data: {'points': _score});
    }
  }

  void _win() {
    _over = true;
    _reached = true;
    _score += 10; // tamamlama bonusu
    if (_budget > rows * cols) _perfects++;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  /// Test kancaları.
  void setBudgetForTest(int n) => _budget = n;
  int get budgetForTest => _budget;

  @override
  void tick(double dt) {
    if (_over) return;
    time += dt;
    shake = math.max(0, shake - dt * 40);
    flash = math.max(0, flash - dt * 3);
  }

  @override
  void stop() {}

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  /* ----------------------------- render ----------------------------- */

  /// HUD'un kapladığı üst bant (px) — kritik öğe konmaz.
  static const double kBandTop = 94;

  /// Hücre merkezi.
  Offset _center(int idx) => Offset(
        boardX + (idx % cols) * cell + cell / 2,
        boardY + (idx ~/ cols) * cell + cell / 2,
      );

  @override
  void render(Canvas canvas, Size size) {
    // ilk kare resize'tan önce gelebilir — w/h=0 iken çizim NaN üretir
    if (w <= 0 || h <= 0) return;
    final theme = _def.theme;
    final bgRect = Offset.zero & size;
    final accent = theme.glow.toDouble();
    SceneKit.backdropFor(canvas, size, def: _def, time: time, horizon: 0.8);
    canvas.save();

    final bw = cols * cell, bh = rows * cell;
    final boardRect = Rect.fromLTWH(boardX, boardY, bw, bh);
    final radius = cell * 0.2;
    final panel = RRect.fromRectAndRadius(
        boardRect.inflate(9), Radius.circular(radius + 8));

    // 1) tahta arkası ışık havuzu (radial gradyan — büyük alanda blur yok)
    final pc = boardRect.center;
    final gr = math.max(bw, bh) * 0.8;
    canvas.drawCircle(
        pc,
        gr,
        Paint()
          ..shader = ui.Gradient.radial(pc, gr, [
            SceneKit.hsl(accent, 85, 62, .22),
            SceneKit.hsl(accent, 85, 58, .07),
            SceneKit.hsl(accent, 85, 58, 0),
          ], [
            0,
            .5,
            1
          ]));

    // 2) yarı saydam cam panel (fon görünür kalır)
    canvas.drawRRect(
        panel,
        Paint()
          ..shader = ui.Gradient.linear(boardRect.topCenter, boardRect.bottomCenter, [
            Colors.white.withValues(alpha: .11),
            Colors.white.withValues(alpha: .035),
          ]));
    canvas.drawRRect(
        panel,
        Paint()
          ..color = Colors.white.withValues(alpha: .18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
    // üst kenar ışık çizgisi
    final capL = Offset(boardRect.left + 24, boardRect.top - 9);
    final capR = Offset(boardRect.right - 24, boardRect.top - 9);
    canvas.drawLine(
        capL,
        capR,
        Paint()
          ..strokeWidth = 1.6
          ..shader = ui.Gradient.linear(capL, capR, [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .5),
            Colors.white.withValues(alpha: 0),
          ], [
            0,
            .5,
            1
          ]));

    // 3) ızgara — yumuşak cam hücreler
    final cellFill = Paint()..color = Colors.white.withValues(alpha: .05);
    final cellLine = Paint()
      ..color = Colors.white.withValues(alpha: .08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final cellR = Radius.circular(radius);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final rect = RRect.fromRectAndRadius(
            Rect.fromLTWH(boardX + c * cell + 3, boardY + r * cell + 3,
                cell - 6, cell - 6),
            cellR);
        canvas.drawRRect(rect, cellFill);
        canvas.drawRRect(rect, cellLine);
      }
    }

    // 4) çift rozetleri (tahta üstü): kalan / biten çiftler bir bakışta
    final chipY = boardY - 9 - 30;
    if (chipY - 14 > kBandTop && pairs.isNotEmpty) {
      const chipW = 54.0, chipH = 22.0, gap = 10.0;
      final total = pairs.length * chipW + (pairs.length - 1) * gap;
      var x = w / 2 - total / 2;
      for (var i = 0; i < pairs.length; i++) {
        final p = pairs[i];
        final hue = p.color.toDouble();
        final on = p.done || selPair == i;
        final rr = RRect.fromRectAndRadius(
            Rect.fromLTWH(x, chipY - chipH / 2, chipW, chipH),
            const Radius.circular(11));
        canvas.drawRRect(
            rr,
            Paint()
              ..color = Colors.white.withValues(alpha: on ? .16 : .06));
        canvas.drawRRect(
            rr,
            Paint()
              ..color = (on ? SceneKit.hsl(hue, 100, 72) : Colors.white)
                  .withValues(alpha: on ? .9 : .16)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
        final cy = chipY;
        // köprü: bitmediyse kesik, bittiyse dolgun
        final bridge = Paint()
          ..color = SceneKit.hsl(hue, 100, 64, p.done ? 1 : .45)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        if (p.done) {
          canvas.drawLine(Offset(x + 13, cy), Offset(x + chipW - 13, cy), bridge);
        } else {
          for (var k = 0; k < 4; k++) {
            final bx = x + 16 + k * 7;
            canvas.drawLine(Offset(bx, cy), Offset(bx + 3, cy), bridge);
          }
        }
        for (final dx in [13.0, chipW - 13]) {
          canvas.drawCircle(Offset(x + dx, cy), 5.5,
              Paint()..color = SceneKit.hsl(hue, 100, 66));
        }
        x += chipW + gap;
      }
    }

    // 5) tamamlanan yollar — kalın neon tüp + akan kıvılcım
    for (final path in donePaths) {
      _drawPath(canvas, path,
          pairs.firstWhere((p) => p.done && _samePath(p, path)).color,
          locked: true);
    }

    // 6) aktif yol — nabız + hedefe kılavuz
    if (selPair != null && activePath.isNotEmpty) {
      final pulse = 0.78 + 0.22 * math.sin(time * 6);
      _drawPath(canvas, activePath, pairs[selPair!].color,
          locked: false, alpha: pulse);
      final head = _center(activePath.last);
      final goal = _center(pairs[selPair!].end);
      final seg = goal - head;
      final len = seg.distance;
      if (len > cell * 0.8) {
        final dir = seg / len;
        final guide = Paint()
          ..color = SceneKit.hsl(pairs[selPair!].color, 100, 80, .55 * pulse)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round;
        // parmak ucundan başla; hedef halkasının dışında bitir
        final from = head + dir * (cell * 0.42);
        final to = goal - dir * (cell * 0.42);
        final n = ((to - from).distance / 12).floor();
        for (var k = 0; k <= n; k++) {
          final q = Offset.lerp(from, to, k / math.max(1, n))!;
          canvas.drawCircle(q, 1.9, guide);
        }
      }
      // imleç halkası
      final cr = cell * (0.40 + 0.03 * math.sin(time * 8));
      canvas.drawCircle(
          head,
          cr,
          Paint()
            ..color = Colors.white.withValues(alpha: .85 * pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4);
    }

    // 7) uç noktalar — büyük ışıklı düğümler
    for (var i = 0; i < pairs.length; i++) {
      final p = pairs[i];
      for (final idx in [p.start, p.end]) {
        final active = selPair == i && activePath.isNotEmpty && activePath.first == idx;
        _drawEndpoint(canvas, _center(idx), p.color, done: p.done, active: active);
      }
    }

    // 8) hamle bütçesi şeridi (tahta altı)
    final budgetMax = rows * cols * 3;
    final frac = (_budget / budgetMax).clamp(0.0, 1.0);
    const barH = 10.0;
    final barTop = boardY + bh + 9 + 13 * scale;
    final track = RRect.fromRectAndRadius(
        Rect.fromLTWH(boardX, barTop, bw, barH), const Radius.circular(5));
    canvas.drawRRect(track, Paint()..color = Colors.white.withValues(alpha: .10));
    canvas.drawRRect(
        track,
        Paint()
          ..color = Colors.white.withValues(alpha: .16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    for (var k = 1; k < 4; k++) {
      final tx = boardX + bw * k / 4;
      canvas.drawLine(Offset(tx, barTop + 2), Offset(tx, barTop + barH - 2),
          Paint()..color = Colors.black.withValues(alpha: .22)..strokeWidth = 1.2);
    }
    if (frac > 0) {
      final low = frac < 0.22;
      final pulse = low ? .65 + .35 * math.sin(time * 10) : 1.0;
      final fillRect = Rect.fromLTWH(boardX, barTop, math.max(barH, bw * frac), barH);
      final c0 = low ? SceneKit.hsl(6, 100, 56) : SceneKit.hsl(accent, 92, 52);
      final c1 = low ? SceneKit.hsl(34, 100, 64) : SceneKit.hsl(accent, 75, 82);
      canvas.drawRRect(
          RRect.fromRectAndRadius(fillRect, const Radius.circular(5)),
          Paint()
            ..shader = ui.Gradient.linear(
                fillRect.bottomLeft, fillRect.topRight, [c0, c1]));
      final tip = Offset(fillRect.right, barTop + barH / 2);
      canvas.drawCircle(
          tip,
          13,
          Paint()
            ..shader = ui.Gradient.radial(tip, 13, [
              c1.withValues(alpha: .7 * pulse),
              c1.withValues(alpha: 0),
            ]));
    }

    canvas.restore();
    if (flash > 0) {
      canvas.drawRect(bgRect,
          Paint()..color = Colors.white.withValues(alpha: flash * .4));
    }
  }

  /// Neon uç düğüm: hale + dış halka + gradyan çekirdek.
  void _drawEndpoint(Canvas canvas, Offset c, int hue,
      {required bool done, required bool active}) {
    final er = cell * 0.30;
    final hr = er * (active ? 2.7 + 0.25 * math.sin(time * 7) : 2.3);
    canvas.drawCircle(
        c,
        hr,
        Paint()
          ..shader = ui.Gradient.radial(c, hr, [
            SceneKit.hsl(hue, 100, 64, .46),
            SceneKit.hsl(hue, 100, 58, .15),
            SceneKit.hsl(hue, 100, 58, 0),
          ], [
            0,
            .42,
            1
          ]));
    canvas.drawCircle(
        c,
        er + 2.6,
        Paint()
          ..color = Colors.white.withValues(alpha: done ? .95 : .78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
    canvas.drawCircle(
        c,
        er,
        Paint()
          ..shader = ui.Gradient.radial(c - Offset(er * .35, er * .4), er * 1.5, [
            SceneKit.hsl(hue, 100, 88),
            SceneKit.hsl(hue, 96, 62),
            SceneKit.hsl(hue, 92, 44),
          ], [
            0,
            .5,
            1
          ]));
    if (done) {
      canvas.drawCircle(
          c,
          er * 0.46,
          Paint()
            ..color = Colors.white.withValues(alpha: .9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6);
    }
    canvas.drawCircle(c - Offset(er * .34, er * .4), er * 0.2,
        Paint()..color = Colors.white.withValues(alpha: .92));
  }

  bool _samePath(FlowPair p, List<int> path) => p.start == path.first && p.end == path.last;

  /// Neon tüp: dış hale → renkli gövde → parlak çekirdek → beyaz iç ışık.
  /// Hale geniş/düşük alfalı vuruşlarla kurulur (MaskFilter.blur yok).
  void _drawPath(Canvas canvas, List<int> path, int hue,
      {required bool locked, double alpha = 1}) {
    if (path.length < 2) return;
    final line = Path();
    for (var i = 0; i < path.length; i++) {
      final c = _center(path[i]);
      i == 0 ? line.moveTo(c.dx, c.dy) : line.lineTo(c.dx, c.dy);
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    stroke.color = SceneKit.hsl(hue, 100, 60, .13 * alpha);
    stroke.strokeWidth = cell * 0.74;
    canvas.drawPath(line, stroke);
    stroke.color = SceneKit.hsl(hue, 96, 56, .5 * alpha);
    stroke.strokeWidth = cell * 0.46;
    canvas.drawPath(line, stroke);
    stroke.color = SceneKit.hsl(hue, 100, 66, alpha);
    stroke.strokeWidth = cell * 0.27;
    canvas.drawPath(line, stroke);
    stroke.color = Colors.white.withValues(alpha: .5 * alpha);
    stroke.strokeWidth = cell * 0.08;
    canvas.drawPath(line, stroke);

    // akan kıvılcım: yolda ilerleyen beyaz ışık
    final segs = path.length - 1;
    final n = segs >= 3 ? 2 : 1;
    for (var k = 0; k < n; k++) {
      final u = ((time * (locked ? 0.32 : 0.55)) + k / n) % 1.0 * segs;
      final i = u.floor().clamp(0, segs - 1);
      final f = u - i;
      final a = _center(path[i]), b = _center(path[i + 1]);
      final p = Offset(a.dx + (b.dx - a.dx) * f, a.dy + (b.dy - a.dy) * f);
      final sr = cell * 0.3;
      canvas.drawCircle(
          p,
          sr,
          Paint()
            ..shader = ui.Gradient.radial(p, sr, [
              Colors.white.withValues(alpha: .9 * alpha),
              SceneKit.hsl(hue, 100, 80, .3 * alpha),
              SceneKit.hsl(hue, 100, 80, 0),
            ], [
              0,
              .35,
              1
            ]));
    }
  }
}
