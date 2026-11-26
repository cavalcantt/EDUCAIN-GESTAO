import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'indicacoes_gestao.dart';

// Transporte escolar (TR do PE 056/2026, itens 942 a 977): requisição pela
// escola com aceite (aluno já na viagem) ou recusa justificada; rotas com
// pontos de parada e cálculo automático do km útil, ocioso e total; tipos
// de veículo, frota, motoristas (CNH categoria D e curso especializado —
// CTB, art. 138; curso de 50 h com validade de 5 anos, Res. CONTRAN
// 789/2020), viagens, manutenção, abastecimento e posição dos veículos
// (GPS a cada 30 s por padrão). Coordenadas das paradas: ruas reais de
// Guararapes no OpenStreetMap; veículos, placas, motoristas e garagem são
// fictícios.

class TipoVeiculo {
  const TipoVeiculo(this.codigo, this.nome, this.maxPassageiros);
  final String codigo;
  final String nome;
  final int maxPassageiros;
}

class Veiculo {
  const Veiculo({
    required this.patrimonio,
    required this.tipo,
    required this.modelo,
    required this.placa,
    required this.renavam,
    required this.chassi,
    required this.cor,
    required this.combustivel,
    required this.capacidade,
    required this.verba,
    this.frotaPropria = true,
  });
  final String patrimonio;
  final String tipo;
  final String modelo;
  final String placa;
  final String renavam;
  final String chassi;
  final String cor;
  final String combustivel;
  final int capacidade;

  /// Própria, PNATE, Caminho da Escola, convênio estadual...
  final String verba;
  final bool frotaPropria;
}

class Motorista {
  const Motorista({
    required this.id,
    required this.nome,
    required this.categoriaCnh,
    required this.validadeCnh,
    required this.validadeCurso,
  });
  final String id;
  final String nome;
  final String categoriaCnh;
  final DateTime validadeCnh;

  /// Curso especializado de transporte escolar (validade de 5 anos).
  final DateTime validadeCurso;
}

class Parada {
  const Parada(this.nome, this.endereco, this.ponto);
  final String nome;

  /// Logradouro, número, bairro, cidade, UF, CEP, país (968).
  final String endereco;
  final (double, double) ponto;
}

class RotaTransporte {
  const RotaTransporte({
    required this.codigo,
    required this.nome,
    required this.bairroInicial,
    required this.bairroFinal,
    required this.garagem,
    required this.paradas,
    required this.escolaId,
    this.homologadaEm,
  });
  final String codigo;
  final String nome;
  final String bairroInicial;
  final String bairroFinal;
  final (double, double) garagem;

  /// Na ordem da ida (a primeira é onde o primeiro aluno embarca).
  final List<Parada> paradas;
  final String escolaId;
  final DateTime? homologadaEm;
}

class Viagem {
  const Viagem({
    required this.id,
    required this.rota,
    required this.patrimonio,
    required this.motoristaId,
    required this.idaInicio,
    required this.idaFim,
    required this.voltaInicio,
    required this.voltaFim,
    this.alunos = const {},
  });
  final String id;
  final String rota;
  final String patrimonio;
  final String motoristaId;

  /// 'HH:mm'.
  final String idaInicio;
  final String idaFim;
  final String voltaInicio;
  final String voltaFim;

  final Set<String> alunos;

  Viagem copiar({
    Set<String>? alunos,
    String? patrimonio,
    String? motoristaId,
    String? idaInicio,
    String? idaFim,
    String? voltaInicio,
    String? voltaFim,
  }) => Viagem(
    id: id,
    rota: rota,
    patrimonio: patrimonio ?? this.patrimonio,
    motoristaId: motoristaId ?? this.motoristaId,
    idaInicio: idaInicio ?? this.idaInicio,
    idaFim: idaFim ?? this.idaFim,
    voltaInicio: voltaInicio ?? this.voltaInicio,
    voltaFim: voltaFim ?? this.voltaFim,
    alunos: alunos ?? this.alunos,
  );
}

enum StatusRequisicao {
  pendente('Pendente'),
  aceita('Aceita'),
  recusada('Recusada');

  const StatusRequisicao(this.rotulo);
  final String rotulo;
}

