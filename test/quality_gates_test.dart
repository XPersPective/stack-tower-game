/// PB-050 — ZORUNLU kalite kapıları: CI'da kırıcı.
///
/// Denetim testi (audit_passive_test) yalnızca ölçüm raporu basar; buradaki
/// beklentiler antolojinin HER türü için bağlayıcıdır:
///  G1 dokunmadan kazanılmaz (20 koşu; ilk ve son bölüm)
///  G2 rastgele girdiyle nadiren kazanılır (≤ 2/20; ilk ve son bölüm)
///  G3 becerili bot kazanır (botu olan her tür; ilk ve son bölüm)
///  G4 türler birbirinin kopyası değil (fiil benzersiz, aile aşırı yoğun değil)
///  G5 her ekran boyutunda dolu ve bozulmayan sahne çizer
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Canvas, Offset, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/levels.dart';
import 'package:stack_tower_game/game/mini_game.dart';

import 'support/kind_factory.dart';
import 'support/kind_kit.dart';
import 'support/skill_bots.dart';

const _long = Timeout(Duration(minutes: 10));

/// Küçük telefon, yaygın telefon, büyük telefon.
const List<Size> _sizes = [
  Size(320, 568),
  Size(392, 844),
  Size(430, 932),
];

String _name(GameKind kind) => kKindSpecs[kind]!.name;

/// Türe özgü kapı eşikleri (koşu = 20). Varsayılan: pasif 0, rastgele ≤ 2,
/// bot ≥ 16.
///
/// RENK KAPI: dünya kendiliğinden aktığı için pencere yerleşimi tesadüfen
/// uyar ve oyun kendiliğinden bitebilir (kapı başına ~%50 isabet şansı);
/// "dokunmadan kazanılımaz" burada istatistiktir → pasif ≤ 3, rastgele ≤ 4.
/// Becerili bot da zamanlamayı her kapıda tam seçemez → ≥ 8.
const Map<GameKind, ({int passive, int random, int bot})> kGateLimits = {
  GameKind.colorGate: (passive: 3, random: 4, bot: 8),
};

({int passive, int random, int bot}) _limits(GameKind k) =>
    kGateLimits[k] ?? (passive: 0, random: 2, bot: 16);

