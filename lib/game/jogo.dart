import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../net/canal.dart';
import 'juiz.dart';
import 'partida.dart';
import 'perguntas.dart';
import 'personagens.dart';

enum Tela { inicio, entrando, sala, escolha, mesa, fim }

/// Controla uma sala do ponto de vista deste celular.
class Jogo extends ChangeNotifier {
  Jogo({
    required this.abrirCanal,
    Random? random,
    Juiz? juiz,
    this.batida = const Duration(seconds: 4),
    this.tique = const Duration(seconds: 1),
    this.tempoEscolhaSozinho = const Duration(seconds: 45),
    this.tempoRespostaSozinha = const Duration(seconds: 15),
    this.tempoFesta = const Duration(milliseconds: 4600),
  }) : _rnd = random ?? Random.secure() {
    _juiz = juiz ?? Juiz(_rnd);
  }

  final AbrirCanal abrirCanal;
  final Random _rnd;
  late final Juiz _juiz;

  /// Intervalo de reenvio da ficha, que também serve de sinal de vida.
  final Duration batida;
  final Duration tique;

  /// Com três ou mais, o app decide por quem demora. É menos que o limite do
  /// [Juiz], para a decisão chegar a tempo.
  final Duration tempoEscolhaSozinho;
  final Duration tempoRespostaSozinha;

  /// Quanto dura o salto de um boneco descoberto.
  final Duration tempoFesta;

  static const _guardado = 'sala_atual';
  static const _letras = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const tamanhoCodigo = 5;

  Canal? _canal;
  StreamSubscription<Map<String, dynamic>>? _escuta;
  Timer? _timer;
  Timer? _limiteEntrada;

  String codigo = '';
  Ficha? eu;
  Estado? estado;
  final Map<String, Ficha> _fichas = {};
  final Map<String, DateTime> _sinais = {};
  int? secreto;

  /// Figurinhas abaixadas no tabuleiro de cada adversário.
  Map<String, Set<int>> abaixadas = {};

  /// Respostas que já abaixaram figurinhas, para o jogador poder desfazer.
  Set<String> _aplicadas = {};
  String? aviso;

  /// Já vi o salto da última descoberta e posso ir para o resultado.
  bool _fimVisto = false;

  DateTime _ultimoTique = DateTime.now();
  DateTime _ultimoEnvio = DateTime(0);
  Object? _etapa;
  DateTime _desde = DateTime.now();

  // ------------------------------------------------------------ leitura

  bool get conectado => _canal?.conectado.value ?? false;
  bool get souDono => estado != null && estado!.dono == eu?.id;
  bool get duelo => estado?.duelo ?? false;
  bool get minhaVez => estado?.fase == Fase.jogo && estado!.daVez.id == eu!.id;
  bool get venci => estado?.vencedor == eu?.id;
  List<int> get tabuleiro => estado?.tabuleiro ?? const [];

  /// Os adversários, começando por quem joga depois de mim.
  List<Jogador> get outros {
    final js = estado?.jogadores ?? const [];
    final i = js.indexWhere((j) => j.id == eu?.id);
    return [for (var k = 1; k < js.length; k++) js[(i + k) % js.length]];
  }

  String nomeDe(String id) => id == eu?.id ? 'Você' : estado?.jogador(id)?.nome ?? 'Alguém';
  int pontosDe(String id) => estado?.pontos[id] ?? 0;
  int? bonecoDe(String id) => estado?.bonecoDe(id) ?? (id == eu?.id ? secreto : null);
  Set<int> abaixadasDe(String id) => abaixadas[id] ?? const {};

  bool presente(String id) =>
      id == eu?.id || (_sinais[id] != null && DateTime.now().difference(_sinais[id]!) < batida * 3);

  Tela get tela {
    if (eu == null) return Tela.inicio;
    final e = estado;
    if (e == null || e.jogador(eu!.id) == null) return Tela.entrando;
    return switch (e.fase) {
      Fase.sala => Tela.sala,
      Fase.escolha => Tela.escolha,
      Fase.jogo => secreto == null ? Tela.escolha : Tela.mesa,
      // Espera um pouco o boneco de quem venceu chegar antes de abrir a festa.
      Fase.fim => secreto != null &&
              ((e.vencedor != null && bonecoDe(e.vencedor!) == null && _passou < batida * 2) || _ultimaFesta)
          ? Tela.mesa
          : Tela.fim,
    };
  }

  /// A rodada acabou com uma descoberta, e o boneco ainda está pulando.
  bool get _ultimaFesta => !duelo && !_fimVisto && estado!.respiro > Duration.zero && _passou < tempoFesta;

