import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/jogo.dart';
import '../game/partida.dart';
import '../game/personagens.dart';
import 'figurinha.dart';
import 'tema.dart';

/// Letras maiúsculas do código da sala.
class _Maiusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue antes, TextEditingValue v) => v.copyWith(text: v.text.toUpperCase());
}

class TelaInicio extends StatefulWidget {
  const TelaInicio(this.jogo, {super.key, this.convite});
  final Jogo jogo;

  /// Código que veio no link de convite.
  final String? convite;

  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> {
  final _nome = TextEditingController();
  late final _codigo = TextEditingController(text: widget.convite);
  String? _erroNome;
  String? _erroCodigo;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted && _nome.text.isEmpty) _nome.text = p.getString('nome') ?? '';
    });
  }

  @override
  void dispose() {
    _nome.dispose();
    _codigo.dispose();
    super.dispose();
  }

  bool _nomeOk() {
    final nome = _nome.text.trim();
    setState(() => _erroNome = nome.isEmpty ? 'Escreva seu nome para os outros verem' : null);
    if (nome.isEmpty) return false;
    SharedPreferences.getInstance().then((p) => p.setString('nome', nome));
    FocusScope.of(context).unfocus();
    return true;
  }

  void _entrar() {
    final ok = _nomeOk();
    final cod = _codigo.text.trim();
    setState(() => _erroCodigo = cod.length == Jogo.tamanhoCodigo ? null : 'O código tem ${Jogo.tamanhoCodigo} letras');
    if (ok && _erroCodigo == null) widget.jogo.entrar(_nome.text.trim(), cod);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final criar = FilledButton(
      onPressed: () {
        if (_nomeOk()) widget.jogo.criarSala(_nome.text.trim());
      },
      child: const Text('Criar sala'),
    );
    final entrar = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _codigo,
        maxLength: Jogo.tamanhoCodigo,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')), _Maiusculas()],
        style: t.headlineSmall?.copyWith(letterSpacing: 6),
        decoration: InputDecoration(labelText: 'Código da sala', counterText: '', errorText: _erroCodigo),
        onSubmitted: (_) => _entrar(),
      ),
      const SizedBox(height: 10),
      widget.convite == null
          ? OutlinedButton(onPressed: _entrar, child: const Text('Entrar na sala'))
          : FilledButton(onPressed: _entrar, child: const Text('Entrar na sala')),
    ]);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const _Leque(),
            const SizedBox(height: 18),
            Text('Figurinha Secreta', style: t.displaySmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('Descubra o boneco dos outros antes que descubram o seu. De 2 a 5 celulares.', style: t.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 22),
            if (widget.jogo.aviso != null) ...[_Aviso(widget.jogo.aviso!), const SizedBox(height: 14)],
            TextField(
              controller: _nome,
              maxLength: Ficha.maxNome,
              textCapitalization: TextCapitalization.words,
              style: t.titleMedium,
              decoration: InputDecoration(labelText: 'Seu nome', counterText: '', errorText: _erroNome),
            ),
            const SizedBox(height: 14),
            if (widget.convite == null) ...[criar, const SizedBox(height: 26), entrar] else ...[
              entrar,
              const SizedBox(height: 26),
              OutlinedButton(
                onPressed: () {
                  if (_nomeOk()) widget.jogo.criarSala(_nome.text.trim());
                },
                child: const Text('Criar outra sala'),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Três figurinhas abertas em leque.
class _Leque extends StatelessWidget {
  const _Leque();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: 160,
          child: Stack(alignment: Alignment.bottomCenter, children: [
            for (final (id, x, ang) in [(35, -84.0, -0.17), (30, 84.0, 0.17), (0, 0.0, 0.0)])
              Transform.translate(
                offset: Offset(x, x == 0 ? 0 : 6),
                child: Transform.rotate(
                  angle: ang,
                  child: SizedBox(width: x == 0 ? 114 : 98, height: x == 0 ? 155 : 133, child: Figurinha(personagens[id])),
                ),
              ),
          ]),
        ),
      );
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: vermelho, width: 2.5),
          ),
          child: Padding(padding: const EdgeInsets.all(12), child: Text(texto, style: Theme.of(context).textTheme.bodyMedium)),
        ),
      );
}

