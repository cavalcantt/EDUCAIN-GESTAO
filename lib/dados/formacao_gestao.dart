import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Formação continuada (TR do PE 056/2026, itens 1476 a 1487): o
// coordenador cria cursos, turmas e aulas e insere docentes; designa um
// gestor por turma, que também inclui alunos e responde dúvidas; o aluno
// (docente) assiste às aulas — a frequência é registrada pelo tempo
// assistido —, pergunta no fórum e faz as avaliações de cada aula.

/// Presença quando o aluno assiste a ao menos esta fração da aula.
const fracaoPresenca = .75;

class QuestaoFormacao {
  const QuestaoFormacao(this.enunciado, this.alternativas, this.correta);
  final String enunciado;
  final List<String> alternativas;
  final int correta;
}

class AulaFormacao {
  const AulaFormacao({
    required this.id,
    required this.turmaId,
    required this.titulo,
    required this.duracaoMin,
    this.link = '',
    this.avaliacao = const [],
  });
  final String id;
  final String turmaId;
  final String titulo;
  final int duracaoMin;
  final String link;
  final List<QuestaoFormacao> avaliacao;
}

class TurmaFormacao {
  const TurmaFormacao({
    required this.id,
    required this.curso,
    required this.nome,
    this.gestorId,
    this.alunos = const {},
  });
  final String id;
  final String curso;
  final String nome;

  /// Servidor responsável pelas dúvidas e inclusões (1477, 1483).
  final String? gestorId;
  final Set<String> alunos;

  TurmaFormacao copiar({String? gestorId, Set<String>? alunos}) =>
      TurmaFormacao(
        id: id,
        curso: curso,
        nome: nome,
        gestorId: gestorId ?? this.gestorId,
        alunos: alunos ?? this.alunos,
      );
}

class PerguntaForum {
  const PerguntaForum({
    required this.id,
    required this.aulaId,
    required this.autor,
    required this.texto,
    this.respostas = const [],
  });
  final String id;
  final String aulaId;
  final String autor;
  final String texto;
  final List<(String, String)> respostas;
}

class EstadoFormacao {
  const EstadoFormacao({
    this.turmas = const [],
    this.aulas = const [],
    this.assistido = const {},
    this.forum = const [],
    this.notas = const {},
  });
  final List<TurmaFormacao> turmas;
  final List<AulaFormacao> aulas;

  /// 'aula|aluno' → segundos assistidos.
  final Map<String, int> assistido;
  final List<PerguntaForum> forum;

  /// 'aula|aluno' → acertos na avaliação.
  final Map<String, int> notas;

  /// Presença automática pelo tempo assistido (1486).
  bool presente(AulaFormacao a, String aluno) =>
      (assistido['${a.id}|$aluno'] ?? 0) >= a.duracaoMin * 60 * fracaoPresenca;

  EstadoFormacao copiar({
    List<TurmaFormacao>? turmas,
    List<AulaFormacao>? aulas,
    Map<String, int>? assistido,
    List<PerguntaForum>? forum,
    Map<String, int>? notas,
  }) => EstadoFormacao(
    turmas: turmas ?? this.turmas,
    aulas: aulas ?? this.aulas,
    assistido: assistido ?? this.assistido,
    forum: forum ?? this.forum,
    notas: notas ?? this.notas,
  );
}

class FormacaoNotifier extends Notifier<EstadoFormacao> {
  @override
  EstadoFormacao build() => const EstadoFormacao(
    turmas: [
      TurmaFormacao(
        id: 'tf-1',
        curso: 'Alfabetização baseada em evidências',
        nome: 'Turma A',
        gestorId: 'sv-prof-01',
        alunos: {'sv-prof-01', 'sv-prof-02', 'sv-prof-03'},
      ),
    ],
    aulas: [
      AulaFormacao(
        id: 'af-1',
        turmaId: 'tf-1',
        titulo: 'Consciência fonológica',
        duracaoMin: 20,
        avaliacao: [
          QuestaoFormacao('Rima é uma habilidade de…', [
            'consciência fonológica',
            'cálculo mental',
            'grafomotricidade',
          ], 0),
        ],
      ),
      AulaFormacao(
        id: 'af-2',
        turmaId: 'tf-1',
        titulo: 'Hipóteses de escrita na prática',
        duracaoMin: 30,
      ),
    ],
  );

