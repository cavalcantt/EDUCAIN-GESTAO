import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Almoxarifado e patrimônio (TR do PE 056/2026, itens 978 a 1071).
//
// Regras do edital seguidas à risca: estoque por lote (início e fim de
// validade), movimentação confirmada não se edita — corrige-se por estorno
// com justificativa, dentro da janela configurável (padrão 30 dias), sem
// deixar lote negativo; recebimento em uma ou duas etapas; estoque
// inteligente com ponto de pedido e curva ABC (80/20 → A, 30% seguintes →
// B). Catálogo, quantidades e valores são fictícios.

const central = 'central';

class CategoriaProduto {
  const CategoriaProduto(this.id, this.nome);
  final String id;
  final String nome;
}

enum TipoValidade { obrigatoria, indeterminada, duracaoPadrao }

class Produto {
  const Produto({
    required this.id,
    required this.codigo,
    required this.nome,
    required this.categoriaId,
    required this.unidade,
    this.validade = TipoValidade.indeterminada,
    this.duracaoDias = 0,
    this.minimo = 0,
    this.critico = 0,
    this.valorUnitario = 0,
    this.leadTimeDias = 15,
    this.margemDias = 7,
  });
  final String id;

  /// Código do município (único; o sistema sugere o próximo).
  final String codigo;
  final String nome;
  final String categoriaId;
  final String unidade;
  final TipoValidade validade;

  /// Duração padrão a partir da fabricação (TipoValidade.duracaoPadrao).
  final int duracaoDias;
  final int minimo;
  final int critico;
  final double valorUnitario;
  final int leadTimeDias;
  final int margemDias;
}

/// Lote = par início/fim de validade (nulos = validade indeterminada).
class Lote {
  const Lote([this.inicio, this.fim]);
  final DateTime? inicio;
  final DateTime? fim;
  String get chave =>
      '${inicio?.toIso8601String() ?? '-'}|${fim?.toIso8601String() ?? '-'}';
  @override
  bool operator ==(Object other) => other is Lote && other.chave == chave;
  @override
  int get hashCode => chave.hashCode;
}

enum TipoMovimento {
  compra('Entrada — compra', 1),
  doacao('Entrada — doação', 1),
  ajusteEntrada('Entrada — ajuste de inventário', 1),
  devolucaoEscola('Entrada — devolução de escola', 1),
  parceria('Entrada — parceria estado-município', 1),
  consumo('Saída — consumo interno', -1),
  perda('Saída — perda', -1),
  ajusteSaida('Saída — ajuste de inventário', -1),
  transferenciaSaida('Transferência — saída', -1),
  transferenciaEntrada('Transferência — entrada', 1),
  envio('Envio para escola', -1),
  recebimento('Recebimento da SME', 1),
  estorno('Estorno', 0);

  const TipoMovimento(this.rotulo, this.sinal);
  final String rotulo;
  final int sinal;
  bool get entrada => sinal > 0;
}

/// Quem fez (itens 1043, 1064, 1065). IP e user-agent: no ar quem grava é
/// o servidor; aqui ficam como "registrado pelo servidor".
class Autor {
  const Autor(
    this.nome,
    this.cpf, {
    this.ip = 'registrado pelo servidor',
    this.userAgent = 'registrado pelo servidor',
  });
  final String nome;
  final String cpf;
  final String ip;
  final String userAgent;
}

class Movimento {
  const Movimento({
    required this.id,
    required this.local,
    required this.produtoId,
    required this.lote,
    required this.quantidade,
    required this.tipo,
    required this.em,
    required this.autor,
    this.estornoDe,
    this.estornado = false,
    this.justificativa = '',
    this.solicitacaoId,
  });
  final String id;

  /// 'central' ou id da escola.
  final String local;
  final String produtoId;
  final Lote lote;

  /// Com sinal: + entra, − sai.
  final int quantidade;
  final TipoMovimento tipo;
  final DateTime em;
  final Autor autor;
  final String? estornoDe;
  final bool estornado;
  final String justificativa;
  final String? solicitacaoId;

  bool get valeParaCalculo => !estornado && tipo != TipoMovimento.estorno;
}

enum StatusSolicitacaoMaterial {
  pendente('Pendente'),
  analise('Em análise'),
  atendidaTotal('Atendida total'),
  atendidaParcial('Atendida parcial'),
  negada('Negada'),
  enviada('Enviada'),
  recebida('Recebida'),
  cancelada('Cancelada');

  const StatusSolicitacaoMaterial(this.rotulo);
  final String rotulo;
  bool get final_ => this == negada || this == cancelada || this == recebida;
}

class ItemSolicitacao {
  const ItemSolicitacao({
    required this.produtoId,
    required this.solicitado,
    this.aprovado,
    this.enviado,
    this.recebido,
  });
  final String produtoId;
  final int solicitado;
  final int? aprovado;
  final int? enviado;
  final int? recebido;
  ItemSolicitacao copiar({int? aprovado, int? enviado, int? recebido}) =>
      ItemSolicitacao(
        produtoId: produtoId,
        solicitado: solicitado,
        aprovado: aprovado ?? this.aprovado,
        enviado: enviado ?? this.enviado,
        recebido: recebido ?? this.recebido,
      );
}

class EventoSolicitacaoMaterial {
  const EventoSolicitacaoMaterial(this.em, this.usuario, this.texto);
  final DateTime em;
  final String usuario;
  final String texto;
}

