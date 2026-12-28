import 'dart:math';

import 'package:flutter/material.dart';

import '../art/boneco.dart';
import '../game/personagens.dart';
import 'tema.dart';

/// A figurinha colada: rosto, borda branca e nome.
class Figurinha extends StatelessWidget {
  const Figurinha(this.p, {super.key, this.pose = const Pose()});

  final Personagem p;
  final Pose pose;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        final borda = max(2.5, w * 0.045);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(w * 0.09),
            boxShadow: [BoxShadow(color: const Color(0x66573A00), offset: Offset(0, max(1.5, w * 0.03)), blurRadius: w * 0.04)],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(borda, borda, borda, 0),
            child: Column(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(w * 0.06),
                  child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: RetratoPainter(p, pose: pose))),
                ),
              ),
              SizedBox(
                height: w * 0.24,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(p.nome, style: TextStyle(fontSize: w * 0.185, height: 1, fontWeight: FontWeight.w700, color: tinta)),
                  ),
                ),
              ),
            ]),
          ),
        );
      });
}

/// O espaço vazio do álbum quando a figurinha foi abaixada.
class _Vaga extends StatelessWidget {
  const _Vaga(this.p, this.numero);
  final Personagem p;
  final int numero;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return CustomPaint(
          painter: _VagaPainter(w * 0.09),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$numero', style: TextStyle(fontSize: w * 0.42, height: 1, fontWeight: FontWeight.w700, color: const Color(0xFFA67400))),
            SizedBox(height: w * 0.05),
            Text(p.nome, maxLines: 1, style: TextStyle(fontSize: w * 0.17, height: 1, color: const Color(0xFF7A5500))),
          ]),
        );
      });
}

class _VagaPainter extends CustomPainter {
  const _VagaPainter(this.raio);
  final double raio;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(raio));
    canvas.drawRRect(r, Paint()..color = amareloFundo);
    final traco = Paint()
      ..color = const Color(0xFFB98300)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, min(d + 5, m.length)), traco);
      }
    }
  }

  @override
  bool shouldRepaint(_VagaPainter old) => old.raio != raio;
}

/// Casa do tabuleiro: vira ao toque entre a figurinha e a vaga.
class Casa extends StatelessWidget {
  const Casa({
    super.key,
    required this.p,
    required this.numero,
    this.abaixada = false,
    this.destaque = false,
    required this.dica,
    required this.aoTocar,
    this.aoSegurar,
  });

  final Personagem p;
  final int numero;
  final bool abaixada;
  final bool destaque;

  /// O que o toque faz, para leitores de tela.
  final String dica;
  final VoidCallback aoTocar;
  final VoidCallback? aoSegurar;

  @override
  Widget build(BuildContext context) {
    final semMovimento = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: abaixada ? '${p.nome}, abaixada' : p.nome,
      hint: dica,
      excludeSemantics: true,
      onTap: aoTocar,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: aoTocar,
        onLongPress: aoSegurar,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: abaixada ? 1 : 0),
            duration: semMovimento ? Duration.zero : const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            builder: (context, t, _) {
              final verso = t > 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.002)
                  ..rotateY(verso ? (t - 1) * pi : t * pi),
                child: verso
                    ? _Vaga(p, numero)
                    : DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: destaque ? Border.all(color: vermelho, width: 3, strokeAlign: BorderSide.strokeAlignOutside) : null,
                        ),
                        child: Figurinha(p),
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Grade 5x5 que sempre cabe inteira na tela.
class Tabuleiro extends StatelessWidget {
  const Tabuleiro({super.key, required this.ids, required this.casa});

  final List<int> ids;
  final Widget Function(int id, int numero) casa;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const vao = 5.0;
        final wMax = (c.maxWidth - 4 * vao) / 5;
        final hMax = (c.maxHeight - 4 * vao) / 5;
        final w = min(wMax, hMax / 1.12);
        final h = min(hMax, w * 1.36);
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var l = 0; l < 5; l++)
              Padding(
                padding: EdgeInsets.only(top: l == 0 ? 0 : vao),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var k = 0; k < 5; k++)
                    Padding(
                      padding: EdgeInsets.only(left: k == 0 ? 0 : vao),
                      child: SizedBox(
                        width: w,
                        height: h,
                        child: l * 5 + k < ids.length ? casa(ids[l * 5 + k], l * 5 + k + 1) : null,
                      ),
                    ),
                ]),
              ),
          ]),
        );
      });
}

/// Mostra a figurinha grande. Com [confirmar], pede a decisão e devolve true.
Future<bool?> mostrarGrande(BuildContext context, Personagem p, {String? titulo, String? texto, String? confirmar, Color corConfirmar = azul}) =>
    showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: amarelo,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: tinta, width: 3)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (titulo != null) ...[
                Text(titulo, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: 14),
              ],
              SizedBox(width: 190, height: 250, child: Figurinha(p)),
              if (texto != null) ...[
                const SizedBox(height: 14),
                Text(texto, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
              ],
              const SizedBox(height: 16),
              if (confirmar != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: corConfirmar),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(confirmar),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(onPressed: () => Navigator.pop(context, false), child: Text(confirmar == null ? 'Fechar' : 'Ainda não')),
              ),
            ]),
          ),
        ),
      ),
    );
