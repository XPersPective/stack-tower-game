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

  /// Tür için hazır fon: bölüm teması + tür vurgusu + tür motifi.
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
        accentHue: kKindSpecs[def.kind]?.accentHue);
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
