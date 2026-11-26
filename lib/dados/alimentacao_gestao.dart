import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Alimentação escolar (TR do PE 056/2026, itens 910 a 941): produtos com
// informação nutricional, tipos de receita, receitas com cálculo
// nutricional e custo, cardápios com cálculo por dia e por refeição,
// comparação com os valores de referência do PNAE e estoque com entradas,
// saídas e alertas.
//
// Composição por 100 g: TACO 4ª ed. (NEPA/UNICAMP, 2011), Tabela 1.
// Referência por refeição: Res. CD/FNDE 6/2020, Anexo IV, na redação da
// Res. CD/FNDE 20/2020. Preços, estoques e validades são fictícios.

class Nutrientes {
  const Nutrientes({
    this.kcal = 0,
    this.proteina = 0,
    this.lipidio = 0,
    this.carboidrato = 0,
    this.fibra = 0,
    this.calcio = 0,
    this.ferro = 0,
    this.sodio = 0,
    this.vitaminaC = 0,
  });
  final double kcal;
  final double proteina;
  final double lipidio;
  final double carboidrato;
  final double fibra;

  /// mg.
  final double calcio;
  final double ferro;
  final double sodio;
  final double vitaminaC;

  Nutrientes operator +(Nutrientes o) => Nutrientes(
    kcal: kcal + o.kcal,
    proteina: proteina + o.proteina,
    lipidio: lipidio + o.lipidio,
    carboidrato: carboidrato + o.carboidrato,
    fibra: fibra + o.fibra,
    calcio: calcio + o.calcio,
    ferro: ferro + o.ferro,
    sodio: sodio + o.sodio,
    vitaminaC: vitaminaC + o.vitaminaC,
  );

  Nutrientes vezes(double f) => Nutrientes(
    kcal: kcal * f,
    proteina: proteina * f,
    lipidio: lipidio * f,
    carboidrato: carboidrato * f,
    fibra: fibra * f,
    calcio: calcio * f,
    ferro: ferro * f,
    sodio: sodio * f,
    vitaminaC: vitaminaC * f,
  );

  static const rotulos = [
    'Energia (kcal)',
    'Proteínas (g)',
    'Lipídios (g)',
    'Carboidratos (g)',
    'Fibras (g)',
    'Cálcio (mg)',
    'Ferro (mg)',
    'Sódio (mg)',
    'Vitamina C (mg)',
  ];
  List<double> get valores => [
    kcal,
    proteina,
    lipidio,
    carboidrato,
    fibra,
    calcio,
    ferro,
    sodio,
    vitaminaC,
  ];
}

class ProdutoAlimento {
  const ProdutoAlimento({
    required this.codigo,
    required this.nome,
    required this.unidade,
    required this.tipo,
    required this.embalagem,
    required this.valor,
    required this.por100g,
    this.perecivel = false,
    this.validade,
    this.estoque = 0,
    this.estoqueMinimo = 0,
  });

  /// Código próprio da contratante.
  final String codigo;
  final String nome;
  final String unidade;
  final String tipo;
  final String embalagem;

  /// R$ por unidade (kg ou L).
  final double valor;
  final Nutrientes por100g;
  final bool perecivel;
  final DateTime? validade;

  /// Na unidade do produto.
  final double estoque;
  final double estoqueMinimo;

  ProdutoAlimento comEstoque(double e) => ProdutoAlimento(
    codigo: codigo,
    nome: nome,
    unidade: unidade,
    tipo: tipo,
    embalagem: embalagem,
    valor: valor,
    por100g: por100g,
    perecivel: perecivel,
    validade: validade,
    estoque: e,
    estoqueMinimo: estoqueMinimo,
  );
}

class Receita {
  const Receita({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.ingredientes,
    this.modoPreparo = '',
    this.escolaId,
  });
  final String id;
  final String nome;
  final String tipo;

  /// código do produto → gramas por porção.
  final Map<String, double> ingredientes;
  final String modoPreparo;

  /// null: receita da rede (todas as unidades).
  final String? escolaId;
}

/// Item de um dia do cardápio: receita ou produto complementar (924).
class ItemCardapio {
  const ItemCardapio(
    this.refeicao, {
    this.receitaId,
    this.produto,
    this.gramas = 0,
  });
  final String refeicao;
  final String? receitaId;
  final String? produto;
  final double gramas;
}

