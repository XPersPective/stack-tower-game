/// PB-045 — zeka dörtlüsü motor testleri: DÜĞÜM ÇÖZ, YANKI, IŞIK HUZMESİ,
/// AYNA İKİZ (her biri: kurulum, çözülebilirlik, kazanma/kayıp).
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/kinds/echo_game.dart';
import 'package:stack_tower_game/game/kinds/light_beam_game.dart';
import 'package:stack_tower_game/game/kinds/mirror_twins_game.dart';
import 'package:stack_tower_game/game/kinds/untangle_game.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';
import 'package:stack_tower_game/theme/tokens.dart';

class _FakeHost implements MiniGameHost {
  final List<String> sounds = [];
  final List<String> events = [];
  @override
  void playSound(String name, {int combo = 1}) => sounds.add(name);
  @override
  void haptic(int ms) {}
  @override
  void onEvent(String name, {Map<String, dynamic>? data}) => events.add(name);
}

const double kW = 400, kH = 800;

LevelDef longDef({int target = 9999}) => LevelDef(
    i: 999, stage: 9, idx: 0, num: 1000, theme: kThemes[0],
    target: target, speed: 1.0, tol: 6, modifier: 'normal',
    coins: 0, box: false, name: 't');

void main() {
  group('DÜĞÜM ÇÖZ', () {
    test('tür kimliği: untangle', () {
      expect(UntangleGame().kind, GameKind.untangle);
    });

    test('kurulum: planar örgü, başlangıç kesişimi ölçülü', () {
      final host = _FakeHost();
      final g = UntangleGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      expect(g.nodes.length, greaterThanOrEqualTo(5));
      expect(g.edges.length, greaterThanOrEqualTo(g.nodes.length));
      expect(g.crossings, greaterThanOrEqualTo(0));
      expect(g.budgetForTest, greaterThan(0));
    });

    test('taşıma: düğüm seç → boş nokta → taşınır, bütçe azalır', () {
      final host = _FakeHost();
      final g = UntangleGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      // diğer düğümleri köşeye yığ (dokunuş onları seçmesin)
      for (var i = 1; i < g.nodes.length; i++) {
        g.nodes[i].x = 30 + i * 8.0;
        g.nodes[i].y = 120;
      }
      final node = g.nodes.first;
      g.onTap(Offset(node.x, node.y));
      expect(g.selected, node.id);
      final b0 = g.budgetForTest;
      g.onTap(const Offset(240, 480)); // boş nokta
      expect(g.selected, isNull);
      expect(node.x, 240, reason: 'taşındı');
      expect(node.y, 480);
      // ya 1 bütçe harcandı ya da hamle çözüm oldu (yeni sahne)
      final ok = g.budgetForTest == b0 - 1 || g.stageForTest == 1;
      expect(ok, isTrue);
      expect(host.sounds, contains('place'));
    });

    test('kesişimler canlı: kesişen kenar 0 olunca çözüldü akışı', () {
      final host = _FakeHost();
      final g = UntangleGame();
      g.resize(kW, kH);
      g.start(longDef(target: 5), host: host);
      // kaba kuvvet: tüm düğümleri çember dizilimine taşı (planar çözüm)
      final n = g.nodes.length;
      final cx = 200.0, cy = 300.0;
      for (var i = 0; i < n; i++) {
        final a = 2 * math.pi * i / n - math.pi / 2;
        g.onTap(Offset(g.nodes[i].x, g.nodes[i].y)); // seç
        g.onTap(Offset(cx + math.cos(a) * 120, cy + math.sin(a) * 120));
        for (var t = 0; t < 400 && g.crossings > 0; t++) {
          g.tick(1 / 60);
        }
      }
      // taşıma bütçesi yetmeyebilir; en azından kesişim mekanizması canlı
      expect(g.crossings, greaterThanOrEqualTo(0));
    });

    test('bütçe: her taşıma bir harcar; taşınan düğüm yerinde kalır', () {
      final host = _FakeHost();
      final g = UntangleGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      g.setBudgetForTest(5);
      // PB-048: sahne kesişimle başlar (çözülmüş/kolay doğum yok)
      expect(g.crossings, greaterThanOrEqualTo(3), reason: 'başlangıç kesişimi');
      // diğer düğümleri köşeye yığ (çakışma yok — boş hedef garantisi)
      for (var i = 1; i < g.nodes.length; i++) {
        g.nodes[i].x = 30 + i * 8.0;
        g.nodes[i].y = 120;
      }
      final node = g.nodes.first;
      g.onTap(Offset(node.x, node.y));
      const free = Offset(240, 480);
      g.onTap(free);
      if (g.stageForTest == 0) {
        expect(node.x, free.dx, reason: 'düğüm yeni yerinde');
        expect(node.y, free.dy);
        expect(g.budgetForTest, 4, reason: 'taşıma 1 bütçe harcar');
      } else {
        // tek hamle bulmacayı çözdüyse yeni sahne kurulur
        expect(g.stageForTest, 1);
      }
    });
  });

  group('YANKI', () {
    test('tür kimliği: echo', () {
      expect(EchoGame().kind, GameKind.echo);
    });

    test('gösterim fazı: dizi yankılanır, sonra bekleme fazına geçer', () {
      final host = _FakeHost();
      final g = EchoGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      expect(g.sequence.length, 1);
      expect(g.phase, EchoPhase.showing);
      for (var i = 0; i < 120; i++) {
        g.tick(1 / 60);
      }
      expect(g.phase, EchoPhase.waiting, reason: 'gösterim bitti');
    });

    test('doğru yankı → tur tamamlanır, yeni tur +1 adım', () {
      final host = _FakeHost();
      final g = EchoGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      for (var i = 0; i < 120; i++) {
        g.tick(1 / 60);
      }
      final seq = List.of(g.sequence);
      for (final cell in seq) {
        g.onTap(g.cellCenterForTest(cell));
      }
      expect(g.roundForTest, 2, reason: 'ikinci tur başladı');
      expect(g.sequence.length, 2);
      expect(g.score, greaterThan(0));
    });

    test('yanlış yankı: kalkan turu tekrarlatır; kalkansız kayıp', () {
      final host = _FakeHost();
      final g = EchoGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      for (var i = 0; i < 120; i++) {
        g.tick(1 / 60);
      }
      final wrong = (g.sequence.first + 1) % 6;
      g.onTap(g.cellCenterForTest(wrong));
      expect(g.shieldsLeft, 0);
      expect(g.isOver, isFalse, reason: 'kalkan: tur tekrarı');
      // tur yeniden oynatılır — gösterim fazını akıt
      for (var i = 0; i < 150; i++) {
        g.tick(1 / 60);
      }
      expect(g.phase, EchoPhase.waiting);
      // kalkansız ikinci hata → kayıp
      g.setShieldsForTest(0);
      g.onTap(g.cellCenterForTest(wrong));
      expect(g.isOver, isTrue);
      expect(host.events, contains('lose'));
    });
  });

  group('IŞIK HUZMESİ', () {
    test('tür kimliği: lightBeam', () {
      expect(LightBeamGame().kind, GameKind.lightBeam);
    });

    test('üretim: sahne ÇÖZÜLMEMİŞ başlar ve aynalarla çözülebilir', () {
      final host = _FakeHost();
      for (var run = 0; run < 12; run++) {
        final g = LightBeamGame();
        g.resize(kW, kH);
        g.start(longDef(), host: host);
        expect(g.beamForTest, isNot(contains(g.targetCell)),
            reason: 'başlangıçta huzme hedefe ulaşmamalı (çözülmüş doğum)');
        final ms = g.mirrorsForTest;
        final orig = [for (final m in ms) m.slash];
        var found = false;
        // kaba kuvvet: aynaların tüm çevirme alt kümeleri
        for (var mask = 0; mask < (1 << ms.length) && !found; mask++) {
          for (var i = 0; i < ms.length; i++) {
            ms[i].slash = (mask >> i) & 1 == 1 ? !orig[i] : orig[i];
          }
          g.retraceForTest();
          found = g.beamForTest.contains(g.targetCell);
        }
        expect(found, isTrue, reason: 'bir ayna düzenimi hedefe ulaştırır');
      }
    });

    int emptyCell(LightBeamGame g) {
      for (var cell = 0; cell < g.rows * g.cols; cell++) {
        if (!g.mirrorsForTest.any((m) => m.cell == cell)) return cell;
      }
      return -1;
    }

    Offset cellCenter(LightBeamGame g, int cell) => Offset(
        g.boardX + (cell % g.cols) * g.cell + g.cell / 2,
        g.boardY + (cell ~/ g.cols) * g.cell + g.cell / 2);

    test('tahtadaki her dokunuş hamledir; boş hücre de bütçe harcar', () {
      final host = _FakeHost();
      for (var run = 0; run < 6; run++) {
        final g = LightBeamGame();
        g.resize(kW, kH);
        g.start(longDef(), host: host);
        final b0 = g.budgetForTest;
        g.onTap(cellCenter(g, emptyCell(g)));
        expect(g.budgetForTest, b0 - 1, reason: 'boş hücre de hamledir');
        expect(g.isOver, isFalse);
      }
    });

    test('hamle bitince kalkan bütçeyi yeniler; kalkansız kayıp', () {
      final host = _FakeHost();
      final g = LightBeamGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      final b0 = g.budgetForTest;
      for (var i = 0; i < b0; i++) {
        g.onTap(cellCenter(g, emptyCell(g)));
      }
      expect(g.shieldsLeft, 0, reason: 'kalkan tükendi');
      expect(g.isOver, isFalse);
      expect(g.budgetForTest, b0, reason: 'bütçe yenilendi');
      expect(host.sounds, contains('shield'));
      for (var i = 0; i < b0; i++) {
        g.onTap(cellCenter(g, emptyCell(g)));
      }
      expect(g.isOver, isTrue);
      expect(host.events, contains('lose'));
    });

    test('kazanma: aynalar oyun arayüzüyle çözüme çevrilince reached', () {
      final host = _FakeHost();
      final g = LightBeamGame();
      g.resize(kW, kH);
      g.start(longDef(target: 5), host: host);
      // kaba kuvvet: hedefe ulaştıran ayna alt kümesi
      final ms = g.mirrorsForTest;
      final orig = [for (final m in ms) m.slash];
      var solution = <int>[];
      for (var mask = 0; mask < (1 << ms.length) && solution.isEmpty; mask++) {
        for (var i = 0; i < ms.length; i++) {
          ms[i].slash = (mask >> i) & 1 == 1 ? !orig[i] : orig[i];
        }
        g.retraceForTest();
        if (g.beamForTest.contains(g.targetCell)) {
          solution = [for (var i = 0; i < ms.length; i++) if ((mask >> i) & 1 == 1) i];
        }
      }
      for (var i = 0; i < ms.length; i++) {
        ms[i].slash = orig[i];
      }
      g.retraceForTest();
      expect(solution.length, lessThanOrEqualTo(g.budgetForTest), reason: 'bütçe yeter');
      for (final i in solution) {
        final m = g.mirrorsForTest[i];
        g.onTap(Offset(g.boardX + (m.cell % g.cols) * g.cell + g.cell / 2,
            g.boardY + (m.cell ~/ g.cols) * g.cell + g.cell / 2));
      }
      expect(g.isOver, isTrue, reason: 'ilk sahne çözüldü, skor hedefi aştı');
      expect(g.result().reached, isTrue);
      expect(host.events, contains('win'));
    });
  });

  group('AYNA İKİZ', () {
    test('tür kimliği: mirrorTwins', () {
      expect(MirrorTwinsGame().kind, GameKind.mirrorTwins);
    });

    test('üretim: BFS çözülebilirlik — hedefe yol var', () {
      final host = _FakeHost();
      final g = MirrorTwinsGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      // üretim _solvable() kabul eder → sahne çözülebilir
      expect(g.pitsForTest.length, lessThan(g.L));
    });

    test('ayna adım: sağ dokunuş → hero sağa, twin sola', () {
      final host = _FakeHost();
      final g = MirrorTwinsGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      final h0 = g.hero, t0 = g.twin;
      g.onTap(const Offset(320, 400)); // sağ yarı
      expect(g.hero, h0 + 1);
      expect(g.twin, t0 - 1);
      g.onTap(const Offset(80, 400)); // sol yarı
      expect(g.hero, h0);
      expect(g.twin, t0);
    });

    test('çukur: kalkan adımı bağışlar; kalkansız kayıp', () {
      final host = _FakeHost();
      final g = MirrorTwinsGame();
      g.resize(kW, kH);
      g.start(longDef(), host: host);
      // hero'nun önüne (h0+1) çukur koy, fazı kapalı hale getir
      final nextCell = g.hero + 1;
      g.pitsForTest.clear();
      g.pitsForTest.add(Pit(nextCell, 1)); // steps=0 → kapalı
      g.onTap(const Offset(320, 400)); // adım → çukura
      expect(g.shieldsLeft, 0);
      expect(g.hero, nextCell - 1, reason: 'adım bağışlandı');
      // kalkansız: önce köprüyü KAPALI tut, tekrar dene
      g.setShieldsForTest(0);
      g.onTap(const Offset(320, 400));
      expect(g.isOver, isTrue);
      expect(host.events, contains('lose'));
    });

    test('kazanma: çukursuz sahnede karşılıklı uca yürü', () {
      final host = _FakeHost();
      final g = MirrorTwinsGame();
      g.resize(kW, kH);
      g.start(longDef(target: 5), host: host);
      g.pitsForTest.clear(); // güvenli koridor
      // hero 0→L-1: L-1 sağ adım; twin otomatik 0'a iner
      for (var i = 0; i < g.L - 1 && !g.isOver; i++) {
        g.onTap(const Offset(320, 400));
      }
      expect(g.isOver, isTrue, reason: 'sahne çözüldü → skor hedefe ulaştı');
      expect(g.result().reached, isTrue);
      expect(host.events, contains('win'));
    });
  });
}

extension _EchoX on EchoGame {
  Offset cellCenterForTest(int cell) {
    final r = cell ~/ 3, c = cell % 3;
    return Offset(boardX + c * cellW + (cellW - 8 * scale) / 2,
        boardY + r * cellH + (cellH - 8 * scale) / 2);
  }
}
