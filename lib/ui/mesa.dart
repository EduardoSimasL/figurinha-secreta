import 'dart:async';

import 'package:flutter/material.dart';

import '../game/jogo.dart';
import '../game/partida.dart';
import '../game/perguntas.dart';
import '../game/personagens.dart';
import 'figurinha.dart';
import 'salto.dart';
import 'tema.dart';

String textoDa(Lance l) => perguntaPorId[l.perguntaId]?.texto ?? l.texto ?? '';
String _simNao(bool sim) => sim ? 'Sim' : 'Não';
TextSpan _resposta(bool sim) =>
    TextSpan(text: _simNao(sim), style: TextStyle(fontWeight: FontWeight.w700, color: sim ? verde : vermelho));

/// Conta um lance em uma frase, com as respostas coloridas.
List<InlineSpan> contarLance(Jogo jogo, Lance l) {
  final quem = jogo.nomeDe(l.de);
  switch (l.tipo) {
    case Tipo.pergunta:
      if (!jogo.duelo && l.alvos.length == 1) {
        final a = l.alvos.first;
        return [
          TextSpan(text: '$quem para ${a == jogo.eu!.id ? 'você' : jogo.nomeDe(a)}: ${textoDa(l)} '),
          l.respostas[a] == null ? const TextSpan(text: 'Sem resposta') : _resposta(l.respostas[a]!),
        ];
      }
      return [
        TextSpan(text: '$quem: ${textoDa(l)}'),
        for (final a in l.alvos) ...[
          TextSpan(text: a == l.alvos.first ? ' ' : ', '),
          TextSpan(text: '${jogo.nomeDe(a)} '),
          l.respostas[a] == null ? const TextSpan(text: 'sem resposta') : _resposta(l.respostas[a]!),
        ],
      ];
    case Tipo.chute:
      final alvo = l.alvos.first;
      final nome = personagens[l.personagem!].nome;
      final de = alvo == jogo.eu!.id ? 'você' : jogo.nomeDe(alvo);
      return [
        TextSpan(text: '$quem chutou $nome para $de: '),
        TextSpan(
          text: switch (l.acertou) { true => 'acertou', false => 'errou', null => 'não valeu' },
          style: TextStyle(
              fontWeight: FontWeight.w700, color: l.acertou == null ? tinta : (l.acertou! ? verde : vermelho)),
        ),
      ];
    case Tipo.pulou:
      return [TextSpan(text: l.castigo ? '$quem perdeu a vez pelo chute errado' : '$quem demorou e perdeu a vez')];
    case Tipo.saiu:
      return [
        TextSpan(text: '$quem saiu${l.personagem == null ? '' : '. O boneco era ${personagens[l.personagem!].nome}'}')
      ];
  }
}

class TelaMesa extends StatefulWidget {
  const TelaMesa(this.jogo, {super.key});
  final Jogo jogo;

  @override
  State<TelaMesa> createState() => _TelaMesaState();
}

class _TelaMesaState extends State<TelaMesa> {
  bool _chutando = false;

  /// Pergunta que o jogador tentou responder errado.
  int? _corrigir;

  /// Adversário cujo tabuleiro está aberto.
  String? _aberto;

  /// Lances já vistos, para festejar só as descobertas novas.
  late int _vistos = jogo.estado!.lances.length;
  Lance? _festa;
  Timer? _fimDaFesta;

  Jogo get jogo => widget.jogo;

  @override
  void dispose() {
    _fimDaFesta?.cancel();
    super.dispose();
  }

  Jogador get _adversario {
    final outros = jogo.outros;
    return outros.where((j) => j.id == _aberto).firstOrNull ?? outros.first;
  }