class Cardapio {
  const Cardapio({
    required this.id,
    required this.nome,
    required this.responsavel,
    required this.inicio,
    required this.fim,
    required this.semanas,
    required this.alunos,
    required this.faixa,
    required this.dias,
    this.observacoes = '',
  });
  final String id;
  final String nome;

  /// Nutricionista responsável técnica (Lei 11.947/2009, art. 12).
  final String responsavel;
  final DateTime inicio;
  final DateTime fim;
  final int semanas;
  final int alunos;
  final String faixa;

  /// Dias da semana do ciclo, cada um com os itens servidos.
  final List<List<ItemCardapio>> dias;
  final String observacoes;
}

/// Valores de referência por refeição — Res. CD/FNDE 20/2020, Anexo IV:
/// (kcal, carboidrato g, proteína g, lipídio g) com faixas mín–máx.
const referenciaPnae =
    <
      String,
      Map<int, (double, (double, double), (double, double), (double, double))>
    >{
      'Pré-escola (4 a 5 anos)': {
        20: (270, (37, 44), (7, 10), (8, 11)),
        30: (405, (56, 66), (10, 15), (11, 16)),
      },
      'Ensino fundamental (6 a 10 anos)': {
        20: (329, (45, 53), (8, 12), (9, 13)),
        30: (493, (68, 80), (12, 18), (14, 19)),
      },
      'Ensino fundamental (11 a 15 anos)': {
        20: (473, (65, 77), (12, 18), (13, 18)),
        30: (710, (98, 115), (18, 27), (20, 28)),
      },
      'Ensino médio (16 a 18 anos)': {
        20: (543, (75, 88), (14, 20), (15, 21)),
        30: (815, (112, 132), (20, 31), (23, 32)),
      },
    };

enum DestinoSaida {
  unidade('Unidade escolar'),
  departamento('Departamento'),
  cozinhaPiloto('Cozinha piloto'),
  vencimento('Descarte por vencimento');

  const DestinoSaida(this.rotulo);
  final String rotulo;
}

class MovimentoEstoque {
  const MovimentoEstoque({
    required this.produto,
    required this.quantidade,
    required this.em,
    required this.usuario,
    this.destino,
    this.destinoNome = '',
    this.validade,
  });
  final String produto;

  /// Positiva: entrada; negativa: saída.
  final double quantidade;
  final DateTime em;
  final String usuario;
  final DestinoSaida? destino;
  final String destinoNome;
  final DateTime? validade;
}

class EstadoAlimentacao {
  const EstadoAlimentacao({
    this.produtos = const [],
    this.tipos = const [],
    this.receitas = const [],
    this.cardapios = const [],
    this.movimentos = const [],
  });
  final List<ProdutoAlimento> produtos;
  final List<String> tipos;
  final List<Receita> receitas;
  final List<Cardapio> cardapios;
  final List<MovimentoEstoque> movimentos;

  ProdutoAlimento? produto(String c) =>
      produtos.where((p) => p.codigo == c).firstOrNull;
  Receita? receita(String id) => receitas.where((r) => r.id == id).firstOrNull;

  /// Nutrientes e custo de uma porção da receita.
  ({Nutrientes n, double custo}) porcao(Receita r) {
    var n = const Nutrientes();
    var c = 0.0;
    for (final MapEntry(key: cod, value: g) in r.ingredientes.entries) {
      final p = produto(cod);
      if (p == null) continue;
      n = n + p.por100g.vezes(g / 100);
      c += p.valor * g / 1000;
    }
    return (n: n, custo: c);
  }

  ({Nutrientes n, double custo}) item(ItemCardapio i) {
    if (i.receitaId != null) {
      final r = receita(i.receitaId!);
      return r == null ? (n: const Nutrientes(), custo: 0.0) : porcao(r);
    }
    final p = i.produto == null ? null : produto(i.produto!);
    return p == null
        ? (n: const Nutrientes(), custo: 0.0)
        : (
            n: p.por100g.vezes(i.gramas / 100),
            custo: p.valor * i.gramas / 1000,
          );
  }

