import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendario_gestao.dart';
import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Plano Educacional Individualizado (TR do PE 056/2026, itens 243 a 335):
// o professor preenche o Planejamento (por bimestre) e a Avaliação (por
// semestre); a coordenação aprova, recusa ou invalida; a supervisão dá a
// validação final. Tudo com histórico.

enum TipoPei {
  planejamento('Planejamento', 'bimestre', 4),
  avaliacao('Avaliação', 'semestre', 2);

  const TipoPei(this.rotulo, this.periodo, this.periodos);
  final String rotulo;
  final String periodo;
  final int periodos;
}

enum StatusPei {
  pendente('Pendente'),
  aprovado('Aprovado'),
  recusado('Recusado'),
  invalidado('Invalidado');

  const StatusPei(this.rotulo);
  final String rotulo;
}

/// Campos do Planejamento (item 265) e da Avaliação (item 273).
const camposPlanejamento = [
  'Objetivos',
  'Atividades diferenciadas',
  'Metodologia',
  'Recursos materiais',
  'Critérios de avaliação',
  'Avaliação do período',
  'Intervenções',
  'Encaminhamentos',
  'Equipe',
  'Responsável',
];

const camposAvaliacao = [
  'Dados familiares',
  'Histórico escolar',
  'Diagnóstico',
  'Medicamentos',
  'Recomendações de saúde',
  'Acompanhamentos profissionais',
  'Habilidades',
  'Comunicação',
  'Aprendizagem',
  'Relacionamento',
  'Autonomia',
  'Desenvolvimento socioemocional',
];

List<String> camposDo(TipoPei t) =>
    t == TipoPei.planejamento ? camposPlanejamento : camposAvaliacao;

/// Uma ação no histórico (itens 325 a 327): quem, quando, o quê, e os
/// dados como estavam.
class EventoPei {
  const EventoPei({
    required this.em,
    required this.usuario,
    required this.acao,
    this.comentario = '',
    this.campos = const {},
  });
  final DateTime em;
  final String usuario;
  final String acao;
  final String comentario;
  final Map<String, String> campos;
}

class Validacao {
  const Validacao({
    this.status = StatusPei.pendente,
    this.comentario = '',
    this.usuario,
    this.em,
  });
  final StatusPei status;
  final String comentario;
  final String? usuario;
  final DateTime? em;
}

class RegistroPei {
  const RegistroPei({
    required this.id,
    required this.tipo,
    required this.alunoId,
    required this.turmaId,
    required this.escolaId,
    required this.disciplina,
    required this.professor,
    required this.anoLetivo,
    required this.periodo,
    required this.matricula,
    required this.criadoEm,
    required this.alteradoEm,
    this.campos = const {},
    this.coordenacao = const Validacao(),
    this.supervisao = const Validacao(),
    this.historico = const [],
    this.excluido = false,
  });
  final String id;
  final TipoPei tipo;
  final String alunoId;
  final String turmaId;
  final String escolaId;
  final String disciplina;
  final String professor;
  final int anoLetivo;

  /// Bimestre (planejamento) ou semestre (avaliação).
  final int periodo;
  final String matricula;
  final Map<String, String> campos;
  final Validacao coordenacao;
  final Validacao supervisao;
  final DateTime criadoEm;
  final DateTime alteradoEm;
  final List<EventoPei> historico;

  /// Exclusão lógica (item 328).
  final bool excluido;

  /// O professor só edita enquanto a coordenação não aprovou nem
  /// invalidou, e a supervisão não invalidou (itens 263, 293, 312, 318).
  bool get editavelPeloProfessor =>
      (coordenacao.status == StatusPei.pendente ||
          coordenacao.status == StatusPei.recusado) &&
      supervisao.status != StatusPei.invalidado;

  /// Pendência da supervisão: a coordenação já agiu e a supervisão não
  /// (item 314).
  bool get pendenteSupervisao =>
      coordenacao.status != StatusPei.pendente &&
      supervisao.status == StatusPei.pendente;