  void _procurarDescoberta() {
    if (jogo.duelo) return;
    final lances = jogo.estado!.lances;
    // Um chute só interessa depois de respondido.
    final prontos = jogo.estado!.pendente ?? lances.length;
    if (_vistos > lances.length) _vistos = 0;
    for (; _vistos < prontos; _vistos++) {
      final l = lances[_vistos];
      if (l.acertou != true) continue;
      _festa = l;
      _fimDaFesta?.cancel();
      _fimDaFesta = Timer(jogo.tempoFesta, _fecharFesta);
    }
  }

  void _fecharFesta() {
    _fimDaFesta?.cancel();
    if (mounted) setState(() => _festa = null);
    jogo.fecharFesta();
  }

  Future<void> _chutar(String alvo, int id) async {
    final p = personagens[id];
    final nome = jogo.nomeDe(alvo);
    final sim = await mostrarGrande(
      context,
      p,
      titulo: 'O boneco de $nome é ${p.nome}?',
      texto: jogo.duelo
          ? 'Se acertar, você vence. Se errar, quem vence é $nome.'
          : 'Se acertar, você ganha 1 ponto. Se errar, perde a próxima vez.',
      confirmar: 'Chutar ${p.nome}',
      corConfirmar: vermelho,
    );
    if (!(sim ?? false) || !mounted) return;
    setState(() => _chutando = false);
    jogo.chutar(alvo, id);
  }

  void _responder(bool sim) {
    final certa = jogo.respostaCerta;
    if (certa != null && certa != sim) {
      // Resposta errada por distração estragaria a partida.
      setState(() => _corrigir = jogo.estado!.pendente);
      return;
    }
    jogo.responder(sim);
  }

  Future<void> _perguntar() async {
    final alvo = jogo.alvoDaPergunta;
    if (alvo == null) return;
    // Mostra o tabuleiro de quem vai responder.
    setState(() => _aberto = alvo.id);
    final r = await showModalBottomSheet<(String?, String?)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => ConstrainedBox(
        // Deixa parte do tabuleiro à vista na hora de escolher a pergunta.
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6 + MediaQuery.viewInsetsOf(context).bottom),
        child: _FolhaPerguntas(jogo, alvo),
      ),
    );
    if (r != null) jogo.perguntar(id: r.$1, texto: r.$2, alvo: alvo.id);
  }

  Future<void> _sair() async {
    final sim = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da partida?'),
        content: Text(jogo.duelo
            ? 'A sala fecha para você e para ${jogo.outros.first.nome}.'
            : 'Seu boneco é revelado e os outros continuam jogando.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Continuar jogando')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sair')),
        ],
      ),
    );
    if (sim ?? false) jogo.sair();
  }

  String get _titulo {
    if (!jogo.conectado) return 'Reconectando…';
    if (jogo.estado!.parado) return 'Esperando voltarem…';
    if (jogo.duelo) {
      final o = jogo.outros.first;
      return jogo.presente(o.id) ? 'Contra ${o.nome}' : '${o.nome} saiu da tela. Esperando voltar…';
    }
    final p = jogo.pontosDe(jogo.eu!.id);
    return p == 1 ? 'Você tem 1 ponto' : 'Você tem $p pontos';
  }

  @override
  Widget build(BuildContext context) {
    _procurarDescoberta();
    final t = Theme.of(context).textTheme;
    final chutando = _chutando && jogo.possoJogar;
    final alvo = _adversario;
    final podeChutar = chutando && (jogo.duelo || jogo.estado!.ativo(alvo.id));
    final baixas = jogo.abaixadasDe(alvo.id);
    final restam = jogo.restamDe(alvo.id);
    final segundos = jogo.segundos;
    final descoberto = jogo.estado!.descobertos[alvo.id];

    return Stack(children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
          child: Row(children: [
            IconButton(onPressed: _sair, tooltip: 'Sair da partida', icon: const Icon(Icons.close, color: tinta)),
            Expanded(child: Text(_titulo, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (jogo.duelo)
              Text(restam == 1 ? 'Resta 1' : 'Restam $restam', style: t.titleMedium)
            else if (segundos != null)
              Semantics(
                label: 'Faltam $segundos segundos',
                excludeSemantics: true,
                child: Row(children: [
                  Icon(Icons.timer_outlined, size: 20, color: segundos <= 10 ? vermelho : tinta),
                  const SizedBox(width: 4),
                  Text('$segundos s', style: t.titleMedium?.copyWith(color: segundos <= 10 ? vermelho : tinta)),
                ]),
              ),
          ]),
        ),
        if (!jogo.duelo) ...[
          _Abas(jogo: jogo, aberto: alvo.id, aoAbrir: (id) => setState(() => _aberto = id)),
          const SizedBox(height: 6),
        ],
        _Ultimo(jogo),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: descoberto != null || alvo.saiu
                ? _Descoberto(jogo: jogo, alvo: alvo)
                : Tabuleiro(
                    ids: jogo.tabuleiro,
                    casa: (id, n) {
                      final abaixada = baixas.contains(id);
                      return Casa(
                        key: ValueKey('${alvo.id}-$id'),
                        p: personagens[id],
                        numero: n,
                        abaixada: abaixada,
                        destaque: podeChutar && !abaixada,
                        dica: podeChutar ? 'Chutar' : (abaixada ? 'Levantar' : 'Abaixar'),
                        aoTocar: () =>
                            podeChutar && !abaixada ? _chutar(alvo.id, id) : jogo.virarFigurinha(alvo.id, id),
                        aoSegurar: () => mostrarGrande(context, personagens[id]),
                      );
                    },
                  ),
          ),
        ),
        const SizedBox(height: 8),
        _Painel(
          jogo: jogo,
          alvo: alvo,
          chutando: chutando,
          corrigir: _corrigir != null && _corrigir == jogo.estado!.pendente,
          aoResponder: _responder,
          aoPerguntar: _perguntar,
          aoChutar: () => setState(() {
            _chutando = true;
            // Abre o tabuleiro de alguém que ainda dá para chutar.
            if (!jogo.estado!.escondido(alvo)) _aberto = jogo.outros.where(jogo.estado!.escondido).firstOrNull?.id;
          }),
          aoDesistir: () => setState(() => _chutando = false),
        ),
      ]),
      if (_festa case final l?) Positioned.fill(child: _Festa(jogo: jogo, lance: l, aoFechar: _fecharFesta)),
    ]);
  }
}

