import 'dart:math';

import 'package:flutter/material.dart';

import '../game/personagens.dart';

/// Tamanho do desenho completo, de corpo inteiro.
const tamanhoBoneco = Size(200, 300);

/// Recorte de rosto e ombros que aparece na figurinha.
const recorteFigurinha = Rect.fromLTWH(20, 2, 160, 184);

const tinta = Color(0xFF241B2F);

const fundos = [
  Color(0xFF7FD6C2), // menta
  Color(0xFF8CC8F5), // céu
  Color(0xFFFF9C86), // coral
  Color(0xFFC7B2F2), // lilás
  Color(0xFFFFB3CF), // rosa
  Color(0xFFBFDD74), // limão
];

const _peles = [
  Color(0xFFFFDCC2),
  Color(0xFFF6C49B),
  Color(0xFFDB9C68),
  Color(0xFFB0713F),
  Color(0xFF7C4A2B),
];

const _cabelos = {
  CorCabelo.preto: Color(0xFF38303F),
  CorCabelo.castanho: Color(0xFF7E4A28),
  CorCabelo.loiro: Color(0xFFF8CB4A),
  CorCabelo.ruivo: Color(0xFFE2622A),
  CorCabelo.branco: Color(0xFFF1EFF3),
  CorCabelo.azul: Color(0xFF3F8BF0),
  CorCabelo.rosa: Color(0xFFF2619F),
  CorCabelo.verde: Color(0xFF3FBF63),
  CorCabelo.roxo: Color(0xFF9257DE),
};

const _cores = {
  Cor.vermelho: Color(0xFFE63E32),
  Cor.azul: Color(0xFF2F68DE),
  Cor.amarelo: Color(0xFFFFC928),
  Cor.verde: Color(0xFF2C9E58),
  Cor.roxo: Color(0xFF8450CF),
  Cor.rosa: Color(0xFFF277A8),
  Cor.laranja: Color(0xFFF58A32),
  Cor.branco: Color(0xFFFFFDF8),
  Cor.preto: Color(0xFF3B3542),
};

/// Posição do corpo. Ângulos em radianos: 0 é o braço ou a perna para baixo,
/// valores positivos abrem para fora.
class Pose {
  const Pose({
    this.bracoE = 0.22,
    this.bracoD = 0.22,
    this.pernaE = 0.04,
    this.pernaD = 0.04,
    this.encolhePerna = 0,
    this.piscando = false,
    this.comemorando = false,
  });

  final double bracoE;
  final double bracoD;
  final double pernaE;
  final double pernaD;

  /// 0 = perna esticada, 1 = joelhos recolhidos no ar.
  final double encolhePerna;
  final bool piscando;
  final bool comemorando;
}

/// Desenha um personagem no espaço de [tamanhoBoneco].
class Boneco {
  Boneco(this.p, {this.pose = const Pose()});

  final Personagem p;
  final Pose pose;

  static const _c = Offset(100, 96);

  late Canvas _canvas;

  Color get _pele => _peles[p.pele];
  Color get _peleSombra => Color.lerp(_pele, const Color(0xFF6B2A2A), 0.22)!;
  Color get _cab => _cabelos[p.corCabelo]!;
  Color get _cabSombra => Color.lerp(_cab, tinta, p.corCabelo == CorCabelo.branco ? 0.18 : 0.28)!;
  Color get _roupa => _cores[p.cor]!;
  Color get _roupa2 => _cores[p.cor2]!;

  double get _rx => switch (p.rosto) {
        Rosto.redondo => 50,
        Rosto.oval => 46,
        Rosto.quadrado => 48,
        Rosto.fino => 42,
      };
  double get _ry => switch (p.rosto) {
        Rosto.redondo => 47,
        Rosto.oval => 51,
        Rosto.quadrado => 48,
        Rosto.fino => 53,
      };