class TelaEntrando extends StatelessWidget {
  const TelaEntrando(this.jogo, {super.key});
  final Jogo jogo;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: tinta),
          const SizedBox(height: 18),
          Text('Procurando a sala ${jogo.codigo}…', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 14),
          TextButton(onPressed: jogo.sair, child: const Text('Cancelar')),
        ]),
      );
}

/// Regras em poucas linhas, abertas da sala.
void mostrarRegras(BuildContext context) {
  final t = Theme.of(context).textTheme;
  Widget parte(String titulo, List<String> linhas) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: t.titleMedium),
          for (final l in linhas) Padding(padding: const EdgeInsets.only(top: 6), child: Text(l, style: t.bodyMedium)),
        ]),
      );
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        parte('Com 2 jogadores', [
          'Na sua vez, faça uma pergunta de sim ou não e abaixe as figurinhas que não servem.',
          'Quando souber quem é, chute. Se acertar, você vence. Se errar, o outro vence.',
        ]),
        parte('Com 3 a 5 jogadores', [
          'Na sua vez, faça uma pergunta ou chute o boneco de quem quiser.',
          'A pergunta vai para uma pessoa só, e a cada vez sua muda para a próxima da fila. Todos veem a resposta.',
          'Acertar um chute vale 1 ponto. Errar faz você perder a próxima vez.',
          'Quem foi descoberto continua jogando. O último boneco escondido ganha 2 pontos.',
          'Vence quem tiver mais pontos. No empate, quem ficou escondido por mais tempo.',
        ]),
      ]),
    ),
  );
}

class TelaSala extends StatelessWidget {
  const TelaSala(this.jogo, {super.key});
  final Jogo jogo;

  /// No navegador o convite é o próprio endereço do jogo com o código.
  String get _convite {
    final base = 'Vem jogar Figurinha Secreta comigo! Código da sala: ${jogo.codigo}';
    if (!kIsWeb) return base;
    final link = Uri.base.replace(queryParameters: {'sala': jogo.codigo}).removeFragment();
    return '$base\n$link';
  }

  Future<void> _convidar(BuildContext context) async {
    try {
      final r = await SharePlus.instance.share(ShareParams(text: _convite));
      if (r.status != ShareResultStatus.unavailable) return;
    } catch (_) {
      // Navegador sem o menu de compartilhar: cai para copiar.
    }
    await Clipboard.setData(ClipboardData(text: _convite));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Convite copiado. Cole na conversa com quem vai jogar.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = jogo.estado!;
    final n = e.jogadores.length;
    final dono = e.jogador(e.dono)?.nome ?? '';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(jogo.souDono ? 'Sala criada' : 'Sala de $dono', style: t.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text('Nos outros celulares, entre com este código:', style: t.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Semantics(
              label: 'Código ${jogo.codigo.split('').join(' ')}',
              excludeSemantics: true,
              child: FittedBox(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final l in jogo.codigo.split(''))
                    Container(
                      width: 54,
                      height: 68,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tinta, width: 2.5),
                      ),
                      child: Text(l, style: t.displaySmall?.copyWith(height: 1)),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () => _convidar(context), child: const Text('Enviar convite')),
            const SizedBox(height: 22),
            Text('$n de $maxJogadores jogadores', style: t.titleMedium),
            const SizedBox(height: 8),
            for (final j in e.jogadores)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  const Icon(Icons.person, size: 22, color: tinta),
                  const SizedBox(width: 8),
                  Expanded(child: Text(j.id == jogo.eu!.id ? '${j.nome} (você)' : j.nome, style: t.bodyLarge)),
                  if (!jogo.presente(j.id)) Text('fora da tela', style: t.bodyMedium),
                ]),
              ),
            const SizedBox(height: 16),
            if (!jogo.conectado)
              Text('Conectando ao servidor…', style: t.bodyLarge, textAlign: TextAlign.center)
            else if (jogo.souDono)
              FilledButton(
                onPressed: jogo.podeComecar ? jogo.comecar : null,
                child: Text(n < 2 ? 'Esperando alguém entrar…' : 'Começar com $n jogadores'),
              )
            else
              Text('Esperando $dono começar…', style: t.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(onPressed: jogo.sair, child: Text(jogo.souDono ? 'Fechar sala' : 'Sair da sala')),
              TextButton(onPressed: () => mostrarRegras(context), child: const Text('Como se joga')),
            ]),
          ]),
        ),
      ),
    );
  }
}