  void fecharFesta() {
    if (estado?.fase != Fase.fim) return;
    _fimVisto = true;
    notifyListeners();
  }

  Duration get _passou => DateTime.now().difference(_desde);

  /// Segundos até o app decidir sozinho; null quando não há limite.
  int? get segundos {
    final e = estado;
    if (e == null || e.duelo || e.parado) return null;
    final Duration limite;
    if (tela == Tela.escolha) {
      if (eu!.pronto) return null;
      limite = tempoEscolhaSozinho;
    } else if (e.fase == Fase.jogo) {
      limite = e.respiro +
          (e.pendente == null ? _juiz.tempoVez : (paraResponder == null ? _juiz.tempoResposta : tempoRespostaSozinha));
    } else {
      return null;
    }
    return max(0, (limite - _passou).inSeconds);
  }

  /// Pergunta esperando a minha resposta.
  Lance? get paraResponder {
    final l = estado?.lancePendente;
    if (l == null || l.tipo != Tipo.pergunta || !l.alvos.contains(eu!.id)) return null;
    return l.respostas.containsKey(eu!.id) || eu!.respostas.containsKey('${estado!.pendente}') ? null : l;
  }

  /// A resposta certa quando a pergunta é da lista; null em pergunta livre.
  bool? _certa(Lance? l) => secreto == null ? null : perguntaPorId[l?.perguntaId]?.teste(personagens[secreto!]);
  bool? get respostaCerta => _certa(paraResponder);

  bool get possoJogar => minhaVez && estado!.pendente == null && !estado!.parado && !_jaJoguei;

  /// Um chute em quem acabou de sair da tela não vale, e posso jogar de novo.
  bool get _jaJoguei {
    final a = eu!.acao;
    if (a == null || a.turno != estado!.turno) return false;
    return a.tipo != Tipo.chute || duelo || estado!.ativo(a.alvo!);
  }

  bool get pediRevanche => eu != null && estado != null && eu!.quer > estado!.rodada;

  /// Quem já aceitou jogar de novo, sem contar comigo.
  int get outrosQueQuerem => outros.where((j) => (_fichas[j.id]?.quer ?? 0) > (estado?.rodada ?? 0)).length;

  /// Bonecos que ainda podem ser de [id], para o contador da aba.
  int restamDe(String id) => tabuleiro.length - abaixadasDe(id).length;

  // --------------------------------------------------------------- sala

  String _novoId() => [for (var i = 0; i < 12; i++) _rnd.nextInt(36).toRadixString(36)].join();

  void criarSala(String nome) {
    codigo = [for (var i = 0; i < tamanhoCodigo; i++) _letras[_rnd.nextInt(_letras.length)]].join();
    eu = Ficha(id: _novoId(), nome: nome);
    estado = Estado(sala: _novoId(), dono: eu!.id);
    _conectar();
  }

  void entrar(String nome, String cod) {
    codigo = cod.toUpperCase();
    eu = Ficha(id: _novoId(), nome: nome);
    _limiteEntrada = Timer(batida * 3, () {
      if (estado == null) {
        _encerrar(conectado
            ? 'Não achei a sala $codigo. Confira o código e se o outro celular está com o jogo aberto.'
            : 'Sem conexão com o servidor. Veja sua internet e tente de novo.');
      }
    });
    _conectar();
  }

  bool get podeComecar => souDono && estado!.fase == Fase.sala && estado!.jogadores.length >= 2;

  void comecar() {
    if (!podeComecar) return;
    _juiz.iniciar(estado!, estado!.jogadores);
    estado!.seq++;
    _mudou(publicar: true);
  }

  void _conectar() {
    aviso = null;
    _darPrazo();
    final canal = _canal = abrirCanal(codigo);
    canal.conectado.addListener(_mudouConexao);
    _escuta = canal.mensagens.listen(_receber);
    _timer = Timer.periodic(tique, (_) => _bater());
    _mudou(publicar: true);
  }

  void _mudouConexao() {
    _darPrazo();
    _publicar();
    notifyListeners();
  }

  /// Depois de uma pausa ninguém conta como ausente até ter chance de falar.
  void _darPrazo() {
    final agora = DateTime.now();
    _ultimoTique = agora;
    for (final j in estado?.jogadores ?? const <Jogador>[]) {
      _sinais[j.id] = agora;
    }
    _desde = agora;
    _juiz.zerarRelogio();
  }

