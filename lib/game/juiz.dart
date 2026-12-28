import 'dart:convert';
import 'dart:math';

import 'partida.dart';
import 'perguntas.dart';
import 'personagens.dart';

/// Aplica as regras. Roda só no celular que organiza a partida: lê os pedidos
/// de todos e decide o que vale.
class Juiz {
  Juiz(
    this._rnd, {
    this.tempoEscolha = const Duration(seconds: 60),
    this.tempoVez = const Duration(seconds: 60),
    this.tempoResposta = const Duration(seconds: 25),
  });

  final Random _rnd;

  // Limites que só valem com três ou mais jogadores.
  final Duration tempoEscolha;
  final Duration tempoVez;
  final Duration tempoResposta;

  static const pontosAcerto = 1;
  static const pontosUltimo = 2;

  Object? _etapa;
  DateTime _desde = DateTime(0);
  late DateTime _agora;
  Set<String> _sumidos = const {};

  static Object etapa(Estado e) => (e.epoca, e.rodada, e.fase, e.turno, e.pendente, e.parado);

  /// Dá tempo novo à etapa atual, por exemplo depois de o celular ficar parado.
  void zerarRelogio() => _etapa = null;

  bool _estourou(Duration limite) => _agora.difference(_desde) > limite;

  /// Processa tudo o que estiver pronto. Devolve se algo mudou.
  ///
  /// Os [ausentes] perdem a vez, mas podem voltar. Os [sumidos] estão fora há
  /// tanto tempo que a rodada pode acabar sem eles.
  bool rodar(
    Estado e,
    Map<String, Ficha> fichas, {
    required Set<String> ausentes,
    required Set<String> sumidos,
    required DateTime agora,
  }) {
    _agora = agora;
    _sumidos = sumidos;
    var mudou = false;
    var antes = jsonEncode(e.toJson());
    for (var i = 0; i < 30; i++) {
      final et = etapa(e);
      if (et != _etapa) {
        _etapa = et;
        _desde = agora;
      }
      switch (e.fase) {
        case Fase.sala:
          _sala(e, fichas, ausentes);
        case Fase.escolha:
          _escolha(e, fichas, ausentes);
        case Fase.jogo:
          _jogo(e, fichas, ausentes);
        case Fase.fim:
          _fim(e, fichas, ausentes);
      }
      final depois = jsonEncode(e.toJson());
      if (depois == antes) break;
      antes = depois;
      mudou = true;
    }
    return mudou;
  }

  // ------------------------------------------------------------- rodadas

  void iniciar(Estado e, List<Jogador> quem) {
    final n = quem.length;
    e
      ..rodada = e.rodada + 1
      ..duelo = n == 2
      ..jogadores = [for (final j in quem) Jogador(j.id, j.nome)]
      ..tabuleiro = sortearTabuleiro(_rnd)
      ..prontos = {}
      ..lances = []
      ..pendente = null
      ..turno = e.turno + 1
      ..castigo = {}
      ..descobertos = {}
      ..ordem = []
      ..pontos = {for (final j in quem) j.id: 0}
      ..revelados = {}
      ..vencedor = null
      ..fase = Fase.escolha;
    // Começar dá vantagem: sorteia na primeira rodada e depois reveza.
    e.comeca = e.rodada > 1 ? (e.comeca + 1) % n : (e.duelo ? 0 : _rnd.nextInt(n));
    e.vez = e.comeca;
    final mistura = [...e.tabuleiro]..shuffle(_rnd);
    e.opcoes = e.duelo ? {} : {for (final (i, j) in quem.indexed) j.id: mistura.sublist(i * 3, i * 3 + 3)};
  }

  void _sala(Estado e, Map<String, Ficha> fichas, Set<String> ausentes) {
    e.jogadores.removeWhere((j) => ausentes.contains(j.id) || (fichas[j.id]?.saiu ?? false));
    for (final f in fichas.values) {
      if (f.saiu || ausentes.contains(f.id) || e.jogador(f.id) != null || e.jogadores.length >= maxJogadores) continue;
      e.jogadores.add(Jogador(f.id, f.nome));
    }
  }

  /// A ficha, só se ela já fala da rodada atual.
  Ficha? _daRodada(Estado e, Ficha? f) => f != null && f.rodada == e.rodada ? f : null;

  void _presenca(Estado e, Map<String, Ficha> fichas, Set<String> ausentes) {
    if (e.duelo) return;
    for (final j in e.jogadores) {
      if (j.saiu) continue;
      final f = fichas[j.id];
      if (f?.saiu ?? false) {
        j
          ..saiu = true
          ..fora = false;
        if (e.fase == Fase.jogo) {
          if (!e.descobertos.containsKey(j.id)) {
            if (f!.revela != null) e.descobertos[j.id] = f.revela!;
            e.ordem.add(j.id);
          }
          e.lances.add(Lance(Tipo.saiu, j.id, personagem: f!.revela));
        }
      } else if (ausentes.contains(j.id)) {
        j.fora = true;
      } else if (j.fora && (_daRodada(e, f)?.pronto ?? false)) {
        j.fora = false;
        e.prontos.add(j.id);
      }
    }
  }

  void _escolha(Estado e, Map<String, Ficha> fichas, Set<String> ausentes) {
    _presenca(e, fichas, ausentes);
    for (final j in e.jogadores) {
      if (_daRodada(e, fichas[j.id])?.pronto ?? false) e.prontos.add(j.id);
    }
    final faltam = e.jogadores.where((j) => j.ativo && !e.prontos.contains(j.id)).toList();
    final prontos = e.jogadores.where((j) => j.ativo && e.prontos.contains(j.id)).length;
    if (prontos < 2) return;
    if (faltam.isNotEmpty) {
      if (e.duelo || !_estourou(tempoEscolha)) return;
      for (final j in faltam) {
        j.fora = true;
      }
    }
    e.fase = Fase.jogo;
    while (!e.daVez.ativo) {
      e.vez = (e.vez + 1) % e.jogadores.length;
    }
  }

