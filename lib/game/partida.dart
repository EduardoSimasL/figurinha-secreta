import 'personagens.dart';

const maxJogadores = 5;

enum Fase { sala, escolha, jogo, fim }

enum Tipo { pergunta, chute, pulou, saiu }

int? _personagemValido(int? id) => id == null ? null : RangeError.checkValidIndex(id, personagens);

/// Corta sem partir um emoji ao meio, o que o Flutter não consegue desenhar.
String _cortar(String s, int n) {
  if (s.length <= n) return s;
  final partiria = (s.codeUnitAt(n - 1) & 0xFC00) == 0xD800;
  return s.substring(0, partiria ? n - 1 : n);
}

/// Um acontecimento da rodada, já aceito por quem organiza a partida.
class Lance {
  Lance(
    this.tipo,
    this.de, {
    this.perguntaId,
    this.texto,
    this.alvos = const [],
    Map<String, bool>? respostas,
    this.personagem,
    this.castigo = false,
  }) : respostas = respostas ?? {};

  final Tipo tipo;
  final String de;
  final String? perguntaId;
  final String? texto;

  /// Quem precisa responder. Num chute, só a pessoa chutada.
  final List<String> alvos;

  /// Num chute, a resposta diz se acertou.
  final Map<String, bool> respostas;

  /// Boneco chutado, ou o de quem saiu.
  final int? personagem;

  /// Perdeu a vez por ter errado um chute, e não por tempo.
  final bool castigo;

  /// Só vale para chutes: null se não é chute, se ninguém respondeu ainda ou
  /// se ele foi anulado.
  bool? get acertou => tipo == Tipo.chute ? respostas[alvos.first] : null;

  Map<String, dynamic> toJson() => {
        't': tipo.name,
        'de': de,
        if (perguntaId != null) 'q': perguntaId,
        if (texto != null) 'x': texto,
        if (alvos.isNotEmpty) 'a': [...alvos],
        if (respostas.isNotEmpty) 'r': {...respostas},
        if (personagem != null) 'p': personagem,
        if (castigo) 'c': true,
      };

  static Lance fromJson(Map<String, dynamic> j) => Lance(
        Tipo.values.byName(j['t'] as String),
        j['de'] as String,
        perguntaId: j['q'] as String?,
        texto: j['x'] == null ? null : _cortar(j['x'] as String, Acao.maxTexto * 2),
        alvos: [for (final a in j['a'] as List? ?? const []) a as String],
        respostas: Map<String, bool>.from(j['r'] as Map? ?? const {}),
        personagem: _personagemValido(j['p'] as int?),
        castigo: j['c'] == true,
      );
}

class Jogador {
  Jogador(this.id, this.nome, {this.fora = false, this.saiu = false});

  final String id;
  final String nome;

  /// Sumiu por um tempo, mas ainda pode voltar.
  bool fora;

  /// Saiu de vez.
  bool saiu;

  bool get ativo => !fora && !saiu;

  Map<String, dynamic> toJson() => {'id': id, 'nome': nome, if (fora) 'fora': true, if (saiu) 'saiu': true};

  static Jogador fromJson(Map<String, dynamic> j) => Jogador(
        j['id'] as String,
        _cortar(j['nome'] as String, Ficha.maxNome * 2),
        fora: j['fora'] == true,
        saiu: j['saiu'] == true,
      );
}

/// A partida como todos a veem. Só o [dono] altera; os outros recebem a cópia.
class Estado {
  Estado({
    required this.sala,
    required this.dono,
    this.epoca = 0,
    this.seq = 0,
    this.fase = Fase.sala,
    this.rodada = 0,
    this.duelo = false,
    List<Jogador>? jogadores,
    this.tabuleiro = const [],
    Map<String, List<int>>? opcoes,
    Set<String>? prontos,
    List<Lance>? lances,
    this.pendente,
    this.comeca = 0,
    this.vez = 0,
    this.turno = 0,
    Set<String>? castigo,
    Map<String, int>? descobertos,
    List<String>? ordem,
    Map<String, int>? pontos,
    Map<String, int>? revelados,
    this.vencedor,
  })  : jogadores = jogadores ?? [],
        opcoes = opcoes ?? {},
        prontos = prontos ?? {},
        lances = lances ?? [],
        castigo = castigo ?? {},
        descobertos = descobertos ?? {},
        ordem = ordem ?? [],
        pontos = pontos ?? {},
        revelados = revelados ?? {};

