import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Tarefas escolares (TR do PE 056/2026, itens 1195 a 1207): o professor
// cria por turma ou por aluno, com questões dissertativas ou de
// alternativas, anexos (imagem, PDF, link) e prazo, e publica; o aluno
// responde por texto, alternativa ou imagem até o prazo; o professor
// corrige questão a questão (correta, parcial, incorreta) com devolutiva;
// o coordenador pode enviar a mesma tarefa a todas as turmas da série; a
// gestão acompanha acessos, respostas e publicações. Tarefas de exemplo
// são fictícias.

enum TipoQuestao {
  dissertativa('Dissertativa'),
  alternativas('Alternativas');

  const TipoQuestao(this.rotulo);
  final String rotulo;
}

class AnexoTarefa {
  const AnexoTarefa({required this.nome, this.link, this.bytes});
  final String nome;
  final String? link;
  final Uint8List? bytes;
}

class Questao {
  const Questao({
    required this.id,
    required this.enunciado,
    required this.tipo,
    this.alternativas = const [],
    this.correta,
    this.anexos = const [],
  });
  final String id;
  final String enunciado;
  final TipoQuestao tipo;
  final List<String> alternativas;

  /// Índice da alternativa correta (questões de alternativas).
  final int? correta;
  final List<AnexoTarefa> anexos;
}

class Tarefa {
  const Tarefa({
    required this.id,
    required this.titulo,
    required this.autor,
    required this.escolaId,
    required this.prazo,
    required this.criadaEm,
    this.turmas = const {},
    this.alunos = const {},
    this.questoes = const [],
    this.anexos = const [],
    this.publicada = false,
    this.publicadaEm,
    this.centralizada = false,
  });
  final String id;
  final String titulo;
  final String autor;
  final String escolaId;
  final DateTime prazo;
  final DateTime criadaEm;

  /// Para turmas inteiras ou para alunos específicos (1197).
  final Set<String> turmas;
  final Set<String> alunos;
  final List<Questao> questoes;
  final List<AnexoTarefa> anexos;
  final bool publicada;
  final DateTime? publicadaEm;

  /// Enviada pelo coordenador para todas as turmas da série (1205).
  final bool centralizada;

  bool paraAluno(AlunoEscolar a) =>
      alunos.contains(a.id) || turmas.contains(a.turmaId);

  Tarefa copiar({
    String? titulo,
    DateTime? prazo,
    Set<String>? turmas,
    Set<String>? alunos,
    List<Questao>? questoes,
    List<AnexoTarefa>? anexos,
    bool? publicada,
    DateTime? publicadaEm,
  }) => Tarefa(
    id: id,
    titulo: titulo ?? this.titulo,
    autor: autor,
    escolaId: escolaId,
    prazo: prazo ?? this.prazo,
    criadaEm: criadaEm,
    turmas: turmas ?? this.turmas,
    alunos: alunos ?? this.alunos,
    questoes: questoes ?? this.questoes,
    anexos: anexos ?? this.anexos,
    publicada: publicada ?? this.publicada,
    publicadaEm: publicadaEm ?? this.publicadaEm,
    centralizada: centralizada,
  );
}

enum Correcao {
  correta('Correta', 1),
  parcial('Parcialmente correta', .5),
  incorreta('Incorreta', 0);

  const Correcao(this.rotulo, this.valor);
  final String rotulo;
  final double valor;
}

class RespostaQuestao {
  const RespostaQuestao({
    this.texto = '',
    this.alternativa,
    this.imagem,
    this.imagemNome,
  });
  final String texto;
  final int? alternativa;
  final Uint8List? imagem;
  final String? imagemNome;
}

class EntregaTarefa {
  const EntregaTarefa({
    required this.tarefaId,
    required this.alunoId,
    required this.respostas,
    required this.enviadaEm,
    this.correcoes = const {},
    this.devolutiva = '',
    this.corrigidaEm,
  });
  final String tarefaId;
  final String alunoId;
  final Map<String, RespostaQuestao> respostas;
  final DateTime enviadaEm;
  final Map<String, Correcao> correcoes;
  final String devolutiva;
  final DateTime? corrigidaEm;

  /// Aproveitamento de 0 a 100 nas questões corrigidas.
  double? get aproveitamento => correcoes.isEmpty
      ? null
      : correcoes.values.fold(0.0, (s, c) => s + c.valor) /
            correcoes.length *
            100;
}

