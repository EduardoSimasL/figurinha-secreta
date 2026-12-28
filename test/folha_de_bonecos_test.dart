import 'dart:io';
import 'dart:ui' as ui;

import 'package:figurinha_secreta/art/boneco.dart';
import 'package:figurinha_secreta/game/personagens.dart';
import 'package:figurinha_secreta/ui/salto.dart';
import 'package:figurinha_secreta/ui/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _salvar(String nome, Size s, void Function(Canvas) pinta) async {
  final rec = ui.PictureRecorder();
  pinta(Canvas(rec));
  final img = await rec.endRecording().toImage(s.width.toInt(), s.height.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File('build/folhas/$nome.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// Gera folhas PNG com todos os bonecos em build/folhas, para conferir o traço.
void main() {
  testWidgets('gera a folha de bonecos', (tester) async {
    await tester.runAsync(() async {
      const w = 160.0, h = 184.0;
      await _salvar('rostos', const Size(8 * (w + 8), 5 * (h + 8)), (c) {
        c.drawColor(Colors.white, BlendMode.src);
        for (final p in personagens) {
          c.save();
          c.translate((p.id % 8) * (w + 8) + 4, (p.id ~/ 8) * (h + 8) + 4);
          RetratoPainter(p).paint(c, const Size(w, h));
          c.restore();
        }
      });
      const pulo = Pose(bracoE: 2.6, bracoD: 2.6, pernaE: 0.5, pernaD: 0.5, encolhePerna: 0.4, comemorando: true);
      await _salvar('corpos', const Size(10 * 170, 4 * 310), (c) {
        c.drawColor(Colors.white, BlendMode.src);
        for (final p in personagens) {
          c.save();
          c.translate((p.id % 10) * 170 - 15, (p.id ~/ 10) * 310 + 2);
          Boneco(p, pose: p.id.isEven ? const Pose() : pulo).pintar(c);
          c.restore();
        }
      });

      const quadros = [0.3, 1.0, 1.6, 1.8, 2.05, 2.3, 2.5, 2.92, 4.5, 5.0];
      const q = Size(300, 420);
      await _salvar('salto', Size(5 * q.width, 2 * q.height), (c) {
        c.drawColor(amarelo, BlendMode.src);
        for (final (i, t) in quadros.indexed) {
          c.save();
          c.translate((i % 5) * q.width, (i ~/ 5) * q.height);
          c.clipRect(Offset.zero & q);
          SaltoPainter(personagens[3], t).paint(c, q);
          c.restore();
        }
      });

      for (final lado in [32, 192, 512, 1024]) {
        await _salvar('icone_$lado', Size.square(lado.toDouble()), (c) {
          c.scale(lado / 184);
          c.drawColor(fundos[1], BlendMode.src);
          c.translate(-8, 4);
          Boneco(personagens[0]).pintar(c);
        });
      }
    });
  });
}
