import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Supervisão escolar digital (TR do PE 056/2026, itens 1332 a 1386):
// templates por ano, vínculo supervisor ↔ escola, Checklist de
// Documentação (escola preenche; coordenador → diretor → supervisor) e
// Termo de Visita (supervisor cria e assina; validação própria → unidade
// escolar → docente → supervisão geral).
//
// O Termo de Visita segue o registro que o supervisor de ensino lavra a
// cada visita na rede paulista (data, horário, interlocutores, ações
// realizadas, assinaturas). Os itens do checklist são documentos com
// exigência legal ou de programa federal (LDB, Censo, PDDE, PNAE, Sistema
// Presença). Supervisores, vínculos e respostas são fictícios.

// ── templates (1335 a 1339) ──────────────────────────────────────────────

enum TipoCampo {
  texto('Texto'),
  numero('Número'),
  data('Data'),
  simNao('Sim/Não'),
  multipla('Múltipla escolha'),
  checkbox('Caixas de seleção');

  const TipoCampo(this.rotulo);
  final String rotulo;
}

class CampoDinamico {
  const CampoDinamico(
    this.id,
    this.rotulo,
    this.tipo, {
    this.opcoes = const [],
    this.obrigatorio = false,
  });
  final String id;
  final String rotulo;
  final TipoCampo tipo;
  final List<String> opcoes;
  final bool obrigatorio;
}

class TipoChecklist {
  const TipoChecklist(this.id, this.nome, this.itens);
  final String id;
  final String nome;
  final List<String> itens;
}

class TemplateSupervisao {
  const TemplateSupervisao({
    required this.ano,
    required this.checklists,
    required this.camposTermo,
    required this.itensObservacao,
    this.publicado = false,
    this.clonadoDe,
  });
  final int ano;
  final List<TipoChecklist> checklists;
  final List<CampoDinamico> camposTermo;
  final List<String> itensObservacao;
  final bool publicado;
  final int? clonadoDe;

  TemplateSupervisao copiar({
    List<TipoChecklist>? checklists,
    List<CampoDinamico>? camposTermo,
    List<String>? itensObservacao,
    bool? publicado,
    int? ano,
    int? clonadoDe,
  }) => TemplateSupervisao(
    ano: ano ?? this.ano,
    checklists: checklists ?? this.checklists,
    camposTermo: camposTermo ?? this.camposTermo,
    itensObservacao: itensObservacao ?? this.itensObservacao,
    publicado: publicado ?? this.publicado,
    clonadoDe: clonadoDe ?? this.clonadoDe,
  );
}

const _checklistsBase = [
  TipoChecklist('ped', 'Documentação pedagógica', [
    'Proposta pedagógica (PPP) atualizada e aprovada (LDB, art. 12, I)',
    'Regimento escolar vigente',
    'Calendário escolar homologado',
    'Diários de classe em dia e validados pela coordenação',
    'Atas do conselho de classe/série',
    'Plano de busca ativa de alunos com baixa frequência (LDB, art. 12, VIII)',
    'Planos de AEE dos alunos público-alvo da educação especial',
  ]),
  TipoChecklist('adm', 'Documentação administrativa e legal', [
    'Prontuários dos alunos com documentos obrigatórios',
    'Históricos e transferências expedidos no prazo',
    'Dados do Censo Escolar conferidos no Educacenso',
    'Frequência do Bolsa Família informada no Sistema Presença',
    'Prestação de contas do PDDE em dia (FNDE)',
    'Cardápio do PNAE assinado por nutricionista (Lei 11.947/2009)',
    'Atas do Conselho de Escola e da APM',
    'AVCB (Corpo de Bombeiros) vigente',
  ]),
];