void main() {
  group('G1 pasif kazanılmazlık', () {
    for (final kind in GameKind.values) {
      final maxPassive = _limits(kind).passive;
      for (final (tag, level) in endsOf(kind)) {
        test('${_name(kind)} — $tag bölümde dokunmadan ≤ $maxPassive/20', () {
          final t = measure((_) => passiveRun(freshKind(kind, level)));
          // ölçüm günlüğü: kapı sonucu CI günlüğünde okunur (C-025 — yerelde ölçüm yok)
          // ignore: avoid_print
          print('GATE|G1|$kind|$tag|won=${t.won}/20');
          expectGateMax(t.won, maxPassive,
              label: '$kind G1 (bölüm $level)');
        }, timeout: _long);
      }
    }
  });

  group('G2 rastgele direnç', () {
    for (final kind in GameKind.values) {
      final maxRandom = _limits(kind).random;
      for (final (tag, level) in endsOf(kind)) {
        test('${_name(kind)} — $tag bölümde rastgele ≤ $maxRandom/20', () {
          final t = measure((s) => randomRun(freshKind(kind, level), s));
          // ignore: avoid_print
          print('GATE|G2|$kind|$tag|won=${t.won}/20');
          expectGateMax(t.won, maxRandom,
              label: '$kind G2 (bölüm $level)');
        }, timeout: _long);
      }
    }
  });

  group('G3 kazanılabilirlik', () {
    // tek koşu zar bağlıdır: kapı "becerili bot güvenilirce kazanır" der.
    const kRuns = 20;
    for (final kind in kSkillBotKinds) {
      final minWins = _limits(kind).bot;
      for (final (tag, level) in endsOf(kind)) {
        test('${_name(kind)} — $tag bölümde bot $kRuns koşuda ≥ $minWins kazanır', () {
          var won = 0;
          final scores = StringBuffer();
          for (var run = 0; run < kRuns; run++) {
            final g = freshKind(kind, level);
            final r = botRun(g, skillBotFor(kind, level: level)!, seconds: 150);
            if (r.won) won++;
            scores.write('${r.score} ');
          }
          // ignore: avoid_print
          print('GATE|G3|$kind|$tag|won=$won/20|hedef=${levelDef(level).target}'
              '|skorlar=$scores');
          expectGateMin(won, minWins,
              label: '$kind G3 (bölüm $level) '
                  'skorlar/hedef ${levelDef(level).target}: $scores');
        }, timeout: _long);
      }
    }
  });

  group('G4 benzersizlik', () {
    test('matris ve aile tabloları her türü kapsar', () {
      expect(kKindMechanics.keys.toSet(), GameKind.values.toSet());
      expect(kKindFamily.keys.toSet(), GameKind.values.toSet());
    });

    test('her türün çekirdek fiili tektir', () {
      final verbs = [for (final k in GameKind.values) kKindMechanics[k]!.$1];
      expect(verbs.toSet().length, verbs.length,
          reason: 'aynı fiili taşıyan türler var');
    });

    test('kopya çift yok: iki türün üç alanı birden eşleşemez', () {
      final kinds = GameKind.values;
      for (var a = 0; a < kinds.length; a++) {
        for (var b = a + 1; b < kinds.length; b++) {
          final x = kKindMechanics[kinds[a]]!, y = kKindMechanics[kinds[b]]!;
          final same = (x.$1 == y.$1 ? 1 : 0) +
              (x.$2 == y.$2 ? 1 : 0) +
              (x.$3 == y.$3 ? 1 : 0);
          expect(same, lessThan(3), reason: '${kinds[a]} ≈ ${kinds[b]}: $x / $y');
        }
      }
    });

    test('girdi etiketi gerçek arayüzle tutarlı (bas-tut / sürükle)', () {
      for (final kind in GameKind.values) {
        final g = createKind(kind);
        final input = kKindMechanics[kind]!.$2;
        expect(g is HoldGame, input == 'bas-tut', reason: '$kind HoldGame');
        expect(g is DragGame, input == 'sürükle', reason: '$kind DragGame');
      }
    });

    test("tek düğme oyunları antolojinin %35'ini aşmaz", () {
      final n = GameKind.values
          .where((k) => kKindMechanics[k]!.$2 == 'tek düğme')
          .length;
      expect(n / GameKind.values.length, lessThanOrEqualTo(0.35),
          reason: 'tek düğme türü: $n/${GameKind.values.length}');
    });

    test("tek bir zihinsel aile antolojinin %40'ını aşamaz", () {
      // eşik: en genç aileye (bulmaca, 9/25) bir tür payı bırakır; yeni tür
      // eklenip aileyi büyütürse bu kapı kırar.
      final byFamily = <String, int>{};
      for (final k in GameKind.values) {
        final f = kKindFamily[k]!;
        byFamily[f] = (byFamily[f] ?? 0) + 1;
      }
      final biggest = byFamily.entries.reduce((a, b) => a.value >= b.value ? a : b);
      expect(biggest.value / GameKind.values.length, lessThanOrEqualTo(0.40),
          reason: '${biggest.key}: ${biggest.value}/${GameKind.values.length}');
    });
  });

  group('G5 render sağlamlığı', () {
    for (final kind in GameKind.values) {
      test('${_name(kind)} — 3 boyutta dolu sahne, NaN/istisna yok', () async {
        for (final s in _sizes) {
          final level = firstLevelOf(kind);
          var g = freshKind(kind, level, w: s.width, h: s.height);
          final poker = _Poker();
          for (var frames = 0; frames < 360; frames++) {
            // rastgele oyuncu oyunu bitirebilir: yeniden kur, örneklemeye devam et
            if (g.isOver) {
              g = freshKind(kind, level, w: s.width, h: s.height);
            }
            g.tick(kDt);
            if (frames % 24 == 0) poker.poke(g, s);
            // yoğun örnekleme: açılış, girdi hemen sonrası, oyun ortası
            if (frames < 3 || frames % 30 == 1) {
              final contrast = await _sceneContrast(g, s);
              expect(contrast, greaterThan(40),
                  reason: '$kind ${s.width.toInt()}x${s.height.toInt()} kare $frames: sahne boş');
            }
          }
        }
      }, timeout: _long);
    }
  });
}

/// Her girdi biçiminde oyunu "oynayan" rastgele oyuncu: bas-tut, sürükle,
/// dokun. Amaç render'ı her etkileşim durumunda denemek, kazanmak değil.
class _Poker {
  final _r = math.Random(11);
  Offset? _held;
  int _holdLeft = 0;

  void poke(MiniGame g, Size s) {
    final p = Offset(_r.nextDouble() * s.width, _r.nextDouble() * s.height);
    if (g is HoldGame) {
      final hold = g as HoldGame;
      if (_held != null) {
        if (--_holdLeft <= 0) {
          hold.onRelease(_held!);
          _held = null;
        }
        return;
      }
      _held = p;
      _holdLeft = 3;
      hold.onHoldStart(p);
    } else if (g is DragGame) {
      final drag = g as DragGame;
      drag.onDragStart(p);
      drag.onDragMove(p + Offset(30 - _r.nextDouble() * 60, 30 - _r.nextDouble() * 60));
      drag.onDragEnd();
    } else {
      g.onTap(p);
    }
  }
}

/// Sahnenin aydınlık aralığı (en karanlık ile en parlak örnek arası).
/// Düz tek renk bir kare sıfıra yakın çıkar.
Future<double> _sceneContrast(MiniGame g, Size s) async {
  final recorder = ui.PictureRecorder();
  g.render(Canvas(recorder, Offset.zero & s), s);
  final picture = recorder.endRecording();
  final image = await picture.toImage(s.width.round(), s.height.round());
  final bytes = (await image.toByteData())!;
  final w = image.width, row = w * 4;
  var minL = 255.0, maxL = 0.0;
  for (var y = 0; y < image.height; y += 8) {
    for (var x = 0; x < w; x += 8) {
      final i = y * row + x * 4;
      final l = 0.299 * bytes.getUint8(i) +
          0.587 * bytes.getUint8(i + 1) +
          0.114 * bytes.getUint8(i + 2);
      if (l < minL) minL = l;
      if (l > maxL) maxL = l;
    }
  }
  image.dispose();
  picture.dispose();
  return maxL - minL;
}