  /// Se este celular ficou parado, os sinais antigos dos outros não valem. Vale
  /// conferir também ao receber mensagens: na volta, elas chegam antes do tique.
  void _notarPausa() {
    final agora = DateTime.now();
    if (agora.difference(_ultimoTique) > batida * 1.5) _darPrazo();
    _ultimoTique = agora;
  }

  void _bater() {
    if (!conectado) _darPrazo();
    _notarPausa();
    final agora = DateTime.now();
    _assumirSePreciso(agora);
    _mudou(publicar: agora.difference(_ultimoEnvio) >= batida, tique: true);
  }

  /// Se quem organiza sumir, o próximo jogador presente assume.
  void _assumirSePreciso(DateTime agora) {
    final e = estado;
    if (e == null || souDono || e.duelo || e.fase == Fase.sala || !conectado) return;
    final sinal = _sinais[e.dono];
    if (sinal != null && agora.difference(sinal) < batida * 4) return;
    final proximo = e.jogadores.where((j) => j.ativo && j.id != e.dono && presente(j.id)).firstOrNull;
    if (proximo?.id != eu!.id) return;
    e.jogador(e.dono)?.fora = true;
    e
      ..dono = eu!.id
      ..epoca = e.epoca + 1
      ..seq = 0;
  }

  void _publicar() {
    if (eu == null) return;
    _ultimoEnvio = DateTime.now();
    _canal?.enviar({'v': 2, 'ficha': eu!.toJson(), if (souDono) 'estado': estado!.toJson()});
  }

  /// Chamado quando o app volta para a frente.
  void voltouParaFrente() {
    if (_canal == null) return;
    _darPrazo();
    _canal!.reconectar();
  }

  void sair() {
    if (eu == null) return;
    eu!
      ..saiu = true
      ..revela = secreto
      ..seq = eu!.seq + 1;
    final e = estado;
    final proximo = outros.where((j) => j.ativo).firstOrNull;
    if (souDono && !e!.duelo && e.fase != Fase.sala && proximo != null) {
      // Entrega a partida para outro celular antes de ir embora.
      _julgar();
      _canal?.enviar({
        'v': 2,
        'ficha': eu!.toJson(),
        'estado': (e
              ..dono = proximo.id
              ..epoca = e.epoca + 1
              ..seq = 0)
            .toJson(),
      });
    } else {
      _publicar();
    }
    _encerrar(null);
  }

  void _encerrar(String? motivo) {
    _timer?.cancel();
    _limiteEntrada?.cancel();
    _escuta?.cancel();
    final canal = _canal;
    canal?.conectado.removeListener(_mudouConexao);
    // Dá tempo de a última mensagem sair.
    if (canal != null) Timer(const Duration(milliseconds: 400), canal.fechar);
    _canal = null;
    eu = null;
    estado = null;
    _fichas.clear();
    _sinais.clear();
    secreto = null;
    abaixadas = {};
    _aplicadas = {};
    _etapa = null;
    aviso = motivo;
    unawaited(_apagarGuardado());
    notifyListeners();
  }

  // ---------------------------------------------------------- mensagens

  void _receber(Map<String, dynamic> m) {
    if (eu == null || m['v'] != 2) return;
    final f = Ficha.tentar(m['ficha']);
    if (f == null || f.id == eu!.id) return;
    _notarPausa();

    final novo = m['estado'] == null ? null : Estado.tentar(m['estado']);
    if (novo != null) {
      final atual = estado;
      if (atual != null && novo.sala != atual.sala) return;
      if (atual == null || novo.maisNovoQue(atual)) {
        if (novo.jogador(eu!.id) == null) {
          if (novo.fase != Fase.sala) {
            return _encerrar(eu!.rodada > 0 ? 'A partida seguiu sem você.' : 'A partida da sala $codigo já começou.');
          }
          if (novo.jogadores.length >= maxJogadores) {
            // Avisa que desisti, para não ocupar uma vaga que abrir depois.
            eu!
              ..saiu = true
              ..seq = eu!.seq + 1;
            _publicar();
            return _encerrar('A sala $codigo já tem $maxJogadores jogadores.');
          }
        }
        estado = novo;
        _limiteEntrada?.cancel();
        if (atual == null) _darPrazo();
      }
    }

    // Quem ainda não entrou só precisa do estado da sala.
    if (estado == null) return;
    final conhecido = estado!.jogador(f.id) != null;
    if (!conhecido && !(souDono && estado!.fase == Fase.sala)) return;

    if (f.saiu && conhecido) {
      if (estado!.fase == Fase.sala) {
        if (f.id == estado!.dono) return _encerrar('${f.nome} fechou a sala.');
      } else if (estado!.duelo) {
        return _encerrar('${f.nome} saiu da sala.');
      }
    }

    _sinais[f.id] = DateTime.now();
    // Mensagem atrasada não pode apagar um pedido mais novo.
    if (f.seq >= (_fichas[f.id]?.seq ?? -1)) _fichas[f.id] = f;
    // Numa aba escondida o navegador atrasa os tiques, mas não as mensagens.
    _mudou(publicar: DateTime.now().difference(_ultimoEnvio) >= batida);
  }

