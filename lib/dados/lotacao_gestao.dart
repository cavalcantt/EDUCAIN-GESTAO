import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'frequencia_gestao.dart';
import 'modelos_gestao.dart';

// Lotação docente na turma (TR do PE 056/2026, itens 638 a 661):
// profissionais por turma com disciplina, função, período e data de início;
// inclusão por nome/CPF ou automática pela atribuição; baixa com motivo;
// quadro de horário sem professor em duas turmas na mesma aula (na rede
// toda); faltas dos lotados que vão ao Boletim de Frequência; substituto
// só eventual do cadastro reserva, com aceite e validação pela SME.

const disciplinasRede = [
  'Polivalente (anos iniciais)',
  'Língua Portuguesa',
  'Matemática',
  'Ciências',
  'História',
  'Geografia',
  'Arte',
  'Educação Física',
  'Língua Inglesa',
];
const funcoesLotacao = [
  'Regente',
  'Professor(a) de área',
  'Professor(a) auxiliar',
  'AEE',
];

class Lotacao {
  const Lotacao({
    required this.id,
    required this.turmaId,
    required this.servidorId,
    required this.disciplina,
    required this.funcao,
    required this.periodo,
    required this.inicio,
    this.fim,
    this.motivoBaixa = '',
    this.origem = 'Inclusão manual',
  });
  final String id;
  final String turmaId;
  final String servidorId;
  final String disciplina;
  final String funcao;
  final String periodo;
  final DateTime inicio;
  final DateTime? fim;
  final String motivoBaixa;
  final String origem;

  bool get ativa => fim == null;

  Lotacao copiar({
    String? disciplina,
    String? funcao,
    String? periodo,
    DateTime? inicio,
    DateTime? fim,
    String? motivoBaixa,
  }) => Lotacao(
    id: id,
    turmaId: turmaId,
    servidorId: servidorId,
    disciplina: disciplina ?? this.disciplina,
    funcao: funcao ?? this.funcao,
    periodo: periodo ?? this.periodo,
    inicio: inicio ?? this.inicio,
    fim: fim ?? this.fim,
    motivoBaixa: motivoBaixa ?? this.motivoBaixa,
    origem: origem,
  );
}

/// Aula do quadro de horário: dia da semana (1–5) e ordem da aula.
class AulaHorario {
  const AulaHorario({
    required this.turmaId,
    required this.dia,
    required this.ordem,
    required this.servidorId,
    required this.disciplina,
  });
  final String turmaId;
  final int dia;
  final int ordem;
  final String servidorId;
  final String disciplina;
}

enum StatusSubstituicao { aguardandoAceite, aceita, recusada, validada }

class SubstituicaoLotacao {
  const SubstituicaoLotacao({
    required this.id,
    required this.turmaId,
    required this.eventualId,
    required this.inicio,
    required this.fim,
    required this.horas,
    required this.justificativa,
    this.titularId,
    this.status = StatusSubstituicao.aguardandoAceite,
    this.observacao = '',
  });
  final String id;
  final String turmaId;

  /// Nulo = turma livre (654).
  final String? titularId;
  final String eventualId;
  final DateTime inicio;
  final DateTime fim;
  final double horas;
  final String justificativa;
  final StatusSubstituicao status;
  final String observacao;

  SubstituicaoLotacao comStatus(StatusSubstituicao s) => SubstituicaoLotacao(
    id: id,
    turmaId: turmaId,
    titularId: titularId,
    eventualId: eventualId,
    inicio: inicio,
    fim: fim,
    horas: horas,
    justificativa: justificativa,
    status: s,
    observacao: observacao,
  );
}

class EstadoLotacao {
  const EstadoLotacao({
    this.lotacoes = const [],
    this.horario = const [],
    this.substituicoes = const [],
    this.anexosFalta = const {},
  });
  final List<Lotacao> lotacoes;
  final List<AulaHorario> horario;
  final List<SubstituicaoLotacao> substituicoes;

  /// id do lançamento de falta → nome do comprovante (pode vir depois, 651).
  final Map<String, String> anexosFalta;