  /// Identifica a sala mesmo que o código se repita.
  final String sala;

  /// Celular que organiza a partida. Se ele sumir, outro assume com [epoca] maior.
  String dono;
  int epoca;
  int seq;

  Fase fase;
  int rodada;

  /// Partida de dois, com a regra clássica: um chute decide.
  bool duelo;
  List<Jogador> jogadores;
  List<int> tabuleiro;

  /// Três bonecos para cada um escolher, sem repetir entre os jogadores.
  Map<String, List<int>> opcoes;
  Set<String> prontos;
  List<Lance> lances;

  /// Posição do lance que ainda espera resposta.
  int? pendente;
  int comeca;
  int vez;
  int turno;
  Set<String> castigo;
  Map<String, int> descobertos;

  /// Ordem em que os bonecos foram descobertos; serve para o desempate.
  List<String> ordem;
  Map<String, int> pontos;

  /// Bonecos mostrados depois que a rodada acaba.
  Map<String, int> revelados;
  String? vencedor;

  /// Só um está com o jogo aberto: a partida espera alguém voltar.
  bool get parado => fase == Fase.jogo && !duelo && jogadores.where((j) => j.ativo).length < 2;

  Jogador? jogador(String id) => jogadores.where((j) => j.id == id).firstOrNull;
  bool ativo(String id) => jogador(id)?.ativo ?? false;
  Jogador get daVez => jogadores[vez];
  Lance? get lancePendente => pendente == null ? null : lances[pendente!];

  /// Tempo a mais logo depois de uma descoberta, enquanto o boneco pula na tela.
  Duration get respiro {
    final n = (pendente ?? lances.length) - 1;
    final festa = n >= 0 && lances[n].acertou == true;
    return festa ? const Duration(seconds: 5) : Duration.zero;
  }

  bool escondido(Jogador j) => j.ativo && !descobertos.containsKey(j.id);

  /// Para quem vai a próxima pergunta de [id]: o seguinte na fila depois do
  /// último a quem ele perguntou. Assim o alvo muda a cada vez.
  Jogador? alvoDe(String id) {
    final ultimo = lances.where((l) => l.tipo == Tipo.pergunta && l.de == id).lastOrNull?.alvos.lastOrNull ?? id;
    final n = jogadores.length, aqui = jogadores.indexWhere((j) => j.id == ultimo);
    final fila = [
      for (var i = 1; i <= n; i++)
        if (jogadores[(aqui + i) % n] case final j when j.id != id && !j.saiu && !descobertos.containsKey(j.id)) j
    ];
    // Quem está fora da tela só é perguntado se não houver outro.
    return fila.where(escondido).firstOrNull ?? fila.firstOrNull;
  }

  int? bonecoDe(String id) => descobertos[id] ?? revelados[id];

  bool maisNovoQue(Estado o) {
    if (epoca != o.epoca) return epoca > o.epoca;
    // Dois assumiram ao mesmo tempo: todos escolhem o mesmo.
    if (dono != o.dono) return dono.compareTo(o.dono) < 0;
    return seq > o.seq;
  }

  Map<String, dynamic> toJson() => {
        'sala': sala,
        'dono': dono,
        'ep': epoca,
        'seq': seq,
        'fase': fase.name,
        'rod': rodada,
        'duelo': duelo,
        'jog': [for (final j in jogadores) j.toJson()],
        'tab': [...tabuleiro],
        'op': {
          for (final o in opcoes.entries) o.key: [...o.value]
        },
        'ok': [...prontos],
        'lan': [for (final l in lances) l.toJson()],
        'pen': pendente,
        'com': comeca,
        'vez': vez,
        'tur': turno,
        'cas': [...castigo],
        'des': {...descobertos},
        'ord': [...ordem],
        'pon': {...pontos},
        'rev': {...revelados},
        'ven': vencedor,
      };

  static Map<String, int> _bonecos(Object? m) =>
      {for (final e in (m! as Map).entries) e.key as String: _personagemValido(e.value as int)!};
  static List<String> _ids(Object? l) => [for (final i in l! as List) i as String];

