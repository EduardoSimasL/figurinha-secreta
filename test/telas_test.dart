import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/juiz.dart';
import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/game/perguntas.dart';
import 'package:figurinha_secreta/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

/// Falha mostrando de onde veio o erro, e não só a mensagem.
void semErro(WidgetTester t, String quando) {
  final Object? e = t.takeException();
  if (e != null) fail('$quando: $e\n${e is Error ? e.stackTrace : ''}');
}

/// Mostra o celular de [j] numa tela pequena.
Future<void> mostrar(WidgetTester t, Jogo j) async {
  t.view.physicalSize = const ui.Size(360, 640);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(App(key: ObjectKey(j), jogo: j));
}

/// Uma jogada qualquer, às vezes ruim, de quem estiver com a decisão.
void agir(List<Jogo> js, Random rnd) {
  for (final j in js) {
    if (j.eu == null) continue;
    if (j.tela == Tela.escolha && !j.eu!.pronto) j.escolherSecreto(j.sorteio());
    if (j.paraResponder != null && rnd.nextInt(4) > 0) j.responder(j.respostaCerta ?? rnd.nextBool());
    if (!j.possoJogar) continue;
    final alvos = [
      for (final o in j.outros)
        if (j.duelo || j.estado!.escondido(o)) o.id
    ];
    // Uma vez ou outra, fica parado até o tempo acabar.
    if (!j.duelo && j.estado!.turno % 6 == 4) continue;
    final sorte = rnd.nextInt(10);
    if (sorte < 5 && alvos.isNotEmpty && (!j.duelo || j.estado!.lances.length > 12)) {
      final alvo = alvos[rnd.nextInt(alvos.length)];
      final certo = dono(js, alvo).secreto!;
      // Até alguém cumprir castigo, todo chute é errado: assim ele sempre acontece.
      final acertar = (j.duelo || j.estado!.lances.any((l) => l.castigo)) && rnd.nextBool();
      j.chutar(alvo, acertar ? certo : j.tabuleiro.firstWhere((p) => p != certo));
    } else if (sorte < 7) {
      j.perguntar(texto: 'Tem uma cara de quem gosta muito de acordar cedo no fim de semana?');
    } else {
      j.perguntar(id: perguntas[rnd.nextInt(perguntas.length)].id);
    }
  }
}

