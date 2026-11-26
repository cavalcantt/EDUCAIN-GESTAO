import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'demo_gestao.dart';
import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Turmas (TR do PE 056/2026, itens 454 a 513): coleta por sala e horário,
// autorização, lista provisória/definitiva com número de chamada,
// remanejamento, baixa e matrícula coletiva. Mais o cadastro de bairros e
// logradouros (itens 901 a 904).

/// Sala ou outro espaço habilitado pra aula (itens 455 e 496).
class Dependencia {
  const Dependencia({
    required this.id,
    required this.escolaId,
    required this.nome,
    required this.capacidade,
    this.habilitadaAula = true,
    this.areaM2,
  });
  final String id;
  final String escolaId;
  final String nome;
  final int capacidade;
  final bool habilitadaAula;

  /// Metragem da sala. Sem medição, estima pela capacidade a 1,5 m² por
  /// aluno (referência municipal comum; não há norma federal única).
  final double? areaM2;
  double get area => areaM2 ?? capacidade * 1.5;
}

/// Horário de atendimento por turno. O ensino fundamental tem jornada de
/// pelo menos 4 horas de trabalho efetivo (LDB, art. 34): 4h20 com o
/// intervalo.
(String, String) horarioDoTurno(String turno) => switch (turno) {
  'Manhã' => ('07:00', '11:20'),
  'Tarde' => ('13:00', '17:20'),
  'Integral' => ('07:30', '16:30'),
  'Noite' => ('19:00', '22:30'),
  _ => ('07:00', '11:20'),
};

const turnos = ['Manhã', 'Tarde', 'Integral', 'Noite'];

/// Séries por etapa (a troca de turma só vale dentro da mesma série/nível).
const seriesPorEtapa = {
  Etapa.creche: ['Berçário', 'Maternal I', 'Maternal II'],
  Etapa.preEscola: ['Pré I', 'Pré II'],
  Etapa.anosIniciais: ['1º ano', '2º ano', '3º ano', '4º ano', '5º ano'],
  Etapa.anosFinais: ['6º ano', '7º ano', '8º ano', '9º ano'],
  Etapa.eja: ['EJA — anos iniciais', 'EJA — anos finais'],
};

