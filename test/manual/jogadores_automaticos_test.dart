// Jogadores automáticos que entram numa sala aberta, para testar sozinho o
// modo de 3 a 5. Precisa do servidor local ligado. Uso:
//   flutter test test/manual/jogadores_automaticos_test.dart --dart-define=SALA=ABCDE --dart-define=QUANTOS=4
import 'dart:math';

import 'package:figurinha_secreta/game/jogo.dart';
import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/game/perguntas.dart';
import 'package:figurinha_secreta/game/personagens.dart';
import 'package:figurinha_secreta/net/canal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sala = String.fromEnvironment('SALA');

/// Sem sala: os jogadores criam uma, disputam uma rodada e saem.
const _criar = bool.fromEnvironment('CRIAR');
const _quantos = int.fromEnvironment('QUANTOS', defaultValue: 4);
const _minutos = int.fromEnvironment('MINUTOS', defaultValue: 20);
const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://localhost:4000');
const _chave = String.fromEnvironment('SUPABASE_KEY', defaultValue: 'local');

void _agir(Jogo j, Random rnd) {
  final e = j.estado;
  if (e == null) return;
  if (j.tela == Tela.escolha && !j.eu!.pronto) j.escolherSecreto(j.sorteio());
  if (j.tela == Tela.fim && !j.pediRevanche && j.outrosQueQuerem > 0) j.pedirRevanche();
  if (j.tela != Tela.mesa) return;
  if (j.paraResponder != null) j.responder(j.respostaCerta ?? rnd.nextBool());
  if (!j.possoJogar) return;
  final alvo =
      j.outros.where((o) => j.duelo || e.escondido(o)).reduce((a, b) => j.restamDe(a.id) <= j.restamDe(b.id) ? a : b);
  List<int> restam(String id) => [
        for (final p in j.tabuleiro)
          if (!j.abaixadasDe(id).contains(p)) p
      ];
  final facil = restam(alvo.id);
  if (facil.length <= 2) return j.chutar(alvo.id, facil[rnd.nextInt(facil.length)]);
  final cand = restam(j.alvoDaPergunta!.id);
  final q = ([...perguntas]..shuffle(rnd)).firstWhere((q) {
    final k = cand.where((p) => q.teste(personagens[p])).length;
    return k > 0 && k < cand.length;
  }, orElse: () => perguntas.first);
  j.perguntar(id: q.id);
}

void main() {
  test('jogadores automáticos', () async {
    SharedPreferences.setMockInitialValues({});
    final rnd = Random();
    const nomes = ['Bia', 'Leo', 'Rui', 'Vera', 'Zeca'];
    final robos = [
      for (final _ in nomes.take(_quantos)) Jogo(abrirCanal: (s) => CanalSupabase(url: _url, chave: _chave, sala: s)),
    ];
    if (_criar) robos.first.criarSala(nomes.first);
    await Future<void>.delayed(const Duration(seconds: 2));
    final sala = _criar ? robos.first.codigo : _sala;
    for (final (i, r) in robos.indexed) {
      if (r.eu == null) r.entrar(nomes[i], sala);
    }
    await Future<void>.delayed(const Duration(seconds: 3));
    if (_criar) {
      debugPrint(
          'conectados: ${[for (final r in robos) r.conectado]}, na sala: ${robos.first.estado!.jogadores.length}');
      robos.first.comecar();
    }
    final fim = DateTime.now().add(const Duration(minutes: _minutos));
    while (DateTime.now().isBefore(fim) && robos.any((r) => r.eu != null)) {
      await Future<void>.delayed(const Duration(milliseconds: _criar ? 400 : 1500));
      for (final r in robos) {
        _agir(r, rnd);
      }
      if (robos.first.estado case final e? when e.fase == Fase.fim) {
        if (_criar) {
          await Future<void>.delayed(const Duration(seconds: 3));
          final finais = {
            for (final r in robos) '${[for (final j in e.jogadores) r.pontosDe(j.id)]} ${r.estado!.vencedor}',
          };
          debugPrint('todos viram o mesmo resultado: ${finais.length == 1}');
        }
        debugPrint('fim da rodada ${e.rodada}: ${{for (final j in e.jogadores) j.nome: e.pontos[j.id]}}');
        if (_criar) break;
      }
    }
    debugPrint('robôs saíram: ${[for (final r in robos) r.aviso]}');
    for (final r in robos) {
      if (_criar) r.sair();
    }
    if (_criar) await Future<void>.delayed(const Duration(seconds: 1));
    for (final r in robos) {
      r.dispose();
    }
  },
      timeout: const Timeout(Duration(minutes: _minutos + 1)),
      skip: _sala.isEmpty && !_criar ? 'informe a sala com --dart-define=SALA=ABCDE' : null);
}
