import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:realtime_client/realtime_client.dart';

/// Caminho entre os dois celulares: tudo que um envia o outro recebe.
abstract class Canal {
  ValueListenable<bool> get conectado;
  Stream<Map<String, dynamic>> get mensagens;
  void enviar(Map<String, dynamic> dados);

  /// Refaz a conexão, por exemplo depois que o celular ficou bloqueado.
  void reconectar();
  Future<void> fechar();
}

typedef AbrirCanal = Canal Function(String sala);

/// Usa só o Broadcast do Supabase Realtime. Nada é gravado no banco.
class CanalSupabase implements Canal {
  CanalSupabase({required String url, required String chave, required this.sala})
      : _url = '${url.replaceFirst(RegExp('^http'), 'ws')}/realtime/v1',
        _chave = chave {
    _abrir();
  }

  final String sala;
  final String _url;
  final String _chave;
  final _conectado = ValueNotifier(false);
  final _mensagens = StreamController<Map<String, dynamic>>.broadcast();
  RealtimeClient? _cliente;
  RealtimeChannel? _canal;
  Timer? _tentativa;
  bool _fechado = false;

  /// Cada reabertura ganha um número, para ignorar avisos da conexão antiga.
  int _geracao = 0;

  @override
  ValueListenable<bool> get conectado => _conectado;
  @override
  Stream<Map<String, dynamic>> get mensagens => _mensagens.stream;

  void _abrir() {
    final g = ++_geracao;
    final cliente = RealtimeClient(_url, params: {'apikey': _chave});
    _cliente = cliente;
    _canal = cliente.channel('figurinha:$sala')
      ..onBroadcast(
        event: 'ficha',
        callback: (bruto) {
          if (g != _geracao || _fechado) return;
          final dados = bruto['payload'] ?? bruto;
          if (dados is Map) _mensagens.add(Map<String, dynamic>.from(dados));
        },
      )
      ..subscribe((status, _) {
        if (g != _geracao || _fechado) return;
        _conectado.value = status == RealtimeSubscribeStatus.subscribed;
        _tentativa?.cancel();
        if (!_conectado.value) _tentativa = Timer(const Duration(seconds: 3), reconectar);
      });
  }

  @override
  void enviar(Map<String, dynamic> dados) {
    if (!_conectado.value || _fechado) return;
    unawaited(_canal!.sendBroadcastMessage(event: 'ficha', payload: dados).catchError((_) => ChannelResponse.error));
  }

  @override
  void reconectar() {
    if (_fechado) return;
    _tentativa?.cancel();
    _conectado.value = false;
    unawaited(_descartar());
    _abrir();
  }

  Future<void> _descartar() async {
    final cliente = _cliente;
    _cliente = null;
    try {
      await cliente?.disconnect();
    } catch (_) {
      // A conexão antiga já tinha caído.
    }
  }

  @override
  Future<void> fechar() async {
    _fechado = true;
    _geracao++;
    _tentativa?.cancel();
    await _descartar();
    await _mensagens.close();
  }
}