class TelaEscolha extends StatelessWidget {
  const TelaEscolha(this.jogo, {super.key});
  final Jogo jogo;

  Future<void> _escolher(BuildContext context, int id) async {
    final sim = await mostrarGrande(
      context,
      personagens[id],
      titulo: 'Este é o seu boneco secreto?',
      texto: jogo.duelo ? '${jogo.outros.first.nome} vai tentar descobrir quem é.' : 'Os outros vão tentar descobrir quem é.',
      confirmar: 'Quero ${personagens[id].nome}',
    );
    if (sim ?? false) jogo.escolherSecreto(id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (jogo.eu!.pronto && jogo.secreto != null) {
      final faltam = [for (final j in jogo.outros) if (j.ativo && !jogo.estado!.prontos.contains(j.id)) j.nome];
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text('Seu boneco secreto', style: t.headlineSmall),
            const SizedBox(height: 16),
            SizedBox(width: 180, height: 240, child: Figurinha(personagens[jogo.secreto!])),
            const SizedBox(height: 18),
            Text(
              faltam.isEmpty ? 'Começando…' : 'Esperando ${faltam.join(', ')} escolher…',
              style: t.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: jogo.sair, child: const Text('Sair da sala')),
          ]),
        ),
      );
    }

    final nomes = [for (final j in jogo.outros) if (!j.saiu) j.nome].join(', ');
    final baixo = 12 + MediaQuery.paddingOf(context).bottom;
    if (!jogo.duelo) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, baixo),
        child: Column(children: [
          Text('Escolha seu boneco secreto', style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text('Jogando com $nomes', style: t.bodyMedium, textAlign: TextAlign.center),
          Expanded(
            child: Center(
              child: Row(children: [
                for (final id in jogo.opcoes)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 300),
                        child: AspectRatio(
                          aspectRatio: 0.74,
                          child: Casa(p: personagens[id], numero: 0, dica: 'Escolher', aoTocar: () => _escolher(context, id)),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          if (jogo.segundos case final s?) Text('O app escolhe por você em $s s', style: t.bodyMedium),
          const SizedBox(height: 4),
          TextButton(onPressed: jogo.sair, child: const Text('Sair da sala')),
        ]),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 10, 10, baixo),
      child: Column(children: [
        Text('Escolha seu boneco secreto', style: t.headlineSmall),
        const SizedBox(height: 2),
        Text('Jogando com $nomes', style: t.bodyMedium),
        const SizedBox(height: 8),
        Expanded(
          child: Tabuleiro(
            ids: jogo.tabuleiro,
            casa: (id, n) => Casa(p: personagens[id], numero: n, dica: 'Escolher', aoTocar: () => _escolher(context, id)),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          TextButton(onPressed: jogo.sair, child: const Text('Sair')),
          const SizedBox(width: 8),
          Expanded(child: FilledButton(onPressed: () => _escolher(context, jogo.sorteio()), child: const Text('Sortear um'))),
        ]),
      ]),
    );
  }
}