  // --------------------------------------------------------------- jogo

  void _jogo(Estado e, Map<String, Ficha> fichas, Set<String> ausentes) {
    _presenca(e, fichas, ausentes);

    // Respostas, inclusive as de quem ficou fora e voltou depois.
    for (final (n, l) in e.lances.indexed) {
      if (l.tipo == Tipo.chute && e.pendente != n) continue;
      for (final a in l.alvos) {
        final r = _daRodada(e, fichas[a])?.respostas['$n'];
        if (r != null) l.respostas.putIfAbsent(a, () => r);
      }
    }

    final l = e.lancePendente;
    if (l != null) {
      final faltam = l.alvos.any((a) => !l.respostas.containsKey(a) && (e.duelo || e.ativo(a)));
      if (faltam && (e.duelo || !_estourou(tempoResposta + e.respiro))) return;
      e.pendente = null;
      if (l.tipo == Tipo.chute) _resolverChute(e, l);
      if (e.fase == Fase.fim || _acabou(e)) return;
      _passar(e);
      return;
    }

    if (_acabou(e) || e.parado) return;
    if (!e.duelo && !e.daVez.ativo) return _passar(e);

    final eu = e.daVez;
    final acao = _daRodada(e, fichas[eu.id])?.acao;
    if (acao != null && acao.turno == e.turno && _aceitar(e, eu, acao)) return;
    if (!e.duelo && _estourou(tempoVez + e.respiro)) {
      e.lances.add(Lance(Tipo.pulou, eu.id));
      _passar(e);
    }
  }

  bool _aceitar(Estado e, Jogador eu, Acao acao) {
    // O alvo da ação pode ter saído da tela ou sido descoberto no caminho.
    final pedido = e.jogador(acao.alvo ?? '');
    final vale = pedido != null && pedido.id != eu.id && e.escondido(pedido);
    final Lance lance;
    if (acao.tipo == Tipo.pergunta &&
        (perguntaPorId.containsKey(acao.perguntaId) || (acao.texto ?? '').trim().isNotEmpty)) {
      final alvo = vale ? pedido : e.alvoDe(eu.id);
      if (alvo == null) return false;
      lance = Lance(Tipo.pergunta, eu.id, perguntaId: acao.perguntaId, texto: acao.texto, alvos: [alvo.id]);
    } else if (acao.tipo == Tipo.chute && vale && e.tabuleiro.contains(acao.personagem)) {
      lance = Lance(Tipo.chute, eu.id, alvos: [pedido.id], personagem: acao.personagem);
    } else {
      return false;
    }
    e.pendente = e.lances.length;
    e.lances.add(lance);
    return true;
  }

  void _resolverChute(Estado e, Lance l) {
    final alvo = l.alvos.first;
    final certo = l.acertou;
    // Quem levou o chute sumiu sem responder: não vale nada.
    if (certo == null) return;
    if (certo) {
      e.descobertos[alvo] = l.personagem!;
      e.ordem.add(alvo);
      e.pontos[l.de] = (e.pontos[l.de] ?? 0) + pontosAcerto;
    }
    if (e.duelo) {
      e
        ..vencedor = certo ? l.de : alvo
        ..fase = Fase.fim;
    } else if (!certo) {
      e.castigo.add(l.de);
    }
  }

  void _passar(Estado e) {
    e.turno++;
    final n = e.jogadores.length;
    // Duas voltas bastam: na primeira os castigos são cumpridos.
    for (var i = 0; i < n * 2; i++) {
      e.vez = (e.vez + 1) % n;
      if (!e.duelo && !e.daVez.ativo) continue;
      if (!e.castigo.remove(e.daVez.id)) return;
      e.lances.add(Lance(Tipo.pulou, e.daVez.id, castigo: true));
    }
  }

  bool _acabou(Estado e) {
    if (e.duelo) return false;
    // Quem só saiu da tela por um instante ainda está no jogo.
    final ficaram = e.jogadores.where((j) => !j.saiu && !_sumidos.contains(j.id)).toList();
    final escondidos = ficaram.where((j) => !e.descobertos.containsKey(j.id)).toList();
    if (escondidos.length > 1) return false;
    if (escondidos.length == 1) {
      final u = escondidos.single.id;
      e.pontos[u] = (e.pontos[u] ?? 0) + pontosUltimo;
    }

    // Mais pontos; no empate, quem ficou escondido por mais tempo.
    int resistencia(Jogador j) {
      final i = e.ordem.indexOf(j.id);
      return i >= 0 ? i : (j.fora ? 100 : 101);
    }

    final placar = e.jogadores.where((j) => !j.saiu).toList()
      ..sort((a, b) {
        final p = e.pontos[b.id]!.compareTo(e.pontos[a.id]!);
        return p != 0 ? p : resistencia(b).compareTo(resistencia(a));
      });
    e
      ..vencedor = placar.firstOrNull?.id
      ..pendente = null
      ..fase = Fase.fim;
    return true;
  }

  void _fim(Estado e, Map<String, Ficha> fichas, Set<String> ausentes) {
    _presenca(e, fichas, ausentes);
    for (final j in e.jogadores) {
      final r = _daRodada(e, fichas[j.id])?.revela;
      if (r != null) e.revelados[j.id] = r;
    }
    final ficam = e.jogadores.where((j) => j.ativo).toList();
    if (ficam.length < 2) return;
    if (ficam.every((j) => (fichas[j.id]?.quer ?? 0) > e.rodada)) iniciar(e, ficam);
  }
}