/// Dá sala e horário às turmas de exemplo: manhã e tarde dividem as salas
/// (Sala 1 da manhã = Sala 1 da tarde), como nas escolas de dois turnos.
({List<TurmaEscolar> turmas, List<Dependencia> salas}) _montarDemo() {
  final salas = <Dependencia>[];
  final turmas = <TurmaEscolar>[];
  final porEscolaTurno = <String, int>{};
  for (final t in turmasDemo) {
    final k = '${t.escolaId}|${t.turno}';
    final n = (porEscolaTurno[k] ?? 0) + 1;
    porEscolaTurno[k] = n;
    final salaId = 'dep-${t.escolaId}-$n';
    if (!salas.any((s) => s.id == salaId)) {
      salas.add(
        Dependencia(
          id: salaId,
          escolaId: t.escolaId,
          nome: 'Sala $n',
          capacidade: t.capacidade < 30 ? 30 : t.capacidade,
        ),
      );
    }
    final (e, s) = horarioDoTurno(t.turno);
    turmas.add(
      t.copiar(
        dependenciaId: salaId,
        horaEntrada: e,
        horaSaida: s,
        inicio: DateTime(2026, 2, 2),
        fim: DateTime(2026, 12, 18),
        codigoCadastro: '${280000 + turmas.length * 37}',
      ),
    );
  }
  // uma sala a mais, livre, e a coleta de 2027 em formação na esc-01
  salas.add(
    const Dependencia(
      id: 'dep-esc-01-lab',
      escolaId: 'esc-01',
      nome: 'Sala de leitura',
      capacidade: 20,
      habilitadaAula: false,
    ),
  );
  turmas.add(
    const TurmaEscolar(
      id: 't-01-2a-27',
      escolaId: 'esc-01',
      nome: '2º ano A',
      etapa: Etapa.anosIniciais,
      turno: 'Manhã',
      professorRegente: '',
      qtdAlunos: 0,
      capacidade: 25,
      frequenciaMedia: 0,
      anoLetivo: 2027,
      dependenciaId: 'dep-esc-01-1',
      horaEntrada: '07:00',
      horaSaida: '11:20',
      definitiva: false,
      autorizada: false,
    ),
  );
  // creches com vagas (pra central de vagas e o mapa da lista de espera)
  for (final (id, escola, nome, etapa, cap, qtd) in const [
    ('t-07-mI', 'esc-07', 'Maternal I A', Etapa.creche, 18, 15),
    ('t-10-mII', 'esc-10', 'Maternal II A', Etapa.creche, 20, 17),
    ('t-11-bI', 'esc-11', 'Berçário I A', Etapa.creche, 12, 10),
  ]) {
    final salaId = 'dep-$escola-1';
    if (!salas.any((x) => x.id == salaId)) {
      salas.add(
        Dependencia(
          id: salaId,
          escolaId: escola,
          nome: 'Sala 1',
          capacidade: cap,
        ),
      );
    }
    turmas.add(
      TurmaEscolar(
        id: id,
        escolaId: escola,
        nome: nome,
        etapa: etapa,
        turno: 'Integral',
        professorRegente: '',
        qtdAlunos: qtd,
        capacidade: cap,
        frequenciaMedia: 90,
        dependenciaId: salaId,
        horaEntrada: '07:30',
        horaSaida: '16:30',
        inicio: DateTime(2026, 2, 2),
        fim: DateTime(2026, 12, 18),
      ),
    );
  }
  // 6º ano de 2027 na EMEB Adelmo Almeida, pra receber os indicados
  turmas.add(
    const TurmaEscolar(
      id: 't-03-6a-27',
      escolaId: 'esc-03',
      nome: '6º ano A',
      etapa: Etapa.anosFinais,
      turno: 'Manhã',
      professorRegente: '',
      qtdAlunos: 0,
      capacidade: 35,
      frequenciaMedia: 0,
      anoLetivo: 2027,
      dependenciaId: 'dep-esc-03-1',
      horaEntrada: '07:00',
      horaSaida: '11:20',
      definitiva: false,
    ),
  );
  return (turmas: turmas, salas: salas);
}

final _demo = _montarDemo();

class DependenciasNotifier extends Notifier<List<Dependencia>> {
  @override
  List<Dependencia> build() => _demo.salas;

  void salvar(Dependencia d) => state = state.any((x) => x.id == d.id)
      ? [for (final x in state) x.id == d.id ? d : x]
      : [...state, d];
}

final dependenciasProvider =
    NotifierProvider<DependenciasNotifier, List<Dependencia>>(
      DependenciasNotifier.new,
    );

/// Por que a turma não pode ser coletada nessa sala/horário (nulo = pode).
/// Duas turmas não dividem a mesma sala no mesmo turno, salvo multisseriada
/// (item 499).
String? conflitoDeColeta(List<TurmaEscolar> turmas, TurmaEscolar nova) {
  if (nova.dependenciaId.isEmpty) return 'Escolha a sala';
  for (final t in turmas) {
    if (t.id == nova.id ||
        t.escolaId != nova.escolaId ||
        t.anoLetivo != nova.anoLetivo ||
        t.dependenciaId != nova.dependenciaId ||
        t.turno != nova.turno) {
      continue;
    }
    if (!(t.multisseriada && nova.multisseriada)) {
      return 'A sala já tem a turma ${t.nome} no turno da ${t.turno.toLowerCase()}';
    }
  }
  return null;
}

class TurmasNotifier extends Notifier<List<TurmaEscolar>> {
  @override
  List<TurmaEscolar> build() => _demo.turmas;

  /// Coleta (cria ou edita). Devolve o erro, ou nulo se salvou.
  String? coletar(TurmaEscolar t) {
    final erro = conflitoDeColeta(state, t);
    if (erro != null) return erro;
    state = state.any((x) => x.id == t.id)
        ? [for (final x in state) x.id == t.id ? t : x]
        : [...state, t];
    return null;
  }

  String novoId(String escolaId) {
    var n = state.length + 1;
    while (state.any((t) => t.id == 't-$escolaId-$n')) {
      n++;
    }
    return 't-$escolaId-$n';
  }