class SolicitacaoMaterial {
  const SolicitacaoMaterial({
    required this.id,
    required this.numero,
    required this.escolaId,
    required this.justificativa,
    required this.itens,
    required this.criadaEm,
    required this.criadaPor,
    this.status = StatusSolicitacaoMaterial.pendente,
    this.motivoRecusa = '',
    this.recebedorNome,
    this.recebedorCpf,
    this.recebidoEm,
    this.conferente,
    this.conferidoEm,
    this.observacaoDivergencia = '',
    this.historico = const [],
  });
  final String id;
  final String numero;
  final String escolaId;
  final String justificativa;
  final List<ItemSolicitacao> itens;
  final DateTime criadaEm;
  final Autor criadaPor;
  final StatusSolicitacaoMaterial status;
  final String motivoRecusa;
  final String? recebedorNome;
  final String? recebedorCpf;
  final DateTime? recebidoEm;
  final String? conferente;
  final DateTime? conferidoEm;
  final String observacaoDivergencia;
  final List<EventoSolicitacaoMaterial> historico;

  /// Recebimento físico feito, conferência pendente (duas etapas).
  bool get aguardandoConferencia => recebidoEm != null && conferidoEm == null;
  bool get comDivergencia =>
      itens.any((i) => i.recebido != null && i.recebido != i.enviado);

  SolicitacaoMaterial copiar({
    List<ItemSolicitacao>? itens,
    StatusSolicitacaoMaterial? status,
    String? motivoRecusa,
    String? recebedorNome,
    String? recebedorCpf,
    DateTime? recebidoEm,
    String? conferente,
    DateTime? conferidoEm,
    String? observacaoDivergencia,
    List<EventoSolicitacaoMaterial>? historico,
  }) => SolicitacaoMaterial(
    id: id,
    numero: numero,
    escolaId: escolaId,
    justificativa: justificativa,
    itens: itens ?? this.itens,
    criadaEm: criadaEm,
    criadaPor: criadaPor,
    status: status ?? this.status,
    motivoRecusa: motivoRecusa ?? this.motivoRecusa,
    recebedorNome: recebedorNome ?? this.recebedorNome,
    recebedorCpf: recebedorCpf ?? this.recebedorCpf,
    recebidoEm: recebidoEm ?? this.recebidoEm,
    conferente: conferente ?? this.conferente,
    conferidoEm: conferidoEm ?? this.conferidoEm,
    observacaoDivergencia: observacaoDivergencia ?? this.observacaoDivergencia,
    historico: historico ?? this.historico,
  );
}

class ConfigAlmox {
  const ConfigAlmox({
    this.usaEstoqueCentral = true,
    this.prazoAtendimentoDias = 10,
    this.periodoInicio,
    this.periodoFim,
    this.janelaCorrecaoDias = 30,
    this.perfilCorrecao = PerfilAcesso.secretariaEducacao,
    this.estoqueInteligente = false,
    this.duasEtapas = const {},
  });
  final bool usaEstoqueCentral;
  final int prazoAtendimentoDias;

  /// Período em que as escolas podem pedir (nulo = sempre).
  final DateTime? periodoInicio;
  final DateTime? periodoFim;
  final int janelaCorrecaoDias;
  final PerfilAcesso perfilCorrecao;
  final bool estoqueInteligente;

  /// Escolas que recebem em duas etapas (item 1023).
  final Set<String> duasEtapas;

  ConfigAlmox copiar({
    bool? usaEstoqueCentral,
    int? prazoAtendimentoDias,
    DateTime? periodoInicio,
    DateTime? periodoFim,
    bool limparPeriodo = false,
    int? janelaCorrecaoDias,
    PerfilAcesso? perfilCorrecao,
    bool? estoqueInteligente,
    Set<String>? duasEtapas,
  }) => ConfigAlmox(
    usaEstoqueCentral: usaEstoqueCentral ?? this.usaEstoqueCentral,
    prazoAtendimentoDias: prazoAtendimentoDias ?? this.prazoAtendimentoDias,
    periodoInicio: limparPeriodo ? null : periodoInicio ?? this.periodoInicio,
    periodoFim: limparPeriodo ? null : periodoFim ?? this.periodoFim,
    janelaCorrecaoDias: janelaCorrecaoDias ?? this.janelaCorrecaoDias,
    perfilCorrecao: perfilCorrecao ?? this.perfilCorrecao,
    estoqueInteligente: estoqueInteligente ?? this.estoqueInteligente,
    duasEtapas: duasEtapas ?? this.duasEtapas,
  );
}

enum StatusSugestao { pendente, aprovada, rejeitada, executada }

class SugestaoCompra {
  const SugestaoCompra({
    required this.id,
    required this.produtoId,
    required this.quantidade,
    required this.em,
    this.status = StatusSugestao.pendente,
    this.justificativa = '',
  });
  final String id;
  final String produtoId;
  final int quantidade;
  final DateTime em;
  final StatusSugestao status;
  final String justificativa;
}

class AuditoriaAlmox {
  const AuditoriaAlmox({
    required this.em,
    required this.autor,
    required this.tabela,
    required this.acao,
    this.antes = '',
    this.depois = '',
    this.justificativa = '',
  });
  final DateTime em;
  final Autor autor;
  final String tabela;
  final String acao;
  final String antes;
  final String depois;
  final String justificativa;
}

class AvisoAlmox {
  const AvisoAlmox({required this.para, required this.texto, required this.em});

  /// 'sme' ou id da escola.
  final String para;
  final String texto;
  final DateTime em;
}

// ── patrimônio (1066 a 1071) ─────────────────────────────────────────────

enum SituacaoBem {
  emUso,
  inservivelSolicitado,
  inservivelBaixado,
  disponibilizado,
  reservado,
}

class BemPatrimonio {
  const BemPatrimonio({
    required this.numero,
    required this.tipo,
    required this.local,
    required this.origem,
    required this.modelo,
    this.descricao = '',
    this.situacao = SituacaoBem.emUso,
    this.imagens = const [],
    this.reservadoPara,
    this.anoAquisicao = 2026,
  });
  final String numero;
  final String tipo;