/// Uma aba por adversário, com quantos bonecos ainda restam para ele.
class _Abas extends StatelessWidget {
  const _Abas({required this.jogo, required this.aberto, required this.aoAbrir});
  final Jogo jogo;
  final String aberto;
  final void Function(String id) aoAbrir;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = jogo.estado!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(children: [
        for (final (i, j) in jogo.outros.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Builder(builder: (context) {
              final boneco = e.descobertos[j.id];
              final pontos = jogo.pontosDe(j.id);
              final situacao = j.saiu
                  ? 'Saiu'
                  : boneco != null
                      ? personagens[boneco].nome
                      : j.fora
                          ? 'Ausente'
                          : jogo.restamDe(j.id) == 1
                              ? 'Resta 1'
                              : 'Restam ${jogo.restamDe(j.id)}';
              final sel = j.id == aberto;
              return Semantics(
                button: true,
                selected: sel,
                label: '${j.nome}, $situacao, $pontos pontos',
                excludeSemantics: true,
                onTap: () => aoAbrir(j.id),
                child: Material(
                  color: sel ? Colors.white : amareloFundo,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: sel ? tinta : const Color(0xFFB98300), width: sel ? 2.5 : 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => aoAbrir(j.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                      child: Column(children: [
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Flexible(
                              child: Text(j.nome,
                                  style: t.titleMedium?.copyWith(fontSize: 16),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis)),
                          if (pontos > 0) ...[
                            const SizedBox(width: 3),
                            const Icon(Icons.star, size: 15, color: vermelho),
                            Text('$pontos', style: t.titleMedium?.copyWith(fontSize: 15)),
                          ],
                        ]),
                        Text(situacao,
                            style: t.bodyMedium?.copyWith(fontSize: 14, height: 1.15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ]),
    );
  }
}

/// No lugar do tabuleiro de quem já foi descoberto ou saiu.
class _Descoberto extends StatelessWidget {
  const _Descoberto({required this.jogo, required this.alvo});
  final Jogo jogo;
  final Jogador alvo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final boneco = jogo.estado!.descobertos[alvo.id];
    final chute = jogo.estado!.lances.where((l) => l.acertou == true && l.alvos.first == alvo.id).firstOrNull;
    return Center(
      child: SingleChildScrollView(
        child: Column(children: [
          if (boneco != null) ...[
            Text('O boneco de ${alvo.nome}', style: t.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            SizedBox(width: 150, height: 200, child: Figurinha(personagens[boneco])),
            const SizedBox(height: 12),
          ],
          Text(
            chute != null
                ? (chute.de == jogo.eu!.id ? 'Você descobriu.' : '${jogo.nomeDe(chute.de)} descobriu.')
                : '${alvo.nome} saiu da partida.',
            style: t.bodyLarge,
          ),
        ]),
      ),
    );
  }
}

/// O boneco descoberto pula na tela de todo mundo.
class _Festa extends StatelessWidget {
  const _Festa({required this.jogo, required this.lance, required this.aoFechar});
  final Jogo jogo;
  final Lance lance;
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final alvo = lance.alvos.first;
    final titulo = alvo == jogo.eu!.id
        ? '${jogo.nomeDe(lance.de)} descobriu você!'
        : '${jogo.nomeDe(lance.de)} descobriu ${jogo.nomeDe(alvo)}!';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: aoFechar,
      child: ColoredBox(
        color: amarelo,
        child: Column(children: [
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Semantics(
                liveRegion: true,
                child: Text(titulo, style: t.displaySmall?.copyWith(fontSize: 38), textAlign: TextAlign.center)),
          ),
          Expanded(child: Salto(personagens[lance.personagem!], key: ObjectKey(lance))),
          Padding(
            padding: EdgeInsets.only(bottom: 14 + MediaQuery.paddingOf(context).bottom),
            child: TextButton(onPressed: aoFechar, child: const Text('Continuar')),
          ),
        ]),
      ),
    );
  }
}

/// Faixa de baixo: meu boneco e o que fazer agora.
class _Painel extends StatelessWidget {
  const _Painel({
    required this.jogo,
    required this.alvo,
    required this.chutando,
    required this.corrigir,
    required this.aoResponder,
    required this.aoPerguntar,
    required this.aoChutar,
    required this.aoDesistir,
  });

  final Jogo jogo;
  final Jogador alvo;
  final bool chutando;

  /// A última resposta tentada não bate com o boneco.
  final bool corrigir;
  final void Function(bool sim) aoResponder;
  final VoidCallback aoPerguntar;
  final VoidCallback aoChutar;
  final VoidCallback aoDesistir;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = jogo.estado!;
    final responder = jogo.paraResponder;
    final pendente = e.lancePendente;
    final vez = jogo.nomeDe(e.daVez.id);
    final descoberto = e.descobertos.containsKey(jogo.eu!.id);

    final String titulo;
    String? detalhe;
    List<Widget> botoes = const [];
    if (responder != null) {
      titulo = textoDa(responder);
      detalhe = corrigir
          ? 'Olhe de novo: para ${personagens[jogo.secreto!].nome}, a resposta é ${_simNao(jogo.respostaCerta!).toLowerCase()}.'
          : '${jogo.nomeDe(responder.de)} perguntou sobre o seu boneco';
      botoes = [
        Expanded(
            child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: verde),
                onPressed: () => aoResponder(true),
                child: const Text('Sim'))),
        const SizedBox(width: 8),
        Expanded(
            child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: vermelho),
                onPressed: () => aoResponder(false),
                child: const Text('Não'))),
      ];
    } else if (e.parado) {
      titulo = 'Os outros saíram da tela';
      detalhe = 'A partida continua quando alguém voltar para o jogo.';
    } else if (chutando) {
      titulo = e.escondido(alvo) || jogo.duelo ? 'Quem é o boneco de ${alvo.nome}?' : 'Escolha outra pessoa';
      detalhe = alvo.fora
          ? '${alvo.nome} está fora da tela agora.'
          : jogo.duelo
              ? 'Toque na figurinha do seu chute.'
              : 'Toque na figurinha, ou troque de pessoa nas abas.';
      botoes = [Expanded(child: OutlinedButton(onPressed: aoDesistir, child: const Text('Voltar')))];
    } else if (jogo.possoJogar) {
      final para = jogo.alvoDaPergunta;
      titulo = 'Sua vez';
      detalhe = jogo.duelo || para == null
          ? null
          : 'Sua pergunta vai para ${para.nome}${para.fora ? ', que responde quando voltar' : ''}.';
      botoes = [
        Expanded(flex: 3, child: FilledButton(onPressed: aoPerguntar, child: const Text('Perguntar'))),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: OutlinedButton(onPressed: aoChutar, child: const Text('Chutar'))),
      ];
    } else if (pendente != null) {
      final faltam = [
        for (final a in pendente.alvos)
          if (!pendente.respostas.containsKey(a) && (jogo.duelo || e.ativo(a)) && a != jogo.eu!.id) jogo.nomeDe(a)
      ];
      titulo = pendente.tipo == Tipo.chute ? 'Conferindo o chute…' : textoDa(pendente);
      detalhe = pendente.tipo == Tipo.chute || faltam.isEmpty
          ? null
          : pendente.de == jogo.eu!.id
              ? 'Esperando ${faltam.join(', ')} responder…'
              : '${jogo.nomeDe(pendente.de)} perguntou para ${faltam.join(', ')}';
    } else if (jogo.minhaVez) {
      titulo = 'Enviando…';
    } else {
      titulo = 'Vez de $vez';
      detalhe = jogo.duelo
          ? 'Toque nas figurinhas que já dá para abaixar.'
          : descoberto
              ? 'Já descobriram você, mas ainda dá para pontuar.'
              : null;
    }

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(top: BorderSide(color: tinta, width: 3)),
      ),
      padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.paddingOf(context).bottom),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          button: true,
          label: 'Seu boneco secreto: ${personagens[jogo.secreto!].nome}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => mostrarGrande(context, personagens[jogo.secreto!], titulo: 'Seu boneco secreto'),
            child: SizedBox(width: 78, height: 106, child: Figurinha(personagens[jogo.secreto!])),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 112),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Semantics(
                        liveRegion: true,
                        child: Text(titulo, style: t.titleMedium, maxLines: 3, overflow: TextOverflow.ellipsis)),
                    if (detalhe != null)
                      Semantics(
                        liveRegion: corrigir,
                        child: Text(
                          detalhe,
                          style: corrigir
                              ? t.bodyMedium?.copyWith(color: vermelho, fontWeight: FontWeight.w700)
                              : t.bodyMedium,
                        ),
                      ),
                  ]),
                  if (botoes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: botoes)),
                ]),
          ),
        ),
      ]),
    );
  }
}