  /// Só exclui turma vazia e sem professor (item 501).
  String? excluir(String id) {
    final t = state.firstWhere((x) => x.id == id);
    final alunos = ref
        .read(matriculasRedeProvider)
        .where((m) => m.turmaId == id && m.ativa)
        .length;
    if (alunos > 0) return 'A turma tem $alunos aluno(s) matriculado(s)';
    if (t.professorRegente.isNotEmpty) {
      return 'A turma tem professor lotado (${t.professorRegente})';
    }
    state = [
      for (final x in state)
        if (x.id != id) x,
    ];
    return null;
  }

  void autorizar(String id, bool autorizada) => state = [
    for (final x in state) x.id == id ? x.copiar(autorizada: autorizada) : x,
  ];

  /// Lotação docente gerada pela atribuição (item 679).
  void definirRegente(String id, String professor) => state = [
    for (final x in state)
      x.id == id ? x.copiar(professorRegente: professor) : x,
  ];

  /// Fecha a lista: de provisória (em formação) pra definitiva (ativa).
  void tornarDefinitiva(String id) => state = [
    for (final x in state) x.id == id ? x.copiar(definitiva: true) : x,
  ];

  /// Matrícula coletiva para o ano seguinte (item 479): uma rematrícula por
  /// aluno escolhido, na turma de destino. Pula quem já tem matrícula
  /// ativa naquele ano (item 477). Devolve quantas fez.
  int matriculaColetiva({
    required List<String> alunos,
    required String turmaDestinoId,
  }) {
    final n = ref.read(matriculasRedeProvider.notifier);
    final turma = state.firstWhere((t) => t.id == turmaDestinoId);
    if (!turma.autorizada) return 0;
    final ja = {
      for (final m in ref.read(matriculasRedeProvider))
        if (m.anoLetivo == turma.anoLetivo && m.ativa) m.alunoId,
    };
    var feitas = 0;
    for (final id in alunos) {
      if (ja.contains(id)) continue;
      final seq = ref.read(matriculasRedeProvider).length + 1;
      n.salvar(
        Matricula(
          id: n.novoId('mat'),
          numero: '${turma.anoLetivo}.${seq.toString().padLeft(4, '0')}',
          alunoId: id,
          escolaId: turma.escolaId,
          turmaId: turma.id,
          anoLetivo: turma.anoLetivo,
          data: ref.read(hojeGestaoProvider),
          tipo: TipoMatricula.rematricula,
        ),
      );
      feitas++;
    }
    return feitas;
  }
}

final turmasRedeProvider = NotifierProvider<TurmasNotifier, List<TurmaEscolar>>(
  TurmasNotifier.new,
);

// ── lista da turma ───────────────────────────────────────────────────────

/// Ordem de chamada por turma (turma → alunos na ordem). Sem ordem
/// salva, vale a alfabética. O número é a posição: nunca repete (item 462).
class OrdemChamadaNotifier extends Notifier<Map<String, List<String>>> {
  @override
  Map<String, List<String>> build() => const {};

  void definir(String turmaId, List<String> alunos) =>
      state = {...state, turmaId: alunos};
}

final ordemChamadaProvider =
    NotifierProvider<OrdemChamadaNotifier, Map<String, List<String>>>(
      OrdemChamadaNotifier.new,
    );

/// Alunos ativos da turma na ordem de chamada (os novos entram no fim).
final listaDaTurmaProvider = Provider.family<List<AlunoEscolar>, String>((
  ref,
  turmaId,
) {
  final ativos = {
    for (final m in ref.watch(matriculasRedeProvider))
      if (m.turmaId == turmaId && m.ativa) m.alunoId,
  };
  final alunos = [
    for (final a in ref.watch(alunosProvider))
      if (a.turmaId == turmaId && ativos.contains(a.id)) a,
  ]..sort((x, y) => x.nome.compareTo(y.nome));
  final ordem = ref.watch(ordemChamadaProvider)[turmaId];
  if (ordem == null) return alunos;
  final porId = {for (final a in alunos) a.id: a};
  return [for (final id in ordem) ?porId.remove(id), ...porId.values];
});