  bool _julgar() {
    final agora = DateTime.now();
    // Na sala a vaga abre logo; no meio da partida há mais tolerância.
    final limite = batida * (estado!.fase == Fase.sala ? 3 : 7);
    Set<String> semSinalHa(Duration d) => {
          for (final f in _fichas.keys.followedBy(estado!.jogadores.map((j) => j.id)))
            if (f != eu!.id && (_sinais[f] == null || agora.difference(_sinais[f]!) > d)) f,
        };
    final mudou = _juiz.rodar(
      estado!,
      {eu!.id: eu!, ..._fichas},
      ausentes: semSinalHa(limite),
      sumidos: semSinalHa(batida * 45),
      agora: agora,
    );
    if (mudou) estado!.seq++;
    return mudou;
  }

  /// Recalcula a partida e faz o que não depende do jogador.
  void _mudou({bool meu = false, bool publicar = false, bool tique = false}) {
    if (meu) eu!.seq++;
    var enviar = publicar || meu;
    for (var i = 0; i < 20; i++) {
      final julgou = souDono && _julgar();
      final agi = _automatico();
      if (agi) eu!.seq++;
      if (!julgou && !agi) break;
      enviar = true;
    }
    final e = estado;
    if (e != null && e.fase != Fase.sala && !e.duelo && outros.every((j) => j.saiu)) {
      return _encerrar('Os outros jogadores saíram da sala.');
    }
    if (enviar) _publicar();
    if (enviar || !tique) unawaited(_guardar());
    notifyListeners();
  }

  /// Uma ação automática por vez. Devolve se a minha ficha mudou.
  bool _automatico() {
    final e = estado, eu = this.eu!;
    if (e == null) return false;
    final et = Juiz.etapa(e);
    if (et != _etapa) {
      _etapa = et;
      _desde = DateTime.now();
    }
    if (e.jogador(eu.id) == null) return false;

    if (e.rodada != eu.rodada) {
      eu
        ..rodada = e.rodada
        ..pronto = false
        ..acao = null
        ..respostas = {}
        ..revela = null;
      secreto = null;
      abaixadas = {};
      _aplicadas = {};
      _fimVisto = false;
      return true;
    }
    if (tela == Tela.escolha && !eu.pronto && !e.duelo && e.opcoes[eu.id] != null && _passou > tempoEscolhaSozinho) {
      _escolher(e.opcoes[eu.id]![_rnd.nextInt(3)]);
      return true;
    }
    if (secreto == null) return false;
    _abaixarSozinho(e);

    for (final (n, l) in e.lances.indexed) {
      if (!l.alvos.contains(eu.id) || l.respostas.containsKey(eu.id) || eu.respostas.containsKey('$n')) continue;
      final esperando = e.pendente == n;
      if (l.tipo == Tipo.chute) {
        if (!esperando) continue;
        eu.respostas['$n'] = l.personagem == secreto;
        return true;
      }
      // Demorei ou estava fora: o app responde o que souber.
      final certa = _certa(l);
      if (e.duelo || certa == null || (esperando && _passou < tempoRespostaSozinha + e.respiro)) continue;
      eu.respostas['$n'] = certa;
      return true;
    }
    if (e.fase == Fase.fim && eu.revela == null) {
      eu.revela = secreto;
      return true;
    }
    return false;
  }

  /// Com três ou mais, abaixa sozinho o que as respostas já descartaram.
  void _abaixarSozinho(Estado e) {
    if (e.duelo) return;
    void abaixa(String chave, String alvo, bool Function(int) descarta) {
      if (alvo == eu!.id || !_aplicadas.add(chave)) return;
      abaixadas[alvo] = {
        ...abaixadasDe(alvo),
        for (final id in e.tabuleiro)
          if (descarta(id)) id
      };
    }

    for (final j in outros) {
      // Ninguém repete boneco, então o meu e os descobertos não são de mais ninguém.
      abaixa('meu:${j.id}', j.id, (id) => id == secreto);
      for (final d in e.descobertos.entries) {
        if (d.key != j.id) abaixa('${d.key}:${j.id}', j.id, (id) => id == d.value);
      }
    }
    for (final (n, l) in e.lances.indexed) {
      for (final r in l.respostas.entries) {
        if (l.tipo == Tipo.chute) {
          if (!r.value) abaixa('$n:${r.key}', r.key, (id) => id == l.personagem);
        } else if (perguntaPorId[l.perguntaId] case final q?) {
          abaixa('$n:${r.key}', r.key, (id) => q.teste(personagens[id]) != r.value);
        }
      }
    }
  }

