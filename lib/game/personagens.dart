import 'dart:math';

/// Traços que definem um boneco. O desenho e as perguntas do jogo saem
/// daqui, então os dois nunca discordam.
enum CorCabelo { preto, castanho, loiro, ruivo, branco, azul, rosa, verde, roxo }

enum Cabelo {
  careca,
  calvo,
  curto,
  topete,
  espetado,
  moicano,
  franja,
  chanel,
  liso,
  ondulado,
  black,
  cachos,
  coque,
  rabo,
  trancas,
  marias,
}

enum Oculos { nenhum, redondo, quadrado, escuro }

enum Cabeca { nada, bone, touca, palha, cartola, chef, coroa, fone, faixa, laco, flor }

enum Pelo { nenhum, bigode, barba, cavanhaque }

enum Boca { sorriso, dentes, serio, lingua, surpreso }

enum Nariz { pequeno, grande, batata }

enum Olho { ponto, redondo, sonolento, risonho }

enum Rosto { redondo, oval, quadrado, fino }

enum Roupa { camiseta, listrada, gravata, borboleta, macacao, moletom, regata, vestido, jaqueta }

enum Cor { vermelho, azul, amarelo, verde, roxo, rosa, laranja, branco, preto }

class Personagem {
  const Personagem(
    this.id,
    this.nome, {
    this.mulher = false,
    required this.pele,
    required this.cabelo,
    required this.corCabelo,
    this.rosto = Rosto.redondo,
    this.olho = Olho.redondo,
    this.oculos = Oculos.nenhum,
    this.cabeca = Cabeca.nada,
    this.pelo = Pelo.nenhum,
    this.boca = Boca.sorriso,
    this.nariz = Nariz.pequeno,
    this.brinco = false,
    this.sardas = false,
    this.corado = false,
    this.sobrancelhaGrossa = false,
    required this.roupa,
    required this.cor,
    this.cor2 = Cor.branco,
    required this.fundo,
  });

  final int id;
  final String nome;
  final bool mulher;

  /// 0 (mais clara) a 4 (mais escura).
  final int pele;
  final Cabelo cabelo;
  final CorCabelo corCabelo;
  final Rosto rosto;
  final Olho olho;
  final Oculos oculos;
  final Cabeca cabeca;
  final Pelo pelo;
  final Boca boca;
  final Nariz nariz;
  final bool brinco;
  final bool sardas;
  final bool corado;
  final bool sobrancelhaGrossa;
  final Roupa roupa;
  final Cor cor;
  final Cor cor2;

  /// Índice na paleta de fundos da figurinha.
  final int fundo;
}

