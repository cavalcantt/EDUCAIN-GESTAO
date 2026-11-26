import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Consumos das unidades (TR do PE 056/2026, itens 867 a 875: telefones,
// medidores de energia e hidrômetros, com lançamento mensal e relatório
// anual) e Suporte Técnico de Informática (itens 1208 a 1220: ordens de
// serviço abertas por qualquer unidade, atendimento, conclusão e
// relatórios). Valores, números e ordens de exemplo são fictícios.

enum TipoConsumo {
  telefone('Telefone', 'Número'),
  energia('Energia elétrica', 'Medidor (instalação)'),
  agua('Água', 'Hidrômetro');

  const TipoConsumo(this.rotulo, this.identificador);
  final String rotulo;
  final String identificador;
}

class PontoConsumo {
  const PontoConsumo({
    required this.id,
    required this.escolaId,
    required this.tipo,
    required this.codigo,
    this.descricao = '',
  });
  final String id;
  final String escolaId;
  final TipoConsumo tipo;

  /// Número de telefone, nº do medidor ou do hidrômetro.
  final String codigo;
  final String descricao;
}

class EstadoConsumo {
  const EstadoConsumo({this.pontos = const [], this.lancamentos = const {}});
  final List<PontoConsumo> pontos;

  /// 'ponto|ano|mes' → valor da fatura.
  final Map<String, double> lancamentos;

  double valor(String pontoId, int ano, int mes) =>
      lancamentos['$pontoId|$ano|$mes'] ?? 0;

  EstadoConsumo copiar({
    List<PontoConsumo>? pontos,
    Map<String, double>? lancamentos,
  }) => EstadoConsumo(
    pontos: pontos ?? this.pontos,
    lancamentos: lancamentos ?? this.lancamentos,
  );
}

class ConsumoNotifier extends Notifier<EstadoConsumo> {
  @override
  EstadoConsumo build() {
    final h = ref.read(hojeGestaoProvider);
    final pontos = [
      const PontoConsumo(
        id: 'tel-1',
        escolaId: 'esc-01',
        tipo: TipoConsumo.telefone,
        codigo: '(18) 3606-0001',
        descricao: 'Secretaria',
      ),
      const PontoConsumo(
        id: 'tel-2',
        escolaId: 'esc-01',
        tipo: TipoConsumo.telefone,
        codigo: '(18) 3606-0002',
        descricao: 'Direção',
      ),
      const PontoConsumo(
        id: 'ene-1',
        escolaId: 'esc-01',
        tipo: TipoConsumo.energia,
        codigo: '0012345678',
      ),
      const PontoConsumo(
        id: 'agu-1',
        escolaId: 'esc-01',
        tipo: TipoConsumo.agua,
        codigo: 'H-554433',
      ),
    ];
    return EstadoConsumo(
      pontos: pontos,
      lancamentos: {
        for (var m = 1; m < h.month; m++) ...{
          'tel-1|${h.year}|$m': 89.9,
          'tel-2|${h.year}|$m': 89.9,
          'ene-1|${h.year}|$m': m == 7 ? 610 : 1180 + m * 12,
          'agu-1|${h.year}|$m': m == 7 ? 210 : 395 + m * 4,
        },
      },
    );
  }

  String? cadastrar(PontoConsumo p) {
    if (p.codigo.trim().isEmpty) {
      return 'Informe o ${p.tipo.identificador.toLowerCase()}';
    }
    if (state.pontos.any(
      (x) => x.tipo == p.tipo && x.codigo == p.codigo.trim(),
    )) {
      return 'Já cadastrado';
    }
    state = state.copiar(pontos: [...state.pontos, p]);
    return null;
  }

  String? lancar(String pontoId, int ano, int mes, double valor) {
    if (valor < 0) return 'Valor inválido';
    state = state.copiar(
      lancamentos: {...state.lancamentos, '$pontoId|$ano|$mes': valor},
    );
    return null;
  }
}

final consumoProvider = NotifierProvider<ConsumoNotifier, EstadoConsumo>(
  ConsumoNotifier.new,
);

// ── suporte técnico de informática ───────────────────────────────────────

enum StatusOs {
  solicitado('Solicitado'),
  agendado('Agendado'),
  andamento('Em andamento'),
  concluido('Concluído');

  const StatusOs(this.rotulo);
  final String rotulo;
}

class OrdemServico {
  const OrdemServico({
    required this.id,
    required this.numero,
    required this.escolaId,
    required this.solicitante,
    required this.defeito,
    required this.criadaEm,
    this.responsavel = '',
    this.status = StatusOs.solicitado,
    this.notaFiscal = '',
    this.empenho = '',
    this.previsao,
    this.valorProdutos = 0,
    this.valorServico = 0,
    this.observacaoFinal = '',
    this.historico = const [],
  });
  final String id;
  final String numero;
  final String escolaId;
  final String solicitante;
  final String defeito;
  final DateTime criadaEm;
  final String responsavel;
  final StatusOs status;
  final String notaFiscal;
  final String empenho;
  final DateTime? previsao;
  final double valorProdutos;
  final double valorServico;
  final String observacaoFinal;
  final List<String> historico;

  OrdemServico copiar({
    String? responsavel,
    StatusOs? status,
    String? notaFiscal,
    String? empenho,
    DateTime? previsao,
    double? valorProdutos,
    double? valorServico,
    String? observacaoFinal,
    String? defeito,
    String? evento,
  }) => OrdemServico(
    id: id,
    numero: numero,
    escolaId: escolaId,
    solicitante: solicitante,
    defeito: defeito ?? this.defeito,
    criadaEm: criadaEm,
    responsavel: responsavel ?? this.responsavel,
    status: status ?? this.status,
    notaFiscal: notaFiscal ?? this.notaFiscal,
    empenho: empenho ?? this.empenho,
    previsao: previsao ?? this.previsao,
    valorProdutos: valorProdutos ?? this.valorProdutos,
    valorServico: valorServico ?? this.valorServico,
    observacaoFinal: observacaoFinal ?? this.observacaoFinal,
    historico: evento == null ? historico : [...historico, evento],
  );
}

class OsNotifier extends Notifier<List<OrdemServico>> {
  @override
  List<OrdemServico> build() {
    final h = ref.read(hojeGestaoProvider);
    return [
      OrdemServico(
        id: 'os-1',
        numero: 'OS ${h.year}/001',
        escolaId: 'esc-03',
        solicitante: 'Secretaria escolar',
        defeito: 'Impressora da secretaria não puxa papel',
        criadaEm: h.subtract(const Duration(days: 3)),
        responsavel: 'Técnico de TI da SME',
        status: StatusOs.agendado,
        previsao: h.add(const Duration(days: 2)),
        historico: const ['Aberta', 'Agendada'],
      ),
    ];
  }

  String _hora() {
    final n = DateTime.now();
    return '${n.day}/${n.month} ${n.hour}:${n.minute.toString().padLeft(2, '0')}';
  }

  /// Qualquer unidade abre (1217).
  String? abrir(String escolaId, String defeito) {
    if (defeito.trim().isEmpty) return 'Descreva o defeito';
    final ano = ref.read(hojeGestaoProvider).year;
    final n = state.where((o) => o.numero.contains('$ano/')).length + 1;
    state = [
      ...state,
      OrdemServico(
        id: 'os-${DateTime.now().microsecondsSinceEpoch}',
        numero: 'OS $ano/${n.toString().padLeft(3, '0')}',
        escolaId: escolaId,
        solicitante: ref.read(usuarioGestaoProvider).nome,
        defeito: defeito.trim(),
        criadaEm: DateTime.now(),
        historico: ['${_hora()} aberta'],
      ),
    ];
    return null;
  }

  void _trocar(OrdemServico o) =>
      state = [for (final x in state) x.id == o.id ? o : x];

  String? editar(
    String id, {
    String? responsavel,
    String? notaFiscal,
    String? empenho,
    DateTime? previsao,
    double? valorProdutos,
    double? valorServico,
    String? defeito,
  }) {
    final o = state.firstWhere((x) => x.id == id);
    _trocar(
      o.copiar(
        responsavel: responsavel,
        notaFiscal: notaFiscal,
        empenho: empenho,
        previsao: previsao,
        valorProdutos: valorProdutos,
        valorServico: valorServico,
        defeito: defeito,
        status: previsao != null && o.status == StatusOs.solicitado
            ? StatusOs.agendado
            : null,
        evento: '${_hora()} editada',
      ),
    );
    return null;
  }

  /// Exclusão só de solicitação ainda não atendida (1211).
  String? excluir(String id) {
    if (state.firstWhere((x) => x.id == id).status != StatusOs.solicitado) {
      return 'Só exclui solicitação ainda não atendida';
    }
    state = [
      for (final x in state)
        if (x.id != id) x,
    ];
    return null;
  }

  String? iniciar(String id) {
    final o = state.firstWhere((x) => x.id == id);
    if (o.responsavel.isEmpty) return 'Designe o funcionário responsável';
    if (o.status == StatusOs.concluido) return 'Já concluída';
    _trocar(
      o.copiar(
        status: StatusOs.andamento,
        evento: '${_hora()} atendimento iniciado',
      ),
    );
    return null;
  }

  String? concluir(String id, String observacao) {
    final o = state.firstWhere((x) => x.id == id);
    if (o.status != StatusOs.andamento) {
      return 'Inicie o atendimento antes de concluir';
    }
    if (observacao.trim().isEmpty) return 'Informe as observações finais';
    _trocar(
      o.copiar(
        status: StatusOs.concluido,
        observacaoFinal: observacao.trim(),
        evento: '${_hora()} concluída',
      ),
    );
    return null;
  }

  /// Volta concluída para agendada ou em andamento (1216).
  String? reabrir(String id, StatusOs para) {
    final o = state.firstWhere((x) => x.id == id);
    if (o.status != StatusOs.concluido ||
        para == StatusOs.concluido ||
        para == StatusOs.solicitado) {
      return 'Só volta concluída para agendada ou em andamento';
    }
    _trocar(
      o.copiar(
        status: para,
        evento: '${_hora()} retornou para ${para.rotulo.toLowerCase()}',
      ),
    );
    return null;
  }
}

final osProvider = NotifierProvider<OsNotifier, List<OrdemServico>>(
  OsNotifier.new,
);