  /// Devolve null para qualquer coisa que não seja um estado válido.
  static Estado? tentar(Object? bruto) {
    try {
      final j = Map<String, dynamic>.from(bruto! as Map);
      final e = Estado(
        sala: j['sala'] as String,
        dono: j['dono'] as String,
        epoca: j['ep'] as int,
        seq: j['seq'] as int,
        fase: Fase.values.byName(j['fase'] as String),
        rodada: j['rod'] as int,
        duelo: j['duelo'] as bool,
        jogadores: [for (final x in j['jog'] as List) Jogador.fromJson(Map<String, dynamic>.from(x as Map))],
        tabuleiro: [for (final i in j['tab'] as List) _personagemValido(i as int)!],
        opcoes: {
          for (final o in (j['op'] as Map).entries)
            o.key as String: [for (final i in o.value as List) _personagemValido(i as int)!],
        },
        prontos: _ids(j['ok']).toSet(),
        lances: [for (final x in j['lan'] as List) Lance.fromJson(Map<String, dynamic>.from(x as Map))],
        pendente: j['pen'] as int?,
        comeca: j['com'] as int,
        vez: j['vez'] as int,
        turno: j['tur'] as int,
        castigo: _ids(j['cas']).toSet(),
        descobertos: _bonecos(j['des']),
        ordem: _ids(j['ord']),
        pontos: Map<String, int>.from(j['pon'] as Map),
        revelados: _bonecos(j['rev']),
        vencedor: j['ven'] as String?,
      );
      final n = e.jogadores.length;
      if (n > maxJogadores || (e.fase != Fase.sala && (e.vez >= n || e.tabuleiro.length != tamanhoTabuleiro))) {
        return null;
      }
      if (e.pendente != null && e.pendente! >= e.lances.length) return null;
      return e;
    } catch (_) {
      return null;
    }
  }
}

/// O que um jogador quer fazer na própria vez.
class Acao {
  const Acao(this.turno, this.tipo, {this.perguntaId, this.texto, this.alvo, this.personagem});

  final int turno;
  final Tipo tipo;
  final String? perguntaId;
  final String? texto;
  final String? alvo;
  final int? personagem;

  static const maxTexto = 80;

  Map<String, dynamic> toJson() => {
        'n': turno,
        't': tipo.name,
        if (perguntaId != null) 'q': perguntaId,
        if (texto != null) 'x': texto,
        if (alvo != null) 'a': alvo,
        if (personagem != null) 'p': personagem,
      };

  static Acao fromJson(Map<String, dynamic> j) => Acao(
        j['n'] as int,
        Tipo.values.byName(j['t'] as String),
        perguntaId: j['q'] as String?,
        texto: j['x'] == null ? null : _cortar(j['x'] as String, maxTexto * 2),
        alvo: j['a'] as String?,
        personagem: _personagemValido(j['p'] as int?),
      );
}

/// Os pedidos de um jogador. Cada celular só escreve a própria ficha e a
/// reenvia inteira, então perder mensagens não estraga a partida.
class Ficha {
  Ficha({
    required this.id,
    required this.nome,
    this.seq = 0,
    this.rodada = 0,
    this.pronto = false,
    this.acao,
    Map<String, bool>? respostas,
    this.revela,
    this.quer = 0,
    this.saiu = false,
  }) : respostas = respostas ?? {};

  final String id;
  final String nome;
  int seq;

  /// Rodada a que os pedidos se referem.
  int rodada;
  bool pronto;
  Acao? acao;

  /// Respostas pela posição do lance.
  Map<String, bool> respostas;

  /// Meu boneco secreto. Só vai preenchido no fim da rodada ou ao sair.
  int? revela;

  /// Rodada que o jogador quer jogar; maior que [rodada] é pedido de revanche.
  int quer;
  bool saiu;

  /// Em letras, como a pessoa conta. Um emoji ocupa mais, daí a folga ao cortar.
  static const maxNome = 14;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'seq': seq,
        'rod': rodada,
        'ok': pronto,
        'acao': acao?.toJson(),
        'resp': {...respostas},
        'rev': revela,
        'quer': quer,
        'saiu': saiu,
      };

  static Ficha? tentar(Object? bruto) {
    try {
      final j = Map<String, dynamic>.from(bruto! as Map);
      return Ficha(
        id: j['id'] as String,
        nome: _cortar(j['nome'] as String, maxNome * 2),
        seq: j['seq'] as int,
        rodada: j['rod'] as int,
        pronto: j['ok'] as bool,
        acao: j['acao'] == null ? null : Acao.fromJson(Map<String, dynamic>.from(j['acao'] as Map)),
        respostas: Map<String, bool>.from(j['resp'] as Map),
        revela: _personagemValido(j['rev'] as int?),
        quer: j['quer'] as int,
        saiu: j['saiu'] as bool,
      );
    } catch (_) {
      return null;
    }
  }
}
