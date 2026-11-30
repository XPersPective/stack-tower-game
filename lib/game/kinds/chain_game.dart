/// ZİNCİR — PB-048: zincirleme patlama (tek dokunuş, hedefli; antolojide yok).
///
/// Sahada 20–26 küre süzülür. Her küre bir kümeye (düğüm) bağlıdır; kümeler
/// yavaşça TOPLANIR: birbirine yaklaşan küreler TORDANIR (çekirdek beyazlar,
/// hale açılır), bir süre sıkı kalır, sonra gevşeyip dağılır ve yeniden
/// toplanır. Oyuncunun sınırlı sayıda kıvılcımı var (ilk bölümde 8).
/// Dokunuş o noktada bir kıvılcım halkası açar; halkanın dokunduğu TORDANMIŞ
/// küreler patlar, her patlama kendi şok halkasını açar ve dokunduğu tordanmış
/// küreleri alır → zincir. Her patlama +1 puan. Zincir söndüğünde patlayan
/// küreler alanın dışından yeniden doğar, sarsılan küme dağılıp yeniden
/// toplanmaya başlar. Kıvılcım bittiğinde skor < hedefse: kalkan varsa +2
/// kıvılcım, yoksa kayıp.
///
/// Beceri: kümelenmeyi BEKLEMEK ve en yoğun kümeye vurmak. Sönük (tordanmamış)
/// küreye değen halka onu patlatmaz — bu yüzden dağınık/rastgele dokunuş az
/// küre yakalar: kümeler ancak bir süre sonra tordanır ve zincir yalnız
/// tordanmış kürelerden geçer.
///
/// İmza görsel: iç içe genişleyen şok halkaları, ışınsal parçacık, zincir
/// büyüdükçe yükselen perde (perfect+N) ve ekran kenarında renk ısınması.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../fx/scene_kit.dart';
import '../levels.dart';
import '../mini_game.dart';

/// Kürenin "patlamaya hazır" (tordanmış) sayılması için gereken charge (0..1).
const double kChainLit = 0.7;

/// Alan süzülen küre. Testler ve botlar alanları okur.
class ChainOrb {
  ChainOrb(this.pos, this.hue, this.node, this.orbitA, this.orbitW, this.orbitK)
      : ang = orbitA;

  Offset pos;
  Offset vel = Offset.zero;
  final int hue;
  final int node;
  final double orbitA; // yörünge açısı (doğuş)
  final double orbitW; // açısal hız (rad/s, işaretli)
  final double orbitK; // yörünge yarıçap katsayısı 0.45..1
  double ang; // anlık yörünge açısı
  double charge = 0; // 0..1 — ≥ kChainLit ⇒ tordanmış
  double born = 0; // doğum animasyonu 0..1
  double wobble = 0; // halka değince dalgalanma 0..1
  int near = 0; // linkR içindeki komşu sayısı
  bool alive = true;
}

/// Genişleyen şok halkası (kıvılcım ya da patlama).
class ChainRing {
  ChainRing(this.c, this.rMax, this.hue, this.life,
      {this.igniter = false, this.depth = 0});

  final Offset c;
  final double rMax;
  final int hue;
  double life; // toplam ömür (sn)
  final bool igniter; // oyuncu kıvılcımı mı
  final int depth; // zincir derinliği (0 = kıvılcım)
  final List<ChainOrb> seen = <ChainOrb>[]; // halkanın dokunduğu küreler
  double t = 0; // yaşı (sn)
  double r = 0; // anlık yarıçap
  bool ignited = false;
}

/// Işınsal parçacık (patlama kırıntısı).
class ChainBit {
  ChainBit(this.x, this.y, this.vx, this.vy, this.life, this.hue) : max = life;
  double x, y, vx, vy, life, hue;
  final double max;
}

/// Küme düğümü: gezinen merkez + yığılma döngüsü.
class _ChainNode {
  _ChainNode(this.base, this.px, this.py, this.wx, this.wy) : center = base;
  Offset base;
  final double px, py, wx, wy; // gezinme fazı ve hızları
  Offset center;
  double t0 = 0; // döngü başlangıcı (sn)
  double spread = 0; // anlık yığılma yarıçapı
  bool hit = false; // bu zincirde küre kaybetti mi
}

class ChainGame implements MiniGame {
  ChainGame();

  /* --------------------------- MiniGame --------------------------- */

  @override
  GameKind get kind => GameKind.chain;

  LevelDef? _def;
  LevelDef get _lv => _def!;

  MiniGameHost? _host;
  double w = 0, h = 0, scale = 1;
  bool _sized = false, _started = false;
  final math.Random _rnd = math.Random();

  final List<ChainOrb> orbs = [];
  final List<ChainRing> rings = [];
  final List<ChainBit> bits = [];
  final List<_ChainNode> _nodes = [];
  final List<int> _noteQueue = <int>[]; // art arda patlamalar: yükselen perde

