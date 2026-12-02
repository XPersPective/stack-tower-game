/// PB-050 — KAPILARIN KIRMIZIYA DÖNDÜĞÜNÜN KANITI (negatif test).
///
/// Kalite kapıları (G1 pasif, G2 rastgele, G3 beceri) CI'da ZORUNLUDUR.
/// Bir kapının "yazılmış olması" yetmez — gerçekten ihlal edildiğinde testin
/// KIRMIZIya döndüğü kanıtlanmalıdır. Bu dosya o kanıtı üretir:
/// kapı denetim yardımcıları ihlal değerinde istisna atar.
///
/// Kapı denetimleri `support/kind_kit.dart` içindeki TEK noktadan geçer
/// (expectGateMax / expectGateMin) — böylece burada doğrulanan davranış CI'daki
/// gerçek kapılarla birebir aynıdır.
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/kind_kit.dart';

void main() {
  group('G1 pasif kazanılmazlık kapısı', () {
    test('dokunmadan kazanan oyuncu kapıyı kırar', () {
      expect(
          () => expectGateMax(1, 0, label: 'pasif'),
          throwsA(isA<TestFailure>()),
          reason: 'pasif kazanım 0 olmalı — 1 kazanç kapıyı kırmalı');
    });

    test('dokunmadan kazanamayan oyuncu kapıdan geçer', () {
      expect(() => expectGateMax(0, 0, label: 'pasif'), returnsNormally);
    });
  });

  group('G2 rastgele direnç kapısı', () {
    test('rastgele fazla kazanınca kapı kırar', () {
      expect(
          () => expectGateMax(3, 2, label: 'rastgele'),
          throwsA(isA<TestFailure>()),
          reason: 'rastgele kazanım ≤ 2/20 olmalı');
    });

    test('rastgele dirençli oyun kapıdan geçer', () {
      expect(() => expectGateMax(2, 2, label: 'rastgele'), returnsNormally);
    });
  });

  group('G3 beceriyle kazanılabilirlik kapısı', () {
    test('bot kazanamıyorsa kapı kırar', () {
      expect(
          () => expectGateMin(15, 16, label: 'bot'),
          throwsA(isA<TestFailure>()),
          reason: 'becerili bot ≥ 16/20 kazanmalı');
    });

    test('becerili bot kazanıyorsa kapıdan geçer', () {
      expect(() => expectGateMin(16, 16, label: 'bot'), returnsNormally);
    });
  });

  group('kapı istisnası anlamlı', () {
    test('ihlal mesajı hangi kapıyı ve değerleri söyler', () {
      try {
        expectGateMax(7, 2, label: 'KATAMARİ ROLL G2');
        fail('ihlal yakalanmadı');
      } on TestFailure catch (e) {
        final msg = e.message.toString();
        expect(msg, contains('KATAMARİ ROLL G2'));
        expect(msg, contains('7'));
      }
    });
  });
}