const personagens = <Personagem>[
  Personagem(0, 'Beto', pele: 1, cabelo: Cabelo.topete, corCabelo: CorCabelo.castanho, sardas: true, boca: Boca.dentes, roupa: Roupa.listrada, cor: Cor.vermelho, fundo: 0),
  Personagem(1, 'Cida', mulher: true, pele: 2, cabelo: Cabelo.coque, corCabelo: CorCabelo.branco, oculos: Oculos.redondo, brinco: true, corado: true, roupa: Roupa.vestido, cor: Cor.roxo, fundo: 3),
  Personagem(2, 'Juca', pele: 4, cabelo: Cabelo.black, corCabelo: CorCabelo.preto, rosto: Rosto.oval, boca: Boca.dentes, roupa: Roupa.moletom, cor: Cor.amarelo, fundo: 2),
  Personagem(3, 'Nina', mulher: true, pele: 0, cabelo: Cabelo.marias, corCabelo: CorCabelo.ruivo, sardas: true, boca: Boca.lingua, roupa: Roupa.macacao, cor: Cor.azul, fundo: 4),
  Personagem(4, 'Raimundo', pele: 2, cabelo: Cabelo.calvo, corCabelo: CorCabelo.branco, rosto: Rosto.oval, olho: Olho.sonolento, pelo: Pelo.bigode, boca: Boca.serio, nariz: Nariz.grande, sobrancelhaGrossa: true, roupa: Roupa.gravata, cor: Cor.azul, cor2: Cor.vermelho, fundo: 5),
  Personagem(5, 'Tainá', mulher: true, pele: 3, cabelo: Cabelo.liso, corCabelo: CorCabelo.preto, rosto: Rosto.oval, cabeca: Cabeca.flor, brinco: true, roupa: Roupa.regata, cor: Cor.verde, fundo: 1),
  Personagem(6, 'Kenji', pele: 0, cabelo: Cabelo.espetado, corCabelo: CorCabelo.preto, olho: Olho.ponto, oculos: Oculos.quadrado, roupa: Roupa.jaqueta, cor: Cor.vermelho, fundo: 2),
  Personagem(7, 'Lorena', mulher: true, pele: 1, cabelo: Cabelo.ondulado, corCabelo: CorCabelo.loiro, rosto: Rosto.oval, oculos: Oculos.escuro, brinco: true, boca: Boca.dentes, roupa: Roupa.vestido, cor: Cor.vermelho, fundo: 1),
  Personagem(8, 'Tião', pele: 4, cabelo: Cabelo.curto, corCabelo: CorCabelo.preto, rosto: Rosto.fino, olho: Olho.risonho, cabeca: Cabeca.palha, pelo: Pelo.cavanhaque, roupa: Roupa.camiseta, cor: Cor.verde, cor2: Cor.amarelo, fundo: 4),
  Personagem(9, 'Malu', mulher: true, pele: 4, cabelo: Cabelo.trancas, corCabelo: CorCabelo.preto, cabeca: Cabeca.fone, boca: Boca.lingua, roupa: Roupa.moletom, cor: Cor.roxo, fundo: 0),
  Personagem(10, 'Vicente', pele: 0, cabelo: Cabelo.curto, corCabelo: CorCabelo.ruivo, rosto: Rosto.quadrado, cabeca: Cabeca.touca, pelo: Pelo.barba, boca: Boca.serio, roupa: Roupa.moletom, cor: Cor.verde, fundo: 3),
  Personagem(11, 'Bia', mulher: true, pele: 1, cabelo: Cabelo.chanel, corCabelo: CorCabelo.castanho, cabeca: Cabeca.laco, corado: true, roupa: Roupa.listrada, cor: Cor.azul, fundo: 5),
  Personagem(12, 'Otávio', pele: 0, cabelo: Cabelo.curto, corCabelo: CorCabelo.branco, rosto: Rosto.fino, olho: Olho.sonolento, cabeca: Cabeca.cartola, pelo: Pelo.bigode, nariz: Nariz.grande, roupa: Roupa.borboleta, cor: Cor.roxo, cor2: Cor.amarelo, fundo: 2),
  Personagem(13, 'Zezé', mulher: true, pele: 4, cabelo: Cabelo.black, corCabelo: CorCabelo.castanho, brinco: true, boca: Boca.dentes, olho: Olho.risonho, roupa: Roupa.vestido, cor: Cor.amarelo, cor2: Cor.laranja, fundo: 1),
  Personagem(14, 'Caio', pele: 2, cabelo: Cabelo.moicano, corCabelo: CorCabelo.verde, rosto: Rosto.quadrado, brinco: true, boca: Boca.serio, sobrancelhaGrossa: true, roupa: Roupa.regata, cor: Cor.preto, fundo: 0),
  Personagem(15, 'Yasmin', mulher: true, pele: 2, cabelo: Cabelo.rabo, corCabelo: CorCabelo.castanho, rosto: Rosto.oval, cabeca: Cabeca.faixa, roupa: Roupa.regata, cor: Cor.azul, fundo: 4),
  Personagem(16, 'Nonato', pele: 3, cabelo: Cabelo.curto, corCabelo: CorCabelo.preto, cabeca: Cabeca.chef, pelo: Pelo.bigode, nariz: Nariz.batata, corado: true, olho: Olho.risonho, roupa: Roupa.borboleta, cor: Cor.branco, cor2: Cor.vermelho, fundo: 3),
  Personagem(17, 'Íris', mulher: true, pele: 0, cabelo: Cabelo.liso, corCabelo: CorCabelo.azul, rosto: Rosto.fino, oculos: Oculos.quadrado, boca: Boca.serio, olho: Olho.sonolento, roupa: Roupa.jaqueta, cor: Cor.amarelo, fundo: 5),
  Personagem(18, 'Davi', pele: 4, cabelo: Cabelo.cachos, corCabelo: CorCabelo.preto, oculos: Oculos.redondo, roupa: Roupa.macacao, cor: Cor.vermelho, fundo: 1),
  Personagem(19, 'Olga', mulher: true, pele: 0, cabelo: Cabelo.ondulado, corCabelo: CorCabelo.branco, cabeca: Cabeca.coroa, brinco: true, nariz: Nariz.batata, boca: Boca.serio, roupa: Roupa.vestido, cor: Cor.azul, fundo: 2),
  Personagem(20, 'Gil', pele: 4, cabelo: Cabelo.careca, corCabelo: CorCabelo.preto, rosto: Rosto.quadrado, oculos: Oculos.escuro, pelo: Pelo.barba, brinco: true, boca: Boca.serio, roupa: Roupa.jaqueta, cor: Cor.preto, fundo: 4),
  Personagem(21, 'Pilar', mulher: true, pele: 0, cabelo: Cabelo.cachos, corCabelo: CorCabelo.ruivo, sardas: true, boca: Boca.dentes, roupa: Roupa.gravata, cor: Cor.verde, cor2: Cor.amarelo, fundo: 3),
  Personagem(22, 'Nando', pele: 1, cabelo: Cabelo.curto, corCabelo: CorCabelo.loiro, cabeca: Cabeca.bone, corado: true, roupa: Roupa.camiseta, cor: Cor.vermelho, cor2: Cor.amarelo, fundo: 1),
  Personagem(23, 'Kaori', mulher: true, pele: 0, cabelo: Cabelo.coque, corCabelo: CorCabelo.preto, olho: Olho.ponto, boca: Boca.surpreso, corado: true, roupa: Roupa.moletom, cor: Cor.vermelho, fundo: 5),
  Personagem(24, 'Ramon', pele: 3, cabelo: Cabelo.topete, corCabelo: CorCabelo.preto, rosto: Rosto.oval, oculos: Oculos.escuro, pelo: Pelo.cavanhaque, boca: Boca.dentes, roupa: Roupa.jaqueta, cor: Cor.azul, fundo: 0),
  Personagem(25, 'Duda', mulher: true, pele: 3, cabelo: Cabelo.chanel, corCabelo: CorCabelo.rosa, cabeca: Cabeca.fone, boca: Boca.lingua, roupa: Roupa.listrada, cor: Cor.amarelo, cor2: Cor.preto, fundo: 2),
  Personagem(26, 'Padilha', pele: 1, cabelo: Cabelo.calvo, corCabelo: CorCabelo.ruivo, oculos: Oculos.quadrado, pelo: Pelo.barba, nariz: Nariz.grande, roupa: Roupa.gravata, cor: Cor.vermelho, cor2: Cor.preto, fundo: 4),
  Personagem(27, 'Janaína', mulher: true, pele: 4, cabelo: Cabelo.coque, corCabelo: CorCabelo.preto, rosto: Rosto.oval, cabeca: Cabeca.faixa, brinco: true, boca: Boca.serio, roupa: Roupa.camiseta, cor: Cor.verde, fundo: 5),
  Personagem(28, 'Enzo', pele: 1, cabelo: Cabelo.franja, corCabelo: CorCabelo.castanho, boca: Boca.lingua, corado: true, roupa: Roupa.camiseta, cor: Cor.azul, cor2: Cor.amarelo, fundo: 3),
  Personagem(29, 'Rosa', mulher: true, pele: 1, cabelo: Cabelo.trancas, corCabelo: CorCabelo.loiro, cabeca: Cabeca.palha, sardas: true, roupa: Roupa.macacao, cor: Cor.verde, fundo: 0),
  Personagem(30, 'Baltazar', pele: 4, cabelo: Cabelo.cachos, corCabelo: CorCabelo.branco, cabeca: Cabeca.coroa, pelo: Pelo.bigode, sobrancelhaGrossa: true, roupa: Roupa.borboleta, cor: Cor.vermelho, cor2: Cor.amarelo, fundo: 1),
  Personagem(31, 'Lia', mulher: true, pele: 3, cabelo: Cabelo.curto, corCabelo: CorCabelo.castanho, oculos: Oculos.redondo, brinco: true, boca: Boca.surpreso, roupa: Roupa.listrada, cor: Cor.verde, fundo: 4),
  Personagem(32, 'Ícaro', pele: 2, cabelo: Cabelo.liso, corCabelo: CorCabelo.castanho, rosto: Rosto.oval, cabeca: Cabeca.faixa, pelo: Pelo.barba, olho: Olho.risonho, roupa: Roupa.regata, cor: Cor.amarelo, fundo: 5),
  Personagem(33, 'Moema', mulher: true, pele: 3, cabelo: Cabelo.rabo, corCabelo: CorCabelo.preto, oculos: Oculos.quadrado, nariz: Nariz.grande, boca: Boca.dentes, roupa: Roupa.jaqueta, cor: Cor.vermelho, fundo: 3),
  Personagem(34, 'Tobias', pele: 0, cabelo: Cabelo.espetado, corCabelo: CorCabelo.loiro, rosto: Rosto.fino, sardas: true, boca: Boca.surpreso, nariz: Nariz.batata, roupa: Roupa.moletom, cor: Cor.azul, fundo: 2),
  Personagem(35, 'Carmem', mulher: true, pele: 2, cabelo: Cabelo.black, corCabelo: CorCabelo.ruivo, oculos: Oculos.escuro, cabeca: Cabeca.flor, brinco: true, roupa: Roupa.vestido, cor: Cor.verde, fundo: 0),
  Personagem(36, 'Abílio', pele: 1, cabelo: Cabelo.careca, corCabelo: CorCabelo.castanho, oculos: Oculos.redondo, sobrancelhaGrossa: true, corado: true, roupa: Roupa.borboleta, cor: Cor.azul, cor2: Cor.vermelho, fundo: 1),
  Personagem(37, 'Luna', mulher: true, pele: 3, cabelo: Cabelo.moicano, corCabelo: CorCabelo.roxo, brinco: true, boca: Boca.lingua, olho: Olho.sonolento, roupa: Roupa.jaqueta, cor: Cor.preto, fundo: 2),
  Personagem(38, 'Zeca', pele: 3, cabelo: Cabelo.cachos, corCabelo: CorCabelo.loiro, cabeca: Cabeca.fone, boca: Boca.dentes, nariz: Nariz.batata, roupa: Roupa.listrada, cor: Cor.roxo, fundo: 4),
  Personagem(39, 'Nair', mulher: true, pele: 4, cabelo: Cabelo.chanel, corCabelo: CorCabelo.branco, oculos: Oculos.quadrado, cabeca: Cabeca.touca, corado: true, roupa: Roupa.camiseta, cor: Cor.amarelo, cor2: Cor.vermelho, fundo: 5),
];

const tamanhoTabuleiro = 25;

/// Sorteia as 25 figurinhas da rodada, com homens e mulheres equilibrados
/// para que nenhuma pergunta única resolva o jogo.
List<int> sortearTabuleiro(Random rnd) {
  final mulheres = [for (final p in personagens) if (p.mulher) p.id]..shuffle(rnd);
  final homens = [for (final p in personagens) if (!p.mulher) p.id]..shuffle(rnd);
  final nMulheres = 12 + rnd.nextInt(2);
  return [
    ...mulheres.take(nMulheres),
    ...homens.take(tamanhoTabuleiro - nMulheres),
  ]..shuffle(rnd);
}
