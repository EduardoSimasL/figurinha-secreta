import 'dart:math';

import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/juiz.dart';
import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/game/personagens.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  preparar();

  test('se quem organiza some, outro assume; ao voltar, ele retoma o lugar', () async {
    final js = await mesaSimples(n: 4);
    final ana = js.first, resto = js.skip(1).toList();
    final canalAna = rede.canais.first;
    canalAna.ligado.value = false;
    await espera(500);
    final novoDono = resto.singleWhere((j) => j.souDono);
    iguais(resto);
    expect(novoDono.estado!.jogador(ana.eu!.id)!.fora, isTrue);
    await perguntaCompleta(resto, 'mulher');
    expect(novoDono.estado!.lances, isNotEmpty);
    final l = novoDono.estado!.lances.first;
    expect(l.alvos.single, isNot(ana.eu!.id), reason: 'a fila pula quem está fora da tela');

    canalAna.reconectar();
    await espera(250);
    expect(ana.souDono, isFalse);
    expect(ana.tela, Tela.mesa);
    expect(novoDono.estado!.jogador(ana.eu!.id)!.fora, isFalse);
    iguais(js);
  });

  test('quem sai da tela antes de responder responde ao voltar', () async {
    final js = await mesaSimples(n: 4);
    // Passa a vez até o alvo não ser quem organiza.
    while (dono(js, daVez(js).alvoDaPergunta!.id).souDono) {
      await perguntaCompleta(js, 'oculos');
    }
    final a = daVez(js), alvo = dono(js, a.alvoDaPergunta!.id), id = alvo.eu!.id;
    final canal = rede.canais[js.indexOf(alvo)];
    canal.ligado.value = false;
    a.perguntar(id: 'mulher');
    await espera(500);
    final n = a.estado!.lances.indexWhere((l) => l.perguntaId == 'mulher');
    expect(a.estado!.lances[n].alvos, [id]);
    expect(a.estado!.lances[n].respostas, isEmpty);
    expect(a.minhaVez, isFalse, reason: 'a partida não fica presa');
    canal.reconectar();
    await espera(250);
    expect(a.estado!.lances[n].respostas[id], personagens[alvo.secreto!].mulher);
    iguais(js);
  });

  test('quem organiza sai de propósito: revela o boneco e a partida segue', () async {
    final js = await mesaSimples(n: 4);
    final ana = js.first, idAna = ana.eu!.id, bonecoAna = ana.secreto;
    ana.sair();
    await espera();
    final resto = js.skip(1).toList();
    expect(resto.where((j) => j.souDono), hasLength(1));
    iguais(resto);
    for (final j in resto) {
      expect(j.tela, Tela.mesa);
      expect(j.bonecoDe(idAna), bonecoAna);
      expect(j.estado!.jogador(idAna)!.saiu, isTrue);
      expect(resto.map((x) => j.pontosDe(x.eu!.id)), everyElement(0), reason: 'saída não dá ponto');
    }
    await perguntaCompleta(resto, 'oculos');
    await perguntaCompleta(resto, 'mulher');
    expect(daVez(resto), isNotNull);
  });

  test('todos saem: sobra o aviso', () async {
    final js = await mesaSimples(n: 3);
    js[1].sair();
    await espera();
    js[0].sair();
    await espera();
    expect(js[2].tela, Tela.inicio);
    expect(js[2].aviso, contains('saíram'));
  });

  test('demora: o app escolhe, responde e passa a vez', () async {
    Juiz rapido(Random r) => Juiz(r,
        tempoEscolha: const Duration(milliseconds: 500),
        tempoVez: const Duration(milliseconds: 300),
        tempoResposta: const Duration(milliseconds: 260));
    final js = await sala(3,
        juiz: rapido, escolha: const Duration(milliseconds: 150), resposta: const Duration(milliseconds: 120));
    await espera(200);
    for (final j in js) {
      expect(j.tela, Tela.mesa);
      expect(j.opcoes, contains(j.secreto));
    }
    final a = daVez(js);
    a.perguntar(id: 'mulher');
    await espera(220);
    final alvo = a.estado!.lances.first.alvos.single;
    expect(a.estado!.lances.first.respostas, {alvo: personagens[dono(js, alvo).secreto!].mulher});
    final b = daVez(js);
    expect(b, isNot(a));
    b.perguntar(texto: 'É simpático?');
    await espera(350);
    expect(b.estado!.lances[1].respostas, isEmpty, reason: 'pergunta livre fica sem resposta');
    await espera(450);
    expect(b.estado!.lances.any((l) => l.tipo == Tipo.pulou && !l.castigo), isTrue);
    iguais(js);
  });

  test('sala cheia ou já iniciada recusa quem chega', () async {
    final ana = novo(1)..criarSala('Ana');
    final outros = [for (var i = 0; i < 4; i++) novo(i + 2)..entrar('J$i', ana.codigo)];
    await espera();
    final sexto = novo(9)..entrar('Fora', ana.codigo);
    await espera();
    expect(sexto.tela, Tela.inicio);
    expect(sexto.aviso, contains('já tem 5'));
    expect(ana.estado!.jogadores, hasLength(5));
    outros.last.sair();
    await espera();
    expect(ana.estado!.jogadores, hasLength(4));
    ana.comecar();
    await espera();
    final tarde = novo(10)..entrar('Tarde', ana.codigo);
    await espera();
    expect(tarde.aviso, contains('já começou'));
    expect(ana.estado!.jogadores, hasLength(4));
  });

  test('sala que não existe avisa', () async {
    final j = novo(1)..entrar('Ana', 'XXXXX');
    await espera(200);
    expect(j.aviso, contains('Não achei a sala'));
  });

  test('dois saem da tela por um instante: a rodada espera em vez de acabar', () async {
    final js = await mesaSimples(n: 3);
    final ana = js.first;
    for (final c in rede.canais.skip(1)) {
      c.ligado.value = false;
    }
    await espera(500);
    expect(ana.estado!.fase, Fase.jogo, reason: 'ninguém foi embora de verdade');
    expect(ana.estado!.parado, isTrue);
    expect(ana.possoJogar, isFalse);
    expect(ana.segundos, isNull);
    for (final c in rede.canais.skip(1)) {
      c.reconectar();
    }
    await espera(250);
    expect(ana.estado!.parado, isFalse);
    expect(js.where((j) => j.possoJogar), hasLength(1));
    iguais(js);
  });

  test('quem some por muito tempo não prende a partida para sempre', () async {
    final js = await mesaSimples(n: 3);
    for (final c in rede.canais.skip(1)) {
      c.ligado.value = false;
    }
    await espera(2200);
    expect(js.first.estado!.fase, Fase.fim);
    expect(js.first.venci, isTrue);
  });

  test('celular que congela não declara os outros ausentes ao acordar', () async {
    final js = await mesaSimples(n: 4);
    // Congela tudo por mais tempo que a tolerância de ausência.
    final fim = DateTime.now().add(const Duration(milliseconds: 400));
    while (DateTime.now().isBefore(fim)) {}
    await espera();
    for (final j in js) {
      expect(j.estado!.fase, Fase.jogo);
      expect(j.estado!.jogadores.where((x) => x.fora), isEmpty);
    }
    iguais(js);
  });

  test('chute em quem saiu da tela não trava a vez', () async {
    final js = await mesaSimples(n: 4);
    final a = daVez(js);
    final alvo = dono(js, a.outros.first.id);
    if (alvo.souDono) return; // Trocar de organizador já é testado à parte.
    rede.canais[js.indexOf(alvo)].ligado.value = false;
    await espera(500);
    a.chutar(alvo.eu!.id, a.tabuleiro.first);
    expect(a.possoJogar, isTrue, reason: 'ainda posso fazer outra coisa');
  });

  test('nome com emoji nunca é cortado ao meio', () {
    for (var n = 0; n < 40; n++) {
      final f = Ficha.tentar(Ficha(id: 'a', nome: 'a' * (n % 3) + '🌸' * n).toJson())!;
      expect(f.nome.runes.every((r) => r < 0xD800 || r > 0xDFFF), isTrue);
    }
  });
}