  ({Nutrientes n, double custo}) dia(List<ItemCardapio> d) {
    var n = const Nutrientes();
    var c = 0.0;
    for (final i in d) {
      final x = item(i);
      n = n + x.n;
      c += x.custo;
    }
    return (n: n, custo: c);
  }

  /// Médias diárias por aluno e custos semanal e total do cardápio (921).
  ({Nutrientes media, double diario, double semanal, double total}) resumo(
    Cardapio c,
  ) {
    if (c.dias.isEmpty) {
      return (media: const Nutrientes(), diario: 0, semanal: 0, total: 0);
    }
    var n = const Nutrientes();
    var custo = 0.0;
    for (final d in c.dias) {
      final x = dia(d);
      n = n + x.n;
      custo += x.custo;
    }
    final diario = custo / c.dias.length;
    return (
      media: n.vezes(1 / c.dias.length),
      diario: diario,
      semanal: custo * c.alunos,
      total: custo * c.alunos * c.semanas,
    );
  }

  EstadoAlimentacao copiar({
    List<ProdutoAlimento>? produtos,
    List<String>? tipos,
    List<Receita>? receitas,
    List<Cardapio>? cardapios,
    List<MovimentoEstoque>? movimentos,
  }) => EstadoAlimentacao(
    produtos: produtos ?? this.produtos,
    tipos: tipos ?? this.tipos,
    receitas: receitas ?? this.receitas,
    cardapios: cardapios ?? this.cardapios,
    movimentos: movimentos ?? this.movimentos,
  );
}

