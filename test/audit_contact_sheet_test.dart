/// Görsel denetim temas sayfaları (token tasarrufu aracı).
///
/// `.project-brain/evidence/audit-visual/` altındaki `<tür>_1.png` ve
/// `<tür>_2.png` dosyalarını (her biri 784×1688) yan yana getirir: her karede
/// hücre 313×674, sol üst köşede türün GameKind sıra numarası (3×5 piksel
/// rakam, yazı tipi gerekmez). Böylece 50 görüntü 4 sayfada incelenir.
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:stack_tower_game/game/levels.dart';

const _kSrc = '.project-brain/evidence/audit-visual';
const _kOut = '$_kSrc/sheets';
const double _kCellW = 313, _kCellH = 674, _kPad = 2;
const int _kCols = 5;

// 3x5 piksel rakamlar; bit 14 = sol üst (Dart'ta 0b sabiti yok).
const List<int> _kDigits = [
  0x7B6F, // 0
  0x2C97, // 1
  0x73CF, // 2
  0x739F, // 3
  0x5BC9, // 4
  0x79CF, // 5
  0x79DF, // 6
  0x7292, // 7
  0x7BDF, // 8
  0x7B9F, // 9
];

void _drawIndex(Canvas canvas, Offset at, int value) {
  const px = 6.0;
  final text = '$value';
  final w = text.length * 4 * px + 8, h = 5 * px + 8;
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(at.dx, at.dy, w, h), const Radius.circular(4)),
    Paint()..color = const Color(0xE6000000),
  );
  var x = at.dx + 4;
  for (final ch in text.codeUnits) {
    final bits = _kDigits[ch - 0x30];
    for (var i = 0; i < 15; i++) {
      if ((bits >> (14 - i)) & 1 == 1) {
        canvas.drawRect(
          Rect.fromLTWH(x + (i % 3) * px, at.dy + 4 + (i ~/ 3) * px, px - 1, px - 1),
          Paint()..color = const Color(0xFFFFFFFF),
        );
      }
    }
    x += 4 * px;
  }
}

Future<void> _sheet(List<GameKind> slice, int offset, int frameNo) async {
  final rows = (slice.length / _kCols).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, _kCols * (_kCellW + _kPad), rows * (_kCellH + _kPad)),
    Paint()..color = const Color(0xFF404040),
  );
  for (var i = 0; i < slice.length; i++) {
    final file = File('$_kSrc/${slice[i].name}_$frameNo.png');
    if (!file.existsSync()) {
      throw StateError('eksik kanit: ${file.path}');
    }
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    final img = (await codec.getNextFrame()).image;
    final dx = (i % _kCols) * (_kCellW + _kPad), dy = (i ~/ _kCols) * (_kCellH + _kPad);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(dx, dy, _kCellW, _kCellH),
      Paint()..filterQuality = FilterQuality.medium,
    );
    _drawIndex(canvas, Offset(dx + 8, dy + 8), offset + i);
    img.dispose();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(
      (_kCols * (_kCellW + _kPad)).round(), (rows * (_kCellH + _kPad)).round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  Directory(_kOut).createSync(recursive: true);
  File('$_kOut/sheet_f${frameNo}_$offset.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('gorsel denetim temas sayfalari', () async {
    // Ham kareler depoda tutulmuyor (audit_visual_capture_test yeniden üretir;
    // CI'da o test bu dosyadan sonra da çalışabilir). Kare eksikse atla.
    final missing = [
      for (final k in GameKind.values)
        for (final f in [1, 2])
          if (!File('$_kSrc/${k.name}_$f.png').existsSync()) '${k.name}_$f'
    ];
    if (missing.isNotEmpty) {
      // ignore: avoid_print
      print('kanit kareleri eksik, tema sayfalari atlandi: '
          '${missing.take(4).join(', ')}');
      return;
    }
    final kinds = GameKind.values;
    for (final frameNo in [1, 2]) {
      await _sheet(kinds.sublist(0, 13), 0, frameNo);
      await _sheet(kinds.sublist(13), 13, frameNo);
    }
    final legend = [
      for (var i = 0; i < kinds.length; i++) '$i=${kinds[i].name}'
    ];
    // ignore: avoid_print
    print('CELLS ${legend.join(' ')}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
