import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/personagens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoio.dart';

void main() {
  preparar();

  test('partida completa: pergunta, resposta, troca de vez e chute certo', () async {
    final [ana, beto] = await mesa(2);
    expect(ana.duelo, isTrue);
    expect(ana.opcoes, hasLength(25), reason: 'escolhe entre todos');
    expect(ana.segundos, isNull, reason: 'sem limite de tempo');
    expect(ana.possoJogar, isTrue);
    beto.perguntar(id: 'oculos');
    await espera();
    expect(ana.estado!.lances, isEmpty, reason: 'fora da vez não vale');

    ana.perguntar(id: 'oculos');
    await espera();
    expect(ana.possoJogar, isFalse);
    expect(beto.respostaCerta, personagens[beto.secreto!].oculos != Oculos.nenhum);
    beto.responder(beto.respostaCerta!);
    await espera();
    expect(ana.estado!.lances.single.respostas[beto.eu!.id], isNotNull);
    expect(ana.abaixadasDe(beto.eu!.id), isEmpty, reason: 'de dois, cada um abaixa à mão');
    expect(beto.possoJogar, isTrue);

    beto.perguntar(texto: 'Parece meu tio?');
    await espera();
    expect(ana.paraResponder!.texto, 'Parece meu tio?');
    expect(ana.respostaCerta, isNull);
    ana.responder(false);
    await espera();

    ana.chutar(beto.eu!.id, beto.secreto!);
    await espera();
    for (final j in [ana, beto]) {
      expect(j.tela, Tela.fim);
      expect(j.bonecoDe(j.estado!.vencedor!), ana.secreto, reason: 'quem pula é o boneco do vencedor');
      expect(j.bonecoDe(beto.eu!.id), beto.secreto);
    }
    expect(ana.venci, isTrue);
    expect(beto.venci, isFalse);
    iguais([ana, beto]);
  });

  test('chute errado dá a vitória ao outro', () async {
    final [ana, beto] = await mesa(2);
    ana.chutar(beto.eu!.id, ana.tabuleiro.firstWhere((p) => p != beto.secreto));
    await espera();
    expect(ana.venci, isFalse);
    expect(beto.venci, isTrue);
    expect(ana.bonecoDe(beto.eu!.id), beto.secreto);
  });

  test('queda de conexão não perde jogadas nem encerra', () async {
    final [ana, beto] = await mesa(2);
    rede.canais.last.ligado.value = false;
    ana.perguntar(id: 'careca');
    await espera(450);
    expect(beto.paraResponder, isNull);
    expect(ana.tela, Tela.mesa);
    expect(ana.presente(beto.eu!.id), isFalse);
    rede.canais.last.reconectar();
    await espera();
    expect(beto.paraResponder!.perguntaId, 'careca');
  });

  test('revanche troca o tabuleiro e quem começa', () async {
    final [ana, beto] = await mesa(2);
    final antes = ana.tabuleiro;
    ana.chutar(beto.eu!.id, beto.secreto!);
    await espera();
    beto.pedirRevanche();
    await espera();
    expect(ana.outrosQueQuerem, 1);
    expect(ana.tela, Tela.fim);
    ana.pedirRevanche();
    await espera();
    expect(ana.tela, Tela.escolha);
    expect(beto.tela, Tela.escolha);
    expect(ana.tabuleiro, isNot(antes));
    ana.escolherSecreto(ana.tabuleiro[3]);
    beto.escolherSecreto(ana.tabuleiro[4]);
    await espera();
    expect(beto.possoJogar, isTrue);
    expect(ana.possoJogar, isFalse);
  });

  test('sair avisa o outro lado', () async {
    final [ana, beto] = await mesa(2);
    beto.sair();
    await espera();
    expect(ana.tela, Tela.inicio);
    expect(ana.aviso, 'Beto saiu da sala.');
  });

  test('recarregar a página volta para a mesma partida', () async {
    final [ana, beto] = await mesa(2);
    ana.virarFigurinha(beto.eu!.id, ana.tabuleiro[7]);
    final guardado = await SharedPreferences.getInstance();
    // As partidas dividem o armazenamento no teste: para o Beto e regrava a da Ana.
    beto.dispose();
    abertos.remove(beto);
    ana.virarFigurinha(beto.eu!.id, ana.tabuleiro[8]);
    await espera(20);
    expect(guardado.getString('sala_atual'), isNotNull);
    final volta = novo(9);
    await volta.retomar();
    await espera();
    expect(volta.eu!.nome, 'Ana');
    expect(volta.tela, Tela.mesa);
    expect(volta.secreto, ana.secreto);
    expect(volta.abaixadasDe(beto.eu!.id), {ana.tabuleiro[7], ana.tabuleiro[8]});
  });
}