const _camposBase = [
  CampoDinamico('data', 'Data da visita', TipoCampo.data, obrigatorio: true),
  CampoDinamico(
    'horario',
    'Horário (chegada–saída)',
    TipoCampo.texto,
    obrigatorio: true,
  ),
  CampoDinamico(
    'interlocutores',
    'Interlocutores',
    TipoCampo.texto,
    obrigatorio: true,
  ),
  CampoDinamico(
    'presentes',
    'Alunos presentes na aula observada',
    TipoCampo.numero,
  ),
  CampoDinamico(
    'planejamento',
    'Planejamento da aula disponível',
    TipoCampo.simNao,
  ),
  CampoDinamico(
    'foco',
    'Foco da visita',
    TipoCampo.multipla,
    opcoes: [
      'Observação de aula',
      'Acompanhamento pedagógico',
      'Documentação',
      'Infraestrutura',
    ],
  ),
  CampoDinamico(
    'recursos',
    'Recursos usados na aula',
    TipoCampo.checkbox,
    opcoes: [
      'Livro didático',
      'Material concreto',
      'Tecnologia',
      'Leitura em voz alta',
    ],
  ),
];

const _observacaoBase = [
  'Organização do ambiente e da rotina',
  'Clareza dos objetivos da aula',
  'Interação professor–alunos',
  'Uso do tempo didático',
  'Intervenções e avaliação formativa',
];

// ── checklist (1356, 1360 a 1364, 1374 a 1381) ───────────────────────────

enum RespostaChecklist {
  sim('Sim'),
  nao('Não'),
  na('Não se aplica');

  const RespostaChecklist(this.rotulo);
  final String rotulo;
}

enum SituacaoEtapa {
  pendente('Pendente'),
  aprovado('Aprovado'),
  recusado('Recusado');

  const SituacaoEtapa(this.rotulo);
  final String rotulo;
}

class EtapaValidacao {
  const EtapaValidacao(
    this.papel, {
    this.situacao = SituacaoEtapa.pendente,
    this.por,
    this.em,
    this.justificativa = '',
  });
  final String papel;
  final SituacaoEtapa situacao;
  final String? por;
  final DateTime? em;
  final String justificativa;

  bool get registrada => situacao != SituacaoEtapa.pendente;
}

const etapasChecklist = ['Coordenador', 'Diretor', 'Supervisor'];
const etapasTermo = [
  'Supervisor (validação própria)',
  'Unidade escolar',
  'Docente',
  'Supervisão geral',
];

class ChecklistEscola {
  const ChecklistEscola({
    required this.id,
    required this.escolaId,
    required this.ano,
    required this.tipoId,
    this.respostas = const {},
    this.etapas = const [],
  });
  final String id;
  final String escolaId;
  final int ano;
  final String tipoId;
  final Map<int, RespostaChecklist> respostas;
  final List<EtapaValidacao> etapas;

  ChecklistEscola copiar({
    Map<int, RespostaChecklist>? respostas,
    List<EtapaValidacao>? etapas,
  }) => ChecklistEscola(
    id: id,
    escolaId: escolaId,
    ano: ano,
    tipoId: tipoId,
    respostas: respostas ?? this.respostas,
    etapas: etapas ?? this.etapas,
  );
}

// ── termo de visita (1349 a 1355, 1365 a 1373, 1382 a 1386) ──────────────

enum Atendimento {
  atende('Atende'),
  parcial('Atende parcialmente'),
  naoAtende('Não atende');

  const Atendimento(this.rotulo);
  final String rotulo;
}

class ObservacaoItem {
  const ObservacaoItem({this.atendimento, this.comentario = ''});
  final Atendimento? atendimento;
  final String comentario;
}

class AnexoTermo {
  const AnexoTermo(this.nome, this.bytes);
  final String nome;
  final Uint8List? bytes;
}

class TermoVisita {
  const TermoVisita({
    required this.id,
    required this.ano,
    required this.escolaId,
    required this.professorId,
    required this.supervisorId,
    required this.criadoEm,
    this.campos = const {},
    this.observacoes = const {},
    this.pontosFortes = '',
    this.pontosAtencao = '',
    this.encaminhamentos = '',
    this.anexos = const [],
    this.assinadoEm,
    this.etapas = const [],
  });
  final String id;
  final int ano;
  final String escolaId;
  final String professorId;
  final String supervisorId;
  final DateTime criadoEm;

  /// Campo dinâmico → valor (texto, número, data, sim/não ou lista).
  final Map<String, Object?> campos;
  final Map<int, ObservacaoItem> observacoes;
  final String pontosFortes;
  final String pontosAtencao;
  final String encaminhamentos;
  final List<AnexoTermo> anexos;
  final DateTime? assinadoEm;
  final List<EtapaValidacao> etapas;

