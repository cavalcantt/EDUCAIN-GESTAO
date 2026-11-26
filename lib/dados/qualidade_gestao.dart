import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Avaliação de qualidade de serviços terceirizados — limpeza e conservação
// (TR do PE 056/2026, itens 1221 a 1309).
//
// Conceitos, pontos, fórmula e faixas de liberação da fatura seguem o modelo
// do Estado de São Paulo (Anexo VII — Avaliação da Qualidade dos Serviços de
// Limpeza, Asseio e Conservação Predial, edital da Fundação Florestal,
// SEI 262.00006316/2025-17): Ótimo 100, Bom 80, Regular 50, Ruim 30;
// nota = soma dos pontos ÷ itens vistoriados (N/A fica fora); ≥ 90 libera
// 100%, ≥ 70 → 90%, ≥ 60 → 80%, ≥ 50 → 65%, abaixo → 50%. O catálogo de
// itens é o do mesmo anexo (itens 4.2 a 4.7). Respostas são fictícias.

/// Departamento Municipal de Educação (DME) dono dos períodos.
const dmeGuararapes = 'dme-guararapes';
const nomesDme = {
  dmeGuararapes: 'Departamento Municipal de Educação de Guararapes',
};

enum Conceito {
  otimo('Ótimo', 100),
  bom('Bom', 80),
  regular('Regular', 50),
  ruim('Ruim', 30),
  na('N/A', null);

  const Conceito(this.rotulo, this.pontos);
  final String rotulo;

  /// Nulo = não se aplica (fora do denominador).
  final int? pontos;
}

class CategoriaQualidade {
  const CategoriaQualidade(this.id, this.nome, this.itens);
  final String id;
  final String nome;
  final List<String> itens;
}

/// Catálogo oficial (Anexo VII, itens 4.2 a 4.7).
const catalogoQualidade = [
  CategoriaQualidade('esp', 'Especificações técnicas e boas práticas', [
    'Documentos que comprovam que produtos, EPIs e aparelhos atendem às especificações técnicas e socioambientais',
    'Medidas adotadas para reduzir o consumo de água e energia',
    'Comprovação dos treinamentos realizados no período',
  ]),
  CategoriaQualidade('amb', 'Todos os ambientes', [
    'Armários (face externa)',
    'Prateleiras',
    'Batentes',
    'Paredes',
    'Filtros e/ou bebedouros',
    'Pias',
    'Mesas',
    'Torneiras',
    'Cadeiras',
    'Corrimãos',
    'Móveis em geral',
    'Cestos de lixo',
    'Cortinas e/ou persianas',
    'Tomadas',
    'Placas indicativas',
    'Pisos',
    'Divisórias',
    'Peitoril das janelas',
    'Dispensadores de papel toalha',
    'Quadros em geral',
    'Dispensadores de papel higiênico',
    'Portas',
    'Escadas',
    'Extintores de incêndio',
    'Ralos',
    'Espelhos',
    'Interruptores',
    'Rodapés',
    'Saídas de ar-condicionado',
    'Gabinetes (pias)',
    'Saboneteiras (face externa)',
    'Teto',
    'Janelas (face externa)',
    'Janelas (face interna)',
    'Ventiladores',
    'Luminárias (e similares)',
    'Vidros internos',
    'Luzes de emergência',
    'Vidros externos (face interna)',
    'Maçanetas',
    'Vidros externos (face externa)',
  ]),
  CategoriaQualidade('san', 'Sanitários e vestiários', [
    'Abastecimento de material higiênico',
    'Pisos',
    'Azulejos',
    'Portas (batentes, maçaneta)',
    'Box',
    'Ralos',
    'Chuveiros',
    'Rodapés',
    'Cestos de lixo',
    'Saboneteiras (face externa)',
    'Dispensadores de papel toalha',
    'Dispensadores de papel higiênico',
    'Tomadas',
    'Divisórias (granito)',
    'Torneiras',
    'Espelhos',
    'Teto',
    'Gabinetes',
    'Válvulas de descarga',
    'Interruptores',
    'Vasos sanitários',
    'Janelas',
    'Vidros do box',
    'Luminárias (e similares)',
    'Parapeitos',
    'Pias',
    'Vidros internos',
  ]),
  CategoriaQualidade('liv', 'Áreas livres — saguão, pátio, hall e salão', [
    'Pisos',
    'Escadas',
    'Rampas',
    'Elevadores',
  ]),
  CategoriaQualidade('equ', 'Equipamentos e utensílios de limpeza', [
    'Equipamentos',
    'Produtos de limpeza',
  ]),
  CategoriaQualidade('uni', 'Apresentação e uniformes', [
    'Equipamentos de proteção individual (EPIs)',
    'Uniforme',
  ]),
];

