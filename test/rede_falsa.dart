import 'dart:async';
import 'dart:convert';

import 'package:figurinha_secreta/game/partida.dart';
import 'package:figurinha_secreta/net/canal.dart';
import 'package:flutter/foundation.dart';

/// Rede de mentira: entrega na hora e deixa derrubar cada lado.
class Rede {
  final canais = <CanalFalso>[];

  /// Tudo o que passou pela rede, para conferir se algum segredo vazou.
  final trafego = <Map<String, dynamic>>[];

  /// Desligue para mandar mensagens adulteradas.
  bool confere = true;

  Canal abrir(String sala) {
    final c = CanalFalso(this, sala);
    canais.add(c);
    return c;
  }
}

class CanalFalso implements Canal {
  CanalFalso(this.rede, this.sala);
  final Rede rede;
  final String sala;
  final ligado = ValueNotifier(true);
  final _c = StreamController<Map<String, dynamic>>.broadcast();

  @override
  ValueListenable<bool> get conectado => ligado;
  @override
  Stream<Map<String, dynamic>> get mensagens => _c.stream;

  @override
  void enviar(Map<String, dynamic> dados) {
    if (!ligado.value) return;
    // Passa por JSON como na rede de verdade.
    final texto = jsonEncode(dados);
    rede.trafego.add(jsonDecode(texto) as Map<String, dynamic>);
    // A conferência não pode recusar o que o próprio jogo manda.
    if (rede.confere && dados['estado'] != null && Estado.tentar(jsonDecode(jsonEncode(dados['estado']))) == null) {
      throw StateError('partida recusada: $texto');
    }
    if (rede.confere && Ficha.tentar((jsonDecode(texto) as Map)['ficha']) == null) {
      throw StateError('ficha recusada: $texto');
    }
    for (final o in [...rede.canais]) {
      if (o != this && o.sala == sala && o.ligado.value && !o._c.isClosed) {
        o._c.add(jsonDecode(texto) as Map<String, dynamic>);
      }
    }
  }

  @override
  void reconectar() => ligado.value = true;

  @override
  Future<void> fechar() async {
    rede.canais.remove(this);
    await _c.close();
  }
}