  EstadoLotacao copiar({
    List<Lotacao>? lotacoes,
    List<AulaHorario>? horario,
    List<SubstituicaoLotacao>? substituicoes,
    Map<String, String>? anexosFalta,
  }) => EstadoLotacao(
    lotacoes: lotacoes ?? this.lotacoes,
    horario: horario ?? this.horario,
    substituicoes: substituicoes ?? this.substituicoes,
    anexosFalta: anexosFalta ?? this.anexosFalta,
  );
}

class LotacaoNotifier extends Notifier<EstadoLotacao> {
  @override
  EstadoLotacao build() {
    // a lotação inicial sai do regente cadastrado em cada turma
    final f = ref.read(frequenciaProvider);
    final ano = ref.read(hojeGestaoProvider).year;
    var n = 0;
    return EstadoLotacao(
      lotacoes: [
        for (final t in ref.read(turmasRedeProvider))
          if (f.servidores
                  .where((s) => s.nome == t.professorRegente)
                  .firstOrNull
              case final s?)
            Lotacao(
              id: 'lt-${n++}',
              turmaId: t.id,
              servidorId: s.id,
              disciplina: t.etapa == Etapa.anosFinais
                  ? 'Língua Portuguesa'
                  : 'Polivalente (anos iniciais)',
              funcao: 'Regente',
              periodo: t.turno,
              inicio: DateTime(ano, 2, 2),
              origem: 'Atribuição',
            ),
      ],
    );
  }

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);
  var _seq = 0;
  String _id(String p) =>
      '$p-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  /// Inclusão manual ou automática (639 a 641).
  String? incluir(
    String turmaId,
    String servidorId, {
    required String disciplina,
    required String funcao,
    required String periodo,
    required DateTime inicio,
    String origem = 'Inclusão manual',
  }) {
    if (state.lotacoes.any(
      (l) =>
          l.turmaId == turmaId &&
          l.servidorId == servidorId &&
          l.disciplina == disciplina &&
          l.ativa,
    )) {
      return 'Profissional já lotado nesta turma e disciplina';
    }
    if (!disciplinasRede.contains(disciplina) ||
        !funcoesLotacao.contains(funcao)) {
      return 'Disciplina ou função não cadastrada';
    }
    state = state.copiar(
      lotacoes: [
        ...state.lotacoes,
        Lotacao(
          id: _id('lt'),
          turmaId: turmaId,
          servidorId: servidorId,
          disciplina: disciplina,
          funcao: funcao,
          periodo: periodo,
          inicio: inicio,
          origem: origem,
        ),
      ],
    );
    return null;
  }

  String? baixar(String id, String motivo, {DateTime? data}) {
    if (motivo.trim().isEmpty) return 'Informe o motivo da baixa';
    state = state.copiar(
      lotacoes: [
        for (final l in state.lotacoes)
          l.id == id
              ? l.copiar(
                  fim: data ?? DateTime.now(),
                  motivoBaixa: motivo.trim(),
                )
              : l,
      ],
    );
    return null;
  }

  /// Correção de disciplina, função e data (644); período só a SME (645).
  String? corrigir(
    String id, {
    String? disciplina,
    String? funcao,
    DateTime? inicio,
    String? periodo,
  }) {
    if (periodo != null && !_u.daRede) return 'Só a SME corrige o período';
    state = state.copiar(
      lotacoes: [
        for (final l in state.lotacoes)
          l.id == id
              ? l.copiar(
                  disciplina: disciplina,
                  funcao: funcao,
                  inicio: inicio,
                  periodo: periodo,
                )
              : l,
      ],
    );
    return null;
  }

  String? excluir(String id) {
    if (!_u.daRede) return 'Só a SME exclui';
    state = state.copiar(
      lotacoes: [
        for (final l in state.lotacoes)
          if (l.id != id) l,
      ],
    );
    return null;
  }

  /// Quadro de horário: só lotados na turma e sem choque na rede (648, 650).
  String? aula(
    String turmaId,
    int dia,
    int ordem,
    String servidorId,
    String disciplina,
  ) {
    if (!state.lotacoes.any(
      (l) => l.turmaId == turmaId && l.servidorId == servidorId && l.ativa,
    )) {
      return 'Professor não está lotado nesta turma';
    }
    final turno = ref
        .read(turmasRedeProvider)
        .firstWhere((t) => t.id == turmaId)
        .turno;
    final choque = state.horario
        .where(
          (a) =>
              a.servidorId == servidorId &&
              a.dia == dia &&
              a.ordem == ordem &&
              a.turmaId != turmaId,
        )
        .where(
          (a) =>
              ref
                  .read(turmasRedeProvider)
                  .firstWhere((t) => t.id == a.turmaId)
                  .turno ==
              turno,
        )
        .firstOrNull;
    if (choque != null) {
      final t = ref
          .read(turmasRedeProvider)
          .firstWhere((t) => t.id == choque.turmaId);
      return 'Professor já tem aula nesse horário em ${t.nome} (${escolaPorId(ref.read(escolasRedeProvider), t.escolaId)?.nome ?? ''})';
    }
    state = state.copiar(
      horario: [
        for (final a in state.horario)
          if (!(a.turmaId == turmaId && a.dia == dia && a.ordem == ordem)) a,
        AulaHorario(
          turmaId: turmaId,
          dia: dia,
          ordem: ordem,
          servidorId: servidorId,
          disciplina: disciplina,
        ),
      ],
    );
    return null;
  }

  /// Falta do lotado: vai ao Boletim de Frequência (651, 657).
  String? falta(
    String servidorId,
    String sigla,
    DateTime inicio,
    DateTime fim, {
    String observacao = '',
    String? anexo,
  }) {
    final r = ref
        .read(frequenciaProvider.notifier)
        .lancar(servidorId, sigla, inicio, fim, observacao: observacao);
    if (r != null) return r;
    if (anexo != null) {
      final id = ref.read(frequenciaProvider).lancamentos.last.id;
      state = state.copiar(anexosFalta: {...state.anexosFalta, id: anexo});
    }
    return null;
  }

  void anexarComprovante(String lancamentoId, String nome) => state = state
      .copiar(anexosFalta: {...state.anexosFalta, lancamentoId: nome});

  /// Substituto: só eventual do cadastro reserva (652 a 655).
  String? substituir({
    required String turmaId,
    String? titularId,
    required String eventualId,
    required DateTime inicio,
    required DateTime fim,
    required double horas,
    required String justificativa,
  }) {
    final ev = ref.read(frequenciaProvider).servidor(eventualId);
    if (ev == null || ev.vinculo != Vinculo.eventual) {
      return 'Substituto precisa ter contrato eventual (cadastro reserva deferido)';
    }
    if (horas <= 0 || fim.isBefore(inicio)) return 'Período ou horas inválidos';
    if (justificativa.trim().isEmpty) return 'Informe a justificativa';
    state = state.copiar(
      substituicoes: [
        ...state.substituicoes,
        SubstituicaoLotacao(
          id: _id('sl'),
          turmaId: turmaId,
          titularId: titularId,
          eventualId: eventualId,
          inicio: inicio,
          fim: fim,
          horas: horas,
          justificativa: justificativa.trim(),
        ),
      ],
    );
    return null;
  }

  void responder(String id, bool aceite) => state = state.copiar(
    substituicoes: [
      for (final s in state.substituicoes)
        s.id == id
            ? s.comStatus(
                aceite
                    ? StatusSubstituicao.aceita
                    : StatusSubstituicao.recusada,
              )
            : s,
    ],
  );

  String? validar(String id) {
    if (!_u.daRede) return 'Só a SME valida';
    final s = state.substituicoes.firstWhere((x) => x.id == id);
    if (s.status != StatusSubstituicao.aceita) {
      return 'O substituto ainda não aceitou';
    }
    state = state.copiar(
      substituicoes: [
        for (final x in state.substituicoes)
          x.id == id ? x.comStatus(StatusSubstituicao.validada) : x,
      ],
    );
    return null;
  }
}

final lotacaoProvider = NotifierProvider<LotacaoNotifier, EstadoLotacao>(
  LotacaoNotifier.new,
);