  String _quem() => ref.read(usuarioGestaoProvider).nome;

  bool _coordena() {
    final u = ref.read(usuarioGestaoProvider);
    return u.daRede || u.ehCoordenacao;
  }

  String? _servidorLogado() {
    final pid = ref.read(usuarioGestaoProvider).professorId;
    return pid == null ? null : 'sv-$pid';
  }

  /// Coordenador cria curso/turma (1476).
  String? criarTurma(String curso, String nome) {
    if (!_coordena()) return 'Só o coordenador cria cursos e turmas';
    if (curso.trim().isEmpty || nome.trim().isEmpty) {
      return 'Informe curso e turma';
    }
    state = state.copiar(
      turmas: [
        ...state.turmas,
        TurmaFormacao(
          id: 'tf-${state.turmas.length + 1}',
          curso: curso.trim(),
          nome: nome.trim(),
        ),
      ],
    );
    return null;
  }

  String? designarGestor(String turmaId, String servidorId) {
    if (!_coordena()) return 'Só o coordenador designa o gestor';
    state = state.copiar(
      turmas: [
        for (final t in state.turmas)
          t.id == turmaId ? t.copiar(gestorId: servidorId) : t,
      ],
    );
    return null;
  }

  /// Coordenador ou gestor da turma inclui alunos (1478, 1481).
  String? incluirAluno(String turmaId, String servidorId) {
    final t = state.turmas.firstWhere((x) => x.id == turmaId);
    if (!_coordena() && _servidorLogado() != t.gestorId) {
      return 'Só o coordenador ou o gestor da turma inclui alunos';
    }
    state = state.copiar(
      turmas: [
        for (final x in state.turmas)
          x.id == turmaId ? x.copiar(alunos: {...x.alunos, servidorId}) : x,
      ],
    );
    return null;
  }

  String? criarAula(AulaFormacao a) {
    if (!_coordena()) return 'Só o coordenador cria aulas e avaliações';
    if (a.titulo.trim().isEmpty || a.duracaoMin <= 0) {
      return 'Informe título e duração';
    }
    state = state.copiar(aulas: [...state.aulas, a]);
    return null;
  }

  /// Tempo assistido (o player soma enquanto a aula toca).
  void assistir(String aulaId, String aluno, int segundos) =>
      state = state.copiar(
        assistido: {
          ...state.assistido,
          '$aulaId|$aluno': (state.assistido['$aulaId|$aluno'] ?? 0) + segundos,
        },
      );

  String? perguntar(String aulaId, String texto) {
    if (texto.trim().isEmpty) return 'Escreva a pergunta';
    state = state.copiar(
      forum: [
        ...state.forum,
        PerguntaForum(
          id: 'pf-${state.forum.length + 1}',
          aulaId: aulaId,
          autor: _quem(),
          texto: texto.trim(),
        ),
      ],
    );
    return null;
  }

  String? responder(String perguntaId, String texto) {
    if (texto.trim().isEmpty) return 'Escreva a resposta';
    state = state.copiar(
      forum: [
        for (final p in state.forum)
          p.id == perguntaId
              ? PerguntaForum(
                  id: p.id,
                  aulaId: p.aulaId,
                  autor: p.autor,
                  texto: p.texto,
                  respostas: [...p.respostas, (_quem(), texto.trim())],
                )
              : p,
      ],
    );
    return null;
  }

  /// Avaliação da aula (1479, 1487).
  int avaliar(String aulaId, String aluno, List<int> respostas) {
    final a = state.aulas.firstWhere((x) => x.id == aulaId);
    var acertos = 0;
    for (var i = 0; i < a.avaliacao.length && i < respostas.length; i++) {
      if (a.avaliacao[i].correta == respostas[i]) acertos++;
    }
    state = state.copiar(notas: {...state.notas, '$aulaId|$aluno': acertos});
    return acertos;
  }
}

final formacaoProvider = NotifierProvider<FormacaoNotifier, EstadoFormacao>(
  FormacaoNotifier.new,
);