void main() {
  preparar();
  // A fonte padrão dos testes é larga demais e acusaria textos que cabem.
  setUpAll(() async {
    final fonte = FontLoader('Condensada');
    for (final peso in ['Regular', 'Bold']) {
      fonte.addFont(File('assets/fonts/RobotoCondensed-$peso.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await fonte.load();
  });

  testWidgets('depois de responder, ser pulado por um chute errado não derruba a tela', (t) async {
    final js = (await t.runAsync(() => mesaSimples(n: 3)))!;
    final a = daVez(js);
    await mostrar(t, a);
    await t.runAsync(() async {
      await espera();
      final errado = a.tabuleiro.firstWhere((p) => js.every((j) => j.secreto != p));
      a.chutar(a.outros.first.id, errado);
      await espera();
      await perguntaCompleta(js, 'cab_preto');
    });
    await t.pump();
    semErro(t, 'depois da primeira resposta');
    await t.runAsync(() => perguntaCompleta(js, 'crespo'));
    expect(a.estado!.lances.last.tipo, Tipo.pulou);
    expect(a.estado!.lances.last.de, a.eu!.id);
    await t.pump();
    semErro(t, 'ao ser pulado');
    expect(find.textContaining('perdeu a vez'), findsOneWidget);
  });

  testWidgets('a tela diz para quem vai a pergunta, em cada celular', (t) async {
    final js = (await t.runAsync(() => mesaSimples(n: 4)))!;
    final a = daVez(js), alvo = dono(js, a.alvoDaPergunta!.id);
    final outro = js.firstWhere((j) => j != a && j != alvo);
    await mostrar(t, a);
    expect(find.text('Sua pergunta vai para ${alvo.eu!.nome}.'), findsOneWidget);
    await t.tap(find.text('Perguntar'));
    await t.pumpAndSettle();
    expect(find.text('Pergunta para ${alvo.eu!.nome}'), findsOneWidget);
    await t.tap(find.text(perguntaPorId['mulher']!.texto));
    await t.pumpAndSettle();
    await t.runAsync(espera);
    await t.pump();
    expect(find.text('Esperando ${alvo.eu!.nome} responder…'), findsOneWidget);

    await mostrar(t, outro);
    expect(find.text('${a.eu!.nome} perguntou para ${alvo.eu!.nome}'), findsOneWidget);
    await mostrar(t, alvo);
    expect(find.text('${a.eu!.nome} perguntou sobre o seu boneco'), findsOneWidget);
    await t.runAsync(() async {
      alvo.responder(alvo.respostaCerta!);
      await espera();
    });
    await mostrar(t, outro);
    expect(find.textContaining('${a.eu!.nome} para ${alvo.eu!.nome}: ', findRichText: true), findsOneWidget);
    semErro(t, 'depois da resposta');
  });

  for (final n in [2, 3, 4, 5]) {
    testWidgets('partidas inteiras de $n desenham todas as telas sem erro', (t) async {
      final rnd = Random(n);
      Juiz rapido(Random r) => Juiz(r,
          tempoEscolha: const Duration(seconds: 2),
          tempoVez: const Duration(milliseconds: 220),
          tempoResposta: const Duration(milliseconds: 160));
      final vistas = <Tela>{};
      final tipos = <String>{};
      for (var partida = 0; partida < 3; partida++) {
        late List<Jogo> js;
        await t.runAsync(() async {
          const nomes = ['Ana', 'Flora 🌸', 'Maximiliano J🌵', '🌸🌵🌻🌼🍀🌸🌵🌻🌼🍀🌸🌵🌻🌼', 'Zé'];
          js = [
            for (var i = 0; i < n; i++)
              novo(partida * 10 + i,
                  juiz: rapido, resposta: const Duration(milliseconds: 90), festa: const Duration(milliseconds: 60)),
          ];
          js.first.criarSala(nomes[0]);
          for (var i = 1; i < n; i++) {
            js[i].entrar(nomes[i], js.first.codigo);
          }
          await espera();
        });
        await mostrar(t, js.last);
        semErro(t, 'sala');
        vistas.add(js.last.tela);
        js.first.comecar();
        for (var passo = 0; passo < 260 && js.any((j) => j.eu != null && j.tela != Tela.fim); passo++) {
          await t.runAsync(() async {
            agir(js, rnd);
            await espera(12);
          });
          // Alterna o celular mostrado, para ver a partida de todos os lados.
          if (passo % 6 == 5) await mostrar(t, js[rnd.nextInt(n)]);
          await t.pump(const Duration(milliseconds: 30));
          final e = js.first.estado;
          final ultimo = e == null || e.lances.isEmpty ? null : e.lances.last;
          semErro(t, 'partida $partida, passo $passo, último lance ${ultimo?.toJson()}');
          for (final j in js) {
            vistas.add(j.tela);
          }
          tipos.addAll(
              [for (final l in e?.lances ?? const <Lance>[]) '${l.tipo.name}${l.castigo ? ' por castigo' : ''}']);
          if (n > 3 && partida == 2 && passo == 40) js[1].sair();
        }
        await t.pump(const Duration(seconds: 1));
        semErro(t, 'fim da partida $partida');
        await t.pumpWidget(const SizedBox());
        await t.runAsync(() async {
          for (final j in js) {
            j.sair();
          }
          await espera(20);
        });
      }
      expect(vistas, containsAll([Tela.sala, Tela.escolha, Tela.mesa, Tela.fim]));
      expect(tipos, containsAll(n == 2 ? ['pergunta', 'chute'] : ['pergunta', 'pulou', 'pulou por castigo']));
    });
  }
}