/// O último resultado, sempre à vista porque a próxima pergunta pode chegar
/// logo em seguida. Tocar abre o histórico da rodada.
class _Ultimo extends StatelessWidget {
  const _Ultimo(this.jogo);
  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final e = jogo.estado!;
    // De dois, o que interessa lembrar é a resposta que eu recebi.
    final lance = [
      for (final (n, l) in e.lances.indexed)
        if (n != e.pendente && (!jogo.duelo || l.de == jogo.eu!.id)) l,
    ].lastOrNull;
    if (lance == null) return const SizedBox();
    final cor = lance.acertou == null ? null : (lance.acertou! ? verde : vermelho);
    final estilo =
        Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.2, color: cor == null ? tinta : Colors.white);
    final meuErro = lance.de == jogo.eu!.id && lance.acertou == false && !jogo.duelo;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Material(
        color: cor ?? const Color(0xFFFFF3CF),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => _FolhaHistorico(jogo),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text.rich(
                    TextSpan(children: [
                      // Sobre fundo colorido, tudo em branco para dar leitura.
                      for (final t in contarLance(jogo, lance))
                        if (cor == null)
                          t
                        else
                          TextSpan(text: (t as TextSpan).text, style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (meuErro) const TextSpan(text: '. Você perde a próxima vez.'),
                    ]),
                    style: estilo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.history,
                  size: 20, color: cor == null ? tinta : Colors.white, semanticLabel: 'Ver o que já aconteceu'),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FolhaHistorico extends StatelessWidget {
  const _FolhaHistorico(this.jogo);
  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lances = [...?jogo.estado?.lances];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('O que já aconteceu', style: t.titleMedium),
        const SizedBox(height: 6),
        for (final l in lances.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text.rich(TextSpan(children: contarLance(jogo, l)), style: t.bodyMedium),
          ),
      ]),
    );
  }
}

