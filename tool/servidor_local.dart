// Servidor de desenvolvimento: fala o mínimo do protocolo do Supabase Realtime
// (entrar no canal, batimento e broadcast) para testar sem usar a conta real.
// Também serve a pasta build/web. Uso: dart run tool/servidor_local.dart
import 'dart:convert';
import 'dart:io';

final _canais = <String, Set<WebSocket>>{};

Future<void> main(List<String> args) async {
  final porta = args.isEmpty ? 4000 : int.parse(args.first);
  final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, porta);
  stdout.writeln('Jogo e canal local em http://localhost:$porta');
  await for (final req in srv) {
    if (req.uri.path == '/realtime/v1/websocket') {
      _atender(await WebSocketTransformer.upgrade(req));
    } else {
      await _arquivo(req);
    }
  }
}

void _atender(WebSocket ws) {
  ws.listen((bruto) {
    if (bruto is! String) return;
    final m = jsonDecode(bruto) as List;
    final canal = m[2] as String;
    void ok() => ws.add(jsonEncode([
          m[0], m[1], canal, 'phx_reply',
          {'status': 'ok', 'response': {'postgres_changes': <Object>[]}},
        ]));
    switch (m[3]) {
      case 'phx_join':
        _canais.putIfAbsent(canal, () => {}).add(ws);
        ok();
      case 'broadcast':
        for (final outro in _canais[canal] ?? <WebSocket>{}) {
          if (outro != ws) outro.add(jsonEncode([null, null, canal, 'broadcast', m[4]]));
        }
      case 'phx_leave':
        _canais[canal]?.remove(ws);
        ok();
      case 'heartbeat':
        ok();
    }
  }, onDone: () {
    for (final c in _canais.values) {
      c.remove(ws);
    }
  });
}

const _tipos = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript',
  'mjs': 'text/javascript',
  'json': 'application/json',
  'wasm': 'application/wasm',
  'png': 'image/png',
};

Future<void> _arquivo(HttpRequest req) async {
  final caminho = req.uri.path == '/' ? '/index.html' : req.uri.path;
  final f = File('build/web$caminho');
  if (caminho.contains('..') || !f.existsSync()) {
    req.response.statusCode = 404;
  } else {
    req.response.headers
      ..set('content-type', _tipos[caminho.split('.').last] ?? 'application/octet-stream')
      ..set('cache-control', 'no-store');
    await req.response.addStream(f.openRead());
  }
  await req.response.close();
}