class RequisicaoTransporte {
  const RequisicaoTransporte({
    required this.id,
    required this.alunoId,
    required this.escolaId,
    required this.motivo,
    required this.em,
    this.status = StatusRequisicao.pendente,
    this.viagemId,
    this.justificativa = '',
  });
  final String id;
  final String alunoId;
  final String escolaId;
  final String motivo;
  final DateTime em;
  final StatusRequisicao status;
  final String? viagemId;
  final String justificativa;
}

class ManutencaoVeiculo {
  const ManutencaoVeiculo({
    required this.patrimonio,
    required this.controle,
    required this.valor,
    required this.elemento,
    required this.ficha,
    required this.fornecedor,
    required this.mes,
    required this.ano,
    required this.empenho,
    required this.dataEmpenho,
    required this.verba,
    required this.situacao,
  });
  final String patrimonio;
  final String controle;
  final double valor;

  /// Serviço ou peça.
  final String elemento;
  final String ficha;
  final String fornecedor;
  final int mes;
  final int ano;
  final String empenho;
  final DateTime dataEmpenho;
  final String verba;
  final String situacao;
}

class Abastecimento {
  const Abastecimento({
    required this.patrimonio,
    required this.motoristaId,
    required this.kmAnterior,
    required this.kmAtual,
    required this.litros,
    required this.em,
  });
  final String patrimonio;
  final String motoristaId;
  final int kmAnterior;
  final int kmAtual;
  final double litros;
  final DateTime em;
}

enum StatusVeiculo {
  transito('Em trânsito'),
  parado('Parado'),
  atrasado('Atrasado'),
  finalizado('Finalizado');

  const StatusVeiculo(this.rotulo);
  final String rotulo;
}

class PosicaoVeiculo {
  const PosicaoVeiculo(this.patrimonio, this.ponto, this.em, this.status);
  final String patrimonio;
  final (double, double) ponto;
  final DateTime em;
  final StatusVeiculo status;
}

/// Distância entre dois pontos pelo traçado urbano: linha reta × 1,3
/// (o mesmo fator da estimativa de rota do aluno).
double kmTrecho((double, double) a, (double, double) b) =>
    distanciaKm(a, b) * 1.3;

/// km útil (com aluno), ocioso (sem aluno: garagem↔primeira parada e
/// escola↔garagem) e total, ida e volta, sem digitação (967).
({double util, double ocioso, double total, double ida, double volta}) kmRota(
  RotaTransporte r,
) {
  final escola = coordenadasEscolas[r.escolaId];
  if (r.paradas.isEmpty || escola == null) {
    return (util: 0, ocioso: 0, total: 0, ida: 0, volta: 0);
  }
  var util = 0.0;
  for (var i = 0; i < r.paradas.length; i++) {
    util += kmTrecho(
      r.paradas[i].ponto,
      i + 1 < r.paradas.length ? r.paradas[i + 1].ponto : escola,
    );
  }
  // ida: garagem → 1ª parada (ocioso) e paradas → escola (útil); escola →
  // garagem (ocioso). A volta repete o percurso no sentido contrário.
  final ociosoIda =
      kmTrecho(r.garagem, r.paradas.first.ponto) + kmTrecho(escola, r.garagem);
  final ida = util + ociosoIda;
  return (
    util: util * 2,
    ocioso: ociosoIda * 2,
    total: ida * 2,
    ida: ida,
    volta: ida,
  );
}

/// Distância de cada ponto ao próximo (968).
List<(String, double)> trechos(RotaTransporte r) {
  final escola = coordenadasEscolas[r.escolaId];
  return [
    for (var i = 0; i < r.paradas.length; i++)
      (
        r.paradas[i].nome,
        i + 1 < r.paradas.length
            ? kmTrecho(r.paradas[i].ponto, r.paradas[i + 1].ponto)
            : (escola == null ? 0 : kmTrecho(r.paradas[i].ponto, escola)),
      ),
  ];
}