class _FolhaPerguntas extends StatefulWidget {
  const _FolhaPerguntas(this.jogo, this.alvo);
  final Jogo jogo;

  /// Quem vai responder.
  final Jogador alvo;

  @override
  State<_FolhaPerguntas> createState() => _FolhaPerguntasState();
}

class _FolhaPerguntasState extends State<_FolhaPerguntas> {
  final _livre = TextEditingController();

  @override
  void dispose() {
    _livre.dispose();
    super.dispose();
  }

  void _enviarLivre() {
    var texto = _livre.text.trim();
    if (texto.isEmpty) return;
    if (!texto.endsWith('?') && texto.length < Acao.maxTexto) texto += '?';
    Navigator.pop(context, (null, texto));
  }

  /// O que quem vai responder já respondeu, a mim ou a outros, por pergunta pronta.
  Map<String, bool> get _sabidas => {
        for (final l in widget.jogo.estado?.lances ?? const <Lance>[])
          if (l.tipo == Tipo.pergunta && l.perguntaId != null && l.respostas[widget.alvo.id] != null)
            l.perguntaId!: l.respostas[widget.alvo.id]!
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final jogo = widget.jogo;
    final sabidas = _sabidas;
    final naMesa = [for (final id in jogo.tabuleiro) personagens[id]];
    // Pergunta que vale para todos os bonecos ou para nenhum não ajuda.
    final uteis = [
      for (final q in perguntas)
        if (naMesa.any(q.teste) && !naMesa.every(q.teste)) q
    ];
    final grupos = {for (final q in uteis) q.grupo};

    Widget botao(Pergunta q) {
      final resposta = sabidas[q.id];
      final feita = resposta != null;
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          side: BorderSide(color: feita ? const Color(0xFFBDB6A6) : tinta, width: 2),
          textStyle: t.bodyMedium?.copyWith(fontFamily: 'Condensada'),
        ),
        onPressed: feita ? null : () => Navigator.pop(context, (q.id, null)),
        child: Text(feita ? '${q.texto} ${_simNao(resposta)}' : q.texto),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!jogo.duelo) ...[
            Text('Pergunta para ${widget.alvo.nome}', style: t.titleLarge),
            const SizedBox(height: 12),
          ],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _livre,
                maxLength: Acao.maxTexto,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Escreva sua pergunta', counterText: ''),
                onSubmitted: (_) => _enviarLivre(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _enviarLivre, child: const Text('Enviar')),
          ]),
          if (!jogo.duelo)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Na pergunta escrita por você, cada um abaixa as próprias figurinhas.', style: t.bodyMedium),
            ),
          for (final g in grupos) ...[
            const SizedBox(height: 16),
            Text(g, style: t.titleMedium),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final q in uteis)
                if (q.grupo == g) botao(q)
            ]),
          ],
        ]),
      ),
    );
  }
}