class EstadoTarefas {
  const EstadoTarefas({
    this.tarefas = const [],
    this.entregas = const [],
    this.acessos = const [],
  });
  final List<Tarefa> tarefas;
  final List<EntregaTarefa> entregas;

  /// (tarefa, aluno, quando): aberturas pelo aluno (1204).
  final List<(String, String, DateTime)> acessos;

  Tarefa? tarefa(String id) => tarefas.where((t) => t.id == id).firstOrNull;
  EntregaTarefa? entrega(String tarefaId, String alunoId) => entregas
      .where((e) => e.tarefaId == tarefaId && e.alunoId == alunoId)
      .firstOrNull;

  EstadoTarefas copiar({
    List<Tarefa>? tarefas,
    List<EntregaTarefa>? entregas,
    List<(String, String, DateTime)>? acessos,
  }) => EstadoTarefas(
    tarefas: tarefas ?? this.tarefas,
    entregas: entregas ?? this.entregas,
    acessos: acessos ?? this.acessos,
  );
}

class TarefasNotifier extends Notifier<EstadoTarefas> {
  @override
  EstadoTarefas build() {
    final h = ref.read(hojeGestaoProvider);
    return EstadoTarefas(
      tarefas: [
        Tarefa(
          id: 'tf-1',
          titulo: 'Frações no dia a dia',
          autor: 'Prof.ª Juliana Prado',
          escolaId: 'esc-01',
          turmas: {'t-01-5a'},
          prazo: h.add(const Duration(days: 5)),
          criadaEm: h.subtract(const Duration(days: 1)),
          publicada: true,
          publicadaEm: h.subtract(const Duration(days: 1)),
          questoes: const [
            Questao(
              id: 'q1',
              enunciado: 'Uma pizza foi cortada em 8 pedaços e você comeu 3. Que fração da pizza você comeu?',
              tipo: TipoQuestao.alternativas,
              alternativas: ['3/5', '3/8', '5/8', '8/3'],
              correta: 1,
            ),
            Questao(
              id: 'q2',
              enunciado:
                  'Conte uma situação da sua casa em que você usa frações.',
              tipo: TipoQuestao.dissertativa,
            ),
          ],
        ),
      ],
    );
  }

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);
  var _seq = 0;
  String _id(String p) =>
      '$p-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  bool _podeEditar(Tarefa t) =>
      _u.daRede ||
      (_u.escolaId == t.escolaId &&
          (_u.ehProfessor ? t.autor == _u.nome : true));

  /// Cria ou atualiza (1195, 1197, 1198, 1206).
  String? salvar(Tarefa t) {
    if (t.titulo.trim().isEmpty) return 'Informe o título';
    if (t.turmas.isEmpty && t.alunos.isEmpty) {
      return 'Escolha a turma ou os alunos';
    }
    if (t.questoes.isEmpty) return 'Inclua ao menos uma questão';
    for (final q in t.questoes) {
      if (q.enunciado.trim().isEmpty) return 'Questão sem enunciado';
      if (q.tipo == TipoQuestao.alternativas &&
          (q.alternativas.length < 2 || q.correta == null)) {
        return 'Questão de alternativas precisa de 2 opções e da correta';
      }
    }
    final existe = state.tarefa(t.id);
    if (existe != null && !_podeEditar(existe)) {
      return 'Sem permissão para editar';
    }
    if (existe != null && state.entregas.any((e) => e.tarefaId == t.id)) {
      return 'Já há respostas: não dá para alterar as questões';
    }
    final nova = existe == null
        ? Tarefa(
            id: _id('tf'),
            titulo: t.titulo.trim(),
            autor: _u.nome,
            escolaId: t.escolaId,
            prazo: t.prazo,
            criadaEm: DateTime.now(),
            turmas: t.turmas,
            alunos: t.alunos,
            questoes: t.questoes,
            anexos: t.anexos,
            centralizada: t.centralizada,
          )
        : t;
    state = state.copiar(
      tarefas: existe == null
          ? [...state.tarefas, nova]
          : [for (final x in state.tarefas) x.id == t.id ? nova : x],
    );
    return null;
  }

  /// Publicação (1207): só depois de publicada o aluno vê.
  String? publicar(String id) {
    final t = state.tarefa(id);
    if (t == null) return 'Tarefa não encontrada';
    if (!_podeEditar(t)) return 'Sem permissão';
    state = state.copiar(
      tarefas: [
        for (final x in state.tarefas)
          x.id == id
              ? x.copiar(publicada: true, publicadaEm: DateTime.now())
              : x,
      ],
    );
    return null;
  }

  /// Envio centralizado para todas as turmas da série (1205).
  String? centralizar(Tarefa base, String escolaId, String serie) {
    if (!(_u.ehCoordenacao ||
        _u.perfil == PerfilAcesso.secretariaEscolar ||
        _u.daRede)) {
      return 'Só o gestor ou o coordenador envia para a série';
    }
    final turmas = {
      for (final t in ref.read(turmasRedeProvider))
        if (t.escolaId == escolaId && t.nome.startsWith(serie)) t.id,
    };
    if (turmas.isEmpty) return 'Nenhuma turma da série $serie na unidade';
    final r = salvar(
      Tarefa(
        id: 'nova',
        titulo: base.titulo,
        autor: _u.nome,
        escolaId: escolaId,
        prazo: base.prazo,
        criadaEm: DateTime.now(),
        turmas: turmas,
        questoes: base.questoes,
        anexos: base.anexos,
        centralizada: true,
      ),
    );
    if (r != null) return r;
    return publicar(state.tarefas.last.id);
  }

  void acessar(String tarefaId, String alunoId) => state = state.copiar(
    acessos: [...state.acessos, (tarefaId, alunoId, DateTime.now())],
  );

  /// Resposta do aluno até o prazo (1199 a 1201).
  String? responder(
    String tarefaId,
    AlunoEscolar a,
    Map<String, RespostaQuestao> respostas, {
    DateTime? agora,
  }) {
    final t = state.tarefa(tarefaId);
    if (t == null || !t.publicada || !t.paraAluno(a)) {
      return 'Tarefa não disponível';
    }
    if ((agora ?? DateTime.now()).isAfter(t.prazo)) {
      return 'Prazo encerrado em ${t.prazo.day}/${t.prazo.month}';
    }
    if (state.entrega(tarefaId, a.id)?.corrigidaEm != null) {
      return 'Tarefa já corrigida';
    }
    final faltam = [
      for (final q in t.questoes)
        if (!(respostas[q.id]?.texto.trim().isNotEmpty ?? false) &&
            respostas[q.id]?.alternativa == null &&
            respostas[q.id]?.imagem == null)
          q,
    ];
    if (faltam.isNotEmpty) return 'Responda todas as questões';
    state = state.copiar(
      entregas: [
        for (final e in state.entregas)
          if (!(e.tarefaId == tarefaId && e.alunoId == a.id)) e,
        EntregaTarefa(
          tarefaId: tarefaId,
          alunoId: a.id,
          respostas: respostas,
          enviadaEm: agora ?? DateTime.now(),
        ),
      ],
    );
    return null;
  }

  /// Correção por questão com devolutiva (1202); alternativas já vêm
  /// sugeridas pelo gabarito.
  String? corrigir(
    String tarefaId,
    String alunoId,
    Map<String, Correcao> correcoes,
    String devolutiva,
  ) {
    final t = state.tarefa(tarefaId);
    final e = state.entrega(tarefaId, alunoId);
    if (t == null || e == null) return 'Entrega não encontrada';
    if (!_podeEditar(t)) return 'Só o professor da tarefa corrige';
    if (t.questoes.any((q) => !correcoes.containsKey(q.id))) {
      return 'Corrija todas as questões';
    }
    state = state.copiar(
      entregas: [
        for (final x in state.entregas)
          x.tarefaId == tarefaId && x.alunoId == alunoId
              ? EntregaTarefa(
                  tarefaId: x.tarefaId,
                  alunoId: x.alunoId,
                  respostas: x.respostas,
                  enviadaEm: x.enviadaEm,
                  correcoes: correcoes,
                  devolutiva: devolutiva.trim(),
                  corrigidaEm: DateTime.now(),
                )
              : x,
      ],
    );
    return null;
  }
}

/// Correção sugerida pelo gabarito (alternativas).
Correcao? sugestao(Questao q, RespostaQuestao? r) =>
    q.tipo == TipoQuestao.alternativas && r?.alternativa != null
    ? (r!.alternativa == q.correta ? Correcao.correta : Correcao.incorreta)
    : null;

final tarefasProvider = NotifierProvider<TarefasNotifier, EstadoTarefas>(
  TarefasNotifier.new,
);
