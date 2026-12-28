import 'dart:math';

import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/game/perguntas.dart';
import 'package:figurinha_secreta/game/personagens.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  preparar();

  test('mensagem inválida é ignorada', () {
    expect(Ficha.tentar(null), isNull);
    expect(Ficha.tentar({'id': 'a'}), isNull);
    final e = Estado(sala: 's', dono: 'a').toJson();
    expect(Estado.tentar(e), isNotNull);
    expect(
        Estado.tentar({
          ...e,
          'tab': [999]
        }),
        isNull);
    expect(Estado.tentar({...e, 'fase': 'jogo'}), isNull);
    expect(Estado.tentar({...e, 'pen': 3}), isNull);
  });

  test('todos os bonecos se distinguem pelas perguntas, em qualquer sorteio', () {
    final assinaturas = {
      for (final p in personagens) p.nome: [for (final q in perguntas) q.teste(p) ? 1 : 0].join()
    };
    expect(assinaturas.values.toSet(), hasLength(personagens.length), reason: '$assinaturas');
    expect([for (final p in personagens) p.id], List.generate(personagens.length, (i) => i));
    expect(perguntaPorId, hasLength(perguntas.length));
    final rnd = Random(4);
    for (var i = 0; i < 300; i++) {
      final ids = sortearTabuleiro(rnd);
      expect(ids.toSet(), hasLength(25));
      final boas = perguntas.where((q) {
        final n = ids.where((id) => q.teste(personagens[id])).length;
        return n >= 5 && n <= 20;
      });
      expect(boas.length, greaterThanOrEqualTo(6), reason: 'sorteio $i ficou sem boas perguntas');
    }
  });
}
