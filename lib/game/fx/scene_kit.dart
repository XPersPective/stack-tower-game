/// Stack Tower Game — SAHNE KİTİ (PB-049).
///
/// Antoloji türlerinin ortak atmosfer katmanı. KULE sahnesi (scene_painter)
/// katmanlı bir dünyaya sahipken diğer türler düz degrade fon üzerinde
/// oynuyordu (PB-047 görsel denetimi: 25 türün 24'ü aynı fon). Bu kit her
/// türün `render` başında aynı kalitede fon kurar:
///
///  gökyüzü degradesi → ışık kaynağı + hale → aurora şeritleri → yıldızlar
///  → türe özgü MOTİF (hayali silüet) → uzak silüet → yakın silüet
///  → zemin ışıması → hava efekti → vinyet
///
/// Tamamı prosedürel ve belirlenimci (varlık yok, rastgelelik yok); büyük
/// alanlarda `MaskFilter.blur` yerine gradyan kullanılır (kare bütçesi).
/// Dünya teması (`WorldTheme`) fonu, tür (`GameKind`) motifi ve vurgu rengini
/// belirler: böylece aynı tür farklı dünyada, farklı tür aynı dünyada ayrı
/// görünür.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../levels.dart' show GameKind, LevelDef, LevelDefKind, kKindSpecs;

/// Tür silüet motifi — ufuk çizgisinin ardındaki "hayali yerleşim".
enum SceneMotif { towers, crystals, gears, waves, arches, canopy, bubbles, circuit, lanterns, blocks }

/// Tür → motif eşlemesi (bir motif en fazla üç türde).
const Map<GameKind, SceneMotif> kSceneMotifs = {
  GameKind.stack: SceneMotif.towers,
  GameKind.catcher: SceneMotif.bubbles,
  GameKind.ring: SceneMotif.waves,
  GameKind.launch: SceneMotif.towers,
  GameKind.merge: SceneMotif.blocks,
  GameKind.path: SceneMotif.circuit,
  GameKind.sort: SceneMotif.lanterns,
  GameKind.balance: SceneMotif.arches,
  GameKind.defend: SceneMotif.gears,
  GameKind.rhythm: SceneMotif.lanterns,
  GameKind.colorGate: SceneMotif.crystals,
  GameKind.neonClean: SceneMotif.canopy,
  GameKind.encircle: SceneMotif.canopy,
  GameKind.pinRoute: SceneMotif.circuit,
  GameKind.flowLink: SceneMotif.waves,
  // zaman kırıcı: buz kristalleri (blok motifi mermiyle karışıyordu);
  // katamari: küpler (kabarcık motifi "yenebilir halka" yanılgısı veriyordu)
  GameKind.timeFreeze: SceneMotif.crystals,
  GameKind.katamariRoll: SceneMotif.blocks,
  GameKind.chain: SceneMotif.gears,
  GameKind.rotFit: SceneMotif.crystals,
  GameKind.wreckingCrew: SceneMotif.towers,
  GameKind.untangle: SceneMotif.canopy,
  GameKind.echo: SceneMotif.lanterns,
  GameKind.lightBeam: SceneMotif.arches,
  GameKind.mirrorTwins: SceneMotif.arches,
  GameKind.colorMix: SceneMotif.bubbles,
};

class SceneKit {
  SceneKit._();

  /// HSL → renk. [hue] 0..360 dışı değerleri sarar.
  static Color hsl(num hue, int s, int l, [double a = 1]) =>
      HSLColor.fromAHSL(a, hue % 360, s / 100, l / 100).toColor();

  /// Belirlenimci 0..1 sahte rastgele (indeks + tohum).
  static double hash(int i, [int seed = 0]) {
    var h = (i * 374761393 + seed * 668265263) & 0x7fffffff;
    h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff;
    return ((h ^ (h >> 16)) & 0xffff) / 0xffff;
  }

  /// Tür için hazır fon: bölüm teması + tür vurgusu + tür motifi + İMZA.
  static void backdropFor(Canvas canvas, Size size,
      {required LevelDef def,
      required double time,
      double scroll = 0,
      double horizon = 0.8}) {
    backdrop(canvas, size,
        theme: def.theme,
        time: time,
        scroll: scroll,
        horizon: horizon,
        motif: kSceneMotifs[def.kind] ?? SceneMotif.towers,
        accentHue: kKindSpecs[def.kind]?.accentHue,
        kind: def.kind);
  }

