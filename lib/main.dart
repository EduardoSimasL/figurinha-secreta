import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'game/jogo.dart';
import 'net/canal.dart';
import 'ui/mesa.dart';
import 'ui/telas.dart';
import 'ui/tema.dart';

// Vêm do build: --dart-define-from-file=config/supabase.json
const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://localhost:4000');
const _chave = String.fromEnvironment('SUPABASE_KEY', defaultValue: 'local');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final jogo = Jogo(abrirCanal: (sala) => CanalSupabase(url: _url, chave: _chave, sala: sala));
  final sala = kIsWeb ? Uri.base.queryParameters['sala']?.toUpperCase() : null;
  runApp(App(jogo: jogo, convite: sala != null && RegExp('^[A-Z]{5}\$').hasMatch(sala) ? sala : null));
}

class App extends StatefulWidget {
  const App({super.key, required this.jogo, this.convite});
  final Jogo jogo;
  final String? convite;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final AppLifecycleListener _vida;

  @override
  void initState() {
    super.initState();
    _vida = AppLifecycleListener(onShow: widget.jogo.voltouParaFrente);
    widget.jogo.retomar();
  }

  @override
  void dispose() {
    _vida.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jogo = widget.jogo;
    return MaterialApp(
      title: 'Figurinha Secreta',
      debugShowCheckedModeBanner: false,
      theme: temaDoJogo(),
      home: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListenableBuilder(
                listenable: jogo,
                builder: (context, _) => switch (jogo.tela) {
                  Tela.inicio => TelaInicio(jogo, convite: widget.convite),
                  Tela.entrando => TelaEntrando(jogo),
                  Tela.sala => TelaSala(jogo),
                  Tela.escolha => TelaEscolha(jogo),
                  Tela.mesa => TelaMesa(jogo),
                  Tela.fim => TelaFim(jogo),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