String chaveItem(String categoriaId, int indice) => '$categoriaId#$indice';

/// Faixas do anexo: (nota mínima, % da fatura liberado).
const faixasFatura = [
  (90.0, 100.0),
  (70.0, 90.0),
  (60.0, 80.0),
  (50.0, 65.0),
  (0.0, 50.0),
];

double percentualFatura(double nota) =>
    faixasFatura.firstWhere((f) => nota >= f.$1).$2;

String rotuloFaixa(double pct) => switch (pct) {
  100 => 'nota ≥ 90 → 100%',
  90 => '70 a 89 → 90%',
  80 => '60 a 69 → 80%',
  65 => '50 a 59 → 65%',
  _ => '< 50 → 50%',
};

/// Soma, itens efetivamente avaliados (sem N/A) e nota (1271 a 1274).
({int soma, int total, double nota}) calcularNota(
  Map<String, Conceito> respostas,
) {
  var soma = 0, total = 0;
  for (final c in respostas.values) {
    if (c.pontos == null) continue;
    soma += c.pontos!;
    total++;
  }
  return (soma: soma, total: total, nota: total == 0 ? 0 : soma / total);
}

class Executor {
  const Executor(this.nome, this.cpf);
  final String nome;
  final String cpf;
}

class LiberacaoEscola {
  const LiberacaoEscola({
    required this.liberada,
    required this.por,
    required this.em,
    this.dme = dmeGuararapes,
  });
  final bool liberada;
  final Executor por;
  final DateTime em;
  final String dme;
}

/// Regra individual da escola no período: prevalece sobre a global (1253).
class RegraEscola {
  const RegraEscola({required this.aberto, required this.dataLimite});
  final bool aberto;
  final DateTime dataLimite;
}

class PeriodoQualidade {
  const PeriodoQualidade({
    required this.id,
    required this.ano,
    required this.mes,
    required this.dataLimite,
    this.dme = dmeGuararapes,
    this.aberto = true,
    this.regras = const {},
  });
  final String id;
  final String dme;
  final int ano;
  final int mes;
  final DateTime dataLimite;
  final bool aberto;
  final Map<String, RegraEscola> regras;

  String get rotulo => '${_meses[mes - 1]}/$ano';

  PeriodoQualidade copiar({
    bool? aberto,
    DateTime? dataLimite,
    Map<String, RegraEscola>? regras,
  }) => PeriodoQualidade(
    id: id,
    dme: dme,
    ano: ano,
    mes: mes,
    dataLimite: dataLimite ?? this.dataLimite,
    aberto: aberto ?? this.aberto,
    regras: regras ?? this.regras,
  );
}

const _meses = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

enum StatusAvaliacao {
  rascunho('Rascunho'),
  finalizada('Finalizada'),
  cancelada('Cancelada');

  const StatusAvaliacao(this.rotulo);
  final String rotulo;
}

enum MotivoEstorno {
  erroPreenchimento('Erro de preenchimento pela escola'),
  conceitoSemEvidencia('Conceito sem evidência na vistoria'),
  contestacaoAcatada('Contestação da contratada acatada'),
  avaliacaoForaDoPadrao('Avaliação fora do padrão do contrato'),
  outro('Outro');

  const MotivoEstorno(this.rotulo);
  final String rotulo;
}