  RegistroPei copiar({
    Map<String, String>? campos,
    Validacao? coordenacao,
    Validacao? supervisao,
    DateTime? alteradoEm,
    List<EventoPei>? historico,
  }) => RegistroPei(
    id: id,
    tipo: tipo,
    alunoId: alunoId,
    turmaId: turmaId,
    escolaId: escolaId,
    disciplina: disciplina,
    professor: professor,
    anoLetivo: anoLetivo,
    periodo: periodo,
    matricula: matricula,
    campos: campos ?? this.campos,
    coordenacao: coordenacao ?? this.coordenacao,
    supervisao: supervisao ?? this.supervisao,
    criadoEm: criadoEm,
    alteradoEm: alteradoEm ?? this.alteradoEm,
    historico: historico ?? this.historico,
    excluido: excluido,
  );
}

/// Aluno elegível: tem deficiência/transtorno ou AEE cadastrado (item 252).
bool elegivelPei(AlunoEscolar a) => a.deficiencias.isNotEmpty || a.temAee;

/// Datas do período no calendário (bimestre ou semestre).
PeriodoLetivo? datasDoPeriodo(CalendarioEscolar c, TipoPei t, int periodo) {
  final l = t == TipoPei.planejamento ? c.bimestres : c.semestres;
  return periodo >= 1 && periodo <= l.length ? l[periodo - 1] : null;
}

/// Elegível no período: matrícula ativa que cobre o período, ou — sem
/// calendário — pela situação atual (itens 268, 269, 276, 323 e 324).
bool elegivelNoPeriodo(Matricula? m, PeriodoLetivo? p) {
  if (m == null) return false;
  if (p == null) return m.ativa;
  if (m.data.isAfter(p.fim)) return false;
  if (!m.ativa && (m.dataSaida == null || m.dataSaida!.isBefore(p.inicio))) {
    return false;
  }
  return true;
}

// ── exemplo ──────────────────────────────────────────────────────────────

List<RegistroPei> peisDemo() {
  RegistroPei r(
    String id,
    TipoPei t,
    int per, {
    StatusPei coord = StatusPei.pendente,
    StatusPei sup = StatusPei.pendente,
    String comCoord = '',
    Map<String, String> campos = const {},
  }) {
    final em = DateTime(
      2026,
      t == TipoPei.planejamento ? 2 + per * 2 : 6 + per,
      20,
    );
    return RegistroPei(
      id: id,
      tipo: t,
      alunoId: 'al-3',
      turmaId: 't-01-5a',
      escolaId: 'esc-01',
      disciplina: 'Polivalente',
      professor: 'Prof.ª Juliana Prado',
      anoLetivo: 2026,
      periodo: per,
      matricula: '2026.0157',
      criadoEm: em,
      alteradoEm: em,
      campos: campos,
      coordenacao: coord == StatusPei.pendente
          ? const Validacao()
          : Validacao(
              status: coord,
              comentario: comCoord,
              usuario: 'Coordenação pedagógica',
              em: em.add(const Duration(days: 3)),
            ),
      supervisao: sup == StatusPei.pendente
          ? const Validacao()
          : Validacao(
              status: sup,
              usuario: 'Supervisão de Ensino',
              em: em.add(const Duration(days: 6)),
            ),
      historico: [
        EventoPei(
          em: em,
          usuario: 'Prof.ª Juliana Prado',
          acao: 'Criou',
          campos: campos,
        ),
      ],
    );
  }

  const plano = {
    'Objetivos':
        'Ampliar a autonomia na rotina e a comunicação funcional em sala.',
    'Atividades diferenciadas':
        'Rotina visual com pictogramas; tarefas em etapas curtas.',
    'Metodologia':
        'Antecipação das mudanças; mediação com apoio verbal e gestual.',
    'Recursos materiais':
        'Pranchas de comunicação, abafador de ruído, timer visual.',
    'Critérios de avaliação':
        'Nível de apoio necessário (físico, gestual, verbal, sozinho).',
    'Equipe': 'Professora regente, professora do AEE, coordenação.',
    'Responsável': 'Prof.ª Juliana Prado',
  };
  return [
    r(
      'pei-1',
      TipoPei.planejamento,
      1,
      coord: StatusPei.aprovado,
      sup: StatusPei.aprovado,
      campos: plano,
    ),
    r(
      'pei-2',
      TipoPei.planejamento,
      2,
      coord: StatusPei.aprovado,
      campos: plano,
    ),
    r(
      'pei-3',
      TipoPei.planejamento,
      3,
      coord: StatusPei.recusado,
      comCoord: 'Detalhar as intervenções e os encaminhamentos do bimestre.',
      campos: plano,
    ),
    r(
      'pei-4',
      TipoPei.avaliacao,
      1,
      campos: const {
        'Diagnóstico': 'Transtorno do espectro autista (laudo de 2021).',
        'Comunicação':
            'Comunica-se por frases curtas; usa prancha em momentos de crise.',
        'Autonomia': 'Organiza o material com apoio verbal.',
      },
    ),
  ];
}

