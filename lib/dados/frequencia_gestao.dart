import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Controle de frequência dos servidores (TR do PE 056/2026, itens 715 a
// 782): tipos de falta parametrizados, Boletim de Frequência mensal por
// escola (frequente por padrão, faltas por dia, período ou coletivas,
// ausência prolongada, fechamento), Falta Aula com teto de 49% do dia,
// Banco de Horas, eventos de HTPC, substituições, relatórios (Tribunal de
// Contas, gratificação de assiduidade) e a Ficha 100.
//
// Regras de falta seguem o estatuto paulista como referência (Lei
// 10.261/1968): até 6 abonadas por ano e 1 por mês (LC 294/1982), gala e
// nojo de 8 dias. O município parametriza. Servidores do apoio, faltas,
// valores e horários são fictícios.

enum Vinculo {
  qm('QM — Quadro do Magistério', efetivo: true),
  qae('QAE — Quadro de Apoio Escolar', efetivo: true),
  contratado('Contratado', efetivo: false),
  eventual('Eventual (substituto)', efetivo: false);

  const Vinculo(this.rotulo, {required this.efetivo});
  final String rotulo;
  final bool efetivo;
  String get sigla => name.toUpperCase();
}

/// Efeito na gratificação de assiduidade (763).
enum EfeitoGratificacao { mantem, parcial, perde }

class TipoFalta {
  const TipoFalta({
    required this.sigla,
    required this.nome,
    this.limiteMes,
    this.limiteAno,
    this.vinculos = const {...Vinculo.values},
    this.gratificacao = EfeitoGratificacao.perde,
    this.ficha100 = true,
    this.efetivoExercicio = false,
    this.descontaUe = true,
    this.abonada = false,
  });
  final String sigla;
  final String nome;
  final int? limiteMes;
  final int? limiteAno;
  final Set<Vinculo> vinculos;
  final EfeitoGratificacao gratificacao;

  /// Vira coluna de afastamento na Ficha 100.
  final bool ficha100;

  /// Conta como efetivo exercício (tempo líquido).
  final bool efetivoExercicio;

  /// Desconta do tempo de unidade escolar (UE).
  final bool descontaUe;

  /// Entra na planilha de abonadas (764).
  final bool abonada;
}

const tiposFaltaPadrao = [
  TipoFalta(
    sigla: 'FA',
    nome: 'Falta abonada',
    limiteMes: 1,
    limiteAno: 6,
    gratificacao: EfeitoGratificacao.mantem,
    efetivoExercicio: true,
    descontaUe: false,
    abonada: true,
  ),
  TipoFalta(sigla: 'FJ', nome: 'Falta justificada'),
  TipoFalta(sigla: 'FI', nome: 'Falta injustificada'),
  TipoFalta(sigla: 'LS', nome: 'Licença para tratamento de saúde'),
  TipoFalta(
    sigla: 'LG',
    nome: 'Licença gala (casamento)',
    limiteAno: 8,
    gratificacao: EfeitoGratificacao.mantem,
    efetivoExercicio: true,
    descontaUe: false,
  ),
  TipoFalta(
    sigla: 'LN',
    nome: 'Licença nojo (falecimento)',
    limiteAno: 8,
    gratificacao: EfeitoGratificacao.mantem,
    efetivoExercicio: true,
    descontaUe: false,
  ),
  TipoFalta(
    sigla: 'FE',
    nome: 'Férias',
    gratificacao: EfeitoGratificacao.parcial,
    efetivoExercicio: true,
    descontaUe: false,
  ),
  TipoFalta(
    sigla: 'LP',
    nome: 'Licença-prêmio',
    vinculos: {Vinculo.qm, Vinculo.qae},
    gratificacao: EfeitoGratificacao.parcial,
    efetivoExercicio: true,
    descontaUe: false,
  ),
  TipoFalta(
    sigla: 'RE',
    nome: 'Recesso escolar',
    gratificacao: EfeitoGratificacao.parcial,
    efetivoExercicio: true,
    descontaUe: false,
  ),
  TipoFalta(
    sigla: 'LGE',
    nome: 'Licença-gestante',
    efetivoExercicio: true,
    descontaUe: false,
  ),
];

/// Tipo de Falta Aula e teto do dia (717, 718, 744).
class TipoFaltaAula {
  const TipoFaltaAula(this.id, this.nome);
  final String id;
  final String nome;
}

const tiposFaltaAula = [
  TipoFaltaAula('atraso', 'Atraso'),
  TipoFaltaAula('saida', 'Saída antecipada'),
  TipoFaltaAula('aula', 'Falta a aulas do dia'),
  TipoFaltaAula('htpc', 'Falta HTPC'),
];

/// Teto da falta aula: 49% da carga diária (744).
const tetoFaltaAula = .49;

/// Origens do banco de horas (719, 720).
const origensBancoHoras = [
  'Reunião fora do horário',
  'Evento escolar (sábado letivo)',
  'Formação',
  'Compensação',
  'Exceção autorizada pela SME',
];

class Servidor {
  const Servidor({
    required this.id,
    required this.nome,
    required this.escolaId,
    required this.cargo,
    required this.funcao,
    required this.vinculo,
    required this.cargaSemanal,
    required this.matricula,
    required this.registro,
    required this.inicioContrato,
    this.cpf = '***.***.***-**',
    this.inicioUe,
    this.situacao = 'Ativo',
    this.acumulaCargo = false,
    this.nascimento = '',
    this.escolaridade = '',
    this.professorId,
  });
  final String id;
  final String nome;
  final String escolaId;
  final String cargo;
  final String funcao;
  final Vinculo vinculo;
  final int cargaSemanal;
  final String matricula;
  final String registro;
  final DateTime inicioContrato;
  final String cpf;

  /// Início na unidade atual (zera a contagem de UE, 779).
  final DateTime? inicioUe;
  final String situacao;
  final bool acumulaCargo;
  final String nascimento;
  final String escolaridade;
  final String? professorId;

  /// Mensal pelas 5 semanas cheias do mês? Não: semanal × 5 (padrão do
  /// boletim; o administrador pode alterar, 741).
  int get cargaMensal => cargaSemanal * 5;

  Servidor copiar({
    int? cargaSemanal,
    bool? acumulaCargo,
    DateTime? inicioUe,
  }) => Servidor(
    id: id,
    nome: nome,
    escolaId: escolaId,
    cargo: cargo,
    funcao: funcao,
    vinculo: vinculo,
    cargaSemanal: cargaSemanal ?? this.cargaSemanal,
    matricula: matricula,
    registro: registro,
    inicioContrato: inicioContrato,
    cpf: cpf,
    inicioUe: inicioUe ?? this.inicioUe,
    situacao: situacao,
    acumulaCargo: acumulaCargo ?? this.acumulaCargo,
    nascimento: nascimento,
    escolaridade: escolaridade,
    professorId: professorId,
  );
}

class LancamentoFalta {
  const LancamentoFalta({
    required this.id,
    required this.servidorId,
    required this.sigla,
    required this.inicio,
    required this.fim,
    this.observacao = '',
    this.prolongadaId,
  });
  final String id;
  final String servidorId;
  final String sigla;
  final DateTime inicio;
  final DateTime fim;
  final String observacao;

  /// Veio de uma ausência prolongada (737).
  final String? prolongadaId;

  bool contem(DateTime d) => !d.isBefore(inicio) && !d.isAfter(fim);
}

class AusenciaProlongada {
  const AusenciaProlongada({
    required this.id,
    required this.servidorId,
    required this.sigla,
    required this.inicio,
    required this.fim,
    this.observacao = '',
  });
  final String id;
  final String servidorId;
  final String sigla;
  final DateTime inicio;
  final DateTime fim;
  final String observacao;
}

class FaltaAula {
  const FaltaAula({
    required this.id,
    required this.servidorId,
    required this.data,
    required this.tipoId,
    required this.horas,
    this.agrupada = false,
    this.eventoId,
  });
  final String id;
  final String servidorId;
  final DateTime data;
  final String tipoId;
  final double horas;

  /// Já virou Falta Dia (746: não edita mais).
  final bool agrupada;
  final String? eventoId;
}

class LancamentoBancoHoras {
  const LancamentoBancoHoras({
    required this.id,
    required this.servidorId,
    required this.origem,
    required this.credito,
    required this.data,
    required this.inicio,
    required this.fim,
  });
  final String id;
  final String servidorId;
  final String origem;
  final bool credito;
  final DateTime data;

  /// Minutos desde a meia-noite.
  final int inicio;
  final int fim;
  int get minutos => (fim - inicio) * (credito ? 1 : -1);
}

class EventoHtpc {
  const EventoHtpc({
    required this.id,
    required this.nome,
    required this.data,
    required this.periodo,
    required this.escolas,
    required this.prazo,
    this.paraFaltaAula = true,
    this.horas = 2,
    this.presenca = const {},
  });
  final String id;
  final String nome;
  final DateTime data;
  final String periodo;
  final Set<String> escolas;
  final DateTime prazo;
  final bool paraFaltaAula;
  final double horas;

  /// servidor → presente.
  final Map<String, bool> presenca;

  EventoHtpc comPresenca(Map<String, bool> p) => EventoHtpc(
    id: id,
    nome: nome,
    data: data,
    periodo: periodo,
    escolas: escolas,
    prazo: prazo,
    paraFaltaAula: paraFaltaAula,
    horas: horas,
    presenca: p,
  );
}

class Substituicao {
  const Substituicao({
    required this.id,
    required this.escolaId,
    required this.ausenteId,
    required this.substituto,
    required this.cpfSubstituto,
    required this.registroSubstituto,
    required this.turma,
    required this.inicio,
    required this.fim,
    required this.horas,
    this.funcao = 'Professor(a) eventual',
    this.validada = false,
    this.anexo,
    this.horario = '',
  });
  final String id;
  final String escolaId;
  final String ausenteId;
  final String substituto;
  final String cpfSubstituto;
  final String registroSubstituto;
  final String turma;
  final DateTime inicio;
  final DateTime fim;
  final double horas;
  final String funcao;
  final bool validada;
  final String? anexo;

  /// Horário das aulas da turma no período (722), ex.: 07:00–11:20.
  final String horario;

  Substituicao copiar({bool? validada, String? anexo}) => Substituicao(
    id: id,
    escolaId: escolaId,
    ausenteId: ausenteId,
    substituto: substituto,
    cpfSubstituto: cpfSubstituto,
    registroSubstituto: registroSubstituto,
    turma: turma,
    inicio: inicio,
    fim: fim,
    horas: horas,
    funcao: funcao,
    validada: validada ?? this.validada,
    anexo: anexo ?? this.anexo,
    horario: horario,
  );
}

/// Dados da Ficha 100 que não vêm do boletim (768 a 772, 774).
class DadosFicha100 {
  const DadosFicha100({
    this.tempoAnterior = const {},
    this.unidadesAtuacao = const [],
    this.observacao = '',
  });

  /// Eventuais, CLT, REJAE, Cargo anterior → dias.
  final Map<String, int> tempoAnterior;

  /// (ano, unidade, critério).
  final List<(int, String, String)> unidadesAtuacao;
  final String observacao;

  DadosFicha100 copiar({
    Map<String, int>? tempoAnterior,
    List<(int, String, String)>? unidadesAtuacao,
    String? observacao,
  }) => DadosFicha100(
    tempoAnterior: tempoAnterior ?? this.tempoAnterior,
    unidadesAtuacao: unidadesAtuacao ?? this.unidadesAtuacao,
    observacao: observacao ?? this.observacao,
  );
}

class ParametrosFrequencia {
  const ParametrosFrequencia({
    this.valorGratificacao = 300,
    this.limiteParcial = 15,
  });

  /// Valor mensal da gratificação integral (definido pela contratante).
  final double valorGratificacao;

  /// Até quantos dias de férias/licença-prêmio/recesso ainda paga parcial.
  final int limiteParcial;
}

class EstadoFrequencia {
  const EstadoFrequencia({
    required this.servidores,
    required this.tipos,
    this.lancamentos = const [],
    this.prolongadas = const [],
    this.faltasAula = const [],
    this.banco = const [],
    this.eventos = const [],
    this.substituicoes = const [],
    this.fechados = const {},
    this.fichas = const {},
    this.fora = const {},
    this.parametros = const ParametrosFrequencia(),
  });
  final List<Servidor> servidores;
  final List<TipoFalta> tipos;
  final List<LancamentoFalta> lancamentos;
  final List<AusenciaProlongada> prolongadas;
  final List<FaltaAula> faltasAula;
  final List<LancamentoBancoHoras> banco;
  final List<EventoHtpc> eventos;
  final List<Substituicao> substituicoes;

  /// 'escola|ano|mes' fechados (738, 761).
  final Set<String> fechados;
  final Map<String, DadosFicha100> fichas;

  /// Servidores lotados mas retirados do boletim pelo administrador
  /// (734, 735).
  final Set<String> fora;
  final ParametrosFrequencia parametros;

  TipoFalta? tipo(String sigla) =>
      tipos.where((t) => t.sigla == sigla).firstOrNull;
  Servidor? servidor(String id) =>
      servidores.where((s) => s.id == id).firstOrNull;
  bool fechado(String escolaId, int ano, int mes) =>
      fechados.contains('$escolaId|$ano|$mes');

  /// Sigla do dia: lançamento ou ausência prolongada vigente (737).
  String? siglaDoDia(String servidorId, DateTime d) {
    for (final p in prolongadas) {
      if (p.servidorId == servidorId &&
          !d.isBefore(p.inicio) &&
          !d.isAfter(p.fim)) {
        return p.sigla;
      }
    }
    for (final l in lancamentos) {
      if (l.servidorId == servidorId && l.contem(d)) return l.sigla;
    }
    return null;
  }

  /// Dias de cada sigla no intervalo.
  Map<String, int> contagem(String servidorId, DateTime de, DateTime ate) {
    final m = <String, int>{};
    for (var d = de; !d.isAfter(ate); d = d.add(const Duration(days: 1))) {
      final s = siglaDoDia(servidorId, d);
      if (s != null) m[s] = (m[s] ?? 0) + 1;
    }
    return m;
  }

  /// Saldo do banco de horas em minutos (757, 758).
  int saldoBanco(String servidorId) => banco
      .where((b) => b.servidorId == servidorId)
      .fold(0, (s, b) => s + b.minutos);

  EstadoFrequencia copiar({
    List<Servidor>? servidores,
    List<TipoFalta>? tipos,
    List<LancamentoFalta>? lancamentos,
    List<AusenciaProlongada>? prolongadas,
    List<FaltaAula>? faltasAula,
    List<LancamentoBancoHoras>? banco,
    List<EventoHtpc>? eventos,
    List<Substituicao>? substituicoes,
    Set<String>? fechados,
    Map<String, DadosFicha100>? fichas,
    Set<String>? fora,
    ParametrosFrequencia? parametros,
  }) => EstadoFrequencia(
    servidores: servidores ?? this.servidores,
    tipos: tipos ?? this.tipos,
    lancamentos: lancamentos ?? this.lancamentos,
    prolongadas: prolongadas ?? this.prolongadas,
    faltasAula: faltasAula ?? this.faltasAula,
    banco: banco ?? this.banco,
    eventos: eventos ?? this.eventos,
    substituicoes: substituicoes ?? this.substituicoes,
    fechados: fechados ?? this.fechados,
    fichas: fichas ?? this.fichas,
    fora: fora ?? this.fora,
    parametros: parametros ?? this.parametros,
  );
}

DateTime _dia(DateTime d) => DateTime(d.year, d.month, d.day);
int diasNoMes(int ano, int mes) => DateTime(ano, mes + 1, 0).day;

// ── gratificação de assiduidade (763) ────────────────────────────────────

class LinhaGratificacao {
  const LinhaGratificacao(
    this.servidor,
    this.integral,
    this.diasParciais,
    this.valor,
    this.convencao,
  );
  final Servidor servidor;
  final bool integral;
  final int diasParciais;
  final double valor;
  final String convencao;
}

/// Só efetivos QM e QAE; quem tem falta que "perde" fica de fora.
List<LinhaGratificacao> gratificacao(
  EstadoFrequencia e,
  int ano,
  int mes, {
  String? escolaId,
}) {
  final de = DateTime(ano, mes), ate = DateTime(ano, mes, diasNoMes(ano, mes));
  final l = <LinhaGratificacao>[];
  for (final s in e.servidores) {
    if (!(s.vinculo == Vinculo.qm || s.vinculo == Vinculo.qae)) continue;
    if (escolaId != null && s.escolaId != escolaId) continue;
    final c = e.contagem(s.id, de, ate);
    if (c.keys.any(
      (k) => e.tipo(k)?.gratificacao == EfeitoGratificacao.perde,
    )) {
      continue;
    }
    final parciais = c.entries
        .where((x) => e.tipo(x.key)?.gratificacao == EfeitoGratificacao.parcial)
        .fold(0, (a, x) => a + x.value);
    if (parciais >= 30 ||
        parciais >= diasNoMes(ano, mes) ||
        parciais > e.parametros.limiteParcial) {
      continue;
    }
    final valor = e.parametros.valorGratificacao * (30 - parciais) / 30;
    l.add(
      LinhaGratificacao(
        s,
        parciais == 0,
        parciais,
        valor,
        c.isEmpty
            ? 'Frequente'
            : c.entries.map((x) => '${x.key} ${x.value}d').join(', '),
      ),
    );
  }
  return l;
}

// ── Ficha 100 (773 a 781) ────────────────────────────────────────────────

class MesFicha100 {
  const MesFicha100({
    required this.mes,
    required this.siglas,
    required this.afastamentos,
    required this.bruto,
    required this.liquido,
    required this.ue,
    required this.efetivo,
  });
  final int mes;

  /// Dia → sigla ('' = frequente, '-' = antes do exercício).
  final List<String> siglas;
  final Map<String, int> afastamentos;
  final int bruto;
  final int liquido;
  final int ue;
  final int efetivo;
}

/// Contagem do ano: bruto conta todos os dias desde o exercício; líquido
/// tira as faltas que não são efetivo exercício; UE começa na unidade atual
/// e tira as faltas descontáveis (777, 779).
List<MesFicha100> ficha100(EstadoFrequencia e, Servidor s, int ano) {
  final meses = <MesFicha100>[];
  for (var m = 1; m <= 12; m++) {
    final n = diasNoMes(ano, m);
    final siglas = <String>[];
    final af = <String, int>{};
    var bruto = 0, liq = 0, ue = 0, efetivo = 0;
    for (var d = 1; d <= n; d++) {
      final dia = DateTime(ano, m, d);
      if (dia.isBefore(_dia(s.inicioContrato))) {
        siglas.add('-');
        continue;
      }
      final sig = e.siglaDoDia(s.id, dia);
      final t = sig == null ? null : e.tipo(sig);
      siglas.add(sig ?? '');
      bruto++;
      final exercicio = t == null || t.efetivoExercicio;
      if (exercicio) liq++;
      if (t == null) efetivo++;
      final naUe = s.inicioUe == null || !dia.isBefore(_dia(s.inicioUe!));
      if (naUe && !(t?.descontaUe ?? false)) ue++;
      if (t != null && t.ficha100) af[t.sigla] = (af[t.sigla] ?? 0) + 1;
    }
    meses.add(
      MesFicha100(
        mes: m,
        siglas: siglas,
        afastamentos: af,
        bruto: bruto,
        liquido: liq,
        ue: ue,
        efetivo: efetivo,
      ),
    );
  }
  return meses;
}

/// Tempo carregado de 31/12 do ano anterior (781): soma das fichas desde o
/// início do exercício.
({int bruto, int liquido, int ue}) acumuladoAnterior(
  EstadoFrequencia e,
  Servidor s,
  int ano,
) {
  var b = 0, l = 0, u = 0;
  for (var a = s.inicioContrato.year; a < ano; a++) {
    for (final m in ficha100(e, s, a)) {
      b += m.bruto;
      l += m.liquido;
      u += m.ue;
    }
  }
  return (bruto: b, liquido: l, ue: u);
}

// ── exemplo ──────────────────────────────────────────────────────────────

const _nomesApoio = [
  'Maria Aparecida Souza',
  'José Carlos Oliveira',
  'Ana Paula Ferreira',
  'Antônio Marcos Silva',
  'Francisca Lima Santos',
  'Sandra Regina Costa',
  'Paulo Roberto Alves',
  'Márcia Cristina Pereira',
  'Luiz Fernando Rodrigues',
  'Rosângela Souza Lima',
];
const _cargosApoio = [
  ('Agente escolar', 'Inspeção de alunos', 40),
  ('Merendeira', 'Cozinha escolar', 40),
  ('Secretário(a) de escola', 'Secretaria', 40),
];

EstadoFrequencia frequenciaDemo(
  List<Professor> professores,
  List<EscolaMunicipal> escolas,
  DateTime hoje,
) {
  final r = math.Random(715);
  final servidores = <Servidor>[
    for (final p in professores)
      Servidor(
        id: 'sv-${p.id}',
        nome: p.nome,
        escolaId: p.escolaId,
        cargo: 'PEB — Professor(a) de Educação Básica',
        funcao: p.funcao.rotulo,
        vinculo: p.vinculo == VinculoProfessor.efetivo
            ? Vinculo.qm
            : Vinculo.contratado,
        cargaSemanal: p.cargaHoraria,
        matricula: p.matriculaFuncional,
        registro: 'R${p.matriculaFuncional.replaceAll(RegExp(r'\D'), '')}',
        inicioContrato: _admissao(p.admissao) ?? DateTime(2018, 2, 1),
        inicioUe: _admissao(p.admissao) ?? DateTime(2018, 2, 1),
        nascimento: p.dataNascimento,
        escolaridade: p.escolaridade.name,
        professorId: p.id,
      ),
  ];
  var k = 0;
  for (final esc in escolas.take(6)) {
    for (final (cargo, funcao, carga) in _cargosApoio) {
      servidores.add(
        Servidor(
          id: 'sv-${esc.id}-$k',
          nome: _nomesApoio[k % _nomesApoio.length],
          escolaId: esc.id,
          cargo: cargo,
          funcao: funcao,
          vinculo: k % 5 == 4 ? Vinculo.contratado : Vinculo.qae,
          cargaSemanal: carga,
          matricula: 'PMG-${2300 + k}',
          registro: 'R${2300 + k}',
          inicioContrato: DateTime(2012 + k % 10, 2, 1),
          inicioUe: DateTime(2019 + k % 6, 2, 1),
        ),
      );
      k++;
    }
  }
  // faltas do ano até o mês passado
  final lanc = <LancamentoFalta>[];
  var n = 0;
  for (final s in servidores) {
    for (var m = 2; m < hoje.month; m++) {
      final x = r.nextDouble();
      final d = 3 + r.nextInt(20);
      final dia = DateTime(hoje.year, m, d);
      if (dia.weekday > 5) continue;
      final sigla = x < .18
          ? 'FA'
          : x < .26
          ? 'FJ'
          : x < .29
          ? 'FI'
          : x < .34
          ? 'LS'
          : null;
      if (sigla == null) continue;
      final fim = sigla == 'LS'
          ? dia.add(Duration(days: 1 + r.nextInt(4)))
          : dia;
      lanc.add(
        LancamentoFalta(
          id: 'lf-${n++}',
          servidorId: s.id,
          sigla: sigla,
          inicio: dia,
          fim: fim,
        ),
      );
    }
    // férias de julho para os efetivos
    if (s.vinculo.efetivo) {
      lanc.add(
        LancamentoFalta(
          id: 'lf-${n++}',
          servidorId: s.id,
          sigla: 'RE',
          inicio: DateTime(hoje.year, 7, 7),
          fim: DateTime(hoje.year, 7, 23),
        ),
      );
    }
  }
  final prof01 = servidores.firstWhere(
    (s) => s.professorId == 'prof-02',
    orElse: () => servidores.first,
  );
  return EstadoFrequencia(
    servidores: servidores,
    tipos: tiposFaltaPadrao,
    lancamentos: lanc,
    prolongadas: [
      AusenciaProlongada(
        id: 'ap-1',
        servidorId: prof01.id,
        sigla: 'LGE',
        inicio: DateTime(hoje.year, hoje.month - 1, 10),
        fim: DateTime(
          hoje.year,
          hoje.month - 1,
          10,
        ).add(const Duration(days: 179)),
        observacao: 'Licença-gestante de 180 dias',
      ),
    ],
    fechados: {
      for (final esc in escolas)
        for (var m = 1; m < hoje.month - 1; m++) '${esc.id}|${hoje.year}|$m',
    },
    banco: [
      for (final s in servidores.where((s) => s.escolaId == 'esc-01').take(3))
        LancamentoBancoHoras(
          id: 'bh-${s.id}',
          servidorId: s.id,
          origem: origensBancoHoras[1],
          credito: true,
          data: DateTime(hoje.year, hoje.month - 1, 12),
          inicio: 8 * 60,
          fim: 12 * 60,
        ),
    ],
    eventos: [
      EventoHtpc(
        id: 'htpc-1',
        nome: 'HTPC coletivo — avaliação diagnóstica',
        data: DateTime(hoje.year, hoje.month, 4),
        periodo: '17:30–19:30',
        escolas: {'esc-01', 'esc-02', 'esc-03'},
        prazo: DateTime(hoje.year, hoje.month, 11),
      ),
    ],
    substituicoes: [
      Substituicao(
        id: 'sb-1',
        escolaId: 'esc-01',
        ausenteId: servidores.firstWhere((s) => s.escolaId == 'esc-01').id,
        substituto: 'Camila Rocha Duarte',
        cpfSubstituto: '***.***.***-**',
        registroSubstituto: 'EV-0112',
        turma: '5º ano A',
        inicio: DateTime(hoje.year, hoje.month - 1, 14),
        fim: DateTime(hoje.year, hoje.month - 1, 15),
        horas: 10,
      ),
    ],
    fichas: {
      for (final s in servidores.take(4))
        s.id: const DadosFicha100(
          tempoAnterior: {
            'Eventuais': 410,
            'CLT': 0,
            'REJAE': 0,
            'Cargo anterior': 0,
          },
          observacao: '',
        ),
    },
  );
}

DateTime? _admissao(String ddmmaaaa) {
  final p = ddmmaaaa.split('/');
  return p.length == 3
      ? DateTime(int.parse(p[2]), int.parse(p[1]), int.parse(p[0]))
      : null;
}

// ── estado ───────────────────────────────────────────────────────────────

class FrequenciaNotifier extends Notifier<EstadoFrequencia> {
  @override
  EstadoFrequencia build() => frequenciaDemo(
    ref.read(professoresRedeProvider),
    ref.read(escolasRedeProvider),
    ref.read(hojeGestaoProvider),
  );

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);
  var _seq = 0;
  String _id(String p) =>
      '$p-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  /// Administrador = Secretaria de Educação (734, 735, 741, 742, 760).
  bool get _admin => _u.secretarioEducacao;

  String? _bloqueio(String escolaId, DateTime d) =>
      state.fechado(escolaId, d.year, d.month)
      ? 'Mês ${d.month}/${d.year} fechado para a unidade'
      : null;

  // tipos (715)
  void salvarTipo(TipoFalta t) => state = state.copiar(
    tipos: [
      for (final x in state.tipos)
        if (x.sigla != t.sigla) x,
      t,
    ],
  );

  void parametros(ParametrosFrequencia p) =>
      state = state.copiar(parametros: p);

  /// Falta por dia ou período (731), validando limite e prolongada.
  String? lancar(
    String servidorId,
    String sigla,
    DateTime inicio,
    DateTime fim, {
    String observacao = '',
  }) {
    final s = state.servidor(servidorId);
    final t = state.tipo(sigla);
    if (s == null || t == null) return 'Servidor ou tipo inválido';
    if (fim.isBefore(inicio)) return 'Fim antes do início';
    if (!t.vinculos.contains(s.vinculo)) {
      return '${t.sigla} não se aplica ao vínculo ${s.vinculo.sigla}';
    }
    for (
      var d = _dia(inicio);
      !d.isAfter(fim);
      d = d.add(const Duration(days: 1))
    ) {
      final b = _bloqueio(s.escolaId, d);
      if (b != null) return b;
      if (state.siglaDoDia(servidorId, d) != null) {
        return 'Já há lançamento em ${d.day}/${d.month}';
      }
    }
    final dias = fim.difference(inicio).inDays + 1;
    if (t.limiteMes != null) {
      final ja =
          state.contagem(
            servidorId,
            DateTime(inicio.year, inicio.month),
            DateTime(
              inicio.year,
              inicio.month,
              diasNoMes(inicio.year, inicio.month),
            ),
          )[sigla] ??
          0;
      if (ja + dias > t.limiteMes!) {
        return 'Limite de ${t.limiteMes} ${t.sigla} por mês';
      }
    }
    if (t.limiteAno != null) {
      final ja =
          state.contagem(
            servidorId,
            DateTime(inicio.year),
            DateTime(inicio.year, 12, 31),
          )[sigla] ??
          0;
      if (ja + dias > t.limiteAno!) {
        return 'Limite de ${t.limiteAno} ${t.sigla} por ano';
      }
    }
    state = state.copiar(
      lancamentos: [
        ...state.lancamentos,
        LancamentoFalta(
          id: _id('lf'),
          servidorId: servidorId,
          sigla: sigla,
          inicio: _dia(inicio),
          fim: _dia(fim),
          observacao: observacao,
        ),
      ],
    );
    return null;
  }

  /// Lançamento coletivo por cargo (732); devolve quantos entraram.
  int lancarColetivo(
    String escolaId,
    Set<String> cargos,
    String sigla,
    DateTime inicio,
    DateTime fim,
  ) {
    var n = 0;
    for (final s in state.servidores) {
      if (s.escolaId == escolaId &&
          cargos.contains(s.cargo) &&
          lancar(s.id, sigla, inicio, fim) == null) {
        n++;
      }
    }
    return n;
  }

  String? excluirLancamento(String id) {
    final l = state.lancamentos.where((x) => x.id == id).firstOrNull;
    if (l == null) return 'Lançamento não encontrado';
    final b = _bloqueio(state.servidor(l.servidorId)!.escolaId, l.inicio);
    if (b != null) return b;
    state = state.copiar(
      lancamentos: [
        for (final x in state.lancamentos)
          if (x.id != id) x,
      ],
    );
    return null;
  }

  // ausência prolongada (736, 737)
  String? prolongada(
    String servidorId,
    String sigla,
    DateTime inicio,
    DateTime fim, {
    String? id,
    String observacao = '',
  }) {
    if (!_admin) return 'Só o administrador lança ausência prolongada';
    final s = state.servidor(servidorId);
    if (s == null || state.tipo(sigla) == null) {
      return 'Servidor ou tipo inválido';
    }
    if (fim.isBefore(inicio)) return 'Fim antes do início';
    final nova = AusenciaProlongada(
      id: id ?? _id('ap'),
      servidorId: servidorId,
      sigla: sigla,
      inicio: _dia(inicio),
      fim: _dia(fim),
      observacao: observacao,
    );
    state = state.copiar(
      prolongadas: [
        for (final p in state.prolongadas)
          if (p.id != nova.id) p,
        nova,
      ],
    );
    return null;
  }

  String? excluirProlongada(String id) {
    if (!_admin) return 'Só o administrador exclui';
    final p = state.prolongadas.where((x) => x.id == id).firstOrNull;
    if (p == null) return 'Não encontrada';
    final s = state.servidor(p.servidorId)!;
    if (state.fechado(s.escolaId, p.inicio.year, p.inicio.month)) {
      return 'O mês de início já foi fechado';
    }
    state = state.copiar(
      prolongadas: [
        for (final x in state.prolongadas)
          if (x.id != id) x,
      ],
    );
    return null;
  }

  // inclusão, exclusão e carga (734, 735, 741)
  /// Contrato novo vindo de outro módulo (eventual do cadastro reserva).
  void incluirNovo(Servidor s) {
    if (state.servidor(s.id) != null) return;
    state = state.copiar(servidores: [...state.servidores, s]);
  }

  /// Volta ao boletim um servidor lotado na unidade (735).
  String? incluirServidor(String id) {
    if (!_admin) return 'Só o administrador inclui';
    if (state.servidor(id) == null) return 'Servidor não lotado na rede';
    if (!state.fora.contains(id)) return 'Servidor já está no boletim';
    state = state.copiar(
      fora: {
        for (final x in state.fora)
          if (x != id) x,
      },
    );
    return null;
  }

  String? excluirServidor(String id) {
    if (!_admin) return 'Só o administrador exclui';
    state = state.copiar(fora: {...state.fora, id});
    return null;
  }

  String? alterarCarga(String id, int semanal) {
    if (!_admin) return 'Só o administrador altera a carga horária';
    if (semanal <= 0 || semanal > 60) return 'Carga inválida';
    state = state.copiar(
      servidores: [
        for (final s in state.servidores)
          s.id == id ? s.copiar(cargaSemanal: semanal) : s,
      ],
    );
    return null;
  }

  // fechamento (738, 742, 761)
  void fechar(String escolaId, int ano, int mes) => state = state.copiar(
    fechados: {...state.fechados, '$escolaId|$ano|$mes'},
  );

  String? reabrir(String escolaId, int ano, int mes) {
    if (!_admin) return 'Só o administrador cancela a finalização';
    state = state.copiar(
      fechados: {
        for (final f in state.fechados)
          if (f != '$escolaId|$ano|$mes') f,
      },
    );
    return null;
  }

  // falta aula (743 a 748)
  String? faltaAula(
    String servidorId,
    DateTime data,
    String tipoId,
    double horas, {
    String? eventoId,
  }) {
    final s = state.servidor(servidorId);
    if (s == null) return 'Servidor inválido';
    final b = _bloqueio(s.escolaId, data);
    if (b != null) return b;
    final diaria = s.cargaSemanal / 5;
    final ja = state.faltasAula
        .where((f) => f.servidorId == servidorId && _dia(f.data) == _dia(data))
        .fold(0.0, (a, f) => a + f.horas);
    if (horas <= 0) return 'Informe as horas';
    if (ja + horas > diaria * tetoFaltaAula + 1e-9) {
      return 'Passa de 49% da carga do dia (${(diaria * tetoFaltaAula).toStringAsFixed(1)} h)';
    }
    state = state.copiar(
      faltasAula: [
        ...state.faltasAula,
        FaltaAula(
          id: _id('fa'),
          servidorId: servidorId,
          data: _dia(data),
          tipoId: tipoId,
          horas: horas,
          eventoId: eventoId,
        ),
      ],
    );
    return null;
  }

  String? excluirFaltaAula(String id) {
    final f = state.faltasAula.where((x) => x.id == id).firstOrNull;
    if (f == null) return 'Não encontrada';
    if (f.agrupada) return 'Já agrupada em Falta Dia';
    state = state.copiar(
      faltasAula: [
        for (final x in state.faltasAula)
          if (x.id != id) x,
      ],
    );
    return null;
  }

  /// Saldo de horas ainda não agrupadas.
  double saldoFaltaAula(String servidorId) => state.faltasAula
      .where((f) => f.servidorId == servidorId && !f.agrupada)
      .fold(0.0, (a, f) => a + f.horas);

  /// Agrupa horas em uma Falta Dia no boletim (745).
  String? agrupar(String servidorId, double horas, String sigla, DateTime dia) {
    final s = state.servidor(servidorId)!;
    final diaria = s.cargaSemanal / 5;
    final saldo = saldoFaltaAula(servidorId);
    if (horas > saldo + 1e-9) return 'Saldo de ${saldo.toStringAsFixed(1)} h';
    if (horas + 1e-9 < diaria) {
      return 'Para uma Falta Dia são ${diaria.toStringAsFixed(1)} h';
    }
    final r = lancar(
      servidorId,
      sigla,
      dia,
      dia,
      observacao: 'Agrupamento de ${horas.toStringAsFixed(1)} h de falta aula',
    );
    if (r != null) return r;
    // consome as faltas mais antigas até cobrir as horas
    var resta = horas;
    final novas = <FaltaAula>[];
    final ordenadas = [...state.faltasAula]
      ..sort((a, b) => a.data.compareTo(b.data));
    for (final f in ordenadas) {
      if (f.servidorId == servidorId && !f.agrupada && resta > 1e-9) {
        if (f.horas <= resta + 1e-9) {
          novas.add(
            FaltaAula(
              id: f.id,
              servidorId: f.servidorId,
              data: f.data,
              tipoId: f.tipoId,
              horas: f.horas,
              agrupada: true,
              eventoId: f.eventoId,
            ),
          );
          resta -= f.horas;
        } else {
          novas
            ..add(
              FaltaAula(
                id: f.id,
                servidorId: f.servidorId,
                data: f.data,
                tipoId: f.tipoId,
                horas: resta,
                agrupada: true,
                eventoId: f.eventoId,
              ),
            )
            ..add(
              FaltaAula(
                id: _id('fa'),
                servidorId: f.servidorId,
                data: f.data,
                tipoId: f.tipoId,
                horas: f.horas - resta,
                eventoId: f.eventoId,
              ),
            );
          resta = 0;
        }
      } else {
        novas.add(f);
      }
    }
    state = state.copiar(faltasAula: novas);
    return null;
  }

  // banco de horas (756 a 760)
  String? bancoHoras(
    String servidorId,
    String origem,
    bool credito,
    DateTime data,
    int inicio,
    int fim,
  ) {
    if (fim <= inicio) return 'Hora final deve ser depois da inicial';
    state = state.copiar(
      banco: [
        ...state.banco,
        LancamentoBancoHoras(
          id: _id('bh'),
          servidorId: servidorId,
          origem: origem,
          credito: credito,
          data: _dia(data),
          inicio: inicio,
          fim: fim,
        ),
      ],
    );
    return null;
  }

  String? excluirBanco(String id) {
    if (!_admin) {
      return 'Só o administrador exclui lançamentos do banco de horas';
    }
    state = state.copiar(
      banco: [
        for (final b in state.banco)
          if (b.id != id) b,
      ],
    );
    return null;
  }

  // HTPC (749 a 755)
  String? criarEvento(
    String nome,
    DateTime data,
    String periodo,
    Set<String> escolas,
    DateTime prazo, {
    bool paraFaltaAula = true,
    double horas = 2,
  }) {
    if (nome.trim().isEmpty || escolas.isEmpty) return 'Informe nome e escolas';
    state = state.copiar(
      eventos: [
        ...state.eventos,
        EventoHtpc(
          id: _id('htpc'),
          nome: nome.trim(),
          data: _dia(data),
          periodo: periodo,
          escolas: escolas,
          prazo: _dia(prazo),
          paraFaltaAula: paraFaltaAula,
          horas: horas,
        ),
      ],
    );
    return null;
  }

  /// Professores das escolas do evento (lotação docente, 750).
  List<Servidor> participantes(EventoHtpc e) => [
    for (final s in state.servidores)
      if (e.escolas.contains(s.escolaId) && s.professorId != null) s,
  ];

  /// Presença por leitor (código = matrícula) ou manual (751); depois do
  /// prazo, só o administrador (754).
  String? presenca(
    String eventoId,
    Map<String, bool> marcas, {
    DateTime? agora,
  }) {
    final e = state.eventos.firstWhere((x) => x.id == eventoId);
    final hoje = _dia(agora ?? DateTime.now());
    if (hoje.isAfter(e.prazo) && !_admin) {
      return 'Prazo de fechamento encerrado';
    }
    final p = {...e.presenca, ...marcas};
    state = state.copiar(
      eventos: [
        for (final x in state.eventos) x.id == eventoId ? x.comPresenca(p) : x,
      ],
    );
    // ausência no HTPC vira falta aula na escola (755)
    if (e.paraFaltaAula) {
      for (final MapEntry(key: sid, value: presente) in marcas.entries) {
        final ja = state.faltasAula.any(
          (f) => f.eventoId == eventoId && f.servidorId == sid,
        );
        if (!presente && !ja) {
          faltaAula(sid, e.data, 'htpc', e.horas, eventoId: eventoId);
        }
        if (presente && ja) {
          state = state.copiar(
            faltasAula: [
              for (final f in state.faltasAula)
                if (!(f.eventoId == eventoId &&
                    f.servidorId == sid &&
                    !f.agrupada))
                  f,
            ],
          );
        }
      }
    }
    return null;
  }

  String? lerCodigo(String eventoId, String codigo) {
    final e = state.eventos.firstWhere((x) => x.id == eventoId);
    final s = participantes(e)
        .where((x) => x.matricula.toUpperCase() == codigo.trim().toUpperCase())
        .firstOrNull;
    if (s == null) return 'Código não pertence a este evento';
    return presenca(eventoId, {s.id: true});
  }

  // substituições (721 a 728)
  String? substituir(Substituicao s) {
    if (s.fim.isBefore(s.inicio) || s.horas <= 0) {
      return 'Período ou carga inválida';
    }
    state = state.copiar(substituicoes: [...state.substituicoes, s]);
    return null;
  }

  void validarSubstituicao(String id, {String? anexo}) => state = state.copiar(
    substituicoes: [
      for (final s in state.substituicoes)
        s.id == id ? s.copiar(validada: true, anexo: anexo) : s,
    ],
  );

  // Ficha 100 (768 a 772, 779)
  void dadosFicha(String servidorId, DadosFicha100 d) =>
      state = state.copiar(fichas: {...state.fichas, servidorId: d});

  void acumulaCargo(String servidorId, bool v) => state = state.copiar(
    servidores: [
      for (final s in state.servidores)
        s.id == servidorId ? s.copiar(acumulaCargo: v) : s,
    ],
  );

  /// Transferência: nova contagem de UE a partir da data (779).
  void novaUe(String servidorId, DateTime inicio) => state = state.copiar(
    servidores: [
      for (final s in state.servidores)
        s.id == servidorId ? s.copiar(inicioUe: _dia(inicio)) : s,
    ],
  );
}

final frequenciaProvider =
    NotifierProvider<FrequenciaNotifier, EstadoFrequencia>(
      FrequenciaNotifier.new,
    );