class TelaFim extends StatelessWidget {
  const TelaFim(this.jogo, {super.key});
  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = jogo.estado!;
    final vencedor = e.vencedor;
    final boneco = vencedor == null ? null : jogo.bonecoDe(vencedor);
    final querem = jogo.outrosQueQuerem;
    final ativos = jogo.outros.where((j) => jogo.duelo || j.ativo).length;

    final String motivo;
    if (jogo.duelo) {
      final certo = e.lances.lastOrNull?.acertou ?? false;
      final outro = jogo.outros.first.nome;
      motivo = jogo.venci
          ? (certo ? 'Seu chute foi certeiro.' : '$outro errou o chute.')
          : (certo ? '$outro descobriu seu boneco.' : 'Seu chute estava errado.');
    } else {
      final p = vencedor == null ? 0 : jogo.pontosDe(vencedor);
      motivo = p == 1 ? 'Com 1 ponto' : 'Com $p pontos';
    }

    final String revanche;
    if (jogo.pediRevanche) {
      revanche =
          jogo.duelo ? 'Esperando ${jogo.outros.first.nome}…' : 'Esperando os outros (${querem + 1} de ${ativos + 1})';
    } else {
      revanche = querem > 0 ? 'Aceitar revanche' : 'Jogar de novo';
    }