/// Uma por período e escola; o id não muda nem no estorno (1278, 1292).
class AvaliacaoQualidade {
  const AvaliacaoQualidade({
    required this.id,
    required this.periodoId,
    required this.escolaId,
    this.status = StatusAvaliacao.rascunho,
    this.respostas = const {},
    this.observacao = '',
    this.nota = 0,
    this.somaPontos = 0,
    this.totalItens = 0,
    this.percentualFatura = 0,
    this.finalizadaEm,
    this.finalizadaPor,
    this.criadaPor,
    this.atualizadaPor,
    this.atualizadaEm,
  });
  final String id;
  final String periodoId;
  final String escolaId;
  final StatusAvaliacao status;

  /// Uma linha por categoria e item (1270).
  final Map<String, Conceito> respostas;
  final String observacao;
  final double nota;
  final int somaPontos;
  final int totalItens;

  /// Gravado na finalização; os relatórios usam este (1275, 1276).
  final double percentualFatura;
  final DateTime? finalizadaEm;
  final Executor? finalizadaPor;
  final Executor? criadaPor;
  final Executor? atualizadaPor;
  final DateTime? atualizadaEm;

  bool get finalizada => status == StatusAvaliacao.finalizada;

  AvaliacaoQualidade copiar({
    StatusAvaliacao? status,
    Map<String, Conceito>? respostas,
    String? observacao,
    double? nota,
    int? somaPontos,
    int? totalItens,
    double? percentualFatura,
    DateTime? finalizadaEm,
    Executor? finalizadaPor,
    bool limparFinalizacao = false,
    Executor? atualizadaPor,
    DateTime? atualizadaEm,
  }) => AvaliacaoQualidade(
    id: id,
    periodoId: periodoId,
    escolaId: escolaId,
    status: status ?? this.status,
    respostas: respostas ?? this.respostas,
    observacao: observacao ?? this.observacao,
    nota: nota ?? this.nota,
    somaPontos: somaPontos ?? this.somaPontos,
    totalItens: totalItens ?? this.totalItens,
    percentualFatura: percentualFatura ?? this.percentualFatura,
    finalizadaEm: limparFinalizacao ? null : finalizadaEm ?? this.finalizadaEm,
    finalizadaPor: limparFinalizacao
        ? null
        : finalizadaPor ?? this.finalizadaPor,
    criadaPor: criadaPor,
    atualizadaPor: atualizadaPor ?? this.atualizadaPor,
    atualizadaEm: atualizadaEm ?? this.atualizadaEm,
  );
}

/// Histórico do período, global ou por escola (1251, 1299 a 1301).
class AcaoPeriodo {
  const AcaoPeriodo({
    required this.periodoId,
    required this.acao,
    required this.por,
    required this.em,
    this.escolaId,
    this.antes = '',
    this.depois = '',
    this.limiteAntes,
    this.limiteDepois,
    this.motivo = '',
  });
  final String periodoId;
  final String? escolaId;
  final String acao;
  final String antes;
  final String depois;
  final DateTime? limiteAntes;
  final DateTime? limiteDepois;
  final Executor por;
  final DateTime em;
  final String motivo;
}

class EstadoQualidade {
  const EstadoQualidade({
    required this.liberacoes,
    required this.periodos,
    required this.avaliacoes,
    required this.historico,
    this.minimoItens = 20,
  });
  final Map<String, LiberacaoEscola> liberacoes;
  final List<PeriodoQualidade> periodos;
  final List<AvaliacaoQualidade> avaliacoes;
  final List<AcaoPeriodo> historico;

  /// Mínimo de itens avaliados (sem N/A) para finalizar (1266).
  final int minimoItens;

  bool liberada(String escolaId) => liberacoes[escolaId]?.liberada ?? false;

  PeriodoQualidade? periodo(String id) =>
      periodos.where((p) => p.id == id).firstOrNull;

  AvaliacaoQualidade? avaliacao(String periodoId, String escolaId) => avaliacoes
      .where((a) => a.periodoId == periodoId && a.escolaId == escolaId)
      .firstOrNull;

  /// Situação valendo para a escola: a regra individual prevalece (1253).
  ({bool aberto, DateTime limite, bool individual}) situacao(
    PeriodoQualidade p,
    String escolaId,
  ) {
    final r = p.regras[escolaId];
    return r == null
        ? (aberto: p.aberto, limite: p.dataLimite, individual: false)
        : (aberto: r.aberto, limite: r.dataLimite, individual: true);
  }