  /// Ortak atmosfer katmanı. Oyun sahnesinin EN ALTINA çizilir.
  static void backdrop(
    Canvas canvas,
    Size size, {
    required WorldTheme theme,
    required double time,
    double scroll = 0,
    double horizon = 0.8,
    SceneMotif motif = SceneMotif.towers,
    int? accentHue,
    GameKind? kind,
    bool weather = true,
  }) {
    if (size.width <= 0 || size.height <= 0) return;
    final w = size.width, h = size.height;
    final accent = (accentHue ?? theme.glow).toDouble();
    final full = Offset.zero & size;
    final hy = h * horizon.clamp(0.3, 0.96);

    // 1) gökyüzü
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, 0),
          Offset(0, h),
          [theme.bg1, theme.bg2, hsl(accent, 50, 15), theme.bg1],
          [0.0, 0.42, horizon, 1.0],
        ),
    );

    // 2) ışık kaynağı: disk + geniş hale (nefes alır)
    final breath = 1 + 0.03 * math.sin(time * 0.7);
    final lx = w * (0.18 + 0.64 * hash(theme.glow));
    final ly = h * 0.19;
    final halo = w * 0.62 * breath;
    canvas.drawCircle(
      Offset(lx, ly),
      halo,
      Paint()
        ..shader = ui.Gradient.radial(Offset(lx, ly), halo, [
          hsl(accent, 70, 72, .30),
          hsl(accent, 60, 55, .10),
          hsl(accent, 60, 50, 0),
        ], [0.0, 0.35, 1.0]),
    );
    canvas.drawCircle(
      Offset(lx, ly),
      w * 0.085,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(lx - w * 0.02, ly - w * 0.025),
          w * 0.085,
          [Colors.white.withValues(alpha: .95), hsl(accent, 55, 74, .9), hsl(accent, 60, 58, .75)],
          [0.0, 0.6, 1.0],
        ),
    );

    // 3) aurora şeritleri
    final hues = theme.hues;
    for (var k = 0; k < 2; k++) {
      final band = Path();
      final top = h * (0.07 + 0.06 * k);
      final amp = h * (0.035 + 0.012 * k);
      for (var i = 0; i <= 16; i++) {
        final x = w * i / 16;
        final y = top + math.sin(i * 0.55 + time * (0.35 + 0.1 * k) + k * 2.1) * amp;
        i == 0 ? band.moveTo(x, y) : band.lineTo(x, y);
      }
      for (var i = 16; i >= 0; i--) {
        final x = w * i / 16;
        final y = top +
            h * (0.05 + 0.03 * k) +
            math.sin(i * 0.55 + time * (0.35 + 0.1 * k) + k * 2.1) * amp;
        band.lineTo(x, y);
      }
      band.close();
      canvas.drawPath(
        band,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(w, 0),
            [
              hsl(hues[k % hues.length], 80, 60, 0),
              hsl(hues[k % hues.length], 80, 62, .13),
              hsl(hues[(k + 1) % hues.length], 80, 60, .09),
              hsl(hues[(k + 1) % hues.length], 80, 60, 0),
            ],
            [0.0, 0.35, 0.7, 1.0],
          ),
      );
    }

    // 4) yıldızlar (kırpışır)
    if (theme.weather != 'sand') {
      final star = Paint()..color = Colors.white;
      for (var i = 0; i < 54; i++) {
        final sx = (hash(i, 11) * w - scroll * 0.04) % w;
        final x = sx < 0 ? sx + w : sx;
        final y = hash(i, 23) * hy * 0.82;
        final tw = 0.22 + 0.5 * (0.5 + 0.5 * math.sin(time * 1.6 + i * 2.39));
        star.color = Colors.white.withValues(alpha: tw);
        canvas.drawCircle(Offset(x, y), 0.7 + hash(i, 31) * 1.3, star);
      }
    }

    // 5) türe özgü motif (ufun arkasında hayali silüet, vurgu rengine boyalı)
    _motif(canvas, w, h, hy, motif, accent, time, scroll);

    // 5b) TÜRE ÖZGÜ İMZA EFEKTİ — ekran görüntüsünden oyunun tanınması için
    // (PB-049 kabul ölçütü: "ekran görüntüsünden hangi oyun olduğu anlaşılır
    // mı?"). Her türün kendi imzası var; hepsi oyun katmanının ARDINDA
    // (oyuncuyu kapatmaz) ama derinlik zincirinde ayrı bir katmandır.
    if (kind != null) {
      _signature(canvas, w, h, hy, kind, accent, time, scroll);
    }

    // 6) uzak + yakın dünya silüetleri (paralaks)
    _silhouettes(canvas, w, h, hy, theme, 0.16, h * 0.11, hsl(theme.glow, 38, 9, .82), scroll, 7);
    _silhouettes(canvas, w, h, hy + h * 0.045, theme, 0.38, h * 0.085, hsl(theme.glow, 42, 5, .95), scroll, 91);

    // 7) zemin: ufuktan aşağı koyulaşma + ufuk ışık çizgisi
    canvas.drawRect(
      Rect.fromLTRB(0, hy - h * 0.02, w, h),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, hy - h * 0.02),
          Offset(0, h),
          [hsl(theme.glow, 45, 6, 0), hsl(theme.glow, 45, 6, .55), theme.bg1],
          [0.0, 0.25, 1.0],
        ),
    );
    canvas.drawRect(
      Rect.fromLTRB(0, hy - h * 0.05, w, hy),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, hy - h * 0.05),
          Offset(0, hy),
          [hsl(accent, 85, 60, 0), hsl(accent, 85, 60, .16)],
        ),
    );
    canvas.drawRect(
      Rect.fromLTRB(0, hy - 1, w, hy + 1),
      Paint()..color = hsl(accent, 90, 68, .45),
    );

    // 8) hava efekti
    if (weather) _weather(canvas, w, h, theme.weather, accent, time, scroll);

    // 9) vinyet
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w / 2, h * 0.45),
          math.max(w, h) * 0.75,
          [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: .42)],
          [0.0, 0.55, 1.0],
        ),
    );
  }

  /// TÜRE ÖZGÜ İMZA EFEKTİ (PB-049).
  ///
  /// Her türün ekranı kendinden ayrılır: bir görüntüden "bu hangi oyun?"
  /// sorusu türler arasında ayırt edilebilir cevap almalı. İmzalar oyun
  /// katmanının arkasında çizilir (oyuncuyu kapatmaz) ve vurgu rengini
  /// kullanır — böylece türün kimliği (accentHue) dünyadan bağımsız okunur.
  static void _signature(Canvas canvas, double w, double h, double hy,
      GameKind kind, double accent, double time, double scroll) {
    final line = Paint()
      ..color = hsl(accent, 85, 70, .30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = hsl(accent, 70, 55, .16);
    final glow = Paint()
      ..color = hsl(accent, 95, 75, .22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    final cy = h * 0.42;

    switch (kind) {
      // KULE — inşaat iskelesi ve blueprint kılavuz çizgileri
      case GameKind.stack:
        for (var i = 0; i < 4; i++) {
          final x = w * (0.16 + i * 0.23) + (scroll * 0.12) % (w * 0.23);
          canvas.drawLine(Offset(x, hy - h * 0.3), Offset(x, hy + h * 0.02), line);
          for (var k = 0; k < 3; k++) {
            final y = hy - h * 0.26 + k * h * 0.1;
            canvas.drawLine(Offset(x, y), Offset(x + w * 0.16, y), line);
          }
        }

      // YILDIZ AVCISI — düşen yıldız izleri + sepet kenarı parıltısı
      case GameKind.catcher:
        for (var i = 0; i < 7; i++) {
          final x = w * hash(i, 71);
          final y = (h * hash(i, 72) + time * 46 + scroll * 0.5) % h;
          canvas.drawLine(Offset(x, y), Offset(x, y + 22), line);
          canvas.drawCircle(Offset(x, y), 2.4, fill);
        }
        canvas.drawArc(
          Rect.fromCenter(
              center: Offset(w * 0.5, hy + h * 0.12),
              width: w * 0.46,
              height: w * 0.2),
          math.pi,
          math.pi,
          false,
          line,
        );

      // HALKA — radar taraması
      case GameKind.ring:
        final c = Offset(w * 0.5, cy);
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(c, w * (0.14 + i * 0.11), line);
        }
        final a = time * 1.2;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(c.dx + math.cos(a) * w * 0.36, c.dy + math.sin(a) * w * 0.36),
          Paint()
            ..color = hsl(accent, 95, 75, .18)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 12
            ..strokeCap = StrokeCap.round,
        );

      // FIRLAT — fırlatma rayı + yörünge noktaları
      case GameKind.launch:
        final ox = w * 0.5, oy = hy + h * 0.1;
        canvas.drawLine(Offset(ox - w * 0.3, oy), Offset(ox + w * 0.3, oy), line);
        for (var i = 0; i <= 10; i++) {
          final t = i / 10;
          final x = ox + (t - 0.5) * w * 0.6;
          final y = oy - math.sin(t * math.pi) * h * 0.28;
          canvas.drawCircle(Offset(x, y), 2.6, fill);
        }

      // BİRLEŞTİR — eşleşen hücre bağlantıları
      case GameKind.merge:
        for (var i = 0; i < 6; i++) {
          final x = w * (0.2 + (i % 3) * 0.3);
          final y = cy + (i ~/ 3) * h * 0.12;
          canvas.drawCircle(Offset(x, y), w * 0.06, line);
          final x2 = w * (0.2 + ((i + 1) % 3) * 0.3);
          final x3 = i < 3 ? x2 : x;
          canvas.drawLine(Offset(x, y), Offset(x3, y), line);
        }

      // TEK ÇİZGİ — devre izleri ve düğüm noktaları
      case GameKind.path:
        for (var i = 0; i < 5; i++) {
          final y0 = cy - h * 0.12 + i * h * 0.07;
          final p = Path()..moveTo(0, y0);
          for (var k = 1; k <= 6; k++) {
            p.lineTo(w * k / 6, y0 + math.sin(k * 1.3 + i + time * 0.4) * h * 0.03);
          }
          canvas.drawPath(p, line);
          for (var k = 1; k <= 5; k++) {
            canvas.drawCircle(
                Offset(w * k / 6, y0 + math.sin(k * 1.3 + i + time * 0.4) * h * 0.03),
                2.2,
                fill);
          }
        }

      // SIRALA — dikey tüpler ve sıvı seviyeleri
      case GameKind.sort:
        for (var i = 0; i < 5; i++) {
          final x = w * (0.16 + i * 0.17);
          final r = Rect.fromLTWH(x - w * 0.05, cy - h * 0.16, w * 0.1, h * 0.32);
          canvas.drawRRect(
              RRect.fromRectAndRadius(r, const Radius.circular(12)), line);
          final lv = (0.25 +
                  0.6 *
                      (0.5 + 0.5 * math.sin(time * 0.8 + i * 1.1))) *
              r.height;
          canvas.drawRect(
              Rect.fromLTWH(r.left + 2, r.bottom - lv, r.width - 4, lv),
              fill);
        }

      // DENGE — fulcrum + denge kirişi
      case GameKind.balance:
        final c = Offset(w * 0.5, hy + h * 0.02);
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy)
              ..lineTo(c.dx - w * 0.12, c.dy + h * 0.08)
              ..lineTo(c.dx + w * 0.12, c.dy + h * 0.08)
              ..close(),
            fill);
        final tilt = math.sin(time * 0.9) * 0.18;
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(tilt);
        canvas.drawLine(Offset(-w * 0.28, 0), Offset(w * 0.28, 0), line);
        canvas.drawCircle(Offset(-w * 0.28, 0), 5, glow);
        canvas.drawCircle(Offset(w * 0.28, 0), 5, glow);
        canvas.restore();

      // SAVUN — kalkan kubbesi + altıgen doku
      case GameKind.defend:
        final c = Offset(w * 0.5, cy);
        canvas.drawArc(
            Rect.fromCenter(center: c, width: w * 0.5, height: w * 0.5),
            math.pi,
            math.pi,
            false,
            line);
        for (var i = 0; i < 8; i++) {
          final a = math.pi + (i + 0.5) * math.pi / 8;
          canvas.drawLine(
              Offset(c.dx + math.cos(a) * w * 0.25, c.dy + math.sin(a) * w * 0.25),
              Offset(c.dx, c.dy),
              line);
        }

      // RİTİM — equalizer barları
      case GameKind.rhythm:
        for (var i = 0; i < 13; i++) {
          final x = w * 0.08 + i * w * 0.07;
          final amp = 0.25 +
              0.7 *
                  (0.5 +
                      0.5 *
                          math.sin(time * 3.1 + i * 0.7) *
                              math.sin(time * 1.3 + i * 0.21));
          final hgt = h * 0.26 * amp;
          canvas.drawRect(
              Rect.fromLTWH(x - 3, cy + h * 0.14 - hgt, 6, hgt),
              fill);
        }

      // RENK KAPI — dikey ışık perdeleri
      case GameKind.colorGate:
        for (var i = 0; i < 4; i++) {
          final x = w * (0.2 + i * 0.2);
          final bw = w * 0.075;
          final hgt = h * 0.3;
          canvas.drawRect(
              Rect.fromLTWH(x - bw / 2, cy - hgt / 2, bw, hgt),
              Paint()
                ..shader = ui.Gradient.linear(
                  Offset(0, cy - hgt / 2),
                  Offset(0, cy + hgt / 2),
                  [hsl(accent + i * 40, 90, 70, .02), hsl(accent + i * 40, 90, 72, .26)],
                ),
          );
          canvas.drawRect(
              Rect.fromLTWH(x - bw / 2, cy - hgt / 2, bw, hgt),
              line);
        }

      // NEON TEMİZLİK — bal peteği kafes
      case GameKind.neonClean:
        final r = w * 0.075;
        for (var row = 0; row < 4; row++) {
          for (var col = 0; col < 5; col++) {
            final x = w * 0.14 + col * w * 0.18 + (row.isOdd ? w * 0.09 : 0);
            final y = cy - h * 0.1 + row * r * 1.5;
            final p = Path();
            for (var k = 0; k < 6; k++) {
              final a = math.pi / 3 * k + math.pi / 6;
              final px = x + math.cos(a) * r, py = y + math.sin(a) * r;
              k == 0 ? p.moveTo(px, py) : p.lineTo(px, py);
            }
            p.close();
            canvas.drawPath(p, line);
          }
        }

      // ÇEVRELE — hedef retikülü + yakalama çemberi
      case GameKind.encircle:
        final c = Offset(w * 0.5, cy);
        for (var i = 0; i < 3; i++) {
          final rr = w * (0.18 + i * 0.1);
          for (var k = 0; k < 12; k++) {
            final a = k * math.pi / 6 + time * 0.3;
            canvas.drawLine(
                Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr),
                Offset(c.dx + math.cos(a) * (rr + 9), c.dy + math.sin(a) * (rr + 9)),
                line);
          }
        }

      // ZİNCİR — halka halka zincir
      case GameKind.chain:
        for (var i = 0; i < 7; i++) {
          final x = w * 0.16 + i * w * 0.11;
          final y = cy + math.sin(i * 0.9 + time * 0.7) * h * 0.02;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(i.isEven ? 0.5 : -0.5);
          canvas.drawOval(
              Rect.fromCenter(center: Offset.zero, width: w * 0.1, height: w * 0.055),
              line);
          canvas.restore();
        }

      // PİN SIRRI — yol şeridi ve kavşak tabelaları
      case GameKind.pinRoute:
        final y = cy + h * 0.06;
        canvas.drawLine(Offset(0, y), Offset(w, y), line);
        for (var i = 0; i < 7; i++) {
          final x = w * (0.06 + i * 0.15) + (scroll * 0.2) % (w * 0.15);
          canvas.drawRect(
              Rect.fromLTWH(x, y - 3, w * 0.07, 6),
              fill);
        }
        for (var i = 0; i < 3; i++) {
          final x = w * (0.22 + i * 0.28);
          canvas.drawLine(Offset(x, y), Offset(x, y - h * 0.12), line);
          canvas.drawCircle(Offset(x, y - h * 0.12), 4, glow);
        }

      // NEON AKIŞ — akış çizgileri
      case GameKind.flowLink:
        for (var i = 0; i < 6; i++) {
          final p = Path();
          for (var k = 0; k <= 14; k++) {
            final x = w * k / 14;
            final y = cy - h * 0.12 +
                i * h * 0.045 +
                math.sin(k * 0.7 + time * 1.3 + i * 0.6) * h * 0.03;
            k == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
          }
          canvas.drawPath(p, line);
        }

      // ZAMAN KIRICI — saat kadranı ve donmuş halka
      case GameKind.timeFreeze:
        final c = Offset(w * 0.5, cy);
        canvas.drawCircle(c, w * 0.19, line);
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          canvas.drawLine(
              Offset(c.dx + math.cos(a) * w * 0.16, c.dy + math.sin(a) * w * 0.16),
              Offset(c.dx + math.cos(a) * w * 0.19, c.dy + math.sin(a) * w * 0.19),
              line);
        }
        canvas.drawLine(c, Offset(c.dx + math.cos(time * 0.3) * w * 0.13,
            c.dy + math.sin(time * 0.3) * w * 0.13), line);

      // DÖNDÜR-GEÇ — dişli çark ve dönüş yayı
      case GameKind.rotFit:
        final c = Offset(w * 0.5, cy);
        final rr = w * 0.17;
        canvas.drawCircle(c, rr * 0.7, line);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4 + time * 0.5;
          canvas.drawRect(
              Rect.fromCenter(
                  center: Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr),
                  width: rr * 0.34,
                  height: rr * 0.22),
              fill);
        }
        canvas.drawArc(
            Rect.fromCircle(center: c, radius: rr * 1.35),
            time * 0.8,
            1.4,
            false,
            line);

      // KATAMARİ ROLL — hız çizgileri ve yuvarlanma izi
      case GameKind.katamariRoll:
        for (var i = 0; i < 8; i++) {
          final y = cy - h * 0.1 + i * h * 0.032;
          final len = w * (0.16 + 0.3 * hash(i, 81)) *
              (0.6 + 0.4 * math.sin(time * 2 + i));
          final x = (w * 1.3 - (scroll * 1.6 + time * 130) % (w * 1.5));
          canvas.drawLine(Offset(x, y), Offset(x + len, y), line);
        }

      // RENK LABI — boya damlaları ve renk çemberi
      case GameKind.colorMix:
        final c = Offset(w * 0.5, cy);
        canvas.drawArc(
            Rect.fromCircle(center: c, radius: w * 0.2), 0, math.pi * 1.6, false,
            line);
        for (var i = 0; i < 7; i++) {
          final a = i * math.pi * 2 / 7 + time * 0.4;
          final rr = w * (0.12 + 0.05 * math.sin(time + i));
          canvas.drawCircle(
              Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr),
              w * 0.022,
              fill);
        }

      // YIKIM EKİBİ — vinç kolu ve sarkaç
      case GameKind.wreckingCrew:
        final ox = w * 0.72, oy = cy - h * 0.14;
        canvas.drawLine(Offset(ox, oy), Offset(ox - w * 0.3, oy), line);
        canvas.drawLine(Offset(ox, oy), Offset(ox, oy + h * 0.12), line);
        final sw = math.sin(time * 1.1) * w * 0.16;
        canvas.drawLine(Offset(ox - w * 0.3, oy), Offset(ox - w * 0.3 + sw, oy + h * 0.2),
            line);
        canvas.drawCircle(Offset(ox - w * 0.3 + sw, oy + h * 0.2), w * 0.045, glow);

      // DÜĞÜM ÇÖZ — ip düğümleri
      case GameKind.untangle:
        for (var i = 0; i < 4; i++) {
          final x = w * (0.24 + i * 0.17);
          final y = cy + math.sin(i * 1.4 + time * 0.5) * h * 0.04;
          canvas.drawOval(
              Rect.fromCenter(center: Offset(x, y), width: w * 0.13, height: w * 0.08),
              line);
        }

      // YANKI — yankı panelleri
      case GameKind.echo:
        for (var i = 0; i < 4; i++) {
          final r = Rect.fromCenter(
              center: Offset(w * 0.5, cy),
              width: w * (0.2 + i * 0.14),
              height: h * (0.12 + i * 0.06));
          canvas.drawRRect(
              RRect.fromRectAndRadius(r, const Radius.circular(10)),
              line);
        }

      // IŞIK HUZMESİ — ayna panelleri ve yansıma
      case GameKind.lightBeam:
        final c = Offset(w * 0.5, cy);
        for (var i = 0; i < 3; i++) {
          final a = -0.5 + i * 0.5;
          final x = c.dx + math.cos(a) * w * 0.3;
          final y = c.dy + math.sin(a) * h * 0.14;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(a);
          canvas.drawRect(
              Rect.fromCenter(center: Offset.zero, width: w * 0.05, height: h * 0.1),
              line);
          canvas.restore();
          canvas.drawLine(c, Offset(x, y), line);
        }

      // AYNA İKİZ — dikey ayna ekseni ve yansıma
      case GameKind.mirrorTwins:
        final mx = w * 0.5;
        canvas.drawLine(Offset(mx, hy - h * 0.28), Offset(mx, hy + h * 0.02), line);
        for (var i = 0; i < 4; i++) {
          final y = cy - h * 0.12 + i * h * 0.07;
          final r = w * 0.06;
          canvas.drawCircle(Offset(mx - w * 0.16, y), r, line);
          canvas.drawCircle(Offset(mx + w * 0.16, y), r, line);
          canvas.drawLine(
              Offset(mx - w * 0.16 - r, y), Offset(mx - w * 0.16 + r, y), line);
          canvas.drawLine(
              Offset(mx + w * 0.16 - r, y), Offset(mx + w * 0.16 + r, y), line);
        }

    }
  }

  /// Dünya silüeti: `WorldTheme.silhouette` türüne göre biçim.
  static void _silhouettes(Canvas canvas, double w, double h, double baseY,
      WorldTheme theme, double parallax, double maxH, Color color, double scroll, int seed) {
    final paint = Paint()..color = color;
    final off = (scroll * parallax) % (w + 80);
    final kind = theme.silhouette;
    if (kind == 'dunes') {
      final path = Path()..moveTo(-40, baseY + 4);
      for (var i = 0; i <= 24; i++) {
        final x = -40 + (w + 80) * i / 24 - off;
        final y = baseY - maxH * (0.35 + 0.65 * (0.5 + 0.5 * math.sin(i * 0.9 + seed)));
        path.lineTo(x, y);
      }
      path.lineTo(w + 40, baseY + 4);
      path.close();
      canvas.drawPath(path, paint);
      return;
    }
    var x = -60.0;
    var i = 0;
    while (x < w + 60) {
      final cw = 22 + hash(i, seed) * 34;
      final ch = maxH * (0.35 + hash(i, seed + 1) * 0.65);
      final px = x - off + (off > 0 ? 0 : 0);
      final sx = ((px + 60) % (w + 120)) - 60; // sarma
      switch (kind) {
        case 'city':
          canvas.drawRect(Rect.fromLTWH(sx, baseY - ch, cw * 0.62, ch), paint);
          if (hash(i, seed + 2) > 0.45) {
            // anten
            canvas.drawRect(Rect.fromLTWH(sx + cw * 0.29, baseY - ch - ch * 0.35, 1.4, ch * 0.35), paint);
          }
        case 'trees':
          final path = Path()
            ..moveTo(sx - cw * 0.5, baseY)
            ..lineTo(sx + cw * 0.1, baseY - ch)
            ..lineTo(sx + cw * 0.7, baseY)
            ..close();
          canvas.drawPath(path, paint);
        case 'ice':
          final lean = (hash(i, seed + 3) - 0.5) * cw * 0.6;
          final path = Path()
            ..moveTo(sx, baseY)
            ..lineTo(sx + cw * 0.3 + lean, baseY - ch)
            ..lineTo(sx + cw * 0.6, baseY)
            ..close();
          canvas.drawPath(path, paint);
        case 'rocks':
          canvas.drawOval(Rect.fromLTWH(sx, baseY - ch * 0.7, cw, ch), paint);
        case 'volcano':
          final path = Path()
            ..moveTo(sx - cw * 0.3, baseY)
            ..lineTo(sx + cw * 0.3, baseY - ch)
            ..lineTo(sx + cw * 0.45, baseY)
            ..close();
          canvas.drawPath(path, paint);
        default:
          canvas.drawRect(Rect.fromLTWH(sx, baseY - ch, cw * 0.6, ch), paint);
      }
      x += cw * 0.72;
      i++;
    }
    // şehir: aydınlık pencereler
    if (kind == 'city') {
      final lit = Paint()..color = hsl(theme.glow, 80, 70, .45);
      x = -60;
      i = 0;
      while (x < w + 60) {
        final cw = 22 + hash(i, seed) * 34;
        final ch = maxH * (0.35 + hash(i, seed + 1) * 0.65);
        final sx = (((x - off) + 60) % (w + 120)) - 60;
        for (var k = 0; k < 3; k++) {
          if (hash(i * 7 + k, seed + 5) > 0.5) {
            canvas.drawRect(
              Rect.fromLTWH(sx + 3 + k * 6, baseY - ch + 6 + hash(i + k, seed + 6) * (ch - 12), 2.6, 3.4),
              lit,
            );
          }
        }
        x += cw * 0.72;
        i++;
      }
    }
  }

  /// Türe özgü motif: ufuk arkasında yükselen, vurgu rengiyle boyalı biçimler.
  static void _motif(Canvas canvas, double w, double h, double baseY, SceneMotif motif,
      double accent, double time, double scroll) {
    final fill = Paint()..color = hsl(accent, 60, 30, .22);
    final line = Paint()
      ..color = hsl(accent, 80, 62, .34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final off = (scroll * 0.26) % (w / 3);
    for (var i = -1; i < 4; i++) {
      final cx = i * (w / 3) + w / 6 - off + ((i + 4) % 2) * w * 0.07;
      final hh = h * (0.14 + 0.08 * hash(i + 1, 3));
      switch (motif) {
        case SceneMotif.towers:
          canvas.drawRect(Rect.fromLTWH(cx - w * 0.035, baseY - hh * 1.5, w * 0.07, hh * 1.5), fill);
          canvas.drawRect(Rect.fromLTWH(cx - w * 0.012, baseY - hh * 1.9, w * 0.024, hh * 0.4), fill);
          canvas.drawLine(Offset(cx, baseY - hh * 1.9), Offset(cx, baseY - hh * 2.2), line);
        case SceneMotif.crystals:
          final lean = (hash(i, 5) - 0.5) * w * 0.08;
          final p = Path()
            ..moveTo(cx - w * 0.045, baseY)
            ..lineTo(cx + lean, baseY - hh * 1.7)
            ..lineTo(cx + w * 0.045, baseY)
            ..close();
          canvas.drawPath(p, fill);
          canvas.drawLine(Offset(cx + lean, baseY - hh * 1.7), Offset(cx - w * 0.045, baseY), line);
        case SceneMotif.gears:
          final r = hh * 0.55;
          canvas.drawCircle(Offset(cx, baseY - r * 1.1), r, fill);
          for (var t = 0; t < 8; t++) {
            final a = t * math.pi / 4 + time * 0.15 * (i.isEven ? 1 : -1);
            canvas.drawRect(
              Rect.fromCenter(center: Offset(cx + math.cos(a) * r * 1.15, baseY - r * 1.1 + math.sin(a) * r * 1.15), width: r * 0.22, height: r * 0.22),
              fill,
            );
          }
          canvas.drawCircle(Offset(cx, baseY - r * 1.1), r * 0.3, Paint()..color = hsl(accent, 60, 12, .6));
        case SceneMotif.waves:
          for (var k = 0; k < 3; k++) {
            canvas.drawArc(
              Rect.fromCenter(center: Offset(cx, baseY + hh * 0.2), width: w * 0.26 - k * w * 0.06, height: hh * 1.1 - k * hh * 0.24),
              math.pi, math.pi, false, line,
            );
          }
        case SceneMotif.arches:
          canvas.drawArc(
            Rect.fromCenter(center: Offset(cx, baseY), width: w * 0.3, height: hh * 1.6),
            math.pi, math.pi, false, fill,
          );
          canvas.drawCircle(Offset(cx, baseY), hh * 0.14, Paint()..color = hsl(accent, 60, 12, .7));
        case SceneMotif.canopy:
          for (var k = 0; k < 4; k++) {
            final r = hh * (0.25 + hash(i * 4 + k, 8) * 0.3);
            canvas.drawCircle(
              Offset(cx + (hash(i * 4 + k, 9) - 0.5) * w * 0.2, baseY - hh * (0.5 + hash(i * 4 + k, 10) * 0.9)),
              r, fill,
            );
          }
        case SceneMotif.bubbles:
          for (var k = 0; k < 5; k++) {
            final r = hh * (0.1 + hash(i * 5 + k, 12) * 0.22);
            final rise = (time * 14 + hash(i * 5 + k, 13) * baseY) % baseY;
            final bx = cx + math.sin(time * 0.8 + k * 1.7 + i) * w * 0.05;
            canvas.drawCircle(Offset(bx, baseY - rise), r, line);
          }
        case SceneMotif.circuit:
          final p = Path()..moveTo(cx - w * 0.13, baseY);
          for (var k = 1; k <= 5; k++) {
            final ny = baseY - hh * 0.32 * k;
            final nx = cx - w * 0.13 + (hash(i * 5 + k, 14) - 0.5) * w * 0.22;
            p..lineTo(nx, baseY - hh * 0.32 * (k - 1))..lineTo(nx, ny);
          }
          canvas.drawPath(p, line);
          canvas.drawCircle(Offset(cx - w * 0.13 + (hash(i * 5 + 5, 14) - 0.5) * w * 0.22, baseY - hh * 1.6), hh * 0.09, fill);
        case SceneMotif.lanterns:
          final sway = math.sin(time * 0.9 + i * 1.3) * w * 0.02;
          final ly = baseY - hh * (0.9 + hash(i, 15) * 0.7);
          canvas.drawLine(Offset(cx, 0), Offset(cx + sway, ly), line);
          canvas.drawCircle(Offset(cx + sway, ly + hh * 0.09), hh * 0.1, fill);
          canvas.drawCircle(Offset(cx + sway, ly + hh * 0.09), hh * 0.22, Paint()..color = hsl(accent, 85, 65, .14));
        case SceneMotif.blocks:
          for (var k = 0; k < 3; k++) {
            final bw = w * (0.11 - k * 0.02);
            canvas.drawRect(
              Rect.fromLTWH(cx - bw / 2 + (hash(i * 3 + k, 16) - 0.5) * w * 0.05, baseY - hh * (0.5 + k * 0.52), bw, hh * 0.42),
              k.isEven ? fill : line,
            );
          }
      }
    }
  }

  /// Hava efekti: dünya temasının `weather` alanı.
  static void _weather(Canvas canvas, double w, double h, String weather, double accent, double time, double scroll) {
    const n = 26;
    switch (weather) {
      case 'leaves':
        final p = Paint()..color = hsl(accent, 60, 55, .55);
        for (var i = 0; i < n; i++) {
          final t = (time * (26 + hash(i, 41) * 20) + hash(i, 42) * h + scroll * 0.5) % h;
          final x = (hash(i, 43) * w + math.sin(time * 1.3 + i) * w * 0.04) % w;
          canvas.save();
          canvas.translate(x, t);
          canvas.rotate(time * 1.8 + i);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 7, height: 4), const Radius.circular(2)), p);
          canvas.restore();
        }
      case 'sand':
        final p = Paint()
          ..color = hsl(accent, 50, 70, .13)
          ..strokeWidth = 1.2;
        for (var i = 0; i < n; i++) {
          final t = (time * (90 + hash(i, 44) * 80) + hash(i, 45) * w) % (w + 120) - 60;
          final y = hash(i, 46) * h;
          canvas.drawLine(Offset(t, y), Offset(t + 34 + hash(i, 47) * 30, y + 5), p);
        }
      case 'snow':
        final p = Paint()..color = Colors.white.withValues(alpha: .7);
        for (var i = 0; i < n; i++) {
          final t = (time * (22 + hash(i, 48) * 26) + hash(i, 49) * h + scroll * 0.6) % h;
          final x = (hash(i, 50) * w + math.sin(time * 0.9 + i * 1.9) * w * 0.03) % w;
          p.color = Colors.white.withValues(alpha: .3 + hash(i, 51) * .5);
          canvas.drawCircle(Offset(x, t), 1.2 + hash(i, 52) * 1.8, p);
        }
      case 'embers':
        for (var i = 0; i < n; i++) {
          final ph = (time * (0.12 + hash(i, 53) * 0.1) + hash(i, 54)) % 1.0;
          final x = (hash(i, 55) * w + math.sin(time * 1.1 + i * 2.3) * w * 0.05) % w;
          final y = h - ph * h;
          final a = math.sin(ph * math.pi) * .85;
          canvas.drawCircle(Offset(x, y), 1.4 + hash(i, 56) * 1.6, Paint()..color = hsl(28, 95, 62, a));
        }
      default: // stars: kayan yıldız (4 sn'de bir)
        final ph = (time % 4) / 4;
        if (ph < 0.18) {
          final k = ph / 0.18;
          final sx = w * (0.15 + 0.7 * hash((time ~/ 4).toInt(), 57));
          final sy = h * (0.08 + 0.2 * hash((time ~/ 4).toInt(), 58));
          canvas.drawLine(
            Offset(sx + k * w * 0.22, sy + k * h * 0.09),
            Offset(sx + k * w * 0.22 - w * 0.07, sy + k * h * 0.09 - h * 0.028),
            Paint()
              ..color = Colors.white.withValues(alpha: math.sin(k * math.pi) * .7)
              ..strokeWidth = 1.6,
          );
        }
    }
  }
}