    return Column(children: [
      const SizedBox(height: 14),
      Semantics(
        liveRegion: true,
        child: Text(jogo.venci ? 'Você venceu!' : '${vencedor == null ? 'Ninguém' : jogo.nomeDe(vencedor)} venceu!',
            style: t.displaySmall, textAlign: TextAlign.center),
      ),
      const SizedBox(height: 4),
      Text(motivo, style: t.bodyLarge),
      Expanded(
        child: boneco == null ? const SizedBox() : Salto(personagens[boneco], key: ValueKey('${e.rodada}-$boneco')),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 14 + MediaQuery.paddingOf(context).bottom),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!jogo.duelo)
              _Placar(jogo)
            else if (jogo.bonecoDe(jogo.outros.first.id) case final o?)
              Text('O boneco de ${jogo.outros.first.nome} era ${personagens[o].nome}.',
                  style: t.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            FilledButton(onPressed: jogo.pediRevanche ? null : jogo.pedirRevanche, child: Text(revanche)),
            const SizedBox(height: 4),
            TextButton(onPressed: jogo.sair, child: const Text('Sair da sala')),
          ]),
        ),
      ),
    ]);
  }
}

/// Todos os bonecos da rodada, do primeiro ao último lugar.
class _Placar extends StatelessWidget {
  const _Placar(this.jogo);
  final Jogo jogo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = jogo.estado!;
    final ordem = [...e.jogadores]..sort((a, b) {
        if (a.id == e.vencedor) return -1;
        if (b.id == e.vencedor) return 1;
        return jogo.pontosDe(b.id).compareTo(jogo.pontosDe(a.id));
      });
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final j in ordem)
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 66),
                child: AspectRatio(
                  aspectRatio: 0.74,
                  child: jogo.bonecoDe(j.id) == null
                      ? DecoratedBox(
                          decoration: BoxDecoration(color: amareloFundo, borderRadius: BorderRadius.circular(6)),
                          child: Center(child: Text('?', style: t.headlineSmall)),
                        )
                      : Figurinha(personagens[jogo.bonecoDe(j.id)!]),
                ),
              ),
              const SizedBox(height: 4),
              Text(jogo.nomeDe(j.id),
                  style: t.bodyMedium?.copyWith(height: 1.1), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(jogo.pontosDe(j.id) == 1 ? '1 ponto' : '${jogo.pontosDe(j.id)} pontos',
                  style: t.titleMedium?.copyWith(fontSize: 15), maxLines: 1),
            ]),
          ),
        ),
    ]);
  }
}