  bool get algumaEtapa => etapas.any((e) => e.registrada);
  bool get concluido =>
      etapas.isNotEmpty &&
      etapas.every((e) => e.situacao == SituacaoEtapa.aprovado);

  TermoVisita copiar({
    Map<String, Object?>? campos,
    Map<int, ObservacaoItem>? observacoes,
    String? pontosFortes,
    String? pontosAtencao,
    String? encaminhamentos,
    List<AnexoTermo>? anexos,
    DateTime? assinadoEm,
    List<EtapaValidacao>? etapas,
  }) => TermoVisita(
    id: id,
    ano: ano,
    escolaId: escolaId,
    professorId: professorId,
    supervisorId: supervisorId,
    criadoEm: criadoEm,
    campos: campos ?? this.campos,
    observacoes: observacoes ?? this.observacoes,
    pontosFortes: pontosFortes ?? this.pontosFortes,
    pontosAtencao: pontosAtencao ?? this.pontosAtencao,
    encaminhamentos: encaminhamentos ?? this.encaminhamentos,
    anexos: anexos ?? this.anexos,
    assinadoEm: assinadoEm ?? this.assinadoEm,
    etapas: etapas ?? this.etapas,
  );
}

/// Próxima etapa a decidir (cascata): a primeira que não está aprovada.
int? etapaDaVez(List<EtapaValidacao> etapas) {
  for (final (i, e) in etapas.indexed) {
    if (e.situacao != SituacaoEtapa.aprovado) return i;
  }
  return null;
}

String statusEtapas(List<EtapaValidacao> etapas, {bool preenchido = true}) {
  if (!preenchido) return 'Não preenchido';
  final i = etapaDaVez(etapas);
  if (i == null) return 'Concluído';
  final e = etapas[i];
  return e.situacao == SituacaoEtapa.recusado
      ? 'Recusado — ${e.papel}'
      : 'Aguardando ${e.papel.toLowerCase()}';
}

class Supervisor {
  const Supervisor(this.id, this.nome);
  final String id;
  final String nome;
}

/// Supervisores de exemplo (nomes fictícios).
const supervisoresDemo = [
  Supervisor('sup-1', 'Márcia Antunes Prado'),
  Supervisor('sup-2', 'Roberto Lemes Fonseca'),
];

String emailSupervisorDemo(String id) =>
    '${id.replaceAll('-', '')}@educain.app';

UsuarioGestao usuarioSupervisorDemo(Supervisor s) => UsuarioGestao(
  nome: s.nome,
  cargo: 'Supervisor(a) de ensino',
  secretaria: 'Secretaria Municipal de Educação',
  municipio: 'Guararapes / SP',
  email: emailSupervisorDemo(s.id),
  perfil: PerfilAcesso.supervisaoEscolar,
  supervisorId: s.id,
);

class LogSupervisao {
  const LogSupervisao(
    this.em,
    this.usuario,
    this.alvo,
    this.acao, {
    this.justificativa = '',
  });
  final DateTime em;
  final String usuario;
  final String alvo;
  final String acao;
  final String justificativa;
}

class EstadoSupervisao {
  const EstadoSupervisao({
    required this.templates,
    required this.vinculos,
    required this.checklists,
    required this.termos,
    this.log = const [],
  });
  final List<TemplateSupervisao> templates;

  /// supervisor → escolas acompanhadas (1340).
  final Map<String, Set<String>> vinculos;
  final List<ChecklistEscola> checklists;
  final List<TermoVisita> termos;
  final List<LogSupervisao> log;

  TemplateSupervisao? template(int ano) =>
      templates.where((t) => t.ano == ano).firstOrNull;

  Set<String> escolasDo(String supervisorId) =>
      vinculos[supervisorId] ?? const {};

  /// Acesso liberado só com escola vinculada (1341, 1342).
  bool supervisorTemAcesso(String supervisorId) =>
      escolasDo(supervisorId).isNotEmpty;

  /// Professor só entra com termo em seu nome (1354, 1355, 1368).
  bool professorTemAcesso(String professorId) =>
      termos.any((t) => t.professorId == professorId);

  ChecklistEscola? checklist(String escolaId, int ano, String tipoId) =>
      checklists
          .where(
            (c) => c.escolaId == escolaId && c.ano == ano && c.tipoId == tipoId,
          )
          .firstOrNull;