  Path get _cabecaPath {
    final r = Rect.fromCenter(center: _c, width: _rx * 2, height: _ry * 2);
    if (p.rosto == Rosto.quadrado) {
      return Path()
        ..addRRect(RRect.fromRectAndCorners(
          r,
          topLeft: const Radius.circular(44),
          topRight: const Radius.circular(44),
          bottomLeft: const Radius.circular(30),
          bottomRight: const Radius.circular(30),
        ));
    }
    return Path()..addOval(r);
  }

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _traco([double w = 4, Color c = tinta]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _forma(Path path, Color cor, [double w = 4]) {
    _canvas.drawPath(path, _fill(cor));
    _canvas.drawPath(path, _traco(w));
  }

  void _bola(Offset o, double r, Color cor, [double w = 4]) =>
      _forma(Path()..addOval(Rect.fromCircle(center: o, radius: r)), cor, w);

  void pintar(Canvas canvas) {
    _canvas = canvas;
    _cabeloAtras();
    _pernas();
    _pescoco();
    _tronco();
    _braco(-1, pose.bracoE);
    _braco(1, pose.bracoD);
    _cabeloSobreCorpo();
    _orelhas();
    _forma(_cabecaPath, _pele);
    _bochechas();
    _barba();
    _olhos();
    _boca();
    _bigode();
    _nariz();
    _cabeloFrente();
    _sobrancelhas();
    _oculos();
    _acessorio();
  }

  // ---------------------------------------------------------------- corpo

  void _pernas() {
    final saia = p.roupa == Roupa.vestido;
    final calca = switch (p.roupa) {
      Roupa.macacao => _roupa,
      Roupa.vestido => _pele,
      _ => p.cor == Cor.azul || p.cor == Cor.preto ? const Color(0xFF8A7A66) : const Color(0xFF34497E),
    };
    final comp = 42 - 20 * pose.encolhePerna;
    for (final (lado, ang) in [(-1, pose.pernaE), (1, pose.pernaD)]) {
      final quadril = Offset(100 + lado * 17.0, 226);
      final pe = quadril + Offset(lado * sin(ang) * comp, cos(ang) * comp);
      final joelho = Offset.lerp(quadril, pe, 0.5)! + Offset(lado * 14 * pose.encolhePerna, 0);
      final perna = Path()
        ..moveTo(quadril.dx, quadril.dy)
        ..quadraticBezierTo(joelho.dx, joelho.dy, pe.dx, pe.dy);
      final larg = saia ? 15.0 : 24.0;
      _canvas.drawPath(perna, _traco(larg + 7));
      _canvas.drawPath(perna, _traco(larg, calca));
      final sapato = Path()
        ..moveTo(pe.dx - 13, pe.dy + 15)
        ..quadraticBezierTo(pe.dx - 15, pe.dy - 3, pe.dx, pe.dy - 3)
        ..quadraticBezierTo(pe.dx + 15, pe.dy - 3, pe.dx + 13, pe.dy + 15)
        ..close();
      _forma(sapato, p.cor == Cor.vermelho ? _cores[Cor.amarelo]! : _cores[Cor.vermelho]!);
      _canvas.drawLine(Offset(pe.dx - 12, pe.dy + 11), Offset(pe.dx + 12, pe.dy + 11), _traco(4.5, Colors.white));
      _canvas.drawLine(Offset(pe.dx - 13, pe.dy + 15), Offset(pe.dx + 13, pe.dy + 15), _traco(4));
    }
  }

  void _pescoco() {
    _forma(Path()..addRect(const Rect.fromLTWH(87, 134, 26, 30)), _peleSombra);
  }

  Path get _troncoPath {
    if (p.roupa == Roupa.vestido) {
      return Path()
        ..moveTo(84, 154)
        ..quadraticBezierTo(62, 156, 62, 172)
        ..quadraticBezierTo(70, 200, 48, 246)
        ..quadraticBezierTo(100, 260, 152, 246)
        ..quadraticBezierTo(130, 200, 138, 172)
        ..quadraticBezierTo(138, 156, 116, 154)
        ..quadraticBezierTo(100, 168, 84, 154)
        ..close();
    }
    return Path()
      ..moveTo(84, 154)
      ..quadraticBezierTo(60, 156, 60, 176)
      ..lineTo(64, 234)
      ..quadraticBezierTo(100, 242, 136, 234)
      ..lineTo(140, 176)
      ..quadraticBezierTo(140, 156, 116, 154)
      ..quadraticBezierTo(100, 168, 84, 154)
      ..close();
  }

  void _tronco() {
    final t = _troncoPath;
    final base = p.roupa == Roupa.macacao ? _roupa2 : _roupa;
    _canvas.drawPath(t, _fill(base));
    _canvas.save();
    _canvas.clipPath(t);
    switch (p.roupa) {
      case Roupa.camiseta:
        _estrela(const Offset(100, 194), 15, _roupa2);
      case Roupa.listrada:
        for (var y = 170.0; y < 240; y += 19) {
          _canvas.drawRect(Rect.fromLTWH(40, y, 120, 9), _fill(_roupa2));
        }
      case Roupa.gravata:
        final gravata = Path()
          ..moveTo(93, 162)
          ..lineTo(107, 162)
          ..lineTo(103, 173)
          ..lineTo(110, 206)
          ..lineTo(100, 217)
          ..lineTo(90, 206)
          ..lineTo(97, 173)
          ..close();
        _forma(gravata, _roupa2, 3.5);
        for (final l in [-1, 1]) {
          _forma(
            Path()
              ..moveTo(100, 164)
              ..lineTo(100 + l * 16, 150)
              ..lineTo(100 + l * 24, 164)
              ..lineTo(100 + l * 12, 176)
              ..close(),
            Colors.white,
            3.5,
          );
        }
      case Roupa.borboleta:
        _canvas.drawLine(const Offset(100, 176), const Offset(100, 240), _traco(3));
        for (final y in [190.0, 208.0, 226.0]) {
          _canvas.drawCircle(Offset(106, y), 2.8, _fill(tinta));
        }
      case Roupa.macacao:
        for (var y = 164.0; y < 240; y += 14) {
          _canvas.drawRect(Rect.fromLTWH(40, y, 120, 5), _fill(tinta.withValues(alpha: 0.14)));
        }
        for (final l in [-1, 1]) {
          _canvas.drawLine(Offset(100 + l * 26, 150), Offset(100 + l * 19, 190), _traco(15));
          _canvas.drawLine(Offset(100 + l * 26, 150), Offset(100 + l * 19, 190), _traco(8, _roupa));
        }
        _forma(
          Path()
            ..moveTo(76, 184)
            ..lineTo(124, 184)
            ..lineTo(126, 208)
            ..lineTo(148, 212)
            ..lineTo(148, 250)
            ..lineTo(52, 250)
            ..lineTo(52, 212)
            ..lineTo(74, 208)
            ..close(),
          _roupa,
        );
        for (final l in [-1, 1]) {
          _bola(Offset(100 + l * 19, 191), 4.5, _cores[Cor.amarelo]!, 2.5);
        }
        _canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(88, 202, 24, 17), const Radius.circular(4)), _traco(3));
      case Roupa.moletom:
        final escuro = Color.lerp(_roupa, tinta, 0.2)!;
        _forma(
          Path()
            ..moveTo(78, 208)
            ..lineTo(122, 208)
            ..lineTo(130, 230)
            ..lineTo(70, 230)
            ..close(),
          escuro,
          3.5,
        );
      case Roupa.regata:
        for (final l in [-1, 1]) {
          _canvas.drawPath(
            Path()
              ..moveTo(100 + l * 24, 148)
              ..quadraticBezierTo(100 + l * 24, 184, 100 + l * 46, 186)
              ..lineTo(100 + l * 46, 148)
              ..close(),
            _fill(_pele),
          );
          _canvas.drawPath(
            Path()
              ..moveTo(100 + l * 24, 148)
              ..quadraticBezierTo(100 + l * 24, 184, 100 + l * 46, 186),
            _traco(3.5),
          );
        }
      case Roupa.vestido:
        for (final o in const [
          Offset(82, 184), Offset(108, 180), Offset(94, 203), Offset(120, 202), Offset(72, 216),
          Offset(104, 226), Offset(132, 226), Offset(84, 240), Offset(120, 246), Offset(60, 240),
        ]) {
          _canvas.drawCircle(o, 4.6, _fill(_roupa2));
        }
      case Roupa.jaqueta:
        _forma(
          Path()
            ..moveTo(84, 146)
            ..lineTo(92, 250)
            ..lineTo(108, 250)
            ..lineTo(116, 146)
            ..close(),
          _roupa2,
          3.5,
        );
        for (final l in [-1, 1]) {
          _forma(
            Path()
              ..moveTo(100 + l * 14, 150)
              ..lineTo(100 + l * 30, 152)
              ..lineTo(100 + l * 32, 178)
              ..lineTo(100 + l * 11, 190)
              ..close(),
            Color.lerp(_roupa, Colors.white, 0.18)!,
            3.5,
          );
        }
    }
    _canvas.restore();
    _canvas.drawPath(t, _traco());