class AlimentacaoNotifier extends Notifier<EstadoAlimentacao> {
  @override
  EstadoAlimentacao build() {
    final h = ref.read(hojeGestaoProvider);
    // TACO 4ª ed., por 100 g (Tr e NA lidos como 0)
    const arroz = Nutrientes(
      kcal: 128,
      proteina: 2.5,
      lipidio: 0.2,
      carboidrato: 28.1,
      fibra: 1.6,
      calcio: 4,
      ferro: 0.1,
      sodio: 1,
    );
    const feijao = Nutrientes(
      kcal: 76,
      proteina: 4.8,
      lipidio: 0.5,
      carboidrato: 13.6,
      fibra: 8.5,
      calcio: 27,
      ferro: 1.3,
      sodio: 2,
    );
    const frango = Nutrientes(
      kcal: 163,
      proteina: 31.5,
      lipidio: 3.2,
      calcio: 6,
      ferro: 0.3,
      sodio: 36,
    );
    const carne = Nutrientes(
      kcal: 212,
      proteina: 26.7,
      lipidio: 10.9,
      calcio: 4,
      ferro: 2.7,
      sodio: 52,
    );
    const cenoura = Nutrientes(
      kcal: 30,
      proteina: 0.8,
      lipidio: 0.2,
      carboidrato: 6.7,
      fibra: 2.6,
      calcio: 26,
      ferro: 0.1,
      sodio: 8,
    );
    const abobora = Nutrientes(
      kcal: 48,
      proteina: 1.4,
      lipidio: 0.7,
      carboidrato: 10.8,
      fibra: 2.5,
      calcio: 8,
      ferro: 0.3,
      sodio: 1,
      vitaminaC: 7.5,
    );
    const alface = Nutrientes(
      kcal: 11,
      proteina: 1.3,
      lipidio: 0.2,
      carboidrato: 1.7,
      fibra: 1.8,
      calcio: 38,
      ferro: 0.4,
      sodio: 3,
      vitaminaC: 15.6,
    );
    const tomate = Nutrientes(
      kcal: 15,
      proteina: 1.1,
      lipidio: 0.2,
      carboidrato: 3.1,
      fibra: 1.2,
      calcio: 7,
      ferro: 0.2,
      sodio: 1,
      vitaminaC: 21.2,
    );
    const banana = Nutrientes(
      kcal: 98,
      proteina: 1.3,
      lipidio: 0.1,
      carboidrato: 26,
      fibra: 2,
      calcio: 8,
      ferro: 0.4,
      vitaminaC: 21.6,
    );
    const laranja = Nutrientes(
      kcal: 37,
      proteina: 1,
      lipidio: 0.1,
      carboidrato: 8.9,
      fibra: 0.8,
      calcio: 22,
      ferro: 0.1,
      vitaminaC: 53.7,
    );
    const macarrao = Nutrientes(
      kcal: 371,
      proteina: 10,
      lipidio: 1.3,
      carboidrato: 77.9,
      fibra: 2.9,
      calcio: 17,
      ferro: 0.9,
      sodio: 7,
    );
    const ovo = Nutrientes(
      kcal: 146,
      proteina: 13.3,
      lipidio: 9.5,
      carboidrato: 0.6,
      calcio: 49,
      ferro: 1.5,
      sodio: 146,
    );
    const oleo = Nutrientes(kcal: 884, lipidio: 100);
    // NaCl: 22,99 / 58,44 = 39,3% de sódio
    const sal = Nutrientes(sodio: 39340);
    ProdutoAlimento p(
      String c,
      String n,
      Nutrientes x,
      double valor, {
      String tipo = 'Gênero',
      bool perecivel = false,
      double estoque = 50,
      double minimo = 20,
      int validadeDias = 180,
    }) => ProdutoAlimento(
      codigo: c,
      nome: n,
      unidade: 'kg',
      tipo: tipo,
      embalagem: perecivel ? 'Caixa/kg' : 'Pacote 5 kg',
      valor: valor,
      por100g: x,
      perecivel: perecivel,
      validade: h.add(Duration(days: validadeDias)),
      estoque: estoque,
      estoqueMinimo: minimo,
    );
    return EstadoAlimentacao(
      produtos: [
        p('AL001', 'Arroz tipo 1 (cozido)', arroz, 6.5),
        p('AL002', 'Feijão carioca (cozido)', feijao, 8.9),
        p(
          'AL003',
          'Peito de frango sem pele (cozido)',
          frango,
          21,
          tipo: 'Proteína',
          perecivel: true,
          estoque: 18,
          minimo: 20,
          validadeDias: 60,
        ),
        p(
          'AL004',
          'Carne bovina, acém moído (cozido)',
          carne,
          34,
          tipo: 'Proteína',
          perecivel: true,
          estoque: 25,
          validadeDias: 60,
        ),
        p(
          'AL005',
          'Cenoura (cozida)',
          cenoura,
          5.2,
          tipo: 'Hortaliça',
          perecivel: true,
          estoque: 15,
          minimo: 10,
          validadeDias: 10,
        ),
        p(
          'AL006',
          'Abóbora cabotiá (cozida)',
          abobora,
          4.8,
          tipo: 'Hortaliça',
          perecivel: true,
          estoque: 12,
          minimo: 10,
          validadeDias: 12,
        ),
        p(
          'AL007',
          'Alface crespa (crua)',
          alface,
          9,
          tipo: 'Hortaliça',
          perecivel: true,
          estoque: 6,
          minimo: 5,
          validadeDias: 4,
        ),
        p(
          'AL008',
          'Tomate com semente (cru)',
          tomate,
          7.5,
          tipo: 'Hortaliça',
          perecivel: true,
          estoque: 10,
          minimo: 8,
          validadeDias: 7,
        ),
        p(
          'AL009',
          'Banana prata (crua)',
          banana,
          6.2,
          tipo: 'Fruta',
          perecivel: true,
          estoque: 30,
          minimo: 15,
          validadeDias: 6,
        ),
        p(
          'AL010',
          'Laranja pera (crua)',
          laranja,
          3.9,
          tipo: 'Fruta',
          perecivel: true,
          estoque: 40,
          minimo: 15,
          validadeDias: 15,
        ),
        p('AL011', 'Macarrão de trigo (cru)', macarrao, 7.8),
        p(
          'AL012',
          'Ovo de galinha (cozido)',
          ovo,
          14,
          tipo: 'Proteína',
          perecivel: true,
          estoque: 20,
          minimo: 10,
          validadeDias: 25,
        ),
        p('AL013', 'Óleo de soja', oleo, 8.4, estoque: 40, minimo: 10),
        p(
          'AL014',
          'Sal refinado',
          sal,
          2.2,
          estoque: 10,
          minimo: 3,
          validadeDias: 720,
        ),
      ],
      tipos: const [
        'Prato principal',
        'Guarnição',
        'Salada',
        'Sobremesa',
        'Lanche',
      ],
      receitas: const [
        Receita(
          id: 'rc-1',
          nome: 'Arroz com feijão',
          tipo: 'Prato principal',
          ingredientes: {'AL001': 90, 'AL002': 70, 'AL013': 3, 'AL014': 0.8},
          modoPreparo: 'Refogar o arroz no óleo, cozinhar em água com sal. Feijão cozido em panela de pressão e temperado.',
        ),
        Receita(
          id: 'rc-2',
          nome: 'Frango ensopado com cenoura',
          tipo: 'Prato principal',
          ingredientes: {'AL003': 60, 'AL005': 30, 'AL013': 2, 'AL014': 0.4},
          modoPreparo:
              'Cozinhar o frango em cubos com cenoura e temperos naturais.',
        ),
        Receita(
          id: 'rc-3',
          nome: 'Salada de alface e tomate',
          tipo: 'Salada',
          ingredientes: {'AL007': 20, 'AL008': 30},
          modoPreparo:
              'Higienizar as folhas (solução clorada), picar e servir.',
        ),
        Receita(
          id: 'rc-4',
          nome: 'Macarronada à bolonhesa',
          tipo: 'Prato principal',
          ingredientes: {
            'AL011': 50,
            'AL004': 50,
            'AL008': 30,
            'AL013': 2,
            'AL014': 0.6,
          },
          modoPreparo:
              'Molho de tomate com carne moída; macarrão cozido al dente.',
        ),
        Receita(
          id: 'rc-5',
          nome: 'Abóbora refogada',
          tipo: 'Guarnição',
          ingredientes: {'AL006': 50, 'AL013': 1, 'AL014': 0.2},
          modoPreparo: 'Refogar a abóbora em cubos.',
        ),
      ],
      cardapios: [
        Cardapio(
          id: 'cd-1',
          nome: 'Cardápio de exemplo — Ensino fundamental, período parcial',
          responsavel: 'Nutricionista RT (exemplo)',
          inicio: DateTime(h.year, h.month),
          fim: DateTime(h.year, h.month + 1, 0),
          semanas: 4,
          alunos: 420,
          faixa: 'Ensino fundamental (6 a 10 anos)',
          dias: const [
            [
              ItemCardapio('Almoço', receitaId: 'rc-1'),
              ItemCardapio('Almoço', receitaId: 'rc-2'),
              ItemCardapio('Almoço', receitaId: 'rc-3'),
              ItemCardapio('Sobremesa', produto: 'AL009', gramas: 80),
            ],
            [
              ItemCardapio('Almoço', receitaId: 'rc-4'),
              ItemCardapio('Almoço', receitaId: 'rc-3'),
              ItemCardapio('Sobremesa', produto: 'AL010', gramas: 120),
            ],
            [
              ItemCardapio('Almoço', receitaId: 'rc-1'),
              ItemCardapio('Almoço', produto: 'AL012', gramas: 50),
              ItemCardapio('Almoço', receitaId: 'rc-5'),
              ItemCardapio('Sobremesa', produto: 'AL009', gramas: 80),
            ],
            [
              ItemCardapio('Almoço', receitaId: 'rc-1'),
              ItemCardapio('Almoço', receitaId: 'rc-2'),
              ItemCardapio('Almoço', receitaId: 'rc-3'),
            ],
            [
              ItemCardapio('Almoço', receitaId: 'rc-4'),
              ItemCardapio('Almoço', receitaId: 'rc-5'),
              ItemCardapio('Sobremesa', produto: 'AL010', gramas: 120),
            ],
          ],
        ),
      ],
    );
  }