  // ------------------------------------------------------------- jogadas

  /// Os bonecos que posso escolher como secreto.
  List<int> get opcoes => duelo ? tabuleiro : estado?.opcoes[eu!.id] ?? const [];

  void _escolher(int id) {
    secreto = id;
    eu!.pronto = true;
  }

  void escolherSecreto(int id) {
    if (tela != Tela.escolha || eu!.pronto || !opcoes.contains(id)) return;
    _escolher(id);
    _mudou(meu: true);
  }

  int sorteio() => opcoes[_rnd.nextInt(opcoes.length)];

  /// Para quem vai a minha próxima pergunta.
  Jogador? get alvoDaPergunta => estado!.alvoDe(eu!.id);

  void perguntar({String? id, String? texto, String? alvo}) {
    if (!possoJogar) return;
    eu!.acao = Acao(estado!.turno, Tipo.pergunta, perguntaId: id, texto: texto, alvo: alvo ?? alvoDaPergunta?.id);
    _mudou(meu: true);
  }

  void chutar(String alvo, int id) {
    if (!possoJogar || !(duelo || estado!.ativo(alvo))) return;
    eu!.acao = Acao(estado!.turno, Tipo.chute, alvo: alvo, personagem: id);
    _mudou(meu: true);
  }

  void responder(bool sim) {
    if (paraResponder == null) return;
    eu!.respostas['${estado!.pendente}'] = sim;
    _mudou(meu: true);
  }

  void virarFigurinha(String alvo, int id) {
    final s = abaixadas[alvo] ??= {};
    s.contains(id) ? s.remove(id) : s.add(id);
    unawaited(_guardar());
    notifyListeners();
  }

  void pedirRevanche() {
    if (estado?.fase != Fase.fim || pediRevanche) return;
    eu!.quer = estado!.rodada + 1;
    _mudou(meu: true);
  }

  // ------------------------------------------------------------- guardar

  /// Guarda a sala para voltar à partida se o navegador recarregar a página.
  Future<void> _guardar() async {
    if (eu == null || estado == null) return;
    final dados = jsonEncode({
      'v': 2,
      'codigo': codigo,
      'eu': eu!.toJson(),
      'estado': estado!.toJson(),
      'secreto': secreto,
      'abaixadas': {
        for (final a in abaixadas.entries) a.key: [...a.value]
      },
      'aplicadas': [..._aplicadas],
      'quando': DateTime.now().millisecondsSinceEpoch,
    });
    final prefs = await SharedPreferences.getInstance();
    if (eu != null) await prefs.setString(_guardado, dados);
  }

  Future<void> _apagarGuardado() async {
    final prefs = await SharedPreferences.getInstance();
    if (eu == null) await prefs.remove(_guardado);
  }

  Future<void> retomar() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_guardado);
    if (texto == null || eu != null) return;
    try {
      final j = jsonDecode(texto) as Map<String, dynamic>;
      final idade = DateTime.now().millisecondsSinceEpoch - (j['quando'] as int);
      final ficha = Ficha.tentar(j['eu']);
      final e = Estado.tentar(j['estado']);
      if (j['v'] != 2 || ficha == null || e == null || idade > const Duration(hours: 2).inMilliseconds) {
        return _apagarGuardado();
      }
      final boneco = j['secreto'] as int?;
      if (boneco != null) RangeError.checkValidIndex(boneco, personagens);
      codigo = j['codigo'] as String;
      eu = ficha;
      estado = e;
      secreto = boneco;
      abaixadas = {
        for (final a in (j['abaixadas'] as Map).entries) a.key as String: {for (final i in a.value as List) i as int},
      };
      _aplicadas = {for (final a in j['aplicadas'] as List) a as String};
      _fimVisto = e.fase == Fase.fim;
      _conectar();
    } catch (_) {
      eu = null;
      estado = null;
      await _apagarGuardado();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _limiteEntrada?.cancel();
    _escuta?.cancel();
    _canal?.fechar();
    super.dispose();
  }
}