  int _score = 0, _perfects = 0, _combo = 0, _shields = 1;
  int _sparks = 8, _sparksMax = 8;
  bool _over = false, _reached = false, _chainOn = false, _dudSeen = false;
  int _chain = 0, _lastChain = 0, _heat = 0, _litTotal = 0;
  Offset _chainAt = Offset.zero;
  Rect _lastField = Rect.zero;
  double _winIn = -1, _hintT = 0, _readyAt = 0, _lastHaptic = -1, _lastNoteAt = -9;
  double _lastPopFx = -9, _edgeHeat = 0, _shieldFx = 0;

  /// İlk kürenin tordandığı an (sn; ölçüm/test için).
  double firstLitAt = -1;

  double time = 0, flash = 0, shake = 0;
  Color flashColor = Colors.white;

  // denge parametreleri (start/resize'da _tune yazar)
  int _n = 20, _k = 5;
  double _tIn = 8, _tHold = 2.5, _tOut = 2.4, _stagger = 2.2, _rich = 1.7;
  double _orbR = 15, _linkR = 56, _ignR = 44, _boomR = 85, _sIn = 30, _sOut = 150,
      _gate = 76;

  @override
  int get score => _score;
  @override
  int get target => _def?.target ?? 0;
  @override
  int get combo => _combo;
  @override
  int get shieldsLeft => _shields;
  @override
  bool get isOver => _over;

  /* ----------------------- test/bot arayüzü ----------------------- */

  int get sparks => _sparks;
  int get sparksMax => _sparksMax;
  int get chain => _chain;
  int get lastChain => _lastChain;
  bool get chainActive => _chainOn;

  /// En yoğun noktadaki tordanmış küre sayısı — "yoğunluk" göstergesi.
  int get heat => _heat;
  int get litCount => _litTotal;

  /// Yeni kıvılcım kullanılabilir mi (halka yok, kıvılcım var, oyun açık).
  bool get canSpark =>
      _started &&
      !_over &&
      rings.isEmpty &&
      _sparks > 0 &&
      time >= _readyAt &&
      _winIn < 0;

  /// Kürelerin yaşadığı alan.
  Rect get field => Rect.fromLTRB(12, h * 0.238, w - 12, h * 0.905);

  /// [p] çevresinde [rad] içindeki tordanmış küre sayısı.
  int litNear(Offset p, double rad) {
    var n = 0;
    final r2 = rad * rad;
    for (final o in orbs) {
      if (o.alive && o.charge >= kChainLit && (o.pos - p).distanceSquared <= r2) {
        n++;
      }
    }
    return n;
  }

  void setSparksForTest(int n) => _sparks = n;
  void setShieldsForTest(int n) => _shields = n;

  /// Sayısal durum NaN/sonsuz içermiyor mu (G5).
  bool get stateIsFinite =>
      time.isFinite &&
      flash.isFinite &&
      shake.isFinite &&
      w.isFinite &&
      h.isFinite &&
      orbs.every((o) =>
          o.pos.dx.isFinite &&
          o.pos.dy.isFinite &&
          o.vel.dx.isFinite &&
          o.vel.dy.isFinite &&
          o.charge.isFinite) &&
      rings.every((r) => r.r.isFinite && r.t.isFinite && r.c.dx.isFinite && r.c.dy.isFinite) &&
      bits.every((b) => b.x.isFinite && b.y.isFinite);

  /* --------------------------- yaşam döngüsü --------------------------- */

  @override
  void resize(double vw, double vh) {
    if (vw <= 0 || vh <= 0) return;
    final nw = math.max(1.0, vw), nh = math.max(1.0, vh);
    if (_sized && nw == w && nh == h) return;
    w = nw;
    h = nh;
    scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    _sized = true;
    if (_started) _reseat();
  }

  @override
  void start(LevelDef def,
      {required MiniGameHost host, int shields = 1, int hue = 200}) {
    _def = def;
    _host = host;
    _started = true;
    if (!_sized) {
      // play_screen ilk karede henüz ölçüm yoksa geçici boyut; resize düzeltir.
      w = 392;
      h = 844;
      scale = (math.min(w / 460, h / 780)).clamp(0.6, 1.6);
    }
    _score = 0;
    _perfects = 0;
    _combo = 0;
    _shields = shields;
    _over = false;
    _reached = false;
    _chainOn = false;
    _dudSeen = false;
    _chain = 0;
    _lastChain = 0;
    _heat = 0;
    _litTotal = 0;
    _winIn = -1;
    _hintT = 0;
    _readyAt = 0;
    _lastHaptic = -1;
    _lastNoteAt = -9;
    _lastPopFx = -9;
    _edgeHeat = 0;
    _shieldFx = 0;
    firstLitAt = -1;
    time = 0;
    flash = 0;
    shake = 0;
    flashColor = Colors.white;
    rings.clear();
    bits.clear();
    _noteQueue.clear();
    _tune();
    _buildNodes();
    _spawnOrbs();
    _sparks = _sparksMax;
    host.playSound('start');
  }

  @override
  void stop() {
    rings.clear();
    bits.clear();
    _noteQueue.clear();
  }

  @override
  MiniGameResult result() =>
      MiniGameResult(points: _score, perfects: _perfects, reached: _reached);

  /* --------------------------- denge --------------------------- */