// ── estado ───────────────────────────────────────────────────────────────

class PeiNotifier extends Notifier<List<RegistroPei>> {
  @override
  List<RegistroPei> build() => peisDemo();

  String get _quem => ref.read(usuarioGestaoProvider).nome;

  RegistroPei? de(String id) => state.where((x) => x.id == id).firstOrNull;

  /// O registro do contexto, se existir (item 257).
  RegistroPei? doContexto({
    required TipoPei tipo,
    required String alunoId,
    required String turmaId,
    required String professor,
    required int ano,
    required int periodo,
    required String disciplina,
  }) => state
      .where(
        (x) =>
            !x.excluido &&
            x.tipo == tipo &&
            x.alunoId == alunoId &&
            x.turmaId == turmaId &&
            x.professor == professor &&
            x.anoLetivo == ano &&
            x.periodo == periodo &&
            x.disciplina == disciplina,
      )
      .firstOrNull;

  void _trocar(RegistroPei r) =>
      state = [for (final x in state) x.id == r.id ? r : x];

  /// Cria ou atualiza — um por professor, aluno, turma, ano, período e
  /// matrícula (itens 258, 266, 271, 274, 329). Devolve o erro.
  String? salvar({
    required TipoPei tipo,
    required AlunoEscolar aluno,
    required TurmaEscolar turma,
    required String disciplina,
    required int periodo,
    required String matricula,
    required Map<String, String> campos,
  }) {
    final u = ref.read(usuarioGestaoProvider);
    if (periodo < 1 || periodo > tipo.periodos) {
      return 'Informe o ${tipo.periodo}';
    }
    if (disciplina.isEmpty || matricula.isEmpty) {
      return 'Faltam disciplina ou matrícula';
    }
    final agora = DateTime.now();
    final existente = doContexto(
      tipo: tipo,
      alunoId: aluno.id,
      turmaId: turma.id,
      professor: u.nome,
      ano: turma.anoLetivo,
      periodo: periodo,
      disciplina: disciplina,
    );
    if (existente != null) {
      if (!existente.editavelPeloProfessor) {
        return 'Este PEI está ${existente.coordenacao.status.rotulo.toLowerCase()} e não pode ser editado';
      }
      _trocar(
        existente.copiar(
          campos: campos,
          alteradoEm: agora,
          historico: [
            ...existente.historico,
            EventoPei(
              em: agora,
              usuario: u.nome,
              acao: 'Atualizou',
              campos: campos,
            ),
          ],
        ),
      );
      return null;
    }
    state = [
      ...state,
      RegistroPei(
        id: 'pei-${agora.microsecondsSinceEpoch}',
        tipo: tipo,
        alunoId: aluno.id,
        turmaId: turma.id,
        escolaId: turma.escolaId,
        disciplina: disciplina,
        professor: u.nome,
        anoLetivo: turma.anoLetivo,
        periodo: periodo,
        matricula: matricula,
        campos: campos,
        criadoEm: agora,
        alteradoEm: agora,
        historico: [
          EventoPei(em: agora, usuario: u.nome, acao: 'Criou', campos: campos),
        ],
      ),
    ];
    return null;
  }

