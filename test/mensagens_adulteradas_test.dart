import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoio.dart';

/// Quem souber o código da sala pode mandar qualquer coisa. Aqui partidas de
/// verdade têm cada campo trocado, e nenhuma versão pode derrubar a tela.

typedef Mapa = Map<String, dynamic>;

Mapa copia(Object m) => jsonDecode(jsonEncode(m)) as Mapa;

/// O que um celular guarda para voltar à partida.
Mapa guardado(Jogo j) => copia({
      'v': 2,
      'codigo': j.codigo,
      'eu': j.eu!.toJson(),
      'estado': j.estado!.toJson(),
      'secreto': j.secreto,
      'abaixadas': {
        for (final a in j.abaixadas.entries) a.key: [...a.value]
      },
      'aplicadas': <String>[],
      'quando': DateTime.now().millisecondsSinceEpoch,
    });

final _trocas = <Object?>[
  null,
  -1,
  0,
  3,
  99,
  1 << 45,
  '',
  'x',
  'x' * 3000,
  '\uD83C',
  'a\n\nb',
  true,
  <Object>[],
  <String, Object>{}
];

/// Todas as versões de [original] com um só campo trocado, apagado ou repetido.
Iterable<(String, Mapa)> adulterar(Mapa original, {Set<String> menos = const {}}) sync* {
  final caminhos = <List<Object>>[];
  void anda(Object? v, List<Object> c) {
    if (c.isNotEmpty) caminhos.add(c);
    if (v is Map) {
      for (final k in v.keys) {
        if (c.isNotEmpty || !menos.contains(k)) anda(v[k], [...c, k as String]);
      }
    } else if (v is List) {
      // As pontas bastam: o meio da lista é igual.
      for (final i in {0, v.length - 1}) {
        if (i >= 0 && i < v.length) anda(v[i], [...c, i]);
      }
    }
  }

  anda(original, []);
  for (final c in caminhos) {
    dynamic pai(Mapa m) => c.take(c.length - 1).fold<dynamic>(m, (x, k) => x[k]);
    for (final t in _trocas) {
      final m = copia(original);
      pai(m)[c.last] = t;
      yield ('${c.join('.')} = ${t is String && t.length > 9 ? 'texto enorme' : jsonEncode(t)}', m);
    }
    final sem = copia(original);
    pai(sem) is Map ? (pai(sem) as Map).remove(c.last) : (pai(sem) as List).removeAt(c.last as int);
    yield ('sem ${c.join('.')}', sem);
    if (c.last is int) {
      final dobro = copia(original);
      (pai(dobro) as List).add((pai(dobro) as List)[c.last as int]);
      yield ('${c.join('.')} repetido', dobro);
    }
  }
}

/// Partidas paradas em cada momento: nome, quem é atacado e a mesa toda.
Future<List<(String, Mapa vitima, Mapa dono)>> momentos() async {
  final fotos = <(String, Mapa, Mapa)>[];
  void foto(String nome, List<Jogo> js, Jogo vitima) =>
      fotos.add((nome, guardado(vitima), guardado(js.firstWhere((j) => j.souDono))));
  Jogo comum(List<Jogo> js) => js.lastWhere((j) => !j.souDono);

  final ana = novo(90)..criarSala('Ana');
  final beto = novo(91)..entrar('Beto', ana.codigo);
  await espera();
  foto('sala', [ana, beto], beto);

  rede = Rede();
  final quatro = await sala(4);
  foto('escolha', quatro, comum(quatro));
  // As salas de teste repetem o código, então cada partida tem a sua rede.
  rede = Rede();
  final js = await mesaSimples(n: 4);
  foto('começo', js, comum(js));
  while (daVez(js).souDono || dono(js, daVez(js).alvoDaPergunta!.id).souDono) {
    await perguntaCompleta(js, 'mulher');
  }
  foto('minha vez', js, daVez(js));
  final a = daVez(js), alvo = dono(js, a.alvoDaPergunta!.id);
  a.perguntar(texto: 'Parece simpático?');
  await espera();
  foto('me perguntaram', js, alvo);
  alvo.responder(true);
  await espera();
  for (final certo in [false, true]) {
    final b = daVez(js);
    final c = dono(js, b.outros.firstWhere(b.estado!.escondido).id);
    b.chutar(c.eu!.id, certo ? c.secreto! : b.tabuleiro.firstWhere((p) => js.every((j) => j.secreto != p)));
    await espera();
    foto(certo ? 'acertaram' : 'erraram', js, comum(js));
  }
  while (js.first.estado!.fase == Fase.jogo) {
    final b = daVez(js);
    final c = dono(js, b.outros.firstWhere(b.estado!.escondido).id);
    b.chutar(c.eu!.id, c.secreto!);
    await espera();
  }
  foto('fim', js, comum(js));

  rede = Rede();
  final dois = await sala(2);
  for (final j in dois) {
    j.escolherSecreto(j.tabuleiro[3]);
  }
  await espera();
  await perguntaCompleta(dois, 'oculos');
  foto('duelo', dois, comum(dois));
  final d = daVez(dois);
  d.chutar(d.outros.first.id, d.tabuleiro[3]);
  await espera();
  foto('fim do duelo', dois, comum(dois));
  return fotos;
}

