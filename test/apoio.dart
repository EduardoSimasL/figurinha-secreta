import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/juiz.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rede_falsa.dart';

export 'rede_falsa.dart';

const _batida = Duration(milliseconds: 40);

late Rede rede;
final abertos = <Jogo>[];

/// Chame no começo do main de cada arquivo.
void preparar() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rede = Rede();
  });
  tearDown(() {
    for (final j in abertos) {
      j.dispose();
    }
    abertos.clear();
  });
}

/// A fonte padrão dos testes é larga demais e acusaria textos que cabem.
void fonteDeVerdade() => setUpAll(() async {
      final fonte = FontLoader('Condensada');
      for (final peso in ['Regular', 'Bold']) {
        fonte
            .addFont(File('assets/fonts/RobotoCondensed-$peso.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
      }
      await fonte.load();
    });

Jogo novo(int semente, {Juiz Function(Random)? juiz, Duration? resposta, Duration? escolha, Duration? festa}) {
  final rnd = Random(semente);
  final j = Jogo(
    abrirCanal: rede.abrir,
    random: rnd,
    juiz: juiz?.call(rnd),
    batida: _batida,
    tique: const Duration(milliseconds: 10),
    tempoFesta: festa ?? Duration.zero,
    tempoRespostaSozinha: resposta ?? const Duration(seconds: 15),
    tempoEscolhaSozinho: escolha ?? const Duration(seconds: 45),
  );
  abertos.add(j);
  return j;
}

Future<void> espera([int ms = 90]) => Future<void>.delayed(Duration(milliseconds: ms));

/// Sala com [n] jogadores, já na escolha dos bonecos.
Future<List<Jogo>> sala(int n, {Juiz Function(Random)? juiz, Duration? resposta, Duration? escolha}) async {
  const nomes = ['Ana', 'Beto', 'Caio', 'Duda', 'Enzo'];
  final js = [for (var i = 0; i < n; i++) novo(i + 1, juiz: juiz, resposta: resposta, escolha: escolha)];
  js.first.criarSala(nomes[0]);
  expect(js.first.tela, Tela.sala);
  for (var i = 1; i < n; i++) {
    js[i].entrar(nomes[i], js.first.codigo.toLowerCase());
  }
  await espera();
  for (final j in js) {
    expect(j.tela, Tela.sala);
    expect(j.estado!.jogadores, hasLength(n));
  }
  js.first.comecar();
  await espera();
  for (final j in js) {
    expect(j.tela, Tela.escolha);
    expect(j.tabuleiro, js.first.tabuleiro);
  }
  return js;
}

Future<List<Jogo>> mesa(int n, {Juiz Function(Random)? juiz, Duration? resposta}) async {
  final js = await sala(n, juiz: juiz, resposta: resposta);
  for (final (i, j) in js.indexed) {
    j.escolherSecreto(j.opcoes[i]);
  }
  await espera();
  for (final j in js) {
    expect(j.tela, Tela.mesa);
  }
  return js;
}

Jogo daVez(List<Jogo> js) => js.singleWhere((j) => j.eu != null && j.possoJogar);
Jogo dono(List<Jogo> js, String id) => js.singleWhere((j) => j.eu?.id == id);

/// Todos os celulares enxergam a mesma partida.
void iguais(Iterable<Jogo> js) {
  final e = {for (final j in js) jsonEncode(j.estado!.toJson())};
  expect(e, hasLength(1), reason: e.join('\n'));
}

Future<void> perguntaCompleta(List<Jogo> js, String id) async {
  daVez(js).perguntar(id: id);
  await espera();
  for (final j in js) {
    if (j.eu != null && j.paraResponder != null) j.responder(j.respostaCerta!);
  }
  await espera();
}

/// Mesa em que cada um escolheu a primeira das suas opções.
Future<List<Jogo>> mesaSimples({int n = 5}) async {
  final js = await sala(n);
  for (final j in js) {
    j.escolherSecreto(j.opcoes.first);
  }
  await espera();
  return js;
}