  /// Bölüm ilerlemesi 0..1 (ilk ZİNCİR bölümü ≈ 0.12, sonuncusu ≈ 0.85).
  double get _d => (_lv.i / (kLevelCount - 1)).clamp(0.0, 1.0);

  void _tune() {
    final d = _d;
    _n = 20 + (6 * d).round();
    _k = d < 0.6 ? 5 : 6;
    _tIn = _lerp(9.2, 3.6, d);
    _tHold = _lerp(2.6, 1.5, d);
    _tOut = _lerp(2.4, 1.5, d);
    _stagger = _lerp(2.4, 1.1, d);
    _rich = _lerp(1.7, 1.5, d);
    _sparksMax = (8 + 2 * d).round();
    _orbR = 15 * scale;
    _linkR = 56 * scale;
    _ignR = 44 * scale;
    _boomR = 85 * scale;
    _sIn = 34 * scale;
    final f = field;
    _sOut = math.min(170 * scale, 0.42 * math.min(f.width, f.height));
    _gate = 76 * scale;
  }

  /// Boyut değişince geometriye bağımlı her şeyi yeniden kur.
  void _reseat() {
    if (_nodes.isEmpty) return;
    final old = _lastField;
    _tune();
    final f = field;
    for (final nd in _nodes) {
      final rx = old.width > 0 ? (nd.base.dx - old.left) / old.width : 0.5;
      final ry = old.height > 0 ? (nd.base.dy - old.top) / old.height : 0.5;
      nd.base = Offset(f.left + rx * f.width, f.top + ry * f.height);
    }
    for (final o in orbs) {
      _clampOrb(o);
    }
    _lastField = f;
  }

  void _buildNodes() {
    _nodes.clear();
    final f = field;
    _lastField = f;
    final order = [for (var j = 0; j < _k; j++) j]..shuffle(_rnd);
    for (var j = 0; j < _k; j++) {
      final q = order[j];
      final a = -math.pi / 2 + q * 2 * math.pi / _k + 0.4;
      final rr = q.isEven ? 1.0 : 0.5;
      final bx = (0.5 + 0.36 * rr * math.cos(a) + (_rnd.nextDouble() - 0.5) * 0.08)
          .clamp(0.2, 0.8);
      final by = (0.5 + 0.36 * rr * math.sin(a) + (_rnd.nextDouble() - 0.5) * 0.08)
          .clamp(0.18, 0.82);
      // 0. düğüm (zengin küme) hemen toplana başlar; diğerler sırayla (aralıklı doğuş)
      _nodes.add(_ChainNode(
        Offset(f.left + bx * f.width, f.top + by * f.height),
        _rnd.nextDouble() * 6.28,
        _rnd.nextDouble() * 6.28,
        0.3 + 0.25 * _rnd.nextDouble(),
        0.3 + 0.25 * _rnd.nextDouble(),
      )..t0 = j * _stagger);
    }
  }

  double _richOr(int j) => j == 0 ? _rich : 1;

  void _spawnOrbs() {
    orbs.clear();
    final hues = _lv.theme.hues;
    final sum = _rich + (_k - 1);
    var idx = 0;
    for (var j = 0; j < _k; j++) {
      final cnt = j == _k - 1 ? _n - idx : (_richOr(j) / sum * _n).round();
      final nodeHue = hues[j % hues.length];
      for (var i = 0; i < cnt; i++, idx++) {
        final a = _rnd.nextDouble() * 2 * math.pi;
        final rr = _sOut * (0.55 + 0.6 * _rnd.nextDouble());
        final p = _clampToField(
            _nodes[j].base + Offset(math.cos(a) * rr, math.sin(a) * rr));
        orbs.add(ChainOrb(
          p,
          (nodeHue + (_rnd.nextDouble() - 0.5) * 18).round(),
          j,
          _rnd.nextDouble() * 2 * math.pi,
          (0.5 + 0.6 * _rnd.nextDouble()) * (_rnd.nextBool() ? 1 : -1),
          0.45 + 0.55 * _rnd.nextDouble(),
        )..born = 1);
      }
    }
  }

  Offset _clampToField(Offset p) {
    final f = field;
    final m = _orbR * 1.5;
    return Offset(
      p.dx.clamp(f.left + m, f.right - m),
      p.dy.clamp(f.top + m, f.bottom - m),
    );
  }

  void _clampOrb(ChainOrb o) {
    o.pos = _clampToField(o.pos);
    o.vel = Offset.zero;
  }

  /* --------------------------- girdi --------------------------- */

  @override
  void onTap(Offset local) {
    if (!canSpark) return;
    if (local.dx.isNaN || local.dy.isNaN) return;
    // alan dışı dokunuş kıvılcım harcamaz (yanlışlıkla kaybetmeyi önler)
    final f = field;
    if (local.dx < f.left - 24 ||
        local.dx > f.right + 24 ||
        local.dy < f.top - 24 ||
        local.dy > f.bottom + 24) {
      _hintT = 1.2;
      return;
    }
    _sparks--;
    _chain = 0;
    _combo = 0;
    _chainOn = true;
    _dudSeen = false;
    _chainAt = local;
    rings.add(ChainRing(local, _ignR, _lv.kindSpec.accentHue, 0.6, igniter: true));
    _host?.playSound('place');
    _host?.haptic(8);
  }