  /// id da escola ou do setor.
  final String local;
  final String origem;
  final String modelo;
  final String descricao;
  final SituacaoBem situacao;
  final List<Uint8List> imagens;
  final String? reservadoPara;
  final int anoAquisicao;

  BemPatrimonio copiar({
    String? local,
    SituacaoBem? situacao,
    List<Uint8List>? imagens,
    String? reservadoPara,
    bool limparReserva = false,
  }) => BemPatrimonio(
    numero: numero,
    tipo: tipo,
    local: local ?? this.local,
    origem: origem,
    modelo: modelo,
    descricao: descricao,
    situacao: situacao ?? this.situacao,
    imagens: imagens ?? this.imagens,
    reservadoPara: limparReserva ? null : reservadoPara ?? this.reservadoPara,
    anoAquisicao: anoAquisicao,
  );
}

// ── estado completo ──────────────────────────────────────────────────────

class EstadoAlmox {
  const EstadoAlmox({
    this.categorias = const [],
    this.produtos = const [],
    this.movimentos = const [],
    this.solicitacoes = const [],
    this.config = const ConfigAlmox(),
    this.sugestoes = const [],
    this.auditoria = const [],
    this.avisos = const [],
    this.bens = const [],
  });
  final List<CategoriaProduto> categorias;
  final List<Produto> produtos;
  final List<Movimento> movimentos;
  final List<SolicitacaoMaterial> solicitacoes;
  final ConfigAlmox config;
  final List<SugestaoCompra> sugestoes;
  final List<AuditoriaAlmox> auditoria;
  final List<AvisoAlmox> avisos;
  final List<BemPatrimonio> bens;

  EstadoAlmox copiar({
    List<CategoriaProduto>? categorias,
    List<Produto>? produtos,
    List<Movimento>? movimentos,
    List<SolicitacaoMaterial>? solicitacoes,
    ConfigAlmox? config,
    List<SugestaoCompra>? sugestoes,
    List<AuditoriaAlmox>? auditoria,
    List<AvisoAlmox>? avisos,
    List<BemPatrimonio>? bens,
  }) => EstadoAlmox(
    categorias: categorias ?? this.categorias,
    produtos: produtos ?? this.produtos,
    movimentos: movimentos ?? this.movimentos,
    solicitacoes: solicitacoes ?? this.solicitacoes,
    config: config ?? this.config,
    sugestoes: sugestoes ?? this.sugestoes,
    auditoria: auditoria ?? this.auditoria,
    avisos: avisos ?? this.avisos,
    bens: bens ?? this.bens,
  );

  Produto? produto(String id) => produtos.where((p) => p.id == id).firstOrNull;

  /// Saldo por lote (item 1033).
  Map<Lote, int> saldoPorLote(String local, String produtoId) {
    final m = <Lote, int>{};
    for (final x in movimentos) {
      if (x.local == local && x.produtoId == produtoId) {
        m.update(x.lote, (v) => v + x.quantidade, ifAbsent: () => x.quantidade);
      }
    }
    m.removeWhere((_, v) => v == 0);
    return m;
  }

  int saldo(String local, String produtoId) =>
      saldoPorLote(local, produtoId).values.fold(0, (a, b) => a + b);

  /// Próximo código livre (item 980).
  String proximoCodigo() {
    var n = produtos.length + 1;
    while (produtos.any(
      (p) => p.codigo == 'MAT-${n.toString().padLeft(4, '0')}',
    )) {
      n++;
    }
    return 'MAT-${n.toString().padLeft(4, '0')}';
  }
}

enum NivelEstoque { ok, baixo, critico }

NivelEstoque nivel(Produto p, int saldo) => saldo <= p.critico
    ? NivelEstoque.critico
    : saldo <= p.minimo
    ? NivelEstoque.baixo
    : NivelEstoque.ok;

// ── estoque inteligente (1044 a 1054) ────────────────────────────────────

class Inteligencia {
  const Inteligencia({
    required this.consumoDia,
    required this.seguranca,
    required this.pontoPedido,
    required this.diasRestantes,
    required this.classe,
  });
  final double consumoDia;
  final double seguranca;
  final double pontoPedido;
  final double? diasRestantes;
  final String classe;
}

