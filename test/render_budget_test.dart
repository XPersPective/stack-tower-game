/// PB-049 — KARE BÜTÇESİ KAPISI: her antoloji türünün kare başına boyama
/// süresi 16.6 ms (60 fps) altında olmalı.
///
/// Ölçüm Dart tarafındaki komut kaydıdır (düzenek atılır; asıl maliyet
/// rasterdadır) — ama oyun sahnesinin kaç çizim komutu ürettiğini ölçer ve
/// "her karede 2000 path" gibi regresyonları yakalar. Yüklü makinelerde
/// duvar saati gürültülüdür: 5 ölçümün EN DÜŞÜĞÜ alınır.
///
/// CI'da (ölçülebilir makine) SIKI denetlenir; yerelde aşım "atlandı"
/// sayılır ve uyarı basılır.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Canvas, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/levels.dart';

import 'support/kind_factory.dart';
import 'support/kind_kit.dart';

const double _kFrameBudgetMs = 16.6;
const double _kW = 392, _kH = 844;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PB-049 kare bütçesi (her tür < 16.6 ms/kare)', () {
    for (final kind in GameKind.values) {
      test('${kind.name} — ilk bölüm karesi bütçede', () {
        final level = firstLevelOf(kind);
        final g = freshKind(kind, level, w: _kW, h: _kH);
        // oyunun "dolu" anı: birkaç kare ilerlet (nesneler sahneye yerleşsin)
        for (var i = 0; i < 30; i++) {
          g.tick(1 / 60);
        }
        final size = Size(_kW, _kH);

        double measure() {
          final rec = ui.PictureRecorder();
          final canvas = Canvas(rec);
          for (var i = 0; i < 10; i++) {
            g.render(canvas, size); // ısınma
          }
          const frames = 40;
          final sw = Stopwatch()..start();
          for (var i = 0; i < frames; i++) {
            g.render(canvas, size);
          }
          sw.stop();
          return sw.elapsedMicroseconds / frames / 1000;
        }

        final runs = [for (var i = 0; i < 5; i++) measure()];
        final best = runs.reduce((a, b) => a < b ? a : b);
        final strict = Platform.environment['CI'] == 'true';
        // ignore: avoid_print
        print('budget|${kind.name}|min=${best.toStringAsFixed(3)}ms '
            '|all=${runs.map((e) => e.toStringAsFixed(2)).join(",")}');
        if (strict) {
          expect(best, lessThan(_kFrameBudgetMs),
              reason: '${kind.name}: kare boyama bütçesi aşıldı '
                  '(${best.toStringAsFixed(2)}ms)');
        } else if (best >= _kFrameBudgetMs) {
          markTestSkipped('yerel makine yüklü (${best.toStringAsFixed(2)}ms) '
              "— CI'da sıkı denetlenir");
        }
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  });
}
