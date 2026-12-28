import 'dart:math';

import 'package:flutter/material.dart';

import '../art/boneco.dart';
import '../game/personagens.dart';
import 'tema.dart';

/// Marcos da animação de vitória, em segundos.
abstract final class _T {
  static const chega = 0.5;
  static const treme = 1.35;
  static const agacha = 1.65;
  static const aterrissa = 2.4;
  static const firma = 2.65;
  static const ciclo = 0.78;
}

/// O boneco vencedor sai da figurinha e fica pulando na frente dela.
/// Todo o desenho depende só de [t], em segundos desde o começo.
class SaltoPainter extends CustomPainter {
  const SaltoPainter(this.p, this.t);

  final Personagem p;
  final double t;

  static double _entre(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = min(size.width * 0.52, size.height * 0.42);
    final card = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.46), width: w, height: w * 1.36);
    final borda = w * 0.045;
    final arte = Rect.fromLTRB(card.left + borda, card.top + borda, card.right - borda, card.bottom - w * 0.24);
    final chao = size.height * 0.93;

    final chegada = Curves.easeOutBack.transform(_entre(t, 0, _T.chega));
    final tremor = t > _T.chega && t < _T.agacha ? sin(t * 46) * 0.045 * _entre(t, _T.chega, _T.treme) : 0.0;
    // Quando o boneco sai, a figurinha recua e fica torta.
    final recuo = Curves.easeOut.transform(_entre(t, _T.agacha, _T.aterrissa));

    canvas.save();
    canvas.translate(card.center.dx, card.center.dy - recuo * size.height * 0.07);
    canvas.scale(max(0.001, chegada) * (1 - 0.06 * recuo));
    canvas.rotate(tremor - 0.07 * recuo);
    canvas.translate(-card.center.dx, -card.center.dy);
    _figurinha(canvas, card, arte, w, vazia: t >= _T.agacha);
    canvas.restore();

    if (t < _T.agacha) return;

    // De dentro do recorte da figurinha até o corpo inteiro no chão.
    final escDentro = max(arte.width / recorteFigurinha.width, arte.height / recorteFigurinha.height);
    final peDentro = Offset(card.center.dx, arte.top + (290 - recorteFigurinha.top) * escDentro);
    final escFora = size.height * 0.62 / tamanhoBoneco.height;
    final voo = _entre(t, _T.agacha, _T.aterrissa);
    final esc = escDentro + (escFora - escDentro) * Curves.easeInOut.transform(voo);
    var pe = Offset(card.center.dx, peDentro.dy + (chao - peDentro.dy) * voo - sin(voo * pi) * size.height * 0.3);

    var amassa = 1.0;
    var ar = 0.0;
    if (voo < 1) {
      ar = sin(voo * pi);
      amassa = 1 + 0.12 * sin(voo * pi);
    } else if (t < _T.firma) {
      amassa = 1 - 0.2 * sin(_entre(t, _T.aterrissa, _T.firma) * pi);
    } else {
      final f = ((t - _T.firma) % _T.ciclo) / _T.ciclo;
      // Sobe em 70% do ciclo e amortece no resto.
      if (f < 0.7) {
        ar = sin(f / 0.7 * pi);
        pe = pe.translate(0, -ar * size.height * 0.15);
        amassa = 1 + 0.06 * ar;
      } else {
        amassa = 1 - 0.13 * sin((f - 0.7) / 0.3 * pi);
      }
    }

    if (voo > 0.35) {
      final larg = escFora * 110 * (1 - 0.4 * ar);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(card.center.dx, chao + 2), width: larg, height: larg * 0.16),
        Paint()..color = const Color(0x40573A00),
      );
    }

    canvas.save();
    canvas.translate(pe.dx, pe.dy);
    canvas.scale(esc / sqrt(amassa), esc * amassa);
    canvas.translate(-100, -287);
    Boneco(
      p,
      pose: Pose(
        bracoE: 0.35 + 2.3 * (voo < 1 ? voo : 0.72 + 0.28 * ar),
        bracoD: 0.35 + 2.3 * (voo < 1 ? voo : 0.72 + 0.28 * ar),
        pernaE: 0.05 + 0.5 * ar,
        pernaD: 0.05 + 0.5 * ar,
        encolhePerna: 0.7 * ar,
        comemorando: true,
      ),
    ).pintar(canvas);
    canvas.restore();

    if (t > _T.aterrissa) _confete(canvas, size);
  }

  void _figurinha(Canvas canvas, Rect card, Rect arte, double w, {required bool vazia}) {
    final forma = RRect.fromRectAndRadius(card, Radius.circular(w * 0.09));
    canvas.drawRRect(forma.shift(Offset(0, w * 0.03)), Paint()..color = const Color(0x55573A00));
    canvas.drawRRect(forma, Paint()..color = Colors.white);

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(arte, Radius.circular(w * 0.06)));
    canvas.drawRect(arte, Paint()..color = fundos[p.fundo]);
    // Antes do salto o boneco se agacha para pegar impulso.
    final agacha = Curves.easeIn.transform(_entre(t, _T.treme, _T.agacha));
    final piscando = (t > 0.75 && t < 0.87) || (t > 1.05 && t < 1.17);
    final esc = max(arte.width / recorteFigurinha.width, arte.height / recorteFigurinha.height);
    if (vazia) {
      // Fica só a silhueta de quem saiu.
      canvas.saveLayer(arte, Paint()..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn));
    }
    canvas.translate(arte.center.dx - recorteFigurinha.width / 2 * esc, arte.top + (vazia ? 0 : agacha * arte.height * 0.16));
    canvas.scale(esc, esc * (vazia ? 1 : 1 - 0.1 * agacha));
    canvas.translate(-recorteFigurinha.left, -recorteFigurinha.top);
    Boneco(p, pose: Pose(piscando: piscando)).pintar(canvas);
    if (vazia) canvas.restore();
    canvas.restore();

    final nome = TextPainter(
      text: TextSpan(
        text: p.nome,
        style: TextStyle(fontFamily: 'Condensada', fontWeight: FontWeight.w700, fontSize: w * 0.17, height: 1, color: tinta),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    nome.paint(canvas, Offset(card.center.dx - nome.width / 2, card.bottom - w * 0.12 - nome.height / 2));
    nome.dispose();
  }

  void _confete(Canvas canvas, Size size) {
    const cores = [Color(0xFFE63E32), Color(0xFF2F68DE), Color(0xFF2C9E58), Color(0xFFF277A8), Colors.white, Color(0xFF8450CF)];
    final rnd = Random(p.id + 7);
    for (var i = 0; i < 60; i++) {
      final x = rnd.nextDouble(), vel = 0.22 + rnd.nextDouble() * 0.25;
      final atraso = rnd.nextDouble() * 2.6, giro = 2 + rnd.nextDouble() * 5, tam = 6 + rnd.nextDouble() * 6;
      final idade = t - _T.aterrissa - atraso;
      if (idade < 0) continue;
      final y = (idade * vel) % 1.15 - 0.08;
      canvas.save();
      canvas.translate((x + sin(idade * 2 + i) * 0.02) * size.width, y * size.height);
      canvas.rotate(idade * giro);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: tam, height: tam * 0.55 * cos(idade * giro * 0.8).abs() + 1),
        Paint()..color = cores[i % cores.length],
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(SaltoPainter oldDelegate) => oldDelegate.t != t || oldDelegate.p != p;
}

class Salto extends StatefulWidget {
  const Salto(this.p, {super.key});
  final Personagem p;

  @override
  State<Salto> createState() => _SaltoState();
}

class _SaltoState extends State<Salto> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier(0.0);
  late final _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Com movimento reduzido, mostra direto o boneco fora da figurinha.
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      _t.value = _T.firma;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: '${widget.p.nome} saiu da figurinha e está pulando',
        child: ClipRect(
          child: ColoredBox(
            color: amarelo,
            child: ValueListenableBuilder(
              valueListenable: _t,
              builder: (context, t, _) => CustomPaint(size: Size.infinite, painter: SaltoPainter(widget.p, t)),
            ),
          ),
        ),
      );
}