  /// Motivo do bloqueio, ou nulo se a escola pode preencher (1252, 1304, 1305).
  String? bloqueio(String periodoId, String escolaId, DateTime agora) {
    if (!liberada(escolaId)) return 'Unidade não liberada para o módulo';
    final p = periodo(periodoId);
    if (p == null) return 'Período não encontrado';
    final s = situacao(p, escolaId);
    if (!s.aberto) return 'Período fechado para a unidade';
    if (agora.isAfter(
      DateTime(s.limite.year, s.limite.month, s.limite.day, 23, 59, 59),
    )) {
      return 'Data limite encerrada';
    }
    return null;
  }

  EstadoQualidade copiar({
    Map<String, LiberacaoEscola>? liberacoes,
    List<PeriodoQualidade>? periodos,
    List<AvaliacaoQualidade>? avaliacoes,
    List<AcaoPeriodo>? historico,
    int? minimoItens,
  }) => EstadoQualidade(
    liberacoes: liberacoes ?? this.liberacoes,
    periodos: periodos ?? this.periodos,
    avaliacoes: avaliacoes ?? this.avaliacoes,
    historico: historico ?? this.historico,
    minimoItens: minimoItens ?? this.minimoItens,
  );
}

// ── exemplo ──────────────────────────────────────────────────────────────

/// Escolas fora do módulo no exemplo (atendidas por servidores próprios).
const _naoLiberadas = {'esc-13', 'esc-14'};