/// Consumo das saídas do central (sem estornos) nos últimos [dias].
Map<String, Inteligencia> analisar(
  EstadoAlmox e,
  DateTime hoje, {
  int dias = 90,
}) {
  final de = hoje.subtract(Duration(days: dias));
  final consumo = <String, int>{};
  for (final m in e.movimentos) {
    if (m.local != central ||
        !m.valeParaCalculo ||
        m.quantidade >= 0 ||
        m.em.isBefore(de)) {
      continue;
    }
    consumo.update(
      m.produtoId,
      (v) => v - m.quantidade,
      ifAbsent: () => -m.quantidade,
    );
  }
  // curva ABC por valor consumido
  final valores = [
    for (final p in e.produtos) (p.id, (consumo[p.id] ?? 0) * p.valorUnitario),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final classe = <String, String>{};
  for (final (i, v) in valores.indexed) {
    final pos = (i + 1) / valores.length;
    classe[v.$1] = pos <= .2
        ? 'A'
        : pos <= .5
        ? 'B'
        : 'C';
  }
  return {
    for (final p in e.produtos)
      p.id: () {
        final cd = (consumo[p.id] ?? 0) / dias;
        final seg = cd * p.margemDias;
        final saldo = e.saldo(central, p.id);
        return Inteligencia(
          consumoDia: cd,
          seguranca: seg,
          pontoPedido: cd * p.leadTimeDias + seg,
          diasRestantes: cd == 0 ? null : saldo / cd,
          classe: classe[p.id] ?? 'C',
        );
      }(),
  };
}

// ── exemplo ──────────────────────────────────────────────────────────────

EstadoAlmox almoxDemo(DateTime hoje) {
  const sme = Autor('Almoxarifado da SME', '***.***.***-**');
  final r = math.Random(7);
  final produtos = [
    const Produto(
      id: 'p1',
      codigo: 'MAT-0001',
      nome: 'Papel sulfite A4 (resma 500 fl.)',
      categoriaId: 'c1',
      unidade: 'resma',
      minimo: 120,
      critico: 50,
      valorUnitario: 29.9,
      leadTimeDias: 20,
    ),
    const Produto(
      id: 'p2',
      codigo: 'MAT-0002',
      nome: 'Lápis preto nº 2',
      categoriaId: 'c1',
      unidade: 'caixa c/ 144',
      minimo: 20,
      critico: 8,
      valorUnitario: 64.0,
    ),
    const Produto(
      id: 'p3',
      codigo: 'MAT-0003',
      nome: 'Detergente neutro 500 ml',
      categoriaId: 'c2',
      unidade: 'frasco',
      validade: TipoValidade.duracaoPadrao,
      duracaoDias: 730,
      minimo: 200,
      critico: 80,
      valorUnitario: 2.6,
    ),
    const Produto(
      id: 'p4',
      codigo: 'MAT-0004',
      nome: 'Álcool 70% 1 L',
      categoriaId: 'c2',
      unidade: 'frasco',
      validade: TipoValidade.obrigatoria,
      minimo: 150,
      critico: 60,
      valorUnitario: 9.8,
    ),
    const Produto(
      id: 'p5',
      codigo: 'MAT-0005',
      nome: 'Papel higiênico folha dupla',
      categoriaId: 'c2',
      unidade: 'fardo c/ 64',
      minimo: 60,
      critico: 25,
      valorUnitario: 79.0,
    ),
    const Produto(
      id: 'p6',
      codigo: 'MAT-0006',
      nome: 'Cadeira escolar (CJA-04)',
      categoriaId: 'c3',
      unidade: 'unidade',
      minimo: 10,
      critico: 4,
      valorUnitario: 189.0,
      leadTimeDias: 45,
    ),
  ];
  final movs = <Movimento>[];
  var k = 0;
  Movimento mov(
    String local,
    String p,
    int q,
    TipoMovimento t,
    DateTime em, [
    Lote lote = const Lote(),
  ]) => Movimento(
    id: 'mv-${++k}',
    local: local,
    produtoId: p,
    lote: lote,
    quantidade: q,
    tipo: t,
    em: em,
    autor: sme,
  );
  final loteAlcool = Lote(DateTime(2026, 1, 10), DateTime(2028, 1, 10));
  final loteDeterg = Lote(DateTime(2026, 2, 3), DateTime(2028, 2, 3));
  movs.addAll([
    mov(central, 'p1', 900, TipoMovimento.compra, DateTime(2026, 2, 5)),
    mov(central, 'p2', 60, TipoMovimento.compra, DateTime(2026, 2, 5)),
    mov(
      central,
      'p3',
      1200,
      TipoMovimento.compra,
      DateTime(2026, 2, 3),
      loteDeterg,
    ),
    mov(
      central,
      'p4',
      600,
      TipoMovimento.parceria,
      DateTime(2026, 1, 20),
      loteAlcool,
    ),
    mov(central, 'p5', 300, TipoMovimento.compra, DateTime(2026, 2, 10)),
    mov(central, 'p6', 40, TipoMovimento.doacao, DateTime(2026, 3, 2)),
  ]);
  // saídas semanais (envios às escolas) desde março, pra o consumo ter base
  for (
    var d = DateTime(2026, 3, 2);
    d.isBefore(hoje);
    d = d.add(const Duration(days: 7))
  ) {
    movs.add(mov(central, 'p1', -(15 + r.nextInt(12)), TipoMovimento.envio, d));
    movs.add(
      mov(
        central,
        'p3',
        -(18 + r.nextInt(10)),
        TipoMovimento.envio,
        d,
        loteDeterg,
      ),
    );
    movs.add(
      mov(
        central,
        'p4',
        -(8 + r.nextInt(6)),
        TipoMovimento.envio,
        d,
        loteAlcool,
      ),
    );
    movs.add(mov(central, 'p5', -(5 + r.nextInt(4)), TipoMovimento.envio, d));
    if (d.day < 8) {
      movs.add(mov(central, 'p2', -(3 + r.nextInt(3)), TipoMovimento.envio, d));
    }
  }
  // estoque local da esc-01
  movs.addAll([
    mov('esc-01', 'p1', 40, TipoMovimento.recebimento, DateTime(2026, 9, 2)),
    mov('esc-01', 'p1', -28, TipoMovimento.consumo, DateTime(2026, 10, 1)),
    mov(
      'esc-01',
      'p3',
      30,
      TipoMovimento.recebimento,
      DateTime(2026, 9, 2),
      loteDeterg,
    ),
  ]);
  final s1 = SolicitacaoMaterial(
    id: 'sm-1',
    numero: '2026/0041',
    escolaId: 'esc-01',
    justificativa: 'Reposição do 4º bimestre',
    itens: const [
      ItemSolicitacao(produtoId: 'p1', solicitado: 30),
      ItemSolicitacao(produtoId: 'p4', solicitado: 20),
    ],
    criadaEm: hoje.subtract(const Duration(days: 2)),
    criadaPor: const Autor('Secretaria escolar', '***.***.***-**'),
    historico: [
      EventoSolicitacaoMaterial(
        hoje.subtract(const Duration(days: 2)),
        'Secretaria escolar',
        'Criou a solicitação',
      ),
    ],
  );
  final s2 = SolicitacaoMaterial(
    id: 'sm-2',
    numero: '2026/0037',
    escolaId: 'esc-03',
    justificativa: 'Material de limpeza para o mês',
    itens: const [
      ItemSolicitacao(
        produtoId: 'p3',
        solicitado: 40,
        aprovado: 40,
        enviado: 40,
      ),
      ItemSolicitacao(produtoId: 'p5', solicitado: 10, aprovado: 6, enviado: 6),
    ],
    criadaEm: hoje.subtract(const Duration(days: 9)),
    criadaPor: const Autor('Secretaria escolar', '***.***.***-**'),
    status: StatusSolicitacaoMaterial.enviada,
    historico: [
      EventoSolicitacaoMaterial(
        hoje.subtract(const Duration(days: 9)),
        'Secretaria escolar',
        'Criou a solicitação',
      ),
      EventoSolicitacaoMaterial(
        hoje.subtract(const Duration(days: 6)),
        'Almoxarifado da SME',
        'Atendeu parcialmente',
      ),
      EventoSolicitacaoMaterial(
        hoje.subtract(const Duration(days: 4)),
        'Almoxarifado da SME',
        'Enviou o material',
      ),
    ],
  );
  return EstadoAlmox(
    categorias: const [
      CategoriaProduto('c1', 'Material de expediente'),
      CategoriaProduto('c2', 'Limpeza e higiene'),
      CategoriaProduto('c3', 'Mobiliário'),
      CategoriaProduto('c4', 'Material pedagógico'),
    ],
    produtos: produtos,
    movimentos: movs,
    solicitacoes: [s1, s2],
    bens: const [
      BemPatrimonio(
        numero: '000451',
        tipo: 'Computador',
        local: 'esc-01',
        origem: 'Compra — recurso próprio',
        modelo: 'Desktop i5 8 GB',
        anoAquisicao: 2022,
      ),
      BemPatrimonio(
        numero: '000452',
        tipo: 'Projetor',
        local: 'esc-01',
        origem: 'PDDE',
        modelo: 'Projetor 3.500 lumens',
        situacao: SituacaoBem.disponibilizado,
        descricao: 'Sobrando após a compra da TV interativa.',
        anoAquisicao: 2021,
      ),
      BemPatrimonio(
        numero: '000873',
        tipo: 'Carteira escolar',
        local: 'esc-03',
        origem: 'FNDE',
        modelo: 'CJA-06',
        situacao: SituacaoBem.inservivelSolicitado,
        descricao: 'Tampo quebrado, estrutura enferrujada.',
        anoAquisicao: 2014,
      ),
      BemPatrimonio(
        numero: '001020',
        tipo: 'Geladeira',
        local: 'sede',
        origem: 'Compra — recurso próprio',
        modelo: 'Frost free 375 L',
        anoAquisicao: 2023,
      ),
    ],
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class AlmoxNotifier extends Notifier<EstadoAlmox> {
  @override
  EstadoAlmox build() => almoxDemo(ref.read(hojeGestaoProvider));

  Autor get _autor {
    final u = ref.read(usuarioGestaoProvider);
    return Autor(u.nome, '***.***.***-**');
  }

  DateTime get _agora => DateTime.now();

  void _auditar(
    String tabela,
    String acao, {
    String antes = '',
    String depois = '',
    String justificativa = '',
  }) => state = state.copiar(
    auditoria: [
      ...state.auditoria,
      AuditoriaAlmox(
        em: _agora,
        autor: _autor,
        tabela: tabela,
        acao: acao,
        antes: antes,
        depois: depois,
        justificativa: justificativa,
      ),
    ],
  );

  void _avisar(String para, String texto) => state = state.copiar(
    avisos: [
      ...state.avisos,
      AvisoAlmox(para: para, texto: texto, em: _agora),
    ],
  );

  // catálogo (979 a 982)
  void salvarCategoria(CategoriaProduto c) {
    state = state.copiar(
      categorias: [
        for (final x in state.categorias)
          if (x.id != c.id) x,
        c,
      ],
    );
    _auditar('categorias', 'salvar', depois: c.nome);
  }

  String? excluirCategoria(String id) {
    if (state.produtos.any((p) => p.categoriaId == id)) {
      return 'A categoria tem produtos vinculados';
    }
    state = state.copiar(
      categorias: [
        for (final x in state.categorias)
          if (x.id != id) x,
      ],
    );
    _auditar('categorias', 'excluir', antes: id);
    return null;
  }

  String? salvarProduto(Produto p) {
    if (state.produtos.any((x) => x.codigo == p.codigo && x.id != p.id)) {
      return 'Código ${p.codigo} já existe no município';
    }
    final antes = state.produto(p.id);
    state = state.copiar(
      produtos: [
        for (final x in state.produtos)
          if (x.id != p.id) x,
        p,
      ],
    );
    _auditar(
      'produtos',
      antes == null ? 'criar' : 'editar',
      antes: antes?.nome ?? '',
      depois: '${p.codigo} ${p.nome}',
    );
    return null;
  }

  /// Lote de entrada conforme o tipo de validade (1029 a 1032).
  String? loteDeEntrada(
    Produto p, {
    DateTime? inicio,
    DateTime? fim,
    DateTime? fabricacao,
  }) => switch (p.validade) {
    TipoValidade.obrigatoria =>
      inicio == null || fim == null ? 'Informe início e fim da validade' : null,
    TipoValidade.duracaoPadrao =>
      fabricacao == null && inicio == null
          ? 'Informe a data de fabricação'
          : null,
    TipoValidade.indeterminada => null,
  };

  Lote lotePara(
    Produto p, {
    DateTime? inicio,
    DateTime? fim,
    DateTime? fabricacao,
  }) => switch (p.validade) {
    TipoValidade.obrigatoria => Lote(inicio, fim),
    TipoValidade.duracaoPadrao => Lote(
      fabricacao ?? inicio,
      fim ?? (fabricacao ?? inicio)!.add(Duration(days: p.duracaoDias)),
    ),
    TipoValidade.indeterminada => const Lote(),
  };

  /// Entrada ou saída no central (983, 984), sempre com lote.
  String? movimentar({
    required String local,
    required String produtoId,
    required int quantidade,
    required TipoMovimento tipo,
    required Lote lote,
    String justificativa = '',
    String? solicitacaoId,
  }) {
    if (quantidade <= 0) return 'Quantidade precisa ser maior que zero';
    final q = quantidade * tipo.sinal;
    if (q < 0) {
      final saldoLote = state.saldoPorLote(local, produtoId)[lote] ?? 0;
      if (saldoLote + q < 0) return 'Saldo insuficiente no lote ($saldoLote)';
    }
    state = state.copiar(
      movimentos: [
        ...state.movimentos,
        Movimento(
          id: 'mv-${_agora.microsecondsSinceEpoch}-${state.movimentos.length}',
          local: local,
          produtoId: produtoId,
          lote: lote,
          quantidade: q,
          tipo: tipo,
          em: _agora,
          autor: _autor,
          justificativa: justificativa,
          solicitacaoId: solicitacaoId,
        ),
      ],
    );
    _auditar(
      'movimentos',
      tipo.rotulo,
      depois: '$local · ${state.produto(produtoId)?.nome} · $q',
    );
    return null;
  }

  /// Transferência entre escolas, consumindo os lotes mais antigos (985).
  String? transferir(String de, String para, String produtoId, int quantidade) {
    final lotes = state.saldoPorLote(de, produtoId).entries.toList()
      ..sort(
        (a, b) => (a.key.fim ?? DateTime(9999)).compareTo(
          b.key.fim ?? DateTime(9999),
        ),
      );
    if (lotes.fold(0, (s, x) => s + x.value) < quantidade) {
      return 'Saldo insuficiente na origem';
    }
    var falta = quantidade;
    for (final MapEntry(key: lote, value: v) in lotes) {
      if (falta == 0) break;
      final q = math.min(falta, v);
      movimentar(
        local: de,
        produtoId: produtoId,
        quantidade: q,
        tipo: TipoMovimento.transferenciaSaida,
        lote: lote,
      );
      movimentar(
        local: para,
        produtoId: produtoId,
        quantidade: q,
        tipo: TipoMovimento.transferenciaEntrada,
        lote: lote,
      );
      falta -= q;
    }
    return null;
  }

  /// Correção por estorno (1034 a 1043).
  String? estornar(String movimentoId, String justificativa) {
    final u = ref.read(usuarioGestaoProvider);
    final m = state.movimentos.where((x) => x.id == movimentoId).firstOrNull;
    if (m == null) return 'Movimentação não encontrada';
    if (u.perfil != state.config.perfilCorrecao) {
      return 'Seu perfil não pode corrigir movimentações';
    }
    if (justificativa.trim().isEmpty) return 'Justificativa obrigatória';
    if (m.tipo == TipoMovimento.estorno) return 'Não se estorna um estorno';
    if (m.estornado) return 'Movimentação já estornada';
    if (_agora.difference(m.em).inDays > state.config.janelaCorrecaoDias) {
      return 'Fora da janela de correção (${state.config.janelaCorrecaoDias} dias)';
    }
    final saldoLote = state.saldoPorLote(m.local, m.produtoId)[m.lote] ?? 0;
    if (saldoLote - m.quantidade < 0) {
      return 'O estorno deixaria o lote negativo';
    }
    state = state.copiar(
      movimentos: [
        for (final x in state.movimentos)
          x.id == m.id
              ? Movimento(
                  id: x.id,
                  local: x.local,
                  produtoId: x.produtoId,
                  lote: x.lote,
                  quantidade: x.quantidade,
                  tipo: x.tipo,
                  em: x.em,
                  autor: x.autor,
                  estornado: true,
                  justificativa: x.justificativa,
                  solicitacaoId: x.solicitacaoId,
                )
              : x,
        Movimento(
          id: 'mv-est-${_agora.microsecondsSinceEpoch}',
          local: m.local,
          produtoId: m.produtoId,
          lote: m.lote,
          quantidade: -m.quantidade,
          tipo: TipoMovimento.estorno,
          em: _agora,
          autor: _autor,
          estornoDe: m.id,
          justificativa: justificativa.trim(),
        ),
      ],
    );
    _auditar(
      'movimentos',
      'estorno',
      antes: '${m.tipo.rotulo} ${m.quantidade}',
      depois: 'estornado',
      justificativa: justificativa.trim(),
    );
    return null;
  }

  void configurar(ConfigAlmox c) {
    state = state.copiar(config: c);
    _auditar(
      'configuracao',
      'editar',
      depois:
          'inteligente ${c.estoqueInteligente}, janela ${c.janelaCorrecaoDias}',
    );
  }

  // solicitações
  SolicitacaoMaterial? sol(String id) =>
      state.solicitacoes.where((s) => s.id == id).firstOrNull;

  void _trocar(SolicitacaoMaterial s, String evento) {
    state = state.copiar(
      solicitacoes: [
        for (final x in state.solicitacoes)
          x.id == s.id
              ? s.copiar(
                  historico: [
                    ...s.historico,
                    EventoSolicitacaoMaterial(_agora, _autor.nome, evento),
                  ],
                )
              : x,
      ],
    );
    _auditar(
      'solicitacoes',
      evento,
      depois: '${s.numero} · ${s.status.rotulo}',
    );
  }

  /// Escola cria (1002, 1003, 1018).
  String? solicitar(
    String escolaId,
    String justificativa,
    List<ItemSolicitacao> itens,
  ) {
    final c = state.config;
    final hoje = _agora;
    if ((c.periodoInicio != null && hoje.isBefore(c.periodoInicio!)) ||
        (c.periodoFim != null &&
            hoje.isAfter(c.periodoFim!.add(const Duration(days: 1))))) {
      return 'Fora do período de solicitações definido pela SME';
    }
    if (itens.isEmpty || itens.any((i) => i.solicitado <= 0)) {
      return 'Inclua itens com quantidade';
    }
    final s = SolicitacaoMaterial(
      id: 'sm-${hoje.microsecondsSinceEpoch}',
      numero:
          '${hoje.year}/${(state.solicitacoes.length + 42).toString().padLeft(4, '0')}',
      escolaId: escolaId,
      justificativa: justificativa,
      itens: itens,
      criadaEm: hoje,
      criadaPor: _autor,
      historico: [
        EventoSolicitacaoMaterial(hoje, _autor.nome, 'Criou a solicitação'),
      ],
    );
    state = state.copiar(solicitacoes: [...state.solicitacoes, s]);
    _auditar('solicitacoes', 'criar', depois: s.numero);
    _avisar('sme', 'Nova solicitação ${s.numero}');
    return null;
  }

  String? cancelar(String id) {
    final s = sol(id);
    if (s == null || s.status != StatusSolicitacaoMaterial.pendente) {
      return 'Só cancela solicitação pendente';
    }
    _trocar(s.copiar(status: StatusSolicitacaoMaterial.cancelada), 'Cancelou');
    return null;
  }

  String? emAnalise(String id) {
    final s = sol(id);
    if (s == null || s.status != StatusSolicitacaoMaterial.pendente) {
      return 'Só pendente vai pra análise';
    }
    _trocar(
      s.copiar(status: StatusSolicitacaoMaterial.analise),
      'Marcou em análise',
    );
    return null;
  }

  /// Atende total ou parcial (989, 990, 1019).
  String? atender(String id, {Map<String, int>? aprovados}) {
    final s = sol(id);
    if (s == null ||
        (s.status != StatusSolicitacaoMaterial.pendente &&
            s.status != StatusSolicitacaoMaterial.analise)) {
      return 'Solicitação não pode ser atendida agora';
    }
    final itens = [
      for (final i in s.itens)
        i.copiar(aprovado: aprovados?[i.produtoId] ?? i.solicitado),
    ];
    final total = itens.every((i) => i.aprovado == i.solicitado);
    _trocar(
      s.copiar(
        itens: itens,
        status: total
            ? StatusSolicitacaoMaterial.atendidaTotal
            : StatusSolicitacaoMaterial.atendidaParcial,
      ),
      total ? 'Atendeu totalmente' : 'Atendeu parcialmente',
    );
    _avisar(
      s.escolaId,
      'Solicitação ${s.numero} ${total ? 'atendida' : 'atendida parcialmente'}',
    );
    return null;
  }

  String? negar(String id, String justificativa) {
    final s = sol(id);
    if (s == null ||
        s.status.final_ ||
        s.status == StatusSolicitacaoMaterial.enviada) {
      return 'Solicitação não pode ser negada';
    }
    if (justificativa.trim().isEmpty) return 'Justificativa obrigatória';
    _trocar(
      s.copiar(
        status: StatusSolicitacaoMaterial.negada,
        motivoRecusa: justificativa.trim(),
      ),
      'Negou: ${justificativa.trim()}',
    );
    _avisar(s.escolaId, 'Solicitação ${s.numero} negada');
    return null;
  }

  /// Envio: só depois de atendida; baixa no central (992, 1020).
  String? enviar(String id) {
    final s = sol(id);
    if (s == null ||
        (s.status != StatusSolicitacaoMaterial.atendidaTotal &&
            s.status != StatusSolicitacaoMaterial.atendidaParcial)) {
      return 'Envio só depois do atendimento';
    }
    for (final i in s.itens) {
      if ((i.aprovado ?? 0) > state.saldo(central, i.produtoId)) {
        return 'Saldo central insuficiente: ${state.produto(i.produtoId)?.nome}';
      }
    }
    for (final i in s.itens) {
      var falta = i.aprovado ?? 0;
      final lotes = state.saldoPorLote(central, i.produtoId).entries.toList()
        ..sort(
          (a, b) => (a.key.fim ?? DateTime(9999)).compareTo(
            b.key.fim ?? DateTime(9999),
          ),
        );
      for (final MapEntry(key: lote, value: v) in lotes) {
        if (falta == 0) break;
        final q = math.min(falta, v);
        movimentar(
          local: central,
          produtoId: i.produtoId,
          quantidade: q,
          tipo: TipoMovimento.envio,
          lote: lote,
          solicitacaoId: s.id,
        );
        falta -= q;
      }
    }
    final atual = sol(id)!;
    _trocar(
      atual.copiar(
        itens: [for (final i in atual.itens) i.copiar(enviado: i.aprovado)],
        status: StatusSolicitacaoMaterial.enviada,
      ),
      'Enviou o material',
    );
    _avisar(s.escolaId, 'Material da solicitação ${s.numero} enviado');
    return null;
  }

  /// 1ª etapa: recebimento físico, sem creditar (1024).
  String? receberFisico(String id, String nome, String cpf) {
    final s = sol(id);
    if (s == null || s.status != StatusSolicitacaoMaterial.enviada) {
      return 'Só recebe solicitação enviada';
    }
    if (nome.trim().isEmpty || cpf.replaceAll(RegExp(r'\D'), '').length != 11) {
      return 'Informe nome e CPF de quem recebeu';
    }
    _trocar(
      s.copiar(
        recebedorNome: nome.trim(),
        recebedorCpf: cpf,
        recebidoEm: _agora,
      ),
      'Recebimento físico por ${nome.trim()}',
    );
    return null;
  }

  /// Conferência item a item, credita o estoque da escola (1008 a 1010,
  /// 1021, 1025 a 1028). Em etapa única, informa também o recebedor.
  String? conferir(
    String id, {
    required String conferente,
    required Map<String, int> recebidos,
    String observacao = '',
    String? recebedorCpf,
  }) {
    final s = sol(id);
    if (s == null || s.status != StatusSolicitacaoMaterial.enviada) {
      return 'Só confere solicitação enviada';
    }
    final duas = state.config.duasEtapas.contains(s.escolaId);
    if (duas && s.recebidoEm == null) {
      return 'Registre antes o recebimento físico';
    }
    final itens = [
      for (final i in s.itens)
        i.copiar(recebido: recebidos[i.produtoId] ?? i.enviado),
    ];
    final divergencia = itens.any((i) => i.recebido != i.enviado);
    if (divergencia && observacao.trim().isEmpty) {
      return 'Divergência: justificativa obrigatória';
    }
    for (final i in itens) {
      final q = i.recebido ?? 0;
      if (q > 0) {
        // crédito no mesmo lote que saiu do central
        final saiu = state.movimentos
            .where(
              (m) =>
                  m.solicitacaoId == s.id &&
                  m.produtoId == i.produtoId &&
                  m.tipo == TipoMovimento.envio,
            )
            .firstOrNull;
        movimentar(
          local: s.escolaId,
          produtoId: i.produtoId,
          quantidade: q,
          tipo: TipoMovimento.recebimento,
          lote: saiu?.lote ?? const Lote(),
          solicitacaoId: s.id,
        );
      }
    }
    final atual = sol(id)!;
    _trocar(
      atual.copiar(
        itens: itens,
        status: StatusSolicitacaoMaterial.recebida,
        conferente: conferente,
        conferidoEm: _agora,
        recebedorNome: atual.recebedorNome ?? conferente,
        recebedorCpf: atual.recebedorCpf ?? recebedorCpf,
        recebidoEm: atual.recebidoEm ?? _agora,
        observacaoDivergencia: observacao.trim(),
      ),
      divergencia ? 'Conferiu com divergência' : 'Conferiu sem divergência',
    );
    if (divergencia) {
      _avisar('sme', 'Recebimento com divergência na ${s.numero}');
    }
    return null;
  }

  // sugestões de compra (1051, 1052)
  int gerarSugestoes() {
    final hoje = ref.read(hojeGestaoProvider);
    final ia = analisar(state, hoje);
    var n = 0;
    for (final p in state.produtos) {
      final x = ia[p.id]!;
      final saldo = state.saldo(central, p.id);
      if (x.pontoPedido == 0 || saldo > x.pontoPedido) continue;
      if (state.sugestoes.any(
        (s) => s.produtoId == p.id && s.status == StatusSugestao.pendente,
      )) {
        continue;
      }
      // recompõe até o nível ideal: ponto de pedido + 30 dias de consumo
      final qtd = (x.pontoPedido + x.consumoDia * 30 - saldo).ceil();
      state = state.copiar(
        sugestoes: [
          ...state.sugestoes,
          SugestaoCompra(
            id: 'sg-${p.id}-${state.sugestoes.length}',
            produtoId: p.id,
            quantidade: qtd,
            em: _agora,
          ),
        ],
      );
      n++;
    }
    return n;
  }

  String? decidirSugestao(
    String id,
    StatusSugestao s, {
    String justificativa = '',
  }) {
    if (s == StatusSugestao.rejeitada && justificativa.trim().isEmpty) {
      return 'Justificativa obrigatória';
    }
    state = state.copiar(
      sugestoes: [
        for (final x in state.sugestoes)
          x.id == id
              ? SugestaoCompra(
                  id: x.id,
                  produtoId: x.produtoId,
                  quantidade: x.quantidade,
                  em: x.em,
                  status: s,
                  justificativa: justificativa,
                )
              : x,
      ],
    );
    _auditar('sugestoes', s.name, justificativa: justificativa);
    return null;
  }

  // patrimônio
  void salvarBem(BemPatrimonio b) {
    final antes = state.bens.where((x) => x.numero == b.numero).firstOrNull;
    state = state.copiar(
      bens: [
        for (final x in state.bens)
          if (x.numero != b.numero) x,
        b,
      ],
    );
    _auditar(
      'patrimonio',
      antes == null ? 'cadastrar' : 'alterar',
      antes: antes?.situacao.name ?? '',
      depois: '${b.numero} ${b.situacao.name} ${b.local}',
    );
  }

  String? reservarBem(String numero, String paraLocal) {
    final b = state.bens.where((x) => x.numero == numero).firstOrNull;
    if (b == null || b.situacao != SituacaoBem.disponibilizado) {
      return 'Bem não está disponível';
    }
    if (b.local == paraLocal) return 'O bem já é desta unidade';
    salvarBem(
      b.copiar(situacao: SituacaoBem.reservado, reservadoPara: paraLocal),
    );
    return null;
  }
}

final almoxProvider = NotifierProvider<AlmoxNotifier, EstadoAlmox>(
  AlmoxNotifier.new,
);
