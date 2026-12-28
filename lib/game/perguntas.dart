import 'personagens.dart';

class Pergunta {
  const Pergunta(this.id, this.grupo, this.texto, this.teste);

  /// Vai pela rede: não mude o id de uma pergunta que já existe.
  final String id;
  final String grupo;
  final String texto;
  final bool Function(Personagem) teste;
}

bool _temCabelo(Personagem p) => p.cabelo != Cabelo.careca;

const _chapeus = {Cabeca.bone, Cabeca.touca, Cabeca.palha, Cabeca.cartola, Cabeca.chef, Cabeca.coroa};
const _coloridos = {CorCabelo.azul, CorCabelo.rosa, CorCabelo.verde, CorCabelo.roxo};

final perguntas = <Pergunta>[
  Pergunta('mulher', 'Pessoa', 'É mulher?', (p) => p.mulher),

  Pergunta('cab_preto', 'Cabelo', 'Tem cabelo preto?', (p) => _temCabelo(p) && p.corCabelo == CorCabelo.preto),
  Pergunta('cab_castanho', 'Cabelo', 'Tem cabelo castanho?', (p) => _temCabelo(p) && p.corCabelo == CorCabelo.castanho),
  Pergunta('cab_loiro', 'Cabelo', 'Tem cabelo loiro?', (p) => _temCabelo(p) && p.corCabelo == CorCabelo.loiro),
  Pergunta('cab_ruivo', 'Cabelo', 'Tem cabelo ruivo?', (p) => _temCabelo(p) && p.corCabelo == CorCabelo.ruivo),
  Pergunta('cab_branco', 'Cabelo', 'Tem cabelo branco?', (p) => _temCabelo(p) && p.corCabelo == CorCabelo.branco),
  Pergunta('cab_colorido', 'Cabelo', 'Tem cabelo pintado de cor diferente?', (p) => _temCabelo(p) && _coloridos.contains(p.corCabelo)),
  Pergunta('careca', 'Cabelo', 'É careca no topo da cabeça?', (p) => p.cabelo == Cabelo.careca || p.cabelo == Cabelo.calvo),
  Pergunta('solto', 'Cabelo', 'Tem cabelo comprido e solto?', (p) => p.cabelo == Cabelo.liso || p.cabelo == Cabelo.ondulado),
  Pergunta('preso', 'Cabelo', 'Está com o cabelo preso?', (p) => const {Cabelo.coque, Cabelo.rabo, Cabelo.trancas, Cabelo.marias}.contains(p.cabelo)),
  Pergunta('crespo', 'Cabelo', 'Tem cabelo crespo ou cacheado?', (p) => p.cabelo == Cabelo.black || p.cabelo == Cabelo.cachos),
  Pergunta('arrepiado', 'Cabelo', 'Tem cabelo em pé?', (p) => const {Cabelo.topete, Cabelo.espetado, Cabelo.moicano}.contains(p.cabelo)),

  Pergunta('oculos', 'Rosto', 'Usa óculos?', (p) => p.oculos != Oculos.nenhum),
  Pergunta('escuros', 'Rosto', 'Usa óculos escuros?', (p) => p.oculos == Oculos.escuro),
  Pergunta('bigode', 'Rosto', 'Tem só bigode?', (p) => p.pelo == Pelo.bigode),
  Pergunta('barba', 'Rosto', 'Tem barba ou cavanhaque?', (p) => p.pelo == Pelo.barba || p.pelo == Pelo.cavanhaque),
  Pergunta('narigao', 'Rosto', 'Tem narigão?', (p) => p.nariz != Nariz.pequeno),
  Pergunta('sardas', 'Rosto', 'Tem sardas?', (p) => p.sardas),
  Pergunta('corado', 'Rosto', 'Tem bochecha rosada?', (p) => p.corado),
  Pergunta('dentes', 'Rosto', 'Está mostrando os dentes?', (p) => p.boca == Boca.dentes),
  Pergunta('lingua', 'Rosto', 'Está com a língua de fora?', (p) => p.boca == Boca.lingua),
  Pergunta('serio', 'Rosto', 'Está com cara séria?', (p) => p.boca == Boca.serio),

  Pergunta('chapeu', 'Acessórios', 'Usa chapéu, boné, touca ou coroa?', (p) => _chapeus.contains(p.cabeca)),
  Pergunta('brinco', 'Acessórios', 'Usa brinco?', (p) => p.brinco),
  Pergunta('fone', 'Acessórios', 'Usa fone de ouvido?', (p) => p.cabeca == Cabeca.fone),
  Pergunta('faixa', 'Acessórios', 'Usa faixa na testa?', (p) => p.cabeca == Cabeca.faixa),
  Pergunta('enfeite', 'Acessórios', 'Tem flor ou laço no cabelo?', (p) => p.cabeca == Cabeca.flor || p.cabeca == Cabeca.laco),

  Pergunta('listrada', 'Roupa', 'A roupa é listrada?', (p) => p.roupa == Roupa.listrada),
  Pergunta('gravata', 'Roupa', 'Usa gravata, comum ou borboleta?', (p) => p.roupa == Roupa.gravata || p.roupa == Roupa.borboleta),
  Pergunta('vestido', 'Roupa', 'Usa vestido?', (p) => p.roupa == Roupa.vestido),
  Pergunta('jaqueta', 'Roupa', 'Usa jaqueta?', (p) => p.roupa == Roupa.jaqueta),
  Pergunta('vermelha', 'Roupa', 'A roupa é vermelha?', (p) => p.cor == Cor.vermelho),
  Pergunta('azul', 'Roupa', 'A roupa é azul?', (p) => p.cor == Cor.azul),
  Pergunta('amarela', 'Roupa', 'A roupa é amarela?', (p) => p.cor == Cor.amarelo),
  Pergunta('verde', 'Roupa', 'A roupa é verde?', (p) => p.cor == Cor.verde),
];

final perguntaPorId = {for (final p in perguntas) p.id: p};