EstadoQualidade qualidadeDemo(DateTime hoje, List<String> escolas) {
  const sme = Executor('Departamento Municipal de Educação', '***.***.***-**');
  final r = math.Random(11);
  final inicio = DateTime(hoje.year, hoje.month - 3, 2);
  final liberacoes = {
    for (final e in escolas)
      e: LiberacaoEscola(
        liberada: !_naoLiberadas.contains(e),
        por: sme,
        em: inicio,
      ),
  };
  final periodos = <PeriodoQualidade>[];
  final avaliacoes = <AvaliacaoQualidade>[];
  final historico = <AcaoPeriodo>[];
  // três meses fechados e o mês passado aberto (avalia-se o mês que terminou)
  for (var k = 4; k >= 1; k--) {
    final ref = DateTime(hoje.year, hoje.month - k);
    final aberto = k == 1;
    final limite = DateTime(ref.year, ref.month + 1, 10);
    final p = PeriodoQualidade(
      id: 'pq-${ref.year}-${ref.month.toString().padLeft(2, '0')}',
      ano: ref.year,
      mes: ref.month,
      dataLimite: limite,
      aberto: aberto,
      regras: !aberto && k == 2
          ? {
              'esc-02': RegraEscola(
                aberto: true,
                dataLimite: hoje.add(const Duration(days: 5)),
              ),
            }
          : const {},
    );
    periodos.add(p);
    historico.add(
      AcaoPeriodo(
        periodoId: p.id,
        acao: 'Criou o período',
        por: sme,
        em: DateTime(ref.year, ref.month + 1, 1),
        depois: 'aberto',
        limiteDepois: limite,
      ),
    );
    if (!aberto) {
      historico.add(
        AcaoPeriodo(
          periodoId: p.id,
          acao: 'Fechou o período',
          por: sme,
          em: limite.add(const Duration(days: 1)),
          antes: 'aberto',
          depois: 'fechado',
        ),
      );
    }
    if (p.regras.isNotEmpty) {
      historico.add(
        AcaoPeriodo(
          periodoId: p.id,
          escolaId: 'esc-02',
          acao: 'Regra individual: reabriu para correção',
          por: sme,
          em: hoje.subtract(const Duration(days: 1)),
          antes: 'fechado',
          depois: 'aberto',
          limiteAntes: limite,
          limiteDepois: p.regras['esc-02']!.dataLimite,
        ),
      );
    }
    for (final (i, e) in escolas.indexed) {
      if (_naoLiberadas.contains(e)) continue;
      // no período aberto, só parte já respondeu; a esc-02 tem rascunho
      if (aberto && i % 3 != 0 && e != 'esc-02') continue;
      // perfil fixo por escola, com variação mês a mês
      final base = 0.55 + (i % 5) * 0.08;
      final resp = <String, Conceito>{};
      for (final c in catalogoQualidade) {
        for (var j = 0; j < c.itens.length; j++) {
          // escola sem chuveiro, elevador ou box: N/A
          final it = c.itens[j];
          if (it.contains('Chuveiro') ||
              it.contains('Box') ||
              it.contains('box') ||
              it == 'Elevadores' ||
              it.contains('ar-condicionado')) {
            resp[chaveItem(c.id, j)] = Conceito.na;
            continue;
          }
          final x = r.nextDouble();
          resp[chaveItem(c.id, j)] = x < base
              ? Conceito.otimo
              : x < base + .25
              ? Conceito.bom
              : x < base + .37
              ? Conceito.regular
              : Conceito.ruim;
        }
      }
      final rascunho = aberto && e == 'esc-02' || (e == 'esc-02' && k == 2);
      final n = calcularNota(resp);
      final quando = DateTime(ref.year, ref.month + 1, 3 + i % 6, 10);
      const quem = Executor('Direção da unidade', '***.***.***-**');
      avaliacoes.add(
        AvaliacaoQualidade(
          id: 'aq-${p.id}-$e',
          periodoId: p.id,
          escolaId: e,
          status: rascunho
              ? StatusAvaliacao.rascunho
              : StatusAvaliacao.finalizada,
          respostas: rascunho && k == 2 ? const {} : resp,
          nota: rascunho ? 0 : n.nota,
          somaPontos: rascunho ? 0 : n.soma,
          totalItens: rascunho ? 0 : n.total,
          percentualFatura: rascunho ? 0 : percentualFatura(n.nota),
          finalizadaEm: rascunho ? null : quando,
          finalizadaPor: rascunho ? null : quem,
          criadaPor: quem,
          atualizadaPor: quem,
          atualizadaEm: quando,
        ),
      );
    }
  }
  // a esc-02 teve a avaliação estornada no período reaberto
  final reaberto = periodos[periodos.length - 2];
  historico.add(
    AcaoPeriodo(
      periodoId: reaberto.id,
      escolaId: 'esc-02',
      acao: 'Estornou a avaliação',
      por: sme,
      em: hoje.subtract(const Duration(days: 1, hours: 1)),
      antes: 'finalizada',
      depois: 'rascunho',
      motivo: MotivoEstorno.erroPreenchimento.rotulo,
    ),
  );
  return EstadoQualidade(
    liberacoes: liberacoes,
    periodos: periodos,
    avaliacoes: avaliacoes,
    historico: historico,
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class QualidadeNotifier extends Notifier<EstadoQualidade> {
  @override
  EstadoQualidade build() => qualidadeDemo(ref.read(hojeGestaoProvider), [
    for (final e in ref.read(escolasRedeProvider)) e.id,
  ]);

  Executor get _eu =>
      Executor(ref.read(usuarioGestaoProvider).nome, '***.***.***-**');
  DateTime get _agora => DateTime.now();

  void _log(AcaoPeriodo a) =>
      state = state.copiar(historico: [...state.historico, a]);

  void _trocarPeriodo(PeriodoQualidade p) => state = state.copiar(
    periodos: [for (final x in state.periodos) x.id == p.id ? p : x],
  );

  void _trocarAvaliacao(AvaliacaoQualidade a) => state = state.copiar(
    avaliacoes: [for (final x in state.avaliacoes) x.id == a.id ? a : x],
  );

  // liberação de escolas (1226, 1241, 1246)
  void liberar(String escolaId, bool liberada) => state = state.copiar(
    liberacoes: {
      ...state.liberacoes,
      escolaId: LiberacaoEscola(liberada: liberada, por: _eu, em: _agora),
    },
  );

  void minimoItens(int n) => state = state.copiar(minimoItens: n.clamp(1, 200));

  // períodos (1228 a 1236, 1247 a 1251)
  String? criarPeriodo(
    int ano,
    int mes,
    DateTime limite, {
    String dme = dmeGuararapes,
  }) {
    if (state.periodos.any(
      (p) => p.dme == dme && p.ano == ano && p.mes == mes,
    )) {
      return 'Já existe período para $mes/$ano neste Departamento';
    }
    final p = PeriodoQualidade(
      id: 'pq-$ano-${mes.toString().padLeft(2, '0')}',
      dme: dme,
      ano: ano,
      mes: mes,
      dataLimite: limite,
    );
    state = state.copiar(periodos: [...state.periodos, p]);
    _log(
      AcaoPeriodo(
        periodoId: p.id,
        acao: 'Criou o período',
        por: _eu,
        em: _agora,
        depois: 'aberto',
        limiteDepois: limite,
      ),
    );
    return null;
  }

  void abrirFechar(String periodoId, bool aberto) {
    final p = state.periodo(periodoId)!;
    if (p.aberto == aberto) return;
    _trocarPeriodo(p.copiar(aberto: aberto));
    _log(
      AcaoPeriodo(
        periodoId: p.id,
        acao: aberto ? 'Reabriu o período' : 'Fechou o período',
        por: _eu,
        em: _agora,
        antes: p.aberto ? 'aberto' : 'fechado',
        depois: aberto ? 'aberto' : 'fechado',
      ),
    );
  }

  /// Ação em lote (1232).
  int emLote(Iterable<String> periodoIds, bool aberto) {
    var n = 0;
    for (final id in periodoIds) {
      if (state.periodo(id)?.aberto != aberto) n++;
      abrirFechar(id, aberto);
    }
    return n;
  }

  void editarLimite(String periodoId, DateTime limite) {
    final p = state.periodo(periodoId)!;
    _trocarPeriodo(p.copiar(dataLimite: limite));
    _log(
      AcaoPeriodo(
        periodoId: p.id,
        acao: 'Alterou a data limite global',
        por: _eu,
        em: _agora,
        limiteAntes: p.dataLimite,
        limiteDepois: limite,
      ),
    );
  }

  void regraEscola(
    String periodoId,
    String escolaId, {
    required bool aberto,
    required DateTime limite,
  }) {
    final p = state.periodo(periodoId)!;
    final antes = state.situacao(p, escolaId);
    _trocarPeriodo(
      p.copiar(
        regras: {
          ...p.regras,
          escolaId: RegraEscola(aberto: aberto, dataLimite: limite),
        },
      ),
    );
    _log(
      AcaoPeriodo(
        periodoId: p.id,
        escolaId: escolaId,
        acao: 'Regra individual da escola',
        por: _eu,
        em: _agora,
        antes: antes.aberto ? 'aberto' : 'fechado',
        depois: aberto ? 'aberto' : 'fechado',
        limiteAntes: antes.limite,
        limiteDepois: limite,
      ),
    );
  }

  /// Volta a herdar a regra global (1235).
  void removerRegra(String periodoId, String escolaId) {
    final p = state.periodo(periodoId)!;
    final r = p.regras[escolaId];
    if (r == null) return;
    _trocarPeriodo(
      p.copiar(
        regras: {
          for (final e in p.regras.entries)
            if (e.key != escolaId) e.key: e.value,
        },
      ),
    );
    _log(
      AcaoPeriodo(
        periodoId: p.id,
        escolaId: escolaId,
        acao: 'Removeu a regra individual (volta à global)',
        por: _eu,
        em: _agora,
        antes: r.aberto ? 'aberto' : 'fechado',
        depois: p.aberto ? 'aberto' : 'fechado',
        limiteAntes: r.dataLimite,
        limiteDepois: p.dataLimite,
      ),
    );
  }

  // preenchimento pela escola (1252, 1258 a 1266, 1278, 1279, 1306, 1307)
  AvaliacaoQualidade _garantir(String periodoId, String escolaId) {
    final a = state.avaliacao(periodoId, escolaId);
    if (a != null) return a;
    final nova = AvaliacaoQualidade(
      id: 'aq-$periodoId-$escolaId',
      periodoId: periodoId,
      escolaId: escolaId,
      criadaPor: _eu,
      atualizadaPor: _eu,
      atualizadaEm: _agora,
    );
    state = state.copiar(avaliacoes: [...state.avaliacoes, nova]);
    return nova;
  }

  String? _validarRespostas(Map<String, Conceito> respostas) {
    final validas = {
      for (final c in catalogoQualidade)
        for (var j = 0; j < c.itens.length; j++) chaveItem(c.id, j),
    };
    if (respostas.keys.any((k) => !validas.contains(k))) {
      return 'Item fora do catálogo oficial';
    }
    return null;
  }

  String? salvarRascunho(
    String periodoId,
    String escolaId,
    Map<String, Conceito> respostas, {
    String observacao = '',
  }) {
    final b = state.bloqueio(periodoId, escolaId, _agora);
    if (b != null) return b;
    final atual = state.avaliacao(periodoId, escolaId);
    if (atual?.finalizada ?? false) {
      return 'Avaliação finalizada: só a SME pode estornar';
    }
    final erro = _validarRespostas(respostas);
    if (erro != null) return erro;
    final a = _garantir(periodoId, escolaId);
    _trocarAvaliacao(
      a.copiar(
        respostas: Map.of(respostas),
        observacao: observacao,
        atualizadaPor: _eu,
        atualizadaEm: _agora,
      ),
    );
    return null;
  }

  String? finalizar(
    String periodoId,
    String escolaId,
    Map<String, Conceito> respostas, {
    String observacao = '',
  }) {
    final r = salvarRascunho(
      periodoId,
      escolaId,
      respostas,
      observacao: observacao,
    );
    if (r != null) return r;
    final n = calcularNota(respostas);
    if (n.total < state.minimoItens) {
      return 'Avalie ao menos ${state.minimoItens} itens (N/A não conta): faltam ${state.minimoItens - n.total}';
    }
    final a = state.avaliacao(periodoId, escolaId)!;
    _trocarAvaliacao(
      a.copiar(
        status: StatusAvaliacao.finalizada,
        nota: n.nota,
        somaPontos: n.soma,
        totalItens: n.total,
        percentualFatura: percentualFatura(n.nota),
        finalizadaEm: _agora,
        finalizadaPor: _eu,
        atualizadaPor: _eu,
        atualizadaEm: _agora,
      ),
    );
    return null;
  }

  /// Estorno pela SME: sem prazo, não reabre o período (1281 a 1292, 1308).
  String? estornar(
    String avaliacaoId,
    MotivoEstorno? motivo, {
    String observacao = '',
  }) {
    final a = state.avaliacoes.where((x) => x.id == avaliacaoId).firstOrNull;
    if (a == null) return 'Avaliação não encontrada';
    if (!a.finalizada) return 'Só se estorna avaliação finalizada';
    if (motivo == null) return 'Informe o tipo de motivo';
    // tudo numa troca só de estado (transação)
    final volta = AvaliacaoQualidade(
      id: a.id,
      periodoId: a.periodoId,
      escolaId: a.escolaId,
      criadaPor: a.criadaPor,
      atualizadaPor: _eu,
      atualizadaEm: _agora,
    );
    state = state.copiar(
      avaliacoes: [for (final x in state.avaliacoes) x.id == a.id ? volta : x],
      historico: [
        ...state.historico,
        AcaoPeriodo(
          periodoId: a.periodoId,
          escolaId: a.escolaId,
          acao:
              'Estornou a avaliação (nota ${a.nota.toStringAsFixed(1)}, fatura ${a.percentualFatura.toStringAsFixed(0)}%)',
          por: _eu,
          em: _agora,
          antes: 'finalizada',
          depois: 'rascunho',
          motivo: observacao.trim().isEmpty
              ? motivo.rotulo
              : '${motivo.rotulo} — ${observacao.trim()}',
        ),
      ],
    );
    return null;
  }
}

final qualidadeProvider = NotifierProvider<QualidadeNotifier, EstadoQualidade>(
  QualidadeNotifier.new,
);