  /* --------------------------- tik --------------------------- */

  @override
  void tick(double dt) {
    if (!_started || _over) return;
    dt = dt.clamp(0.0, 0.05);
    time += dt;
    _tickNodes();
    _tickOrbs(dt);
    _tickCharge(dt);
    _tickRings(dt);
    _tickBits(dt);
    _tickFx(dt);
  }

  /// Düğüm döngüsü: toplan (tIn) → sıkı tut (tHold) → dağıl (tOut).
  double _spreadOf(_ChainNode nd) {
    final c = time - nd.t0;
    if (c < 0) return _sOut;
    final cycle = _tIn + _tHold + _tOut;
    final k = c % cycle;
    if (k < _tIn) return _lerp(_sOut, _sIn, _ease(k / _tIn));
    if (k < _tIn + _tHold) return _sIn;
    return _lerp(_sIn, _sOut, _ease((k - _tIn - _tHold) / _tOut));
  }

  void _tickNodes() {
    final f = field;
    final ax = f.width * 0.07, ay = f.height * 0.045;
    for (final nd in _nodes) {
      nd.center = nd.base +
          Offset(
            math.sin(time * nd.wx + nd.px) * ax,
            math.sin(time * nd.wy + nd.py) * ay,
          );
      nd.spread = _spreadOf(nd);
    }
  }

  void _tickOrbs(double dt) {
    for (final o in orbs) {
      if (!o.alive) continue;
      final nd = _nodes[o.node];
      o.ang += o.orbitW * dt;
      final rad = nd.spread * o.orbitK;
      final tx = nd.center.dx + math.cos(o.ang) * rad;
      final ty = nd.center.dy + math.sin(o.ang) * rad;
      final ax = (tx - o.pos.dx) * 9 - o.vel.dx * 4.2 + (_rnd.nextDouble() - 0.5) * 70;
      final ay = (ty - o.pos.dy) * 9 - o.vel.dy * 4.2 + (_rnd.nextDouble() - 0.5) * 70;
      o.vel = Offset(o.vel.dx + ax * dt, o.vel.dy + ay * dt);
      o.pos = Offset(o.pos.dx + o.vel.dx * dt, o.pos.dy + o.vel.dy * dt);
      if (o.born < 1) o.born = math.min(1, o.born + dt * 3.2);
      if (o.wobble > 0) o.wobble = math.max(0, o.wobble - dt * 3.4);
    }
    // ayrışma: küreler üst üste binmez
    final minD = _orbR * 2.15;
    final minD2 = minD * minD;
    for (var i = 0; i < orbs.length; i++) {
      final a = orbs[i];
      if (!a.alive) continue;
      for (var j = i + 1; j < orbs.length; j++) {
        final b = orbs[j];
        if (!b.alive) continue;
        var dx = b.pos.dx - a.pos.dx;
        var dy = b.pos.dy - a.pos.dy;
        var d2 = dx * dx + dy * dy;
        if (d2 >= minD2) continue;
        if (d2 < 1e-6) {
          dx = 0.6;
          dy = 0.8;
          d2 = 1;
        }
        final d = math.sqrt(d2);
        final push = (minD - d) * 0.5;
        final ux = dx / d, uy = dy / d;
        a.pos = Offset(a.pos.dx - ux * push, a.pos.dy - uy * push);
        b.pos = Offset(b.pos.dx + ux * push, b.pos.dy + uy * push);
      }
    }
    for (final o in orbs) {
      if (o.alive) _boundOrb(o);
    }
  }

  void _boundOrb(ChainOrb o) {
    final f = field;
    final m = _orbR * 1.3;
    var x = o.pos.dx, y = o.pos.dy, vx = o.vel.dx, vy = o.vel.dy;
    if (x < f.left + m) {
      x = f.left + m;
      vx = vx.abs() * 0.4;
    } else if (x > f.right - m) {
      x = f.right - m;
      vx = -vx.abs() * 0.4;
    }
    if (y < f.top + m) {
      y = f.top + m;
      vy = vy.abs() * 0.4;
    } else if (y > f.bottom - m) {
      y = f.bottom - m;
      vy = -vy.abs() * 0.4;
    }
    o.pos = Offset(x, y);
    o.vel = Offset(vx, vy);
  }