  String get _u => ref.read(usuarioGestaoProvider).nome;

  /// Unicidade por nome e por código (918). [codigoAnterior] nulo: produto
  /// novo; senão, edição do produto que tinha esse código.
  String? salvarProduto(ProdutoAlimento p, {String? codigoAnterior}) {
    if (p.codigo.trim().isEmpty || p.nome.trim().isEmpty) {
      return 'Informe código e nome';
    }
    final outros = [
      for (final x in state.produtos)
        if (x.codigo != codigoAnterior) x,
    ];
    if (outros.any((x) => x.codigo == p.codigo)) return 'Código já cadastrado';
    if (outros.any(
      (x) => x.nome.toLowerCase() == p.nome.trim().toLowerCase(),
    )) {
      return 'Nome já cadastrado';
    }
    state = state.copiar(produtos: [...outros, p]);
    return null;
  }

  String? tipoReceita(String t) {
    if (t.trim().isEmpty) return 'Informe o tipo';
    if (state.tipos.any((x) => x.toLowerCase() == t.trim().toLowerCase())) {
      return 'Tipo já existe';
    }
    state = state.copiar(tipos: [...state.tipos, t.trim()]);
    return null;
  }

  String? salvarReceita(Receita r) {
    if (r.nome.trim().isEmpty) return 'Informe o nome';
    if (!state.tipos.contains(r.tipo)) {
      return 'Escolha um tipo de receita cadastrado';
    }
    if (r.ingredientes.isEmpty || r.ingredientes.values.any((g) => g <= 0)) {
      return 'Inclua os produtos com a quantidade';
    }
    state = state.copiar(
      receitas: [
        for (final x in state.receitas)
          if (x.id != r.id) x,
        r,
      ],
    );
    return null;
  }

