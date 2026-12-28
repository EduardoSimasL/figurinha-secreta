import 'dart:convert';
import 'dart:math';

import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/juiz.dart';
import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/game/perguntas.dart';
import 'package:figurinha_secreta/game/personagens.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  preparar();

  test('três opções para cada um, sem repetir entre jogadores', () async {
    final js = await sala(5);
    final todas = [for (final j in js) ...j.opcoes];
    expect(todas, hasLength(15));
    expect(todas.toSet(), hasLength(15));
    expect(js.first.tabuleiro, containsAll(todas));
    js[1].escolherSecreto(js[0].opcoes.first);
    expect(js[1].secreto, isNull, reason: 'só vale uma das suas opções');
  });

  test('só uma pessoa responde, e a resposta abaixa as figurinhas de todos', () async {
    final js = await mesaSimples();
    final quem = daVez(js);
    final alvo = dono(js, quem.alvoDaPergunta!.id);
    quem.perguntar(id: 'mulher');
    await espera();
    expect(js.where((j) => j.paraResponder != null), [alvo]);
    expect(js.where((j) => j.possoJogar), isEmpty, reason: 'ainda falta responder');
    alvo.responder(alvo.respostaCerta!);
    await espera();
    expect(daVez(js), isNot(quem));
    iguais(js);

    final q = perguntaPorId['mulher']!;
    for (final j in js) {
      for (final o in js) {
        if (o == j) continue;
        final baixas = j.abaixadasDe(o.eu!.id);
        if (o != alvo) {
          expect(baixas, {j.secreto}, reason: 'só o meu, que não pode ser de outro');
          continue;
        }
        expect(baixas, isNot(contains(o.secreto)), reason: 'nunca abaixa o boneco certo');
        for (final id in j.tabuleiro) {
          if (q.teste(personagens[id]) != q.teste(personagens[o.secreto!])) expect(baixas, contains(id));
        }
      }
    }
  });

  test('a fila anda: cada volta muda o alvo, e todos respondem uma vez por volta', () async {
    for (final n in [3, 4, 5]) {
      final js = await mesaSimples(n: n);
      const ids = ['mulher', 'oculos', 'chapeu', 'brinco'];
      for (var volta = 1; volta < n; volta++) {
        final responderam = <String>[];
        for (var i = 0; i < n; i++) {
          final quem = daVez(js);
          final e = quem.estado!;
          final lugar = e.jogadores.indexWhere((j) => j.id == quem.eu!.id);
          final previsto = quem.alvoDaPergunta!.id;
          expect(previsto, e.jogadores[(lugar + volta) % n].id, reason: '$n jogadores, volta $volta');
          await perguntaCompleta(js, ids[volta - 1]);
          expect(quem.estado!.lances.last.alvos, [previsto]);
          responderam.add(previsto);
        }
        expect(responderam.toSet(), hasLength(n));
      }
      // Depois de passar por todos, recomeça.
      final quem = daVez(js), lugar = quem.estado!.jogadores.indexWhere((j) => j.id == quem.eu!.id);
      expect(quem.alvoDaPergunta!.id, quem.estado!.jogadores[(lugar + 1) % n].id);
      iguais(js);
      for (final j in js) {
        j.dispose();
        abertos.remove(j);
      }
    }
  });

  test('acerto vale 1 ponto e revela para todos; quem foi descoberto continua', () async {
    final js = await mesaSimples();
    final quem = daVez(js);
    final alvo = dono(js, quem.outros.first.id);
    quem.chutar(alvo.eu!.id, alvo.secreto!);
    await espera();
    iguais(js);
    expect(quem.pontosDe(quem.eu!.id), 1);
    for (final j in js) {
      expect(j.estado!.descobertos, {alvo.eu!.id: alvo.secreto});
      for (final o in j.outros) {
        if (o.id != alvo.eu!.id) expect(j.abaixadasDe(o.id), contains(alvo.secreto));
      }
    }
    expect(daVez(js), alvo, reason: 'descoberto continua jogando');
    alvo.perguntar(id: 'oculos');
    await espera();
    expect(js.where((j) => j.paraResponder != null), hasLength(1));

    // Nenhuma fila passa mais por quem já foi descoberto.
    for (final j in js) {
      expect(j.alvoDaPergunta!.id, isNot(alvo.eu!.id));
    }
  });

  test('erro perde a próxima vez, e só ela', () async {
    final js = await mesaSimples(n: 3);
    final a = daVez(js);
    final alvo = dono(js, a.outros.first.id);
    final errado = a.tabuleiro.firstWhere((p) => js.every((j) => j.secreto != p));
    a.chutar(alvo.eu!.id, errado);
    await espera();
    expect(a.pontosDe(a.eu!.id), 0);
    for (final j in js) {
      if (j != alvo) expect(j.abaixadasDe(alvo.eu!.id), contains(errado));
    }
    final b = daVez(js);
    await perguntaCompleta(js, 'oculos');
    final c = daVez(js);
    await perguntaCompleta(js, 'mulher');
    expect({a, b, c}, hasLength(3));
    expect(daVez(js), b, reason: 'pulou quem errou');
    expect(a.estado!.lances.last.tipo, Tipo.pulou);
    expect(a.estado!.lances.last.castigo, isTrue);
    await perguntaCompleta(js, 'chapeu');
    expect(daVez(js), c);
    await perguntaCompleta(js, 'brinco');
    expect(daVez(js), a, reason: 'castigo só vale uma vez');
    iguais(js);
  });

  test('último escondido ganha 2 e o desempate é por quem durou mais', () async {
    final js = await mesaSimples(n: 3);
    final a = daVez(js);
    final b = dono(js, a.outros[0].id), c = dono(js, a.outros[1].id);
    a.chutar(b.eu!.id, b.secreto!); // a:1
    await espera();
    b.chutar(a.eu!.id, a.secreto!); // b:1, sobra c
    await espera();
    for (final j in js) {
      expect(j.tela, Tela.fim);
      expect(j.estado!.vencedor, c.eu!.id);
      expect(j.bonecoDe(c.eu!.id), c.secreto);
    }
    expect([a, b, c].map((j) => j.pontosDe(j.eu!.id)), [1, 1, 2]);
    iguais(js);

    for (final j in js) {
      j.pedirRevanche();
    }
    await espera();
    for (final j in js) {
      expect(j.tela, Tela.escolha);
      expect(j.secreto, isNull);
      expect(j.estado!.rodada, 2);
    }
  });

  test('empate em pontos: vence quem ficou escondido por mais tempo', () async {
    final js = await mesaSimples(n: 4);
    final a = daVez(js);
    final [b, c, d] = [for (final o in a.outros) dono(js, o.id)];
    a.chutar(b.eu!.id, b.secreto!); // a:1
    await espera();
    await perguntaCompleta(js, 'oculos'); // b
    await perguntaCompleta(js, 'mulher'); // c
    d.chutar(a.eu!.id, a.secreto!); // d:1
    await espera();
    a.chutar(d.eu!.id, d.secreto!); // a:2, sobra c com 2
    await espera();
    expect([a, b, c, d].map((j) => a.pontosDe(j.eu!.id)), [2, 0, 2, 1]);
    expect(a.estado!.vencedor, c.eu!.id);
  });

  test('nenhum boneco secreto passa pela rede antes da hora', () async {
    final js = await mesaSimples();
    await perguntaCompleta(js, 'mulher');
    for (final m in rede.trafego) {
      final f = Ficha.tentar(m['ficha'])!;
      expect(f.revela, isNull);
      expect(jsonEncode(m), isNot(contains('secreto')));
      if (m['estado'] != null) expect(Estado.tentar(m['estado'])!.revelados, isEmpty);
    }
  });

  test('partidas inteiras com jogadores automáticos sempre terminam iguais', () async {
    for (final n in [3, 4, 5]) {
      final js = await sala(n);
      for (final j in js) {
        j.escolherSecreto(j.sorteio());
      }
      final rnd = Random(n);
      for (var i = 0; i < 400 && js.any((j) => j.tela != Tela.fim); i++) {
        await espera(8);
        for (final j in js) {
          if (j.paraResponder != null) j.responder(j.respostaCerta!);
          if (!j.possoJogar) continue;
          List<int> restam(String id) => [
                for (final p in j.tabuleiro)
                  if (!j.abaixadasDe(id).contains(p)) p
              ];
          final facil = j.outros
              .where((o) => j.estado!.escondido(o))
              .reduce((a, b) => j.restamDe(a.id) <= j.restamDe(b.id) ? a : b);
          expect(restam(facil.id), contains(dono(js, facil.id).secreto));
          if (restam(facil.id).length <= 2) {
            j.chutar(facil.id, restam(facil.id)[rnd.nextInt(restam(facil.id).length)]);
          } else {
            final cand = restam(j.alvoDaPergunta!.id);
            final q = ([...perguntas]..shuffle(rnd)).firstWhere((q) {
              final k = cand.where((p) => q.teste(personagens[p])).length;
              return k > 0 && k < cand.length;
            });
            j.perguntar(id: q.id);
          }
        }
      }
      await espera();
      expect(js.map((j) => j.tela), everyElement(Tela.fim), reason: '$n jogadores');
      iguais(js);
      final e = js.first.estado!;
      expect(e.pontos.values.reduce((a, b) => a + b), n - 1 + Juiz.pontosUltimo);
      expect(e.pontos[e.vencedor], e.pontos.values.reduce(max));
      for (final j in js) {
        j.dispose();
        abertos.remove(j);
      }
    }
  });

  test('a última descoberta ainda pula antes do resultado', () async {
    final ana = novo(1, festa: const Duration(milliseconds: 400))..criarSala('Ana');
    final js = [
      ana,
      for (final i in [2, 3]) novo(i)..entrar('J$i', ana.codigo)
    ];
    await espera();
    ana.comecar();
    await espera();
    for (final j in js) {
      j.escolherSecreto(j.opcoes.first);
    }
    await espera();
    for (var i = 0; i < 2; i++) {
      final quem = daVez(js);
      final alvo = js.firstWhere((j) => j != quem && quem.estado!.escondido(quem.estado!.jogador(j.eu!.id)!));
      quem.chutar(alvo.eu!.id, alvo.secreto!);
      await espera();
    }
    expect(ana.estado!.fase, Fase.fim);
    expect(ana.tela, Tela.mesa);
    expect(js.last.tela, Tela.fim);
    await espera(450);
    expect(ana.tela, Tela.fim);
  });
}