var _folhas = 0;

/// Abre o jogo de [salvo], entrega [mensagem] e devolve o que deu errado.
Future<String?> atacar(WidgetTester t, Mapa salvo, Mapa? mensagem) async {
  Object? erro;
  StackTrace? onde;
  rede = Rede()..confere = false;
  SharedPreferences.setMockInitialValues({'sala_atual': jsonEncode(salvo)});
  final jogo = Jogo(abrirCanal: rede.abrir);
  await runZonedGuarded(() async {
    await jogo.retomar();
  }, (e, s) => (erro, onde) = (erro ?? e, onde ?? s));
  await t.pumpWidget(App(key: UniqueKey(), jogo: jogo));
  if (mensagem != null) {
    final intruso = rede.abrir(salvo['codigo'] as String);
    intruso.enviar(mensagem);
    await t.pump();
  }
  // Mais um segundo, para o relógio do jogo também rodar sobre o que entrou.
  await t.pump(const Duration(milliseconds: 1100));
  // As folhas mostram outras partes da mesma partida.
  for (final abre in [find.byIcon(Icons.history), find.text('Perguntar')]) {
    if (abre.evaluate().isEmpty) continue;
    await t.tap(abre.first, warnIfMissed: false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    if (find.byType(BottomSheet).evaluate().isEmpty) continue;
    _folhas++;
    Navigator.of(t.element(find.byType(BottomSheet).first)).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }
  final Object? tela = t.takeException();
  if (tela != null && erro == null) {
    erro = tela;
    onde = tela is Error ? tela.stackTrace : null;
  }
  await t.pumpWidget(const SizedBox());
  jogo.dispose();
  await t.pump(const Duration(seconds: 1));
  t.takeException();
  if (erro == null) return null;
  final linha = '$onde'.split('\n').where((l) => l.contains('package:figurinha_secreta')).firstOrNull ?? '';
  return '${'$erro'.split('\n').first} @ ${linha.replaceAll(RegExp(r'^#\d+\s+'), '')}';
}

void main() {
  preparar();
  fonteDeVerdade();

  testWidgets('nenhuma mensagem adulterada derruba o jogo', (t) async {
    t.view.physicalSize = const ui.Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final fotos = (await t.runAsync(momentos))!;
    final falhas = <String, List<String>>{};
    var tentativas = 0, aceitas = 0;
    void anota(String onde, String? erro) {
      if (erro != null) (falhas[erro] ??= []).add(onde);
    }

    for (final (nome, vitima, dono) in fotos) {
      expect(await atacar(t, vitima, null), isNull, reason: '$nome, sem ataque');

      // Um intruso se passando por quem organiza.
      final estado = vitima['estado'] as Mapa;
      for (final (como, m) in adulterar(estado, menos: {'seq', 'ep', 'sala'})) {
        tentativas++;
        if (Estado.tentar(m) == null) continue;
        aceitas++;
        m['seq'] = (estado['seq'] as int) + 1000;
        anota('$nome: estado.$como', await atacar(t, vitima, {'v': 2, 'ficha': dono['eu'], 'estado': m}));
      }

      // Um intruso se passando por jogador, contra quem organiza.
      final ficha = copia(vitima['eu'] as Mapa);
      ficha['seq'] = (ficha['seq'] as int) + 1000;
      ficha['acao'] ??= {
        'n': estado['tur'],
        't': 'chute',
        'a': (dono['eu'] as Mapa)['id'],
        'p': 0,
        'q': 'mulher',
        'x': 'a'
      };
      for (final (como, m) in adulterar(ficha, menos: {'id'})) {
        tentativas++;
        if (Ficha.tentar(m) == null) continue;
        aceitas++;
        anota('$nome: ficha.$como', await atacar(t, dono, {'v': 2, 'ficha': m}));
      }

      // O que ficou guardado no navegador.
      for (final (como, m) in adulterar(vitima, menos: {'eu', 'estado', 'v', 'quando', 'codigo'})) {
        tentativas++;
        anota('$nome: guardado.$como', await atacar(t, m, null));
      }
    }
    debugPrint('$tentativas adulterações, $aceitas aceitas pela conferência, $_folhas folhas abertas');
    expect(_folhas, greaterThan(500));
    expect(falhas, isEmpty,
        reason: [
          for (final f in falhas.entries) '${f.value.length}x ${f.key}\n     ex.: ${f.value.take(3).join(' | ')}'
        ].join('\n'));
  });
}