  String? salvarCardapio(Cardapio c) {
    if (c.nome.trim().isEmpty || c.responsavel.trim().isEmpty) {
      return 'Informe nome e responsável';
    }
    if (!c.fim.isAfter(c.inicio)) return 'Vigência inválida';
    if (c.dias.isEmpty || c.dias.every((d) => d.isEmpty)) {
      return 'Monte ao menos um dia';
    }
    state = state.copiar(
      cardapios: [
        for (final x in state.cardapios)
          if (x.id != c.id) x,
        c,
      ],
    );
    return null;
  }

  // estoque (928 a 937)
  String? entrada(String codigo, double qtd, {DateTime? validade}) {
    final p = state.produto(codigo);
    if (p == null) return 'ProdutoAlimento não encontrado';
    if (qtd <= 0) return 'Quantidade inválida';
    if (p.perecivel && validade == null) return 'Perecível: informe a validade';
    state = state.copiar(
      produtos: [
        for (final x in state.produtos)
          x.codigo == codigo ? x.comEstoque(x.estoque + qtd) : x,
      ],
      movimentos: [
        ...state.movimentos,
        MovimentoEstoque(
          produto: codigo,
          quantidade: qtd,
          em: DateTime.now(),
          usuario: _u,
          validade: validade,
        ),
      ],
    );
    return null;
  }

  String? saida(
    String codigo,
    double qtd,
    DestinoSaida destino, {
    String nome = '',
  }) {
    final p = state.produto(codigo);
    if (p == null) return 'ProdutoAlimento não encontrado';
    if (qtd <= 0) return 'Quantidade inválida';
    if (qtd > p.estoque) {
      return 'Estoque insuficiente (${p.estoque} ${p.unidade})';
    }
    state = state.copiar(
      produtos: [
        for (final x in state.produtos)
          x.codigo == codigo ? x.comEstoque(x.estoque - qtd) : x,
      ],
      movimentos: [
        ...state.movimentos,
        MovimentoEstoque(
          produto: codigo,
          quantidade: -qtd,
          em: DateTime.now(),
          usuario: _u,
          destino: destino,
          destinoNome: nome,
        ),
      ],
    );
    return null;
  }
}

final alimentacaoProvider =
    NotifierProvider<AlimentacaoNotifier, EstadoAlimentacao>(
      AlimentacaoNotifier.new,
    );

/// Alertas: estoque até 10% acima do mínimo e validade em até 7 dias (936, 937).
List<String> alertasEstoque(EstadoAlimentacao e, DateTime hoje) => [
  for (final p in e.produtos)
    if (p.estoque <= p.estoqueMinimo * 1.1)
      '${p.nome}: estoque ${p.estoque} ${p.unidade} (mínimo ${p.estoqueMinimo})',
  for (final p in e.produtos)
    if (p.validade != null && p.validade!.difference(hoje).inDays <= 7)
      '${p.nome}: vence em ${p.validade!.difference(hoje).inDays} dia(s)',
];