    if (p.roupa == Roupa.moletom) {
      final capuz = Path()
        ..moveTo(70, 158)
        ..quadraticBezierTo(74, 142, 86, 146)
        ..quadraticBezierTo(100, 164, 114, 146)
        ..quadraticBezierTo(126, 142, 130, 158)
        ..quadraticBezierTo(118, 178, 100, 178)
        ..quadraticBezierTo(82, 178, 70, 158)
        ..close();
      _forma(capuz, Color.lerp(_roupa, tinta, 0.12)!);
      for (final l in [-1, 1]) {
        _canvas.drawLine(Offset(100 + l * 9, 177), Offset(100 + l * 10, 196), _traco(3.5, Colors.white));
      }
    }
    if (p.roupa == Roupa.borboleta) {
      _forma(
        Path()
          ..moveTo(100, 164)
          ..lineTo(78, 152)
          ..quadraticBezierTo(73, 164, 78, 176)
          ..lineTo(100, 164)
          ..lineTo(122, 152)
          ..quadraticBezierTo(127, 164, 122, 176)
          ..close(),
        _roupa2,
      );
      _bola(const Offset(100, 164), 5.5, _roupa2, 3.5);
    }
  }

  void _estrela(Offset c, double r, Color cor) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final d = i.isEven ? r : r * 0.48;
      final pt = c + Offset(cos(a) * d, sin(a) * d);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    _forma(path..close(), cor, 3);
  }

  void _braco(int lado, double ang) {
    final ombro = Offset(100 + lado * 36.0, 171);
    final dir = Offset(lado * sin(ang), cos(ang));
    final mao = ombro + dir * 50;
    final cotovelo = ombro + dir * 26 + Offset(lado * 5.0, 0);
    Path trecho(double fim) {
      final m = Path()
        ..moveTo(ombro.dx, ombro.dy)
        ..quadraticBezierTo(cotovelo.dx, cotovelo.dy, mao.dx, mao.dy);
      final metrica = m.computeMetrics().first;
      return metrica.extractPath(0, metrica.length * fim);
    }

    final manga = switch (p.roupa) {
      Roupa.moletom || Roupa.jaqueta || Roupa.gravata || Roupa.borboleta => 0.86,
      Roupa.regata => 0.0,
      _ => 0.42,
    };
    final corManga = p.roupa == Roupa.macacao ? _roupa2 : _roupa;
    _canvas.drawPath(trecho(1), _traco(22));
    _bola(mao, 9.5, _pele);
    _canvas.drawPath(trecho(1), _traco(14, _pele));
    if (manga > 0) {
      _canvas.drawPath(trecho(manga), _traco(23)..strokeCap = StrokeCap.butt);
      _canvas.drawPath(trecho(manga - 0.07), _traco(15.5, corManga));
      if (p.roupa == Roupa.listrada) {
        _canvas.drawPath(trecho(0.24), _traco(15.5, _roupa2)..strokeCap = StrokeCap.butt);
        _canvas.drawPath(trecho(0.1), _traco(15.5, corManga)..strokeCap = StrokeCap.butt);
      }
    }
  }

  // --------------------------------------------------------------- cabelo

  Path _nuvem(Offset c, double rx, double ry, int n, double r) {
    var path = Path()..addOval(Rect.fromCenter(center: c, width: rx * 2, height: ry * 2));
    for (var i = 0; i < n; i++) {
      final a = i * 2 * pi / n - pi / 2;
      path = Path.combine(
        PathOperation.union,
        path,
        Path()..addOval(Rect.fromCircle(center: c + Offset(cos(a) * rx, sin(a) * ry), radius: r)),
      );
    }
    return path;
  }

  void _cabeloAtras() {
    switch (p.cabelo) {
      case Cabelo.black:
        _forma(_nuvem(const Offset(100, 82), 58, 54, 13, 16), _cab);
      case Cabelo.cachos:
        _forma(_nuvem(const Offset(100, 88), 50, 46, 11, 14), _cab);
      case Cabelo.liso:
        _forma(
          Path()
            ..moveTo(44, 90)
            ..quadraticBezierTo(44, 36, 100, 36)
            ..quadraticBezierTo(156, 36, 156, 90)
            ..lineTo(160, 184)
            ..quadraticBezierTo(144, 192, 128, 184)
            ..lineTo(72, 184)
            ..quadraticBezierTo(56, 192, 40, 184)
            ..close(),
          _cabSombra,
        );
      case Cabelo.ondulado:
        final path = Path()
          ..moveTo(46, 80)
          ..quadraticBezierTo(48, 34, 100, 34)
          ..quadraticBezierTo(152, 34, 154, 80)
          ..quadraticBezierTo(174, 98, 160, 118)
          ..quadraticBezierTo(180, 136, 164, 156)
          ..quadraticBezierTo(170, 180, 142, 180)
          ..lineTo(58, 180)
          ..quadraticBezierTo(30, 180, 36, 156)
          ..quadraticBezierTo(20, 136, 40, 118)
          ..quadraticBezierTo(26, 98, 46, 80)
          ..close();
        _forma(path, _cabSombra);
      case Cabelo.chanel:
        _forma(
          Path()
            ..moveTo(44, 88)
            ..quadraticBezierTo(44, 36, 100, 36)
            ..quadraticBezierTo(156, 36, 156, 88)
            ..lineTo(162, 136)
            ..quadraticBezierTo(148, 148, 130, 142)
            ..lineTo(70, 142)
            ..quadraticBezierTo(52, 148, 38, 136)
            ..close(),
          _cabSombra,
        );
      case Cabelo.coque:
        _forma(_nuvem(const Offset(100, 32), 17, 14, 8, 7), _cab);
      case Cabelo.rabo:
        _forma(
          Path()
            ..moveTo(128, 50)
            ..quadraticBezierTo(168, 22, 178, 70)
            ..quadraticBezierTo(188, 118, 166, 156)
            ..quadraticBezierTo(162, 128, 154, 112)
            ..quadraticBezierTo(150, 82, 128, 50)
            ..close(),
          _cab,
        );
      case Cabelo.marias:
        for (final l in [-1, 1]) {
          _forma(_nuvem(Offset(100 + l * 62, 82), 15, 20, 8, 9), _cab);
        }
      case Cabelo.calvo:
        for (final l in [-1, 1]) {
          _forma(_nuvem(Offset(100 + l * (_rx + 1), 88), 8, 15, 7, 7), _cab);
        }
      default:
        break;
    }
  }

  void _cabeloSobreCorpo() {
    if (p.cabelo != Cabelo.trancas) return;
    for (final l in [-1, 1]) {
      for (var i = 0; i < 5; i++) {
        final o = Offset(100 + l * (_rx + 1.0 + i * 1.2), 118.0 + i * 15);
        _forma(
          Path()..addOval(Rect.fromCenter(center: o, width: 21 - i * 1.3, height: 19)),
          i.isEven ? _cab : _cabSombra,
          3.5,
        );
      }
      final ponta = Offset(100 + l * (_rx + 7.0), 191);
      _forma(Path()..addOval(Rect.fromCenter(center: ponta, width: 12, height: 14)), _cab, 3.5);
      _canvas.drawLine(ponta + const Offset(-6, -8), ponta + const Offset(6, -8), _traco(6, _cores[Cor.vermelho]!));
    }
  }

  /// Calota do cabelo: a forma da cabeça um pouco maior, recortada por uma
  /// linha de testa.
  void _calota(Path testa, {double folga = 5}) {
    final maior = Path()
      ..addOval(Rect.fromCenter(center: _c.translate(0, -1), width: (_rx + folga) * 2, height: (_ry + folga) * 2));
    _forma(Path.combine(PathOperation.intersect, maior, testa), _cab);
  }

  Path get _testaCurta => Path()
    ..moveTo(30, 10)
    ..lineTo(170, 10)
    ..lineTo(170, 96)
    ..lineTo(100 + _rx - 5, 96)
    ..quadraticBezierTo(100 + _rx - 7, 78, 130, 72)
    ..quadraticBezierTo(100, 62, 70, 72)
    ..quadraticBezierTo(100 - _rx + 7, 78, 100 - _rx + 5, 96)
    ..lineTo(30, 96)
    ..close();

  Path get _testaAoMeio => Path()
    ..moveTo(30, 10)
    ..lineTo(170, 10)
    ..lineTo(170, 108)
    ..lineTo(100 + _rx - 4, 108)
    ..quadraticBezierTo(138, 72, 100, 62)
    ..quadraticBezierTo(62, 72, 100 - _rx + 4, 108)
    ..lineTo(30, 108)
    ..close();

  Path get _testaDeLado => Path()
    ..moveTo(30, 10)
    ..lineTo(170, 10)
    ..lineTo(170, 106)
    ..lineTo(100 + _rx - 4, 106)
    ..quadraticBezierTo(140, 74, 78, 58)
    ..quadraticBezierTo(66, 78, 100 - _rx + 4, 100)
    ..lineTo(30, 100)
    ..close();

  Path get _testaFranja => Path()
    ..moveTo(30, 10)
    ..lineTo(170, 10)
    ..lineTo(170, 112)
    ..lineTo(100 + _rx - 5, 112)
    ..lineTo(100 + _rx - 8, 84)
    ..quadraticBezierTo(100, 76, 100 - _rx + 8, 84)
    ..lineTo(100 - _rx + 5, 112)
    ..lineTo(30, 112)
    ..close();

  void _cabeloFrente() {
    switch (p.cabelo) {
      case Cabelo.careca:
        _canvas.drawArc(Rect.fromCenter(center: const Offset(100, 92), width: 74, height: 76), -2.35, 0.62, false,
            _traco(6, Colors.white.withValues(alpha: 0.55)));
      case Cabelo.calvo:
        _canvas.drawArc(Rect.fromCenter(center: const Offset(100, 92), width: 70, height: 78), -2.2, 0.5, false,
            _traco(6, Colors.white.withValues(alpha: 0.55)));
        for (final (dx, h) in [(-7.0, 30.0), (3.0, 26.0), (13.0, 31.0)]) {
          _canvas.drawPath(
              Path()
                ..moveTo(100 + dx * 0.5, 47)
                ..quadraticBezierTo(98 + dx, h + 6, 104 + dx * 1.5, h),
              _traco(3.5));
        }
      case Cabelo.curto:
        _calota(_testaCurta);
      case Cabelo.topete:
        _calota(_testaCurta);
        _forma(
          Path()
            ..moveTo(60, 72)
            ..quadraticBezierTo(46, 40, 74, 34)
            ..quadraticBezierTo(82, 14, 112, 22)
            ..quadraticBezierTo(148, 14, 150, 42)
            ..quadraticBezierTo(152, 60, 134, 70)
            ..quadraticBezierTo(98, 56, 60, 72)
            ..close(),
          _cab,
        );
        _canvas.drawPath(
            Path()
              ..moveTo(78, 52)
              ..quadraticBezierTo(98, 32, 132, 40),
            _traco(4, _cabSombra));
      case Cabelo.espetado:
        final path = Path()..moveTo(100 - _rx - 4, 98);
        const n = 7;
        for (var i = 0; i < n; i++) {
          final a0 = pi + i * pi / n, a1 = pi + (i + 0.5) * pi / n, a2 = pi + (i + 1) * pi / n;
          if (i == 0) path.lineTo(100 + cos(a0) * (_rx + 3), 84 + sin(a0) * 42);
          path.lineTo(100 + cos(a1) * (_rx + 22), 82 + sin(a1) * 70);
          path.lineTo(100 + cos(a2) * (_rx + 3), 84 + sin(a2) * 42);
        }
        path
          ..lineTo(100 + _rx + 4, 98)
          ..lineTo(100 + _rx - 7, 80)
          ..lineTo(126, 66)
          ..lineTo(114, 78)
          ..lineTo(100, 64)
          ..lineTo(86, 78)
          ..lineTo(74, 66)
          ..lineTo(100 - _rx + 7, 80)
          ..close();
        _forma(path, _cab);
      case Cabelo.moicano:
        _canvas.save();
        _canvas.clipPath(_cabecaPath);
        _canvas.drawPath(_testaCurta, _fill(_cabSombra.withValues(alpha: 0.38)));
        _canvas.restore();
        _canvas.drawPath(_cabecaPath, _traco());
        _forma(
          Path()
            ..moveTo(84, 74)
            ..lineTo(76, 44)
            ..lineTo(68, 24)
            ..lineTo(86, 28)
            ..lineTo(90, 7)
            ..lineTo(103, 22)
            ..lineTo(118, 7)
            ..lineTo(117, 28)
            ..lineTo(134, 26)
            ..lineTo(124, 46)
            ..lineTo(116, 74)
            ..quadraticBezierTo(100, 84, 84, 74)
            ..close(),
          _cab,
        );
      case Cabelo.franja:
        _calota(_testaFranja, folga: 7);
        for (final x in [80.0, 100.0, 120.0]) {
          _canvas.drawLine(Offset(x, 80), Offset(x + 3, 66), _traco(3.5, _cabSombra));
        }
      case Cabelo.chanel:
        _calota(_testaFranja, folga: 6);
      case Cabelo.liso:
        _calota(_testaAoMeio);
      case Cabelo.ondulado:
        _calota(_testaDeLado, folga: 7);
      case Cabelo.black:
        _calota(_testaCurta, folga: 3);
      case Cabelo.cachos:
        for (var i = 0; i < 6; i++) {
          final a = pi + (i + 0.5) * pi / 6;
          _bola(Offset(100 + cos(a) * (_rx - 6), 88 + sin(a) * 34), 12.5, i.isEven ? _cab : Color.lerp(_cab, _cabSombra, 0.4)!, 3.5);
        }
      case Cabelo.coque:
      case Cabelo.rabo:
        _calota(_testaCurta);
        if (p.cabelo == Cabelo.rabo) _bola(const Offset(140, 50), 7, _cores[Cor.amarelo]!, 3.5);
      case Cabelo.trancas:
      case Cabelo.marias:
        _calota(_testaAoMeio);
        _canvas.drawLine(const Offset(100, 47), const Offset(100, 61), _traco(3, _cabSombra));
        if (p.cabelo == Cabelo.marias) {
          for (final l in [-1, 1]) {
            _bola(Offset(100 + l * (_rx - 1), 72), 6.5, _cores[Cor.amarelo]!, 3.5);
          }
        }
    }
  }

  // ---------------------------------------------------------------- rosto

  void _orelhas() {
    for (final l in [-1, 1]) {
      final o = Offset(100 + l * (_rx + 2), 102);
      _bola(o, 10, _pele);
      _canvas.drawCircle(o.translate(-l * 1.0, 1), 3.5, _fill(_peleSombra));
      if (p.brinco) {
        _bola(o.translate(l * 3.0, 17), 6.5, _cores[Cor.amarelo]!, 3.5);
      }
    }
  }

  void _bochechas() {
    if (p.corado) {
      for (final l in [-1, 1]) {
        _canvas.drawOval(
          Rect.fromCenter(center: Offset(100 + l * (_rx - 16), 116), width: 21, height: 14),
          _fill(const Color(0xFFFF4F6D).withValues(alpha: p.pele > 2 ? 0.6 : 0.5)),
        );
      }
    }
    if (p.sardas) {
      for (final l in [-1, 1]) {
        for (final o in const [Offset(0, 0), Offset(8, -4), Offset(9, 5)]) {
          _canvas.drawCircle(Offset(100 + l * (_rx - 23 + o.dx), 114 + o.dy), 2.5, _fill(const Color(0xFFB5562B)));
        }
      }
    }
  }

  void _olhos() {
    final olho = pose.comemorando ? Olho.risonho : p.olho;
    for (final l in [-1, 1]) {
      final o = Offset(100 + l * 19.0, 98);
      if (pose.piscando && olho != Olho.risonho) {
        _canvas.drawLine(o.translate(-7, 1), o.translate(7, 1), _traco(4));
        continue;
      }
      switch (olho) {
        case Olho.ponto:
          _canvas.drawOval(Rect.fromCenter(center: o, width: 10, height: 14), _fill(tinta));
          _canvas.drawCircle(o.translate(1.8, -3), 2, _fill(Colors.white));
        case Olho.redondo:
        case Olho.sonolento:
          final branco = Path()..addOval(Rect.fromCenter(center: o, width: 23, height: 25));
          _canvas.drawPath(branco, _fill(Colors.white));
          _canvas.drawCircle(o.translate(-l * 1.5, 1), 6.8, _fill(tinta));
          _canvas.drawCircle(o.translate(-l * 1.5 + 2.4, -1.6), 2.2, _fill(Colors.white));
          if (olho == Olho.sonolento) {
            _canvas.save();
            _canvas.clipPath(branco);
            _canvas.drawRect(Rect.fromLTWH(o.dx - 14, o.dy - 14, 28, 13), _fill(_peleSombra));
            _canvas.drawLine(o.translate(-14, -1), o.translate(14, -1), _traco(3.5));
            _canvas.restore();
          }
          _canvas.drawPath(branco, _traco(3.5));
        case Olho.risonho:
          _canvas.drawArc(Rect.fromCenter(center: o.translate(0, 4), width: 19, height: 18), pi, pi, false, _traco(4.5));
      }
      if (p.mulher && olho != Olho.risonho) {
        if (olho == Olho.ponto) {
          _canvas.drawLine(o.translate(l * 5.0, -2), o.translate(l * 11.0, -5), _traco(3.5));
          continue;
        }
        final base = o.translate(l * 10.0, -6);
        _canvas.drawLine(base, base.translate(l * 6.5, -4.5), _traco(3.5));
        _canvas.drawLine(base.translate(-l * 3.0, -4), base.translate(l * 1.5, -10), _traco(3.5));
      }
    }
  }

  void _sobrancelhas() {
    if (p.oculos == Oculos.escuro) return;
    final cor = p.corCabelo == CorCabelo.branco && p.pele < 3
        ? const Color(0xFFB9B3BF)
        : p.corCabelo == CorCabelo.loiro
            ? const Color(0xFFB98420)
            : p.corCabelo == CorCabelo.branco
                ? _cab
                : Color.lerp(_cab, tinta, 0.35)!;
    final dy = pose.comemorando || p.boca == Boca.surpreso ? -5.0 : 0.0;
    final bravo = p.boca == Boca.serio && !pose.comemorando ? 3.5 : 0.0;
    for (final l in [-1, 1]) {
      final o = Offset(100 + l * 20.0, 80 + dy);
      final path = Path()
        ..moveTo(o.dx - l * 9, o.dy + bravo)
        ..quadraticBezierTo(o.dx + l * 1, o.dy - 5, o.dx + l * 10, o.dy + 1);
      if (p.sobrancelhaGrossa) _canvas.drawPath(path, _traco(11));
      _canvas.drawPath(path, _traco(p.sobrancelhaGrossa ? 7 : 4, p.sobrancelhaGrossa ? _cab : cor));
    }
  }

  void _nariz() {
    switch (p.nariz) {
      case Nariz.pequeno:
        _canvas.drawArc(Rect.fromCenter(center: const Offset(100, 109), width: 10, height: 8), 0.2, pi - 0.4, false, _traco(3.5));
      case Nariz.grande:
        final path = Path()
          ..moveTo(94, 96)
          ..quadraticBezierTo(82, 116, 90, 119)
          ..quadraticBezierTo(100, 126, 110, 119)
          ..quadraticBezierTo(118, 116, 106, 96);
        _canvas.drawPath(path, _fill(_peleSombra));
        _canvas.drawPath(path, _traco(3.5));
      case Nariz.batata:
        _forma(Path()..addOval(Rect.fromCenter(center: const Offset(100, 111), width: 27, height: 20)), _peleSombra, 3.5);
        _canvas.drawCircle(const Offset(94, 107), 2.6, _fill(Colors.white.withValues(alpha: 0.65)));
    }
  }

  double get _yBoca => p.nariz == Nariz.pequeno ? 124 : 128;

  void _boca() {
    final y = _yBoca;
    final boca = pose.comemorando && p.boca != Boca.lingua ? Boca.dentes : p.boca;
    switch (boca) {
      case Boca.sorriso:
        _canvas.drawPath(
            Path()
              ..moveTo(84, y - 1)
              ..quadraticBezierTo(100, y + 13, 116, y - 1),
            _traco(4));
      case Boca.serio:
        _canvas.drawLine(Offset(88, y + 3), Offset(112, y + 3), _traco(4.5));
      case Boca.surpreso:
        _forma(Path()..addOval(Rect.fromCenter(center: Offset(100, y + 4), width: 15, height: 19)), const Color(0xFF8E2338), 3.5);
      case Boca.dentes:
      case Boca.lingua:
        final path = Path()
          ..moveTo(80, y - 3)
          ..quadraticBezierTo(100, y + 2, 120, y - 3)
          ..quadraticBezierTo(117, y + 17, 100, y + 17)
          ..quadraticBezierTo(83, y + 17, 80, y - 3)
          ..close();
        _canvas.drawPath(path, _fill(const Color(0xFF8E2338)));
        if (boca == Boca.dentes) {
          _canvas.save();
          _canvas.clipPath(path);
          _canvas.drawRect(Rect.fromLTWH(78, y - 6, 44, 14), _fill(Colors.white));
          _canvas.restore();
        }
        _canvas.drawPath(path, _traco(3.5));
        if (boca == Boca.lingua) {
          final lingua = Path()
            ..moveTo(91, y + 7)
            ..lineTo(91, y + 19)
            ..quadraticBezierTo(100, y + 31, 109, y + 19)
            ..lineTo(109, y + 7)
            ..close();
          _forma(lingua, const Color(0xFFFF6B86), 3.5);
          _canvas.drawLine(Offset(100, y + 10), Offset(100, y + 19), _traco(2.5, const Color(0xFFC93A58)));
        }
    }
  }

  void _barba() {
    if (p.pelo == Pelo.barba) {
      final maior = Path()
        ..addOval(Rect.fromCenter(center: _c.translate(0, 3), width: (_rx + 4) * 2, height: (_ry + 7) * 2));
      final regiao = Path()
        ..moveTo(30, 96)
        ..lineTo(100 - _rx + 7, 96)
        ..quadraticBezierTo(100 - _rx + 14, 114, 80, 114)
        ..quadraticBezierTo(100, 108, 120, 114)
        ..quadraticBezierTo(100 + _rx - 14, 114, 100 + _rx - 7, 96)
        ..lineTo(170, 96)
        ..lineTo(170, 176)
        ..lineTo(30, 176)
        ..close();
      _forma(Path.combine(PathOperation.intersect, maior, regiao), _cab);
      if (p.boca == Boca.serio || p.boca == Boca.sorriso) {
        // Área clara para a boca aparecer sobre a barba.
        _canvas.drawOval(Rect.fromCenter(center: Offset(100, _yBoca + 3), width: 42, height: 19), _fill(_pele));
      }
    } else if (p.pelo == Pelo.cavanhaque) {
      _forma(
        Path()
          ..moveTo(86, 140)
          ..quadraticBezierTo(100, 134, 114, 140)
          ..quadraticBezierTo(114, 160, 100, 163)
          ..quadraticBezierTo(86, 160, 86, 140)
          ..close(),
        _cab,
        3.5,
      );
    }
  }

  void _bigode() {
    if (p.pelo != Pelo.bigode) return;
    final y = _yBoca - 7;
    _forma(
      Path()
        ..moveTo(100, y - 4)
        ..quadraticBezierTo(84, y - 9, 76, y + 4)
        ..quadraticBezierTo(70, y + 8, 64, y + 2)
        ..quadraticBezierTo(68, y + 18, 84, y + 13)
        ..quadraticBezierTo(95, y + 11, 100, y + 5)
        ..quadraticBezierTo(105, y + 11, 116, y + 13)
        ..quadraticBezierTo(132, y + 18, 136, y + 2)
        ..quadraticBezierTo(130, y + 8, 124, y + 4)
        ..quadraticBezierTo(116, y - 9, 100, y - 4)
        ..close(),
      _cab,
      3.5,
    );
  }

  // ----------------------------------------------------------- acessórios

  void _oculos() {
    if (p.oculos == Oculos.nenhum) return;
    final escuro = p.oculos == Oculos.escuro;
    final armacao = switch (p.oculos) {
      Oculos.redondo => const Color(0xFFE63E32),
      Oculos.quadrado => const Color(0xFF2F68DE),
      _ => tinta,
    };
    for (final l in [-1, 1]) {
      final o = Offset(100 + l * 20.0, 98);
      final lente = switch (p.oculos) {
        Oculos.redondo => Path()..addOval(Rect.fromCircle(center: o, radius: 17.5)),
        Oculos.quadrado => Path()
          ..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 34, height: 29), const Radius.circular(6))),
        _ => Path()
          ..moveTo(o.dx - 18, o.dy - 12)
          ..lineTo(o.dx + 18, o.dy - 12)
          ..quadraticBezierTo(o.dx + 18, o.dy + 14, o.dx, o.dy + 14)
          ..quadraticBezierTo(o.dx - 18, o.dy + 14, o.dx - 18, o.dy - 12)
          ..close(),
      };
      if (escuro) {
        _forma(lente, const Color(0xFF2B2533));
        _canvas.drawLine(o.translate(-8, 3), o.translate(0, -7), _traco(4, Colors.white.withValues(alpha: 0.6)));
      } else {
        _canvas.drawPath(lente, _fill(Colors.white.withValues(alpha: 0.18)));
        _canvas.drawPath(lente, _traco(8));
        _canvas.drawPath(lente, _traco(3.6, armacao));
      }
      _canvas.drawLine(Offset(o.dx + l * 18, 95), Offset(100 + l * (_rx + 1), 93), _traco(4.5));
    }
    _canvas.drawLine(const Offset(97, 94), const Offset(103, 94), _traco(5));
  }

  void _acessorio() {
    switch (p.cabeca) {
      case Cabeca.nada:
        break;
      case Cabeca.bone:
        final copa = Path()
          ..moveTo(100 - _rx - 6, 74)
          ..quadraticBezierTo(100 - _rx - 4, 28, 100, 28)
          ..quadraticBezierTo(100 + _rx + 4, 28, 100 + _rx + 6, 74)
          ..close();
        _forma(copa, _cores[Cor.azul]!);
        _bola(const Offset(100, 50), 11, Colors.white, 3.5);
        _forma(
          Path()
            ..moveTo(46, 73)
            ..quadraticBezierTo(100, 54, 154, 73)
            ..quadraticBezierTo(160, 86, 148, 86)
            ..quadraticBezierTo(100, 72, 52, 86)
            ..quadraticBezierTo(40, 86, 46, 73)
            ..close(),
          _cores[Cor.amarelo]!,
        );
      case Cabeca.touca:
        final cor = p.mulher ? _cores[Cor.rosa]! : _cores[Cor.laranja]!;
        _forma(
          Path()
            ..moveTo(100 - _rx - 4, 72)
            ..quadraticBezierTo(100 - _rx, 24, 100, 24)
            ..quadraticBezierTo(100 + _rx, 24, 100 + _rx + 4, 72)
            ..close(),
          cor,
        );
        _forma(
          Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(100 - _rx - 9, 58, 100 + _rx + 9, 79), const Radius.circular(10))),
          Colors.white,
        );
        for (var x = 100 - _rx + 4; x < 100 + _rx; x += 13) {
          _canvas.drawLine(Offset(x, 63), Offset(x, 74), _traco(3, tinta.withValues(alpha: 0.3)));
        }
        _forma(_nuvem(const Offset(100, 20), 8, 7, 7, 5), Colors.white);
      case Cabeca.palha:
        const palha = Color(0xFFF2C65B);
        _forma(
          Path()
            ..moveTo(62, 64)
            ..quadraticBezierTo(62, 22, 84, 24)
            ..quadraticBezierTo(100, 32, 116, 24)
            ..quadraticBezierTo(138, 22, 138, 64)
            ..close(),
          palha,
        );
        _forma(
          Path()
            ..moveTo(61, 52)
            ..quadraticBezierTo(100, 60, 139, 52)
            ..lineTo(140, 66)
            ..lineTo(60, 66)
            ..close(),
          _cores[Cor.vermelho]!,
        );
        _forma(
          Path()
            ..moveTo(28, 62)
            ..quadraticBezierTo(100, 72, 172, 62)
            ..quadraticBezierTo(166, 84, 100, 82)
            ..quadraticBezierTo(34, 84, 28, 62)
            ..close(),
          palha,
        );
      case Cabeca.cartola:
        _forma(
          Path()
            ..moveTo(68, 62)
            ..lineTo(62, 9)
            ..quadraticBezierTo(100, 3, 138, 9)
            ..lineTo(132, 62)
            ..close(),
          const Color(0xFF3B3542),
        );
        _forma(
          Path()
            ..moveTo(66, 46)
            ..quadraticBezierTo(100, 52, 134, 46)
            ..lineTo(132, 62)
            ..lineTo(68, 62)
            ..close(),
          _cores[Cor.vermelho]!,
        );
        _forma(Path()..addOval(Rect.fromCenter(center: const Offset(100, 65), width: 122, height: 19)), const Color(0xFF3B3542));
      case Cabeca.chef:
        _forma(_nuvem(const Offset(100, 32), 34, 12, 8, 14), Colors.white);
        _forma(
          Path()
            ..moveTo(100 - _rx + 4, 46)
            ..lineTo(100 + _rx - 4, 46)
            ..lineTo(100 + _rx - 1, 74)
            ..quadraticBezierTo(100, 64, 100 - _rx + 1, 74)
            ..close(),
          Colors.white,
        );
        for (final x in [80.0, 100.0, 120.0]) {
          _canvas.drawLine(Offset(x, 51), Offset(x, 61), _traco(3, tinta.withValues(alpha: 0.3)));
        }
      case Cabeca.coroa:
        _forma(
          Path()
            ..moveTo(62, 58)
            ..lineTo(54, 20)
            ..lineTo(76, 36)
            ..lineTo(100, 10)
            ..lineTo(124, 36)
            ..lineTo(146, 20)
            ..lineTo(138, 58)
            ..quadraticBezierTo(100, 48, 62, 58)
            ..close(),
          _cores[Cor.amarelo]!,
        );
        _bola(const Offset(100, 38), 6, _cores[Cor.vermelho]!, 3);
        _bola(const Offset(76, 45), 4, _cores[Cor.azul]!, 3);
        _bola(const Offset(124, 45), 4, _cores[Cor.azul]!, 3);
      case Cabeca.fone:
        final arco = Rect.fromCenter(center: const Offset(100, 92), width: (_rx + 9) * 2, height: 118);
        _canvas.drawArc(arco, pi, pi, false, _traco(14));
        _canvas.drawArc(arco, pi, pi, false, _traco(6.5, _cores[Cor.verde]!));
        for (final l in [-1, 1]) {
          _forma(
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                  Rect.fromCenter(center: Offset(100 + l * (_rx + 6), 101), width: 21, height: 36), const Radius.circular(9))),
            _cores[Cor.verde]!,
          );
        }
      case Cabeca.faixa:
        final faixa = Path()
          ..moveTo(30, 66)
          ..quadraticBezierTo(100, 50, 170, 66)
          ..lineTo(170, 83)
          ..quadraticBezierTo(100, 64, 30, 83)
          ..close();
        final maior = Path()
          ..addOval(Rect.fromCenter(center: _c.translate(0, -1), width: (_rx + 6) * 2, height: (_ry + 6) * 2));
        final cor = p.cor == Cor.vermelho ? _cores[Cor.amarelo]! : _cores[Cor.vermelho]!;
        _forma(Path.combine(PathOperation.intersect, maior, faixa), cor);
      case Cabeca.laco:
        const c = Offset(132, 48);
        for (final l in [-1, 1]) {
          _forma(
            Path()
              ..moveTo(c.dx, c.dy)
              ..quadraticBezierTo(c.dx + l * 10, c.dy - 20, c.dx + l * 25, c.dy - 13)
              ..quadraticBezierTo(c.dx + l * 30, c.dy, c.dx + l * 25, c.dy + 13)
              ..quadraticBezierTo(c.dx + l * 10, c.dy + 16, c.dx, c.dy)
              ..close(),
            _cores[Cor.vermelho]!,
          );
        }
        _bola(c, 6.5, _cores[Cor.vermelho]!);
      case Cabeca.flor:
        const c = Offset(142, 60);
        for (var i = 0; i < 5; i++) {
          final a = i * 2 * pi / 5 - pi / 2;
          _bola(c + Offset(cos(a) * 11, sin(a) * 11), 8.5, const Color(0xFFFF5C93), 3.5);
        }
        _bola(c, 6.5, _cores[Cor.amarelo]!, 3.5);
    }
  }
}

/// O rosto recortado, do jeito que aparece na figurinha.
class RetratoPainter extends CustomPainter {
  const RetratoPainter(this.p, {this.pose = const Pose()});

  final Personagem p;
  final Pose pose;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = fundos[p.fundo]);
    final esc = max(size.width / recorteFigurinha.width, size.height / recorteFigurinha.height);
    canvas.translate((size.width - recorteFigurinha.width * esc) / 2, 0);
    canvas.scale(esc);
    canvas.translate(-recorteFigurinha.left, -recorteFigurinha.top);
    Boneco(p, pose: pose).pintar(canvas);
  }

  @override
  bool shouldRepaint(RetratoPainter oldDelegate) => oldDelegate.p != p || oldDelegate.pose != pose;
}