int _min(String hhmm) {
  final p = hhmm.split(':');
  return (int.tryParse(p.first) ?? 0) * 60 +
      (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

/// Status pela posição anterior e pelo horário da viagem (977): passou do
/// fim da volta → finalizado; não andou 20 m → parado; passou do horário de
/// chegada com tolerância de 10 min → atrasado; senão, em trânsito.
StatusVeiculo statusVeiculo(
  Viagem? v,
  (double, double)? anterior,
  (double, double) atual,
  DateTime agora,
) {
  final m = agora.hour * 60 + agora.minute;
  if (v != null && m > _min(v.voltaFim) + 30) return StatusVeiculo.finalizado;
  if (anterior != null && distanciaKm(anterior, atual) < .02) {
    return StatusVeiculo.parado;
  }
  if (v != null &&
      ((m > _min(v.idaFim) + 10 && m < _min(v.voltaInicio)) ||
          m > _min(v.voltaFim) + 10)) {
    return StatusVeiculo.atrasado;
  }
  return StatusVeiculo.transito;
}

class EstadoTransporte {
  const EstadoTransporte({
    this.tipos = const [],
    this.combustiveis = const [],
    this.veiculos = const [],
    this.motoristas = const [],
    this.rotas = const [],
    this.viagens = const [],
    this.requisicoes = const [],
    this.manutencoes = const [],
    this.abastecimentos = const [],
    this.posicoes = const {},
    this.intervaloGps = 30,
  });
  final List<TipoVeiculo> tipos;
  final List<(String, String)> combustiveis;
  final List<Veiculo> veiculos;
  final List<Motorista> motoristas;
  final List<RotaTransporte> rotas;
  final List<Viagem> viagens;
  final List<RequisicaoTransporte> requisicoes;
  final List<ManutencaoVeiculo> manutencoes;
  final List<Abastecimento> abastecimentos;

  /// patrimônio → última posição.
  final Map<String, PosicaoVeiculo> posicoes;

  /// Segundos entre envios do GPS (976).
  final int intervaloGps;

  Veiculo? veiculo(String p) =>
      veiculos.where((v) => v.patrimonio == p).firstOrNull;
  RotaTransporte? rota(String c) =>
      rotas.where((r) => r.codigo == c).firstOrNull;
  Viagem? viagemDoAluno(String alunoId) =>
      viagens.where((v) => v.alunos.contains(alunoId)).firstOrNull;

  EstadoTransporte copiar({
    List<TipoVeiculo>? tipos,
    List<(String, String)>? combustiveis,
    List<Veiculo>? veiculos,
    List<Motorista>? motoristas,
    List<RotaTransporte>? rotas,
    List<Viagem>? viagens,
    List<RequisicaoTransporte>? requisicoes,
    List<ManutencaoVeiculo>? manutencoes,
    List<Abastecimento>? abastecimentos,
    Map<String, PosicaoVeiculo>? posicoes,
    int? intervaloGps,
  }) => EstadoTransporte(
    tipos: tipos ?? this.tipos,
    combustiveis: combustiveis ?? this.combustiveis,
    veiculos: veiculos ?? this.veiculos,
    motoristas: motoristas ?? this.motoristas,
    rotas: rotas ?? this.rotas,
    viagens: viagens ?? this.viagens,
    requisicoes: requisicoes ?? this.requisicoes,
    manutencoes: manutencoes ?? this.manutencoes,
    abastecimentos: abastecimentos ?? this.abastecimentos,
    posicoes: posicoes ?? this.posicoes,
    intervaloGps: intervaloGps ?? this.intervaloGps,
  );
}

class TransporteNotifier extends Notifier<EstadoTransporte> {
  @override
  EstadoTransporte build() {
    final h = ref.read(hojeGestaoProvider);
    const garagem = (
      -21.2555553,
      -50.6450878,
    ); // fictícia, na R. Duque de Caxias
    Parada p(String rua, String n, String bairro) => Parada(
      rua,
      '$rua, $n — $bairro, Guararapes, SP, Brasil',
      coordenadasRuas[rua]!,
    );
    return EstadoTransporte(
      tipos: const [
        TipoVeiculo('TV1', 'Ônibus escolar', 44),
        TipoVeiculo('TV2', 'Micro-ônibus', 29),
        TipoVeiculo('TV3', 'Van', 15),
      ],
      combustiveis: const [
        ('C1', 'Diesel S10'),
        ('C2', 'Gasolina'),
        ('C3', 'Etanol'),
      ],
      veiculos: const [
        Veiculo(
          patrimonio: 'PAT-0101',
          tipo: 'TV1',
          modelo: 'Ônibus escolar (exemplo)',
          placa: 'EXE1A01',
          renavam: '00000000101',
          chassi: '9BWEXEMPLO0000101',
          cor: 'Amarela',
          combustivel: 'Diesel S10',
          capacidade: 44,
          verba: 'Caminho da Escola',
        ),
        Veiculo(
          patrimonio: 'PAT-0102',
          tipo: 'TV2',
          modelo: 'Micro-ônibus (exemplo)',
          placa: 'EXE1A02',
          renavam: '00000000102',
          chassi: '9BWEXEMPLO0000102',
          cor: 'Amarela',
          combustivel: 'Diesel S10',
          capacidade: 29,
          verba: 'PNATE',
        ),
        Veiculo(
          patrimonio: 'TER-0201',
          tipo: 'TV3',
          modelo: 'Van (exemplo)',
          placa: 'EXE1A03',
          renavam: '00000000103',
          chassi: '9BWEXEMPLO0000103',
          cor: 'Branca',
          combustivel: 'Diesel S10',
          capacidade: 15,
          verba: 'Contrato de terceirização',
          frotaPropria: false,
        ),
      ],
      motoristas: [
        Motorista(
          id: 'mot-1',
          nome: 'Motorista de exemplo 1',
          categoriaCnh: 'D',
          validadeCnh: DateTime(h.year + 2, 5, 10),
          validadeCurso: DateTime(h.year + 1, 3, 1),
        ),
        Motorista(
          id: 'mot-2',
          nome: 'Motorista de exemplo 2',
          categoriaCnh: 'D',
          validadeCnh: h.add(const Duration(days: 20)),
          validadeCurso: h.subtract(const Duration(days: 5)),
        ),
      ],
      rotas: [
        RotaTransporte(
          codigo: 'R01',
          nome: 'Centro → EMEB (esc-01)',
          bairroInicial: 'Centro',
          bairroFinal: 'Centro',
          garagem: garagem,
          paradas: [
            p('Rua Rio de Janeiro', '120', 'Centro'),
            p('Rua Minas Gerais', '45', 'Centro'),
            p('Rua Marechal Deodoro', '300', 'Centro'),
          ],
          escolaId: 'esc-01',
          homologadaEm: DateTime(h.year, 2, 1),
        ),
        RotaTransporte(
          codigo: 'R02',
          nome: 'Av. Tiradentes → esc-09',
          bairroInicial: 'Av. Tiradentes',
          bairroFinal: 'Centro',
          garagem: garagem,
          paradas: [
            p('Avenida Tiradentes', '900', 'Bairro de exemplo'),
            p('Avenida Rio Branco', '210', 'Centro'),
          ],
          escolaId: 'esc-09',
          homologadaEm: DateTime(h.year, 2, 1),
        ),
      ],
      viagens: const [
        Viagem(
          id: 'V01',
          rota: 'R01',
          patrimonio: 'PAT-0101',
          motoristaId: 'mot-1',
          idaInicio: '06:20',
          idaFim: '06:55',
          voltaInicio: '11:50',
          voltaFim: '12:30',
          alunos: {'al-2'},
        ),
        Viagem(
          id: 'V02',
          rota: 'R02',
          patrimonio: 'TER-0201',
          motoristaId: 'mot-2',
          idaInicio: '06:30',
          idaFim: '07:00',
          voltaInicio: '12:00',
          voltaFim: '12:35',
        ),
      ],
      requisicoes: [
        RequisicaoTransporte(
          id: 'rq-1',
          alunoId: 'al-7',
          escolaId: 'esc-01',
          motivo: 'Mora a mais de 2 km da escola',
          em: h.subtract(const Duration(days: 3)),
        ),
      ],
      manutencoes: [
        ManutencaoVeiculo(
          patrimonio: 'PAT-0101',
          controle: 'SOL-001',
          valor: 1280,
          elemento: 'Peça',
          ficha: 'Ficha 120',
          fornecedor: 'Fornecedor de exemplo',
          mes: h.month,
          ano: h.year,
          empenho: 'NE 0001',
          dataEmpenho: h.subtract(const Duration(days: 12)),
          verba: 'PNATE',
          situacao: 'Concluída',
        ),
      ],
      posicoes: {
        'PAT-0101': PosicaoVeiculo(
          'PAT-0101',
          coordenadasRuas['Rua Minas Gerais']!,
          h,
          StatusVeiculo.transito,
        ),
        'TER-0201': PosicaoVeiculo(
          'TER-0201',
          coordenadasRuas['Avenida Tiradentes']!,
          h,
          StatusVeiculo.atrasado,
        ),
        'PAT-0102': PosicaoVeiculo(
          'PAT-0102',
          garagem,
          h,
          StatusVeiculo.finalizado,
        ),
      },
    );
  }

  bool get _sme => ref.read(usuarioGestaoProvider).daRede;

  // requisições
  String? requisitar(String alunoId, String escolaId, String motivo) {
    if (motivo.trim().isEmpty) return 'Informe o motivo';
    if (state.viagemDoAluno(alunoId) != null) {
      return 'Aluno já está numa viagem';
    }
    if (state.requisicoes.any(
      (r) => r.alunoId == alunoId && r.status == StatusRequisicao.pendente,
    )) {
      return 'Já há requisição pendente';
    }
    state = state.copiar(
      requisicoes: [
        ...state.requisicoes,
        RequisicaoTransporte(
          id: 'rq-${state.requisicoes.length + 1}',
          alunoId: alunoId,
          escolaId: escolaId,
          motivo: motivo.trim(),
          em: DateTime.now(),
        ),
      ],
    );
    return null;
  }

  /// Aceite já inclui o aluno na viagem (943), respeitando a lotação.
  String? aceitar(String id, String viagemId) {
    if (!_sme) return 'Só a Secretaria aceita requisições';
    final r = state.requisicoes.firstWhere((x) => x.id == id);
    final v = state.viagens.firstWhere((x) => x.id == viagemId);
    final cap = state.veiculo(v.patrimonio)?.capacidade ?? 0;
    if (v.alunos.length >= cap) return 'Viagem lotada ($cap lugares)';
    state = state.copiar(
      viagens: [
        for (final x in state.viagens)
          x.id == viagemId ? x.copiar(alunos: {...x.alunos, r.alunoId}) : x,
      ],
      requisicoes: [
        for (final x in state.requisicoes)
          x.id == id
              ? RequisicaoTransporte(
                  id: x.id,
                  alunoId: x.alunoId,
                  escolaId: x.escolaId,
                  motivo: x.motivo,
                  em: x.em,
                  status: StatusRequisicao.aceita,
                  viagemId: viagemId,
                )
              : x,
      ],
    );
    return null;
  }

  String? recusar(String id, String justificativa) {
    if (!_sme) return 'Só a Secretaria recusa requisições';
    if (justificativa.trim().isEmpty) return 'Justifique a recusa';
    state = state.copiar(
      requisicoes: [
        for (final x in state.requisicoes)
          x.id == id
              ? RequisicaoTransporte(
                  id: x.id,
                  alunoId: x.alunoId,
                  escolaId: x.escolaId,
                  motivo: x.motivo,
                  em: x.em,
                  status: StatusRequisicao.recusada,
                  justificativa: justificativa.trim(),
                )
              : x,
      ],
    );
    return null;
  }

  // cadastros
  String? salvarRota(RotaTransporte r) {
    if (r.codigo.trim().isEmpty || r.nome.trim().isEmpty) {
      return 'Informe código e nome';
    }
    if (r.paradas.isEmpty) return 'Inclua ao menos uma parada';
    state = state.copiar(
      rotas: [
        for (final x in state.rotas)
          if (x.codigo != r.codigo) x,
        r,
      ],
    );
    return null;
  }

  /// Não exclui rota com escola atendida ou usada em viagem (950).
  String? excluirRota(String codigo) {
    if (state.viagens.any((v) => v.rota == codigo)) {
      return 'Rota usada em viagem: não pode ser excluída';
    }
    if (state.rota(codigo)?.escolaId.isNotEmpty ?? false) {
      return 'Rota com escola de atendimento: não pode ser excluída';
    }
    state = state.copiar(
      rotas: [
        for (final x in state.rotas)
          if (x.codigo != codigo) x,
      ],
    );
    return null;
  }

  String? salvarViagem(Viagem v) {
    final h = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    if ([
      v.idaInicio,
      v.idaFim,
      v.voltaInicio,
      v.voltaFim,
    ].any((x) => !h.hasMatch(x))) {
      return 'Horários no formato HH:mm';
    }
    if (_min(v.idaFim) <= _min(v.idaInicio) ||
        _min(v.voltaFim) <= _min(v.voltaInicio)) {
      return 'Fim deve ser depois do início';
    }
    if (state.rota(v.rota) == null || state.veiculo(v.patrimonio) == null) {
      return 'Rota ou veículo inexistente';
    }
    final m = state.motoristas.where((x) => x.id == v.motoristaId).firstOrNull;
    final hoje = ref.read(hojeGestaoProvider);
    if (m == null) return 'Escolha o motorista';
    if (m.validadeCnh.isBefore(hoje) || m.validadeCurso.isBefore(hoje)) {
      return 'Motorista com CNH ou curso vencido';
    }
    state = state.copiar(
      viagens: [
        for (final x in state.viagens)
          if (x.id != v.id) x,
        v,
      ],
    );
    return null;
  }

  String? salvarVeiculo(Veiculo v) {
    if (v.patrimonio.trim().isEmpty || v.placa.trim().isEmpty) {
      return 'Informe patrimônio e placa';
    }
    if (!RegExp(r'^[A-Z]{3}\d[A-Z0-9]\d{2}$').hasMatch(v.placa.toUpperCase())) {
      return 'Placa inválida (ABC1D23)';
    }
    state = state.copiar(
      veiculos: [
        for (final x in state.veiculos)
          if (x.patrimonio != v.patrimonio) x,
        v,
      ],
    );
    return null;
  }

  String? salvarMotorista(Motorista m) {
    if (m.nome.trim().isEmpty) return 'Informe o nome';
    if (m.categoriaCnh != 'D' && m.categoriaCnh != 'E') {
      return 'Transporte escolar exige CNH D ou E (CTB, art. 138)';
    }
    state = state.copiar(
      motoristas: [
        for (final x in state.motoristas)
          if (x.id != m.id) x,
        m,
      ],
    );
    return null;
  }

  void tipo(TipoVeiculo t) => state = state.copiar(
    tipos: [
      for (final x in state.tipos)
        if (x.codigo != t.codigo) x,
      t,
    ],
  );
  void combustivel(String codigo, String nome) => state = state.copiar(
    combustiveis: [
      for (final x in state.combustiveis)
        if (x.$1 != codigo) x,
      (codigo, nome),
    ],
  );

  String? manutencao(ManutencaoVeiculo m) {
    if (m.valor <= 0 || m.controle.trim().isEmpty) {
      return 'Informe controle e valor';
    }
    state = state.copiar(manutencoes: [...state.manutencoes, m]);
    return null;
  }

  String? abastecer(Abastecimento a) {
    if (a.kmAtual <= a.kmAnterior) {
      return 'Km atual deve ser maior que o anterior';
    }
    if (a.litros <= 0) return 'Informe os litros';
    state = state.copiar(abastecimentos: [...state.abastecimentos, a]);
    return null;
  }

  /// Último km registrado do veículo (abastecimento anterior).
  int kmAnterior(String patrimonio) => state.abastecimentos
      .where((a) => a.patrimonio == patrimonio)
      .fold(0, (m, a) => a.kmAtual > m ? a.kmAtual : m);

  // GPS
  void intervalo(int s) => state = state.copiar(intervaloGps: s.clamp(5, 600));

  /// Recebe a coordenada do GPS/aplicativo do motorista (976).
  void receberPosicao(String patrimonio, double lat, double lon, DateTime em) {
    final v = state.viagens
        .where((x) => x.patrimonio == patrimonio)
        .firstOrNull;
    final ant = state.posicoes[patrimonio]?.ponto;
    state = state.copiar(
      posicoes: {
        ...state.posicoes,
        patrimonio: PosicaoVeiculo(
          patrimonio,
          (lat, lon),
          em,
          statusVeiculo(v, ant, (lat, lon), em),
        ),
      },
    );
  }
}

final transporteProvider =
    NotifierProvider<TransporteNotifier, EstadoTransporte>(
      TransporteNotifier.new,
    );