  TermoVisita? termo(String id) => termos.where((t) => t.id == id).firstOrNull;

  EstadoSupervisao copiar({
    List<TemplateSupervisao>? templates,
    Map<String, Set<String>>? vinculos,
    List<ChecklistEscola>? checklists,
    List<TermoVisita>? termos,
    List<LogSupervisao>? log,
  }) => EstadoSupervisao(
    templates: templates ?? this.templates,
    vinculos: vinculos ?? this.vinculos,
    checklists: checklists ?? this.checklists,
    termos: termos ?? this.termos,
    log: log ?? this.log,
  );
}

List<EtapaValidacao> _novas(List<String> papeis) => [
  for (final p in papeis) EtapaValidacao(p),
];

EstadoSupervisao supervisaoDemo(DateTime hoje) {
  final ano = hoje.year;
  EtapaValidacao ok(String papel, String por, int dias) => EtapaValidacao(
    papel,
    situacao: SituacaoEtapa.aprovado,
    por: por,
    em: hoje.subtract(Duration(days: dias)),
  );
  final sim = {for (var i = 0; i < 7; i++) i: RespostaChecklist.sim};
  return EstadoSupervisao(
    templates: [
      TemplateSupervisao(
        ano: ano - 1,
        checklists: _checklistsBase,
        camposTermo: _camposBase,
        itensObservacao: _observacaoBase,
        publicado: true,
      ),
      TemplateSupervisao(
        ano: ano,
        checklists: _checklistsBase,
        camposTermo: _camposBase,
        itensObservacao: _observacaoBase,
        publicado: true,
        clonadoDe: ano - 1,
      ),
    ],
    vinculos: {
      'sup-1': {'esc-01', 'esc-02', 'esc-03', 'esc-04'},
      'sup-2': {'esc-05', 'esc-06', 'esc-13'},
    },
    checklists: [
      ChecklistEscola(
        id: 'ck-01-ped',
        escolaId: 'esc-01',
        ano: ano,
        tipoId: 'ped',
        respostas: {...sim, 5: RespostaChecklist.nao},
        etapas: [
          ok('Coordenador', 'Coordenação pedagógica', 6),
          ok('Diretor', 'Direção', 4),
          const EtapaValidacao('Supervisor'),
        ],
      ),
      ChecklistEscola(
        id: 'ck-01-adm',
        escolaId: 'esc-01',
        ano: ano,
        tipoId: 'adm',
        respostas: {
          for (var i = 0; i < 8; i++)
            i: i == 7 ? RespostaChecklist.na : RespostaChecklist.sim,
        },
        etapas: [
          ok('Coordenador', 'Coordenação pedagógica', 9),
          ok('Diretor', 'Direção', 8),
          ok('Supervisor', 'Márcia Antunes Prado', 5),
        ],
      ),
      ChecklistEscola(
        id: 'ck-02-ped',
        escolaId: 'esc-02',
        ano: ano,
        tipoId: 'ped',
        respostas: {for (var i = 0; i < 7; i++) i: RespostaChecklist.sim},
        etapas: [
          EtapaValidacao(
            'Coordenador',
            situacao: SituacaoEtapa.recusado,
            por: 'Coordenação pedagógica',
            em: hoje.subtract(const Duration(days: 2)),
            justificativa: 'As atas do conselho de classe do 2º bimestre não estão assinadas.',
          ),
          const EtapaValidacao('Diretor'),
          const EtapaValidacao('Supervisor'),
        ],
      ),
    ],
    termos: [
      TermoVisita(
        id: 'tv-1',
        ano: ano,
        escolaId: 'esc-01',
        professorId: 'prof-01',
        supervisorId: 'sup-1',
        criadoEm: hoje.subtract(const Duration(days: 12)),
        assinadoEm: hoje.subtract(const Duration(days: 12)),
        campos: {
          'data': hoje.subtract(const Duration(days: 12)),
          'horario': '07:30–09:10',
          'interlocutores': 'Professora regente e coordenadora pedagógica',
          'presentes': 26,
          'planejamento': true,
          'foco': 'Observação de aula',
          'recursos': ['Livro didático', 'Leitura em voz alta'],
        },
        observacoes: const {
          0: ObservacaoItem(atendimento: Atendimento.atende),
          1: ObservacaoItem(
            atendimento: Atendimento.atende,
            comentario: 'Objetivo escrito na lousa e retomado no fechamento.',
          ),
          2: ObservacaoItem(atendimento: Atendimento.atende),
          3: ObservacaoItem(
            atendimento: Atendimento.parcial,
            comentario: 'A correção coletiva tomou 25 minutos.',
          ),
          4: ObservacaoItem(atendimento: Atendimento.parcial),
        },
        pontosFortes: 'Leitura compartilhada bem conduzida; turma engajada.',
        pontosAtencao:
            'Tempo da correção coletiva; poucas intervenções individuais.',
        encaminhamentos: 'Coordenação acompanha o replanejamento do tempo; retorno na próxima visita.',
        etapas: [
          ok(etapasTermo[0], 'Márcia Antunes Prado', 12),
          ok(etapasTermo[1], 'Direção', 10),
          const EtapaValidacao('Docente'),
          const EtapaValidacao('Supervisão geral'),
        ],
      ),
    ],
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class SupervisaoNotifier extends Notifier<EstadoSupervisao> {
  @override
  EstadoSupervisao build() => supervisaoDemo(ref.read(hojeGestaoProvider));

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);
  DateTime get _agora => DateTime.now();
  var _seq = 0;

  void _log(String alvo, String acao, {String justificativa = ''}) =>
      state = state.copiar(
        log: [
          ...state.log,
          LogSupervisao(
            _agora,
            _u.nome,
            alvo,
            acao,
            justificativa: justificativa,
          ),
        ],
      );

  bool get _geral => _u.daRede && _u.supervisorId == null;

  // templates
  /// Template do ano; clona o do ano anterior se não houver (1339).
  TemplateSupervisao templateDoAno(int ano) {
    final t = state.template(ano);
    if (t != null) return t;
    final anterior = [...state.templates]
      ..sort((a, b) => b.ano.compareTo(a.ano));
    final base = anterior.where((x) => x.ano < ano).firstOrNull;
    final novo =
        (base ??
                TemplateSupervisao(
                  ano: ano,
                  checklists: _checklistsBase,
                  camposTermo: _camposBase,
                  itensObservacao: _observacaoBase,
                ))
            .copiar(ano: ano, publicado: false, clonadoDe: base?.ano);
    state = state.copiar(templates: [...state.templates, novo]);
    _log(
      'Template $ano',
      base == null ? 'Criou o template' : 'Clonou o template de ${base.ano}',
    );
    return novo;
  }

  String? editarTemplate(
    int ano,
    TemplateSupervisao Function(TemplateSupervisao) mudar,
  ) {
    if (!_geral) return 'Só a supervisão geral edita templates';
    final t = templateDoAno(ano);
    if (t.publicado) return 'Template publicado não pode ser editado (1338)';
    state = state.copiar(
      templates: [for (final x in state.templates) x.ano == ano ? mudar(x) : x],
    );
    _log('Template $ano', 'Editou o template');
    return null;
  }

  String? publicar(int ano) {
    if (!_geral) return 'Só a supervisão geral publica';
    final t = templateDoAno(ano);
    if (t.publicado) return 'Já publicado';
    state = state.copiar(
      templates: [
        for (final x in state.templates)
          x.ano == ano ? x.copiar(publicado: true) : x,
      ],
    );
    _log('Template $ano', 'Publicou o template');
    return null;
  }

  // vínculos (1340 a 1342)
  String? vincular(String supervisorId, String escolaId, bool ligado) {
    if (!_geral) return 'Só a supervisão geral vincula';
    final atual = {...state.escolasDo(supervisorId)};
    ligado ? atual.add(escolaId) : atual.remove(escolaId);
    state = state.copiar(vinculos: {...state.vinculos, supervisorId: atual});
    _log(
      supervisorId,
      '${ligado ? 'Vinculou' : 'Desvinculou'} $escolaId${atual.isEmpty ? ' — acesso revogado' : ''}',
    );
    return null;
  }

  // checklist (escola preenche)

  String? responder(
    String escolaId,
    int ano,
    String tipoId,
    int item,
    RespostaChecklist r,
  ) {
    if (_u.escolaId != escolaId || _u.ehProfessor) {
      return 'Só a equipe gestora da escola preenche';
    }
    final t = state.template(ano);
    if (t == null || !t.publicado) return 'Template do ano não publicado';
    final atual =
        state.checklist(escolaId, ano, tipoId) ??
        ChecklistEscola(
          id: 'ck-$escolaId-$tipoId-$ano',
          escolaId: escolaId,
          ano: ano,
          tipoId: tipoId,
          etapas: _novas(etapasChecklist),
        );
    // qualquer edição zera todas as etapas (1361, 1380)
    final novo = atual.copiar(
      respostas: {...atual.respostas, item: r},
      etapas: _novas(etapasChecklist),
    );
    final existe = state.checklist(escolaId, ano, tipoId) != null;
    state = state.copiar(
      checklists: existe
          ? [for (final c in state.checklists) c.id == atual.id ? novo : c]
          : [...state.checklists, novo],
    );
    _log(
      novo.id,
      'Editou item ${item + 1}: ${r.rotulo} — etapas voltaram a pendente',
    );
    return null;
  }

  /// Validação em cascata (1356, 1362 a 1364, 1374 a 1379).
  String? validarChecklist(
    String checklistId,
    bool aprovar, {
    String justificativa = '',
  }) {
    final c = state.checklists.where((x) => x.id == checklistId).firstOrNull;
    if (c == null) return 'Checklist não encontrado';
    final tipo = state
        .template(c.ano)
        ?.checklists
        .where((t) => t.id == c.tipoId)
        .firstOrNull;
    if (tipo == null || c.respostas.length < tipo.itens.length) {
      return 'A escola ainda não respondeu todos os itens';
    }
    final i = etapaDaVez(c.etapas);
    if (i == null) return 'Checklist já concluído';
    final papel = etapasChecklist[i];
    final pode = switch (papel) {
      'Coordenador' => _u.ehCoordenacao && _u.escolaId == c.escolaId,
      'Diretor' =>
        _u.perfil == PerfilAcesso.secretariaEscolar &&
            _u.escolaId == c.escolaId,
      _ =>
        _u.supervisorId != null &&
            state.escolasDo(_u.supervisorId!).contains(c.escolaId),
    };
    if (!pode) return 'Agora é a vez do ${papel.toLowerCase()}';
    if (!aprovar && justificativa.trim().isEmpty) {
      return 'Justificativa obrigatória para recusar';
    }
    final etapas = [...c.etapas];
    etapas[i] = EtapaValidacao(
      papel,
      situacao: aprovar ? SituacaoEtapa.aprovado : SituacaoEtapa.recusado,
      por: _u.nome,
      em: _agora,
      justificativa: justificativa.trim(),
    );
    state = state.copiar(
      checklists: [
        for (final x in state.checklists)
          x.id == c.id ? c.copiar(etapas: etapas) : x,
      ],
    );
    _log(
      c.id,
      '$papel ${aprovar ? 'aprovou' : 'recusou'}',
      justificativa: justificativa.trim(),
    );
    return null;
  }

  // termo de visita
  String? criarTermo(String escolaId, String professorId, int ano) {
    final sid = _u.supervisorId;
    if (sid == null) return 'Só o supervisor cria termos';
    if (!state.escolasDo(sid).contains(escolaId)) {
      return 'Escola não vinculada a você';
    }
    final t = state.template(ano);
    if (t == null || !t.publicado) return 'Template do ano não publicado';
    final id = 'tv-${_agora.microsecondsSinceEpoch}-${_seq++}';
    final primeiro = !state.professorTemAcesso(professorId);
    state = state.copiar(
      termos: [
        ...state.termos,
        TermoVisita(
          id: id,
          ano: ano,
          escolaId: escolaId,
          professorId: professorId,
          supervisorId: sid,
          criadoEm: _agora,
          etapas: _novas(etapasTermo),
        ),
      ],
    );
    _log(
      id,
      'Criou o termo de visita${primeiro ? ' — acesso do professor liberado' : ''}',
    );
    return null;
  }

  String? _editavel(TermoVisita? t) {
    if (t == null) return 'Termo não encontrado';
    if (_u.supervisorId != t.supervisorId) return 'Só o supervisor autor edita';
    if (t.algumaEtapa) return 'Termo já entrou em validação';
    return null;
  }

  String? salvarTermo(String id, TermoVisita Function(TermoVisita) mudar) {
    final t = state.termo(id);
    final e = _editavel(t);
    if (e != null) return e;
    state = state.copiar(
      termos: [for (final x in state.termos) x.id == id ? mudar(x) : x],
    );
    _log(id, 'Editou o termo');
    return null;
  }

  String? anexar(String id, String nome, Uint8List? bytes) => salvarTermo(
    id,
    (t) => t.copiar(anexos: [...t.anexos, AnexoTermo(nome, bytes)]),
  );

  /// Assinatura do supervisor (1383); exige os campos obrigatórios.
  String? assinar(String id) {
    final t = state.termo(id);
    final e = _editavel(t);
    if (e != null) return e;
    final tpl = state.template(t!.ano)!;
    final faltam = [
      for (final c in tpl.camposTermo)
        if (c.obrigatorio && (t.campos[c.id] == null || t.campos[c.id] == ''))
          c.rotulo,
    ];
    if (faltam.isNotEmpty) return 'Preencha: ${faltam.join(', ')}';
    state = state.copiar(
      termos: [
        for (final x in state.termos)
          x.id == id ? x.copiar(assinadoEm: _agora) : x,
      ],
    );
    _log(id, 'Assinou o termo');
    return null;
  }

  /// Exclui só sem etapa registrada (1353, 1355, 1385).
  String? excluirTermo(String id) {
    final t = state.termo(id);
    final e = _editavel(t);
    if (e != null) return e;
    state = state.copiar(
      termos: [
        for (final x in state.termos)
          if (x.id != id) x,
      ],
    );
    _log(
      id,
      'Excluiu o termo${state.professorTemAcesso(t!.professorId) ? '' : ' — acesso do professor revogado'}',
    );
    return null;
  }

  /// Cascata: supervisor → unidade escolar → docente → supervisão geral.
  String? validarTermo(String id, bool aprovar, {String justificativa = ''}) {
    final t = state.termo(id);
    if (t == null) return 'Termo não encontrado';
    if (t.assinadoEm == null) return 'O supervisor ainda não assinou';
    final i = etapaDaVez(t.etapas);
    if (i == null) return 'Termo já concluído';
    final pode = switch (i) {
      0 => _u.supervisorId == t.supervisorId,
      1 => !_u.daRede && !_u.ehProfessor && _u.escolaId == t.escolaId,
      2 => _u.ehProfessor && _u.professorId == t.professorId,
      _ => _geral,
    };
    if (!pode) return 'Agora é a vez de: ${etapasTermo[i].toLowerCase()}';
    if (!aprovar && justificativa.trim().isEmpty) {
      return 'Justificativa obrigatória para recusar';
    }
    final etapas = [...t.etapas];
    etapas[i] = EtapaValidacao(
      etapasTermo[i],
      situacao: aprovar ? SituacaoEtapa.aprovado : SituacaoEtapa.recusado,
      por: _u.nome,
      em: _agora,
      justificativa: justificativa.trim(),
    );
    state = state.copiar(
      termos: [
        for (final x in state.termos) x.id == id ? x.copiar(etapas: etapas) : x,
      ],
    );
    _log(
      id,
      '${etapasTermo[i]} ${aprovar ? 'aprovou' : 'recusou'}',
      justificativa: justificativa.trim(),
    );
    return null;
  }
}

/// Papel do usuário da escola, pelo cargo (1359).
String papelEscola(UsuarioGestao u) =>
    u.ehCoordenacao ? 'Coordenador' : 'Diretor';

final supervisaoProvider =
    NotifierProvider<SupervisaoNotifier, EstadoSupervisao>(
      SupervisaoNotifier.new,
    );

/// O professor logado tem termo de visita em seu nome (1354, 1368).
final acessoSupervisaoProfessorProvider = Provider<bool>((ref) {
  final u = ref.watch(usuarioGestaoProvider);
  return u.ehProfessor &&
      u.professorId != null &&
      ref.watch(supervisaoProvider).professorTemAcesso(u.professorId!);
});