/// Troca de turma registrada (remanejamento, item 463).
class Remanejamento {
  const Remanejamento({
    required this.alunoId,
    required this.deTurma,
    required this.paraTurma,
    required this.saida,
    required this.entrada,
    required this.usuario,
  });
  final String alunoId;
  final String deTurma;
  final String paraTurma;
  final DateTime saida;
  final DateTime entrada;
  final String usuario;
}

class RemanejamentosNotifier extends Notifier<List<Remanejamento>> {
  @override
  List<Remanejamento> build() => const [];

  /// Só entre turmas da mesma série (itens 463 e 464). Devolve o erro.
  String? remanejar({
    required String alunoId,
    required String paraTurmaId,
    required DateTime saida,
    required DateTime entrada,
  }) {
    final turmas = ref.read(turmasRedeProvider);
    final a = alunoPorId(ref.read(alunosRedeProvider), alunoId);
    final de = turmaPorId(turmas, a?.turmaId ?? '');
    final para = turmaPorId(turmas, paraTurmaId);
    if (a == null || de == null || para == null) return 'Turma não encontrada';
    if (para.serie != de.serie && !para.seriesMulti.contains(de.serie)) {
      return 'Só dá pra remanejar para outra turma de ${de.serie}';
    }
    if (!para.autorizada) return 'A turma ${para.nome} não está autorizada';
    if (entrada.isBefore(saida)) {
      return 'A entrada na nova turma não pode ser antes da saída';
    }
    final mats = ref.read(matriculasRedeProvider.notifier);
    final m = ref
        .read(matriculasRedeProvider)
        .where((x) => x.alunoId == alunoId && x.ativa)
        .firstOrNull;
    if (m == null) return 'O aluno não tem matrícula ativa';
    mats.remanejar(m.id, paraTurmaId);
    state = [
      ...state,
      Remanejamento(
        alunoId: alunoId,
        deTurma: de.id,
        paraTurma: para.id,
        saida: saida,
        entrada: entrada,
        usuario: ref.read(usuarioGestaoProvider).nome,
      ),
    ];
    return null;
  }
}

final remanejamentosProvider =
    NotifierProvider<RemanejamentosNotifier, List<Remanejamento>>(
      RemanejamentosNotifier.new,
    );

// ── bairros e logradouros (itens 901 a 904) ──────────────────────────────

class Logradouro {
  const Logradouro({
    required this.cep,
    required this.nome,
    required this.bairro,
  });
  final String cep;
  final String nome;
  final String bairro;
}

class EnderecosNotifier
    extends Notifier<({Set<String> bairros, List<Logradouro> ruas})> {
  @override
  ({Set<String> bairros, List<Logradouro> ruas}) build() {
    // ponto de partida: bairros e logradouros reais (ViaCEP), mais os
    // bairros já usados nos cadastros da rede
    final ruas = [
      for (final (cep, nome, bairro) in enderecosReaisGuararapes)
        Logradouro(cep: cep, nome: nome, bairro: bairro),
    ];
    return (
      bairros: {
        for (final r in ruas) r.bairro,
        for (final e in escolasDemo)
          if (e.bairro.isNotEmpty) e.bairro,
      },
      ruas: ruas,
    );
  }

  bool novoBairro(String nome) {
    final n = nome.trim();
    if (n.isEmpty ||
        state.bairros.any((b) => b.toLowerCase() == n.toLowerCase())) {
      return false;
    }
    state = (bairros: {...state.bairros, n}, ruas: state.ruas);
    return true;
  }

  bool novaRua(Logradouro r) {
    if (r.nome.trim().isEmpty ||
        state.ruas.any((x) => x.cep == r.cep && x.nome == r.nome)) {
      return false;
    }
    state = (
      bairros: {...state.bairros, if (r.bairro.isNotEmpty) r.bairro},
      ruas: [...state.ruas, r],
    );
    return true;
  }
}

final enderecosProvider =
    NotifierProvider<
      EnderecosNotifier,
      ({Set<String> bairros, List<Logradouro> ruas})
    >(EnderecosNotifier.new);