  /// Tordanma: yalnız TOPLANMIŞ kümede, en az 2 komşusu olan küre şarj olur.
  void _tickCharge(double dt) {
    final link2 = _linkR * _linkR;
    for (var i = 0; i < orbs.length; i++) {
      final a = orbs[i];
      if (!a.alive) continue;
      var n = 0;
      for (var j = 0; j < orbs.length; j++) {
        if (j == i) continue;
        final b = orbs[j];
        if (b.alive && (a.pos - b.pos).distanceSquared < link2) n++;
      }
      a.near = n;
      final gathered = _nodes[a.node].spread <= _gate;
      if (gathered && n >= 2) {
        a.charge = math.min(1.0, a.charge + dt / 1.3);
      } else if (gathered && n == 1) {
        a.charge = math.min(1.0, a.charge + dt / 2.8);
      } else {
        a.charge = math.max(0.0, a.charge - dt);
      }
    }
    var lit = 0, heat = 0;
    final hr = 70 * scale, hr2 = hr * hr;
    for (final a in orbs) {
      if (!a.alive || a.charge < kChainLit) continue;
      lit++;
      var c = 0;
      for (final b in orbs) {
        if (b.alive && b.charge >= kChainLit && (a.pos - b.pos).distanceSquared <= hr2) {
          c++;
        }
      }
      if (c > heat) heat = c;
    }
    if (lit > 0 && firstLitAt < 0) firstLitAt = time;
    _litTotal = lit;
    _heat = heat;
  }

  void _tickRings(double dt) {
    for (var i = 0; i < rings.length; i++) {
      final rg = rings[i];
      rg.t += dt;
      final grow = rg.igniter ? 0.3 : 0.42;
      final u = (rg.t / grow).clamp(0.0, 1.0);
      rg.r = rg.rMax * (1 - (1 - u) * (1 - u));
      for (final o in orbs) {
        if (!o.alive || rg.seen.contains(o)) continue;
        final d = (o.pos - rg.c).distance;
        if (d - _orbR * 1.2 > rg.r) continue;
        rg.seen.add(o);
        if (o.charge >= kChainLit) {
          rg.ignited = true;
          _pop(o, rg);
        } else {
          o.wobble = 1;
        }
      }
      if (rg.igniter && !_dudSeen && rg.t >= 0.32) {
        _dudSeen = true;
        if (rg.ignited) {
          rg.life = 1.0;
        } else {
          _hintT = 2.4;
          _host?.playSound('box');
        }
      }
    }
    rings.removeWhere((r) => r.t >= r.life);
    if (rings.isEmpty && _chainOn) _endChain();
  }

  void _pop(ChainOrb o, ChainRing from) {
    o.alive = false;
    _chain++;
    _score++;
    _nodes[o.node].hit = true;
    rings.add(ChainRing(o.pos, _boomR, o.hue, 0.72, depth: from.depth + 1));
    _spawnBits(o.pos, o.hue, 9 + math.min(5, from.depth));
    _noteQueue.add(_chain);
    if (time - _lastHaptic > 0.06) {
      _host?.haptic(_chain >= 5 ? 16 : 8);
      _lastHaptic = time;
    }
    shake = math.min(9.0, shake + 1.5);
    _lastPopFx = time;
    if (_chain == 6) _host?.playSound('crit');
    if (_score >= target && _winIn < 0) _winIn = 0.55;
  }