  /// Reenvio depois de recusado pela coordenação: as duas validações
  /// voltam a pendente (itens 262, 292, 317, 334).
  String? reenviar(String id) {
    final r = de(id);
    if (r == null || r.coordenacao.status != StatusPei.recusado) {
      return 'Só dá pra reenviar PEI recusado pela coordenação';
    }
    _trocar(
      r.copiar(
        coordenacao: const Validacao(),
        supervisao: const Validacao(),
        historico: [
          ...r.historico,
          EventoPei(
            em: DateTime.now(),
            usuario: _quem,
            acao: 'Reenviou para análise',
            campos: r.campos,
          ),
        ],
      ),
    );
    return null;
  }

  /// Coordenação (itens 285 a 288, 291, 294, 316, 333).
  String? coordenar(String id, StatusPei status, {String comentario = ''}) {
    final r = de(id);
    if (r == null) return 'PEI não encontrado';
    if ((status == StatusPei.recusado || status == StatusPei.invalidado) &&
        comentario.trim().isEmpty) {
      return 'Comentário obrigatório para ${status == StatusPei.recusado ? 'recusar' : 'invalidar'}';
    }
    if (r.coordenacao.status != StatusPei.pendente &&
        status != StatusPei.pendente) {
      return 'A coordenação já registrou ${r.coordenacao.status.rotulo.toLowerCase()}';
    }
    final agora = DateTime.now();
    _trocar(
      r.copiar(
        coordenacao: Validacao(
          status: status,
          comentario: comentario.trim(),
          usuario: _quem,
          em: agora,
        ),
        historico: [
          ...r.historico,
          EventoPei(
            em: agora,
            usuario: _quem,
            acao: 'Coordenação: ${status.rotulo}',
            comentario: comentario.trim(),
            campos: r.campos,
          ),
        ],
      ),
    );
    return null;
  }

  /// Comentário da coordenação sem mudar o status (item 288).
  void comentarCoordenacao(String id, String comentario) {
    final r = de(id);
    if (r == null) return;
    final c = r.coordenacao;
    _trocar(
      r.copiar(
        coordenacao: Validacao(
          status: c.status,
          comentario: comentario,
          usuario: _quem,
          em: DateTime.now(),
        ),
        historico: [
          ...r.historico,
          EventoPei(
            em: DateTime.now(),
            usuario: _quem,
            acao: 'Coordenação comentou',
            comentario: comentario,
            campos: r.campos,
          ),
        ],
      ),
    );
  }

  /// Supervisão: só depois da coordenação (itens 305 a 313, 319, 320).
  String? supervisionar(String id, StatusPei status, {String comentario = ''}) {
    final r = de(id);
    if (r == null) return 'PEI não encontrado';
    if (r.coordenacao.status == StatusPei.pendente) {
      return 'A coordenação ainda não analisou este PEI';
    }
    if ((status == StatusPei.recusado || status == StatusPei.invalidado) &&
        comentario.trim().isEmpty) {
      return 'Comentário obrigatório para ${status == StatusPei.recusado ? 'reprovar' : 'invalidar'}';
    }
    final agora = DateTime.now();
    _trocar(
      r.copiar(
        supervisao: Validacao(
          status: status,
          comentario: comentario.trim(),
          usuario: _quem,
          em: agora,
        ),
        historico: [
          ...r.historico,
          EventoPei(
            em: agora,
            usuario: _quem,
            acao: 'Supervisão: ${status.rotulo}',
            comentario: comentario.trim(),
            campos: r.campos,
          ),
        ],
      ),
    );
    return null;
  }

  void comentarSupervisao(String id, String comentario) {
    final r = de(id);
    if (r == null) return;
    final s = r.supervisao;
    _trocar(
      r.copiar(
        supervisao: Validacao(
          status: s.status,
          comentario: comentario,
          usuario: _quem,
          em: DateTime.now(),
        ),
        historico: [
          ...r.historico,
          EventoPei(
            em: DateTime.now(),
            usuario: _quem,
            acao: 'Supervisão comentou',
            comentario: comentario,
            campos: r.campos,
          ),
        ],
      ),
    );
  }
}

final peiProvider = NotifierProvider<PeiNotifier, List<RegistroPei>>(
  PeiNotifier.new,
);