  void _spawnBits(Offset p, int hue, int n) {
    if (bits.length > 240) return;
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * 2 * math.pi;
      final sp = (150 + 260 * _rnd.nextDouble()) * scale;
      bits.add(ChainBit(p.dx, p.dy, math.cos(a) * sp, math.sin(a) * sp,
          0.35 + 0.35 * _rnd.nextDouble(), hue.toDouble()));
    }
  }

  void _tickBits(double dt) {
    for (final b in bits) {
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.vx -= b.vx * 2.6 * dt;
      b.vy -= b.vy * 2.6 * dt;
      b.life -= dt;
    }
    bits.removeWhere((b) => b.life <= 0);
  }

  void _tickFx(double dt) {
    flash = math.max(0, flash - dt * 2.2);
    shake = math.max(0, shake - dt * 24);
    _hintT = math.max(0, _hintT - dt);
    _shieldFx = math.max(0, _shieldFx - dt);
    // yükselen perde: her patlama bir nota (45 ms arayla)
    if (_noteQueue.isNotEmpty && time - _lastNoteAt >= 0.045) {
      final c = _noteQueue.removeAt(0);
      _host?.playSound('perfect', combo: c.clamp(1, 8));
      _lastNoteAt = time;
    }
    // kenar ısınması
    final want = _chainOn ? (_chain / 8).clamp(0.0, 1.0) : 0.0;
    _edgeHeat += (want - _edgeHeat) * math.min(1.0, dt * (want > _edgeHeat ? 14 : 3));
    if (_winIn >= 0) {
      _winIn -= dt;
      if (_winIn <= 0) _win();
    }
  }

  /// Zincir söndü: sarsılan kümeler dağılır, patlayanlar dışarıdan doğar.
  void _endChain() {
    _chainOn = false;
    _lastChain = _chain;
    _combo = _chain;
    if (_chain >= 6) _perfects++;
    for (final nd in _nodes) {
      if (nd.hit) {
        nd.hit = false;
        nd.t0 = time;
      }
    }
    for (final o in orbs) {
      if (!o.alive) _reborn(o);
    }
    _readyAt = time + 0.1;
    if (_score >= target) {
      if (_winIn < 0) _winIn = 0.25;
      return;
    }
    if (_sparks <= 0) _outOfSparks();
  }

  void _reborn(ChainOrb o) {
    o.alive = true;
    o.charge = 0;
    o.born = 0;
    o.wobble = 0;
    o.vel = Offset.zero;
    o.ang = _rnd.nextDouble() * 2 * math.pi;
    final rr = _sOut * (0.8 + 0.35 * _rnd.nextDouble());
    o.pos = _clampToField(
        _nodes[o.node].center + Offset(math.cos(o.ang) * rr, math.sin(o.ang) * rr));
  }

  void _outOfSparks() {
    if (_shields > 0) {
      _shields--;
      _sparks += 2;
      flash = 0.45;
      flashColor = const Color(0xFF8CD9FF);
      _shieldFx = 1;
      _host?.playSound('shield');
      _host?.haptic(30);
      _host?.onEvent('shield', data: {'left': _shields});
      return;
    }
    _over = true;
    _combo = 0;
    _host?.playSound('lose');
    _host?.haptic(50);
    flash = 0.5;
    flashColor = const Color(0xFFFF5A5A);
    _host?.onEvent('lose', data: {'points': _score});
  }

  void _win() {
    _over = true;
    _reached = true;
    flash = 0.5;
    flashColor = Colors.white;
    _host?.playSound('win');
    _host?.haptic(30);
    _host?.onEvent('win', data: {'points': _score});
  }

  /* --------------------------- çizim --------------------------- */

  @override
  void render(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (size.width != w || size.height != h) resize(size.width, size.height);
    final def = _def;
    if (def == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0B1020));
      return;
    }
    SceneKit.backdropFor(canvas, size, def: def, time: time, horizon: 0.94);
    canvas.save();
    if (shake > 0.2) {
      canvas.translate(math.sin(time * 61.0) * shake, math.cos(time * 47.0) * shake);
    }
    _drawLinks(canvas);
    _drawRings(canvas);
    _drawOrbs(canvas);
    _drawBits(canvas);
    _drawChainCounter(canvas);
    canvas.restore();
    _drawEdgeHeat(canvas, size);
    _drawStatus(canvas);
    _drawHint(canvas);
    if (_shieldFx > 0) _drawShieldFx(canvas);
    if (flash > 0.01) {
      canvas.drawRect(
          Offset.zero & size,
          Paint()..color = flashColor.withValues(alpha: (flash * 0.6).clamp(0.0, 1.0)));
    }
  }

  void _drawLinks(Canvas canvas) {
    final lr = _linkR * 1.2, lr2 = lr * lr;
    for (var i = 0; i < orbs.length; i++) {
      final a = orbs[i];
      if (!a.alive || a.charge < 0.3) continue;
      for (var j = i + 1; j < orbs.length; j++) {
        final b = orbs[j];
        if (!b.alive || b.charge < 0.3) continue;
        final d2 = (a.pos - b.pos).distanceSquared;
        if (d2 > lr2) continue;
        final d = math.sqrt(d2);
        final al = 0.5 * math.min(a.charge, b.charge) * (1 - d / lr);
        if (al < 0.03) continue;
        canvas.drawLine(
            a.pos,
            b.pos,
            Paint()
              ..color = SceneKit.hsl(a.hue, 90, 72, al)
              ..strokeWidth = 1.5);
      }
    }
  }

  void _drawRings(Canvas canvas) {
    for (final rg in rings) {
      final u = (rg.t / rg.life).clamp(0.0, 1.0);
      final a = (1 - u) * (1 - u);
      final c = rg.c;
      // iç (iz) halka
      if (!rg.igniter && rg.r > 4) {
        canvas.drawCircle(
            c,
            rg.r * 0.62,
            Paint()
              ..color = Colors.white.withValues(alpha: a * 0.35)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
      }
      // geniş yumuşak halka
      canvas.drawCircle(
          c,
          rg.r,
          Paint()
            ..color = SceneKit.hsl(rg.hue, 100, 62, a * 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = rg.igniter ? 9 : 12);
      // parlak ön cephe
      canvas.drawCircle(
          c,
          rg.r,
          Paint()
            ..color = SceneKit.hsl(rg.hue, 100, 82, a * 0.95)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6);
      // patlama anı merkez parlaması
      if (!rg.igniter && rg.t < 0.2) {
        final k = 1 - rg.t / 0.2;
        final fr = rg.rMax * 0.55 * (1 + rg.t * 3);
        canvas.drawCircle(
            c,
            fr,
            Paint()
              ..shader = ui.Gradient.radial(c, fr, [
                Colors.white.withValues(alpha: 0.9 * k),
                SceneKit.hsl(rg.hue, 100, 65, 0.5 * k),
                SceneKit.hsl(rg.hue, 100, 55, 0),
              ], [
                0,
                0.45,
                1
              ]));
      }
    }
  }

  void _drawOrbs(Canvas canvas) {
    for (var i = 0; i < orbs.length; i++) {
      final o = orbs[i];
      if (!o.alive) continue;
      final lit = _smooth((o.charge - 0.25) / 0.6);
      final wob = o.wobble > 0 ? math.sin(o.wobble * 22) * 0.09 * o.wobble : 0.0;
      final r = _orbR * (0.55 + 0.45 * o.born) * (1 + 0.24 * lit + wob);
      final c = o.pos;
      if (lit > 0.03) {
        final gr = r * (2.0 + 0.3 * math.sin(time * 4 + i));
        canvas.drawCircle(
            c,
            gr,
            Paint()
              ..shader = ui.Gradient.radial(c, gr, [
                SceneKit.hsl(o.hue, 95, 62, 0.40 * lit),
                SceneKit.hsl(o.hue, 95, 56, 0.12 * lit),
                SceneKit.hsl(o.hue, 95, 50, 0),
              ], [
                0.42,
                0.7,
                1
              ]));
      }
      final c0 = _mix(SceneKit.hsl(o.hue, 45, 36), Colors.white, lit * 0.9);
      final c1 = _mix(SceneKit.hsl(o.hue, 52, 21), SceneKit.hsl(o.hue, 100, 62), lit);
      final c2 = _mix(SceneKit.hsl(o.hue, 58, 10), SceneKit.hsl(o.hue, 96, 36), lit);
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = ui.Gradient.radial(c - Offset(r * 0.34, r * 0.38), r * 1.3,
                [c0, c1, c2], [
                  0,
                  0.5,
                  1
                ]));
      if (lit > 0.2) {
        canvas.drawCircle(
            c,
            r * 0.62,
            Paint()
              ..shader = ui.Gradient.radial(c, r * 0.62, [
                Colors.white.withValues(alpha: 0.85 * lit),
                Colors.white.withValues(alpha: 0),
              ]));
      }
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.16 + 0.5 * lit)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3);
      canvas.drawCircle(
          c - Offset(r * 0.36, r * 0.42),
          r * 0.2,
          Paint()..color = Colors.white.withValues(alpha: 0.35 + 0.5 * lit));
    }
  }

  void _drawBits(Canvas canvas) {
    for (final b in bits) {
      final k = (b.life / b.max).clamp(0.0, 1.0);
      canvas.drawLine(
          Offset(b.x, b.y),
          Offset(b.x - b.vx * 0.035, b.y - b.vy * 0.035),
          Paint()
            ..color = _mix(SceneKit.hsl(b.hue.round(), 100, 70), Colors.white, k * 0.6)
                .withValues(alpha: k)
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round);
    }
  }

  void _drawChainCounter(Canvas canvas) {
    if (!_chainOn || _chain == 0) return;
    final pop = (1 - (time - _lastPopFx) / 0.18).clamp(0.0, 1.0);
    final sc = 1 + 0.38 * pop;
    final c = _chainAt + Offset(0, -62 * scale);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(sc, sc);
    _text(canvas, '×$_chain', Offset.zero, 26, Colors.white,
        w: FontWeight.w900, outline: SceneKit.hsl(35, 100, 55));
    canvas.restore();
  }

  void _drawEdgeHeat(Canvas canvas, Size size) {
    if (_edgeHeat < 0.02) return;
    final col = SceneKit.hsl(18 + 4.5 * math.min(12, _chain), 100, 60);
    final a = 0.55 * _edgeHeat * (0.85 + 0.15 * math.sin(time * 18));
    final th = 44 * scale * (0.7 + 0.5 * _edgeHeat);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, th),
        Paint()
          ..shader = ui.Gradient.linear(
              Offset(0, 0), Offset(0, th), [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    canvas.drawRect(
        Rect.fromLTWH(0, size.height - th, size.width, th),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, size.height), Offset(0, size.height - th),
              [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    canvas.drawRect(
        Rect.fromLTWH(0, 0, th, size.height),
        Paint()
          ..shader = ui.Gradient.linear(
              Offset(0, 0), Offset(th, 0), [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    canvas.drawRect(
        Rect.fromLTWH(size.width - th, 0, th, size.height),
        Paint()
          ..shader = ui.Gradient.linear(Offset(size.width, 0), Offset(size.width - th, 0),
              [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..color = col.withValues(alpha: (a * 1.2).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  void _drawStatus(Canvas canvas) {
    final r = Rect.fromLTRB(14, h * 0.166, w - 14, h * 0.2215);
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(14)), Paint()..color = Colors.black.withValues(alpha: 0.30));
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(14)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    final amber = SceneKit.hsl(40, 100, 62);
    final cy = r.top + r.height * 0.64;
    // --- kıvılcım ---
    final low = _sparks <= 2 && !_over;
    final starCol = low ? SceneKit.hsl(8, 100, 62) : amber;
    _star(canvas, Offset(r.left + 20, cy), 9 * scale + 2, starCol);
    _text(canvas, '$_sparks', Offset(r.left + 40, cy), 16, Colors.white, w: FontWeight.w800);
    for (var i = 0; i < _sparksMax; i++) {
      final px = r.left + 60 + i * 11;
      final on = i < _sparks;
      _diamond(canvas, Offset(px, cy), 3.8, on ? starCol : Colors.white.withValues(alpha: 0.22));
    }
    _text(canvas, 'KIVILCIM', Offset(r.left + 20, r.top + 10), 8.5,
        Colors.white.withValues(alpha: 0.55),
        w: FontWeight.w700, spacing: 1.4, align: TextAlign.left);
    // --- yoğunluk ---
    final bx0 = r.left + r.width * 0.56;
    final seg = (r.right - 14 - bx0) / 8;
    final hot = _heat >= 6;
    for (var i = 0; i < 8; i++) {
      final on = i < _heat;
      var col = Colors.white.withValues(alpha: 0.10);
      if (on) {
        col = i < 4
            ? SceneKit.hsl(175, 85, 58)
            : i < 6
                ? SceneKit.hsl(40, 100, 60)
                : SceneKit.hsl(8, 100, 60, hot ? 0.75 + 0.25 * math.sin(time * 14) : 1);
      }
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(bx0 + i * seg + 1.5, cy - 7, bx0 + (i + 1) * seg - 1.5, cy + 7),
              const Radius.circular(3)),
          Paint()..color = col);
    }
    _text(canvas, hot ? 'ŞİMDİ!' : 'YOĞUNLUK', Offset(bx0, r.top + 10), 8.5,
        hot ? SceneKit.hsl(8, 100, 66) : Colors.white.withValues(alpha: 0.55),
        w: FontWeight.w800, spacing: 1.4, align: TextAlign.left);
  }

  void _drawHint(Canvas canvas) {
    if (_over) return;
    String? msg;
    Color col = Colors.white;
    if (_hintT > 0 && _lastChain == 0 && !_chainOn) {
      msg = 'Sönük küreler patlamaz — ışıldamayı bekle!';
      col = const Color(0xFFFFD28A);
    } else if (time < 14 && _score == 0 && !_chainOn) {
      msg = 'Kümeler toplanıp ışıldayınca en yoğun olana dokun';
    } else if (!_chainOn && _sparks <= 2 && _sparks > 0 && _score < target) {
      msg = 'Son $_sparks kıvılcım!';
      col = const Color(0xFFFF8A7A);
    }
    if (msg == null) return;
    final tp = _layoutText(msg, 12.5, FontWeight.w700, col);
    final tw = tp.width, th = tp.height;
    tp.dispose();
    final f = field;
    final c = Offset(w / 2, f.bottom - 26);
    const pad = 12.0;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: tw + pad * 2, height: th + pad * 1.3),
            const Radius.circular(12)),
        Paint()..color = Colors.black.withValues(alpha: 0.42));
    _text(canvas, msg, c, 12.5, col);
  }

  void _drawShieldFx(Canvas canvas) {
    final k = 1 - _shieldFx; // 0..1
    final c = Offset(w / 2, h * 0.56);
    final rr = (40 + 320 * _ease(k)) * scale;
    final a = (1 - k) * 0.9;
    canvas.drawCircle(
        c,
        rr,
        Paint()
          ..color = const Color(0xFF8CD9FF).withValues(alpha: a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * (1 - k) + 1);
    _text(canvas, '+2 KIVILCIM', c + Offset(0, -70 * scale), 18, const Color(0xFFBFEAFF),
        w: FontWeight.w900);
  }

  /* --------------------------- yardımcılar --------------------------- */

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
  static double _ease(double u) => u * u * (3 - 2 * u);
  static double _smooth(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static Color _mix(Color a, Color b, double t) => Color.from(
        alpha: _lerp(a.a, b.a, t),
        red: _lerp(a.r, b.r, t),
        green: _lerp(a.g, b.g, t),
        blue: _lerp(a.b, b.b, t),
      );

  TextPainter _layoutText(String s, double size, FontWeight weight, Color color,
          {double spacing = 0.3}) =>
      TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(
                fontFamily: 'Inter',
                color: color,
                fontSize: size,
                fontWeight: weight,
                letterSpacing: spacing,
                height: 1.05)),
        textDirection: TextDirection.ltr,
      )..layout();

  /// [at] = merkez (align center) ya da sol-üst köşe (align left).
  void _text(Canvas canvas, String s, Offset at, double size, Color color,
      {FontWeight w = FontWeight.w700,
      double spacing = 0.3,
      TextAlign align = TextAlign.center,
      Color? outline}) {
    final tp = _layoutText(s, size, w, color, spacing: spacing);
    final dx = align == TextAlign.center ? at.dx - tp.width / 2 : at.dx;
    final dy = align == TextAlign.center ? at.dy - tp.height / 2 : at.dy;
    if (outline != null) {
      // sahte kontur: dört yönde kaydırılmış alt yazı
      final o = _layoutText(s, size, w, outline, spacing: spacing);
      const offs = [Offset(-1.6, 0), Offset(1.6, 0), Offset(0, -1.6), Offset(0, 1.6)];
      for (final d in offs) {
        o.paint(canvas, Offset(dx + d.dx, dy + d.dy));
      }
      o.dispose();
    }
    tp.paint(canvas, Offset(dx, dy));
    tp.dispose();
  }

  void _star(Canvas canvas, Offset c, double r, Color col) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final a = -math.pi / 2 + i * math.pi / 4;
      final rr = i.isEven ? r : r * 0.38;
      final pt = Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    canvas.drawPath(p, Paint()..color = col);
  }

  void _diamond(Canvas canvas, Offset c, double r, Color col) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r, c.dy)
      ..close();
    canvas.drawPath(p, Paint()..color = col);
  }
}
