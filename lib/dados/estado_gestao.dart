import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../formato.dart';
import 'demo_gestao.dart';
import 'modelos_gestao.dart';
import 'sistema_gestao.dart';
import 'supervisao_gestao.dart';
import 'turmas_gestao.dart';

export 'turmas_gestao.dart' show turmasRedeProvider;

// ── sessão ──────────────────────────────────────────────────────────────

/// Quem está logado (nulo = tela de entrada).
class SessaoNotifier extends Notifier<UsuarioGestao?> {
  @override
  UsuarioGestao? build() => null;

  /// Confere e-mail e senha nas contas de demonstração. Devolve a mensagem
  /// de erro, ou nulo se entrou.
  String? entrar(String email, String senha) {
    final e = email.trim().toLowerCase();
    final UsuarioGestao? u;
    if (e == emailSecretariaDemo) {
      u = usuarioDemoGestao;
    } else if (e == emailSupervisaoDemo) {
      u = usuarioSupervisaoDemo;
    } else if (e.startsWith('sup')) {
      final s = supervisoresDemo
          .where((x) => emailSupervisorDemo(x.id) == e)
          .firstOrNull;
      u = s == null ? null : usuarioSupervisorDemo(s);
    } else if (e.startsWith('prof')) {
      final p = ref
          .read(professoresRedeProvider)
          .where((x) => emailProfessorDemo(x.id) == e)
          .firstOrNull;
      u = p == null
          ? null
          : usuarioProfessorDemo(
              p,
              escola:
                  escolaPorId(
                    ref.read(escolasRedeProvider),
                    p.escolaId,
                  )?.nome ??
                  '',
            );
    } else if (e.startsWith('coord')) {
      final esc = ref
          .read(escolasRedeProvider)
          .where((x) => emailCoordenacaoDemo(x.id) == e)
          .firstOrNull;
      u = esc == null ? null : usuarioCoordenacaoDemo(esc);
    } else {
      final escola = ref
          .read(escolasRedeProvider)
          .where((x) => emailEscolaDemo(x.id) == e)
          .firstOrNull;
      u = escola == null ? null : usuarioEscolaDemo(escola);
    }
    if (u == null || senha != senhaDemo) return 'E-mail ou senha incorretos';
    state = u;
    ref.read(sistemaProvider.notifier).logon(u.email, u.nome, u.perfil.rotulo);
    return null;
  }

  void entrarComo(UsuarioGestao u) => state = u;

  void sair() => state = null;
}

final sessaoProvider = NotifierProvider<SessaoNotifier, UsuarioGestao?>(
  SessaoNotifier.new,
);

final usuarioGestaoProvider = Provider<UsuarioGestao>(
  (ref) => ref.watch(sessaoProvider) ?? usuarioDemoGestao,
);

/// Unidade a que o usuário está restrito (nulo = rede toda).
final escopoEscolaProvider = Provider<String?>(
  (ref) => ref.watch(sessaoProvider)?.escolaId,
);

/// Filtra pela unidade do usuário, se ele for de uma escola.
List<T> _doEscopo<T>(Ref ref, List<T> todos, String? Function(T) escolaDe) {
  final escopo = ref.watch(escopoEscolaProvider);
  return escopo == null
      ? todos
      : [
          for (final x in todos)
            if (escolaDe(x) == escopo) x,
        ];
}

/// Lista que aceita cadastro e edição (substitui pelo id).
abstract class _Cadastro<T> extends Notifier<List<T>> {
  String idDe(T item);

  void salvar(T item) {
    final id = idDe(item);
    state = state.any((x) => idDe(x) == id)
        ? [for (final x in state) idDe(x) == id ? item : x]
        : [...state, item];
  }

  /// Próximo id livre com o [prefixo] (esc-18, al-10…).
  String novoId(String prefixo) {
    var n = state.length + 1;
    while (state.any((x) => idDe(x) == '$prefixo-$n')) {
      n++;
    }
    return '$prefixo-$n';
  }
}

class EscolasNotifier extends _Cadastro<EscolaMunicipal> {
  @override
  List<EscolaMunicipal> build() => escolasDemo;
  @override
  String idDe(EscolaMunicipal e) => e.id;
}

class AlunosNotifier extends _Cadastro<AlunoEscolar> {
  @override
  List<AlunoEscolar> build() => [
    ...alunosDemo,
    ...alunosGeradosDemo,
    ...alunosInfantisDemo,
  ];
  @override
  String idDe(AlunoEscolar a) => a.id;
}

class ProfessoresNotifier extends _Cadastro<Professor> {
  @override
  List<Professor> build() => professoresDemo;
  @override
  String idDe(Professor p) => p.id;
}

// Os providers "Rede" têm tudo e recebem as gravações; os sem sufixo são o
// que o usuário logado pode ver (a secretaria escolar, só a sua unidade).

final escolasRedeProvider =
    NotifierProvider<EscolasNotifier, List<EscolaMunicipal>>(
      EscolasNotifier.new,
    );
final alunosRedeProvider = NotifierProvider<AlunosNotifier, List<AlunoEscolar>>(
  AlunosNotifier.new,
);
final professoresRedeProvider =
    NotifierProvider<ProfessoresNotifier, List<Professor>>(
      ProfessoresNotifier.new,
    );

final escolasProvider = Provider<List<EscolaMunicipal>>(
  (ref) => _doEscopo(ref, ref.watch(escolasRedeProvider), (e) => e.id),
);

/// Alunos com dados sigilosos (item 481 do TR): só a própria escola os vê;
/// a marcação é exclusiva da Secretaria de Educação (administração).
class SigilososNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void marcar(String alunoId, bool sigiloso) => state = sigiloso
      ? {...state, alunoId}
      : {
          for (final x in state)
            if (x != alunoId) x,
        };
}

final sigilososProvider = NotifierProvider<SigilososNotifier, Set<String>>(
  SigilososNotifier.new,
);

final alunosProvider = Provider<List<AlunoEscolar>>((ref) {
  final u = ref.watch(usuarioGestaoProvider);
  final sigilo = ref.watch(sigilososProvider);
  return [
    for (final a in _doEscopo(
      ref,
      ref.watch(alunosRedeProvider),
      (a) => a.escolaId,
    ))
      if (!sigilo.contains(a.id) ||
          u.secretarioEducacao ||
          u.escolaId == a.escolaId)
        a,
  ];
});
final professoresProvider = Provider<List<Professor>>(
  (ref) =>
      _doEscopo(ref, ref.watch(professoresRedeProvider), (p) => p.escolaId),
);
final turmasProvider = Provider<List<TurmaEscolar>>(
  (ref) => _doEscopo(ref, ref.watch(turmasRedeProvider), (t) => t.escolaId),
);

// ── matrículas ──────────────────────────────────────────────────────────

class MatriculasNotifier extends _Cadastro<Matricula> {
  @override
  List<Matricula> build() => matriculasDemo();
  @override
  String idDe(Matricula m) => m.id;

  int get _ano => ref.read(hojeGestaoProvider).year;

  /// Número novo no formato da rede: 2026.0001.
  String novoNumero() {
    var n = 700 + state.length;
    String m() => '$_ano.${n.toString().padLeft(4, '0')}';
    while (state.any((x) => x.numero == m())) {
      n++;
    }
    return m();
  }

  /// Matrícula de um aluno recém-cadastrado.
  Matricula matricular({
    required AlunoEscolar aluno,
    required TipoMatricula tipo,
    Set<DocumentoMatricula> documentos = const {},
    String origem = '',
  }) {
    final m = Matricula(
      id: novoId('mat'),
      numero: aluno.matricula,
      alunoId: aluno.id,
      escolaId: aluno.escolaId,
      turmaId: aluno.turmaId,
      anoLetivo: _ano,
      data: ref.read(hojeGestaoProvider),
      tipo: tipo,
      documentos: documentos,
      origem: origem,
    );
    salvar(m);
    return m;
  }

  /// Troca de turma na mesma unidade.
  void remanejar(String id, String turmaId) {
    final m = state.firstWhere((x) => x.id == id);
    salvar(m.copiar(turmaId: turmaId));
    _moverAluno(m.alunoId, m.escolaId, turmaId);
  }

  /// Encerra a matrícula e, se o destino for da rede, abre outra lá.
  void transferir({
    required String id,
    String? escolaDestinoId,
    String turmaDestinoId = '',
    String destinoExterno = '',
    String motivo = '',
    DateTime? data,
  }) {
    final m = state.firstWhere((x) => x.id == id);
    final escolas = ref.read(escolasRedeProvider);
    final DateTime hoje = data ?? ref.read(hojeGestaoProvider);
    final destino = escolaDestinoId == null
        ? null
        : escolaPorId(escolas, escolaDestinoId);
    salvar(
      m.copiar(
        situacao: SituacaoMatricula.transferida,
        dataSaida: hoje,
        motivoSaida: motivo,
        destino: destino?.nome ?? destinoExterno,
      ),
    );
    if (destino == null) return;
    final nova = Matricula(
      id: novoId('mat'),
      numero: novoNumero(),
      alunoId: m.alunoId,
      escolaId: destino.id,
      turmaId: turmaDestinoId,
      anoLetivo: m.anoLetivo,
      data: hoje,
      tipo: TipoMatricula.transferenciaRede,
      // os documentos já conferidos vão junto com o prontuário
      documentos: {...m.documentos, DocumentoMatricula.historico},
      origem: escolaPorId(escolas, m.escolaId)?.nome ?? '',
    );
    salvar(nova);
    _moverAluno(m.alunoId, destino.id, turmaDestinoId, numero: nova.numero);
  }

  /// Abandono ou cancelamento.
  void encerrar(
    String id,
    SituacaoMatricula situacao,
    String motivo, {
    DateTime? data,
  }) {
    final m = state.firstWhere((x) => x.id == id);
    salvar(
      m.copiar(
        situacao: situacao,
        dataSaida: data ?? ref.read(hojeGestaoProvider),
        motivoSaida: motivo,
      ),
    );
  }

  void conferirDocumentos(String id, Set<DocumentoMatricula> documentos) {
    final m = state.firstWhere((x) => x.id == id);
    salvar(m.copiar(documentos: documentos));
  }

  void _moverAluno(
    String alunoId,
    String escolaId,
    String turmaId, {
    String? numero,
  }) {
    final alunos = ref.read(alunosRedeProvider.notifier);
    final a = alunoPorId(ref.read(alunosRedeProvider), alunoId);
    if (a == null) return;
    alunos.salvar(
      a.enturmar(escolaId: escolaId, turmaId: turmaId, matricula: numero),
    );
  }
}

final matriculasRedeProvider =
    NotifierProvider<MatriculasNotifier, List<Matricula>>(
      MatriculasNotifier.new,
    );
final matriculasProvider = Provider<List<Matricula>>(
  (ref) => _doEscopo(ref, ref.watch(matriculasRedeProvider), (m) => m.escolaId),
);

/// Matrícula ativa do aluno (nula se ele saiu ou ainda não tem).
Matricula? matriculaAtivaDe(List<Matricula> l, String alunoId) =>
    l.where((m) => m.alunoId == alunoId && m.ativa).firstOrNull;

/// Alunos de exemplo por turma: a turma vem do Censo com a ocupação total,
/// e só uma parte dos alunos está cadastrada.
final _demoPorTurma =
    <String, int>{
      for (final a in [
        ...alunosDemo,
        ...alunosGeradosDemo,
        ...alunosInfantisDemo,
      ])
        if (a.turmaId.isNotEmpty) a.turmaId: 0,
    }..updateAll(
      (t, _) => [
        ...alunosDemo,
        ...alunosGeradosDemo,
        ...alunosInfantisDemo,
      ].where((a) => a.turmaId == t).length,
    );

/// Vagas ocupadas na turma: ocupação do Censo mais as matrículas feitas
/// (ou encerradas) no sistema depois disso.
int ocupadasNaTurma(TurmaEscolar t, List<Matricula> matriculas) {
  final ativas = matriculas.where((m) => m.ativa && m.turmaId == t.id).length;
  return t.qtdAlunos + ativas - (_demoPorTurma[t.id] ?? 0);
}

/// Pedidos das escolas à Secretaria. Cada passo fica no histórico, com quem
/// fez e quando.
class SolicitacoesNotifier extends _Cadastro<Solicitacao> {
  @override
  List<Solicitacao> build() => solicitacoesDemo;
  @override
  String idDe(Solicitacao c) => c.id;

  DateTime get _hoje => ref.read(hojeGestaoProvider);

  /// Quem está fazendo: a escola, ou a Secretaria de Educação.
  String get _autor {
    final u = ref.read(usuarioGestaoProvider);
    return u.daRede ? 'Secretaria de Educação' : u.secretaria;
  }

  Solicitacao _de(String id) => state.firstWhere((s) => s.id == id);

  void _passo(
    String id,
    String texto, {
    StatusSolicitacao? status,
    List<Orcamento>? orcamentos,
    int? orcamentoEscolhido,
    double? valorLiberado,
    String? fonte,
    String? contaId,
  }) {
    final s = _de(id);
    salvar(
      s.copiar(
        status: status,
        orcamentos: orcamentos,
        orcamentoEscolhido: orcamentoEscolhido,
        valorLiberado: valorLiberado,
        fonte: fonte,
        contaId: contaId,
        historico: [...s.historico, EventoSolicitacao(_hoje, _autor, texto)],
      ),
    );
  }

  static String _qtd(int n) => switch (n) {
    0 => 'sem orçamento',
    1 => 'com 1 orçamento',
    _ => 'com $n orçamentos',
  };

  /// A escola envia o pedido.
  Solicitacao enviar({
    required String escolaId,
    required CategoriaSolicitacao categoria,
    required String titulo,
    required String descricao,
    required PrioridadeSolicitacao prioridade,
    required double custoEstimado,
    List<Orcamento> orcamentos = const [],
  }) {
    final s = Solicitacao(
      id: novoId('sol'),
      escolaId: escolaId,
      categoria: categoria,
      titulo: titulo,
      descricao: descricao,
      prioridade: prioridade,
      status: StatusSolicitacao.enviada,
      dataAbertura: _hoje,
      custoEstimado: custoEstimado,
      orcamentos: orcamentos,
      historico: [
        EventoSolicitacao(
          _hoje,
          _autor,
          'Solicitação enviada ${_qtd(orcamentos.length)}.',
        ),
      ],
    );
    salvar(s);
    return s;
  }

  void anexarOrcamento(String id, Orcamento o) => _passo(
    id,
    'Orçamento anexado: ${o.fornecedor} (${fmtReais(o.valor, centavos: true)}).',
    orcamentos: [..._de(id).orcamentos, o],
  );

  /// A escola manda de novo depois dos ajustes.
  void reenviar(String id, String observacao) => _passo(
    id,
    observacao.isEmpty ? 'Reenviada com os ajustes.' : 'Reenviada: $observacao',
    status: StatusSolicitacao.enviada,
  );

  void analisar(String id) =>
      _passo(id, 'Em análise.', status: StatusSolicitacao.emAnalise);

  void devolver(String id, String motivo) => _passo(
    id,
    'Devolvida pra ajustes: $motivo',
    status: StatusSolicitacao.ajustes,
  );

  void recusar(String id, String motivo) =>
      _passo(id, 'Recusada: $motivo', status: StatusSolicitacao.recusada);

  /// A Secretaria aprova e libera a verba: vira conta a pagar no financeiro.
  void liberarVerba({
    required String id,
    required double valor,
    required String fonte,
    required DateTime vencimento,
    int? orcamento,
  }) {
    final s = _de(id);
    final o = orcamento == null ? null : s.orcamentos[orcamento];
    final escola = escolaPorId(ref.read(escolasRedeProvider), s.escolaId);
    final contas = ref.read(contasRedeProvider.notifier);
    final conta = ContaFinanceira(
      id: contas.novoId('cp'),
      tipo: TipoConta.pagar,
      descricao: '${s.titulo} — ${escola?.nomeCurto ?? ''}',
      favorecido: o?.fornecedor ?? 'A definir (${escola?.nome ?? ''})',
      categoria: s.categoria == CategoriaSolicitacao.compra
          ? 'Material pedagógico'
          : 'Manutenção das unidades',
      fonte: fonte,
      valor: valor,
      vencimento: vencimento,
      documento: 'Solicitação ${s.id}',
      escolaId: s.escolaId,
    );
    contas.salvar(conta);
    _passo(
      id,
      'Verba liberada: ${fmtReais(valor, centavos: true)} ($fonte)'
      '${o == null ? '' : ' para ${o.fornecedor}'}.',
      status: StatusSolicitacao.aprovada,
      orcamentoEscolhido: orcamento,
      valorLiberado: valor,
      fonte: fonte,
      contaId: conta.id,
    );
  }

  void iniciar(String id) =>
      _passo(id, 'Serviço iniciado.', status: StatusSolicitacao.emExecucao);

  void concluir(String id, String observacao) => _passo(
    id,
    observacao.isEmpty ? 'Serviço concluído.' : 'Concluído: $observacao',
    status: StatusSolicitacao.concluida,
  );
}

final solicitacoesRedeProvider =
    NotifierProvider<SolicitacoesNotifier, List<Solicitacao>>(
      SolicitacoesNotifier.new,
    );
final solicitacoesProvider = Provider<List<Solicitacao>>(
  (ref) =>
      _doEscopo(ref, ref.watch(solicitacoesRedeProvider), (c) => c.escolaId),
);

/// "Hoje" da gestão (trocável nos testes).
final hojeGestaoProvider = Provider<DateTime>((ref) => DateTime.now());

class ContasNotifier extends _Cadastro<ContaFinanceira> {
  @override
  List<ContaFinanceira> build() => contasDemo(ref.watch(hojeGestaoProvider));
  @override
  String idDe(ContaFinanceira c) => c.id;

  void quitar(String id) => state = [
    for (final c in state)
      c.id == id ? c.quitar(ref.read(hojeGestaoProvider)) : c,
  ];
}

final contasRedeProvider =
    NotifierProvider<ContasNotifier, List<ContaFinanceira>>(ContasNotifier.new);

/// Contas a pagar e a receber: só a Secretaria de Educação vê.
final contasProvider = Provider<List<ContaFinanceira>>(
  (ref) => ref.watch(escopoEscolaProvider) == null
      ? ref.watch(contasRedeProvider)
      : const [],
);
final itensCensoProvider = Provider<List<ItemCensoEscolar>>(
  (ref) => _doEscopo(ref, itensCensoDemo, (i) => i.escolaId),
);

/// Orçamento da rede: a escola não vê.
final despesasProvider = Provider<List<DespesaEscolar>>(
  (ref) => ref.watch(escopoEscolaProvider) == null ? despesasDemo : const [],
);
final prazosProvider = Provider<List<PrazoOficial>>((ref) => prazosDemo);

class NotificacoesGestaoNotifier extends Notifier<List<NotificacaoGestao>> {
  @override
  List<NotificacaoGestao> build() => notificacoesDemo;

  void marcarComoLida(String id) => state = [
    for (final n in state)
      if (n.id == id) n.copyWith(lida: true) else n,
  ];

  void marcarTodasComoLidas() =>
      state = [for (final n in state) n.copyWith(lida: true)];
}

final notificacoesGestaoProvider =
    NotifierProvider<NotificacoesGestaoNotifier, List<NotificacaoGestao>>(
      NotificacoesGestaoNotifier.new,
    );

final contagemNotificacoesNaoLidasProvider = Provider<int>(
  (ref) => ref.watch(notificacoesGestaoProvider).where((n) => !n.lida).length,
);

EscolaMunicipal? escolaPorId(List<EscolaMunicipal> l, String id) =>
    l.where((e) => e.id == id).firstOrNull;

AlunoEscolar? alunoPorId(List<AlunoEscolar> l, String id) =>
    l.where((a) => a.id == id).firstOrNull;

TurmaEscolar? turmaPorId(List<TurmaEscolar> l, String id) =>
    l.where((t) => t.id == id).firstOrNull;

/// Números da rede inteira (média ponderada pelas matrículas).
class MetricasRede {
  MetricasRede(this.escolas, List<Solicitacao> chamados) {
    // unidade recém-cadastrada ainda não tem indicadores: fica fora das médias
    final comDados = escolas.where((e) => !e.indicadoresPendentes).toList();
    matriculas = escolas.fold(0, (s, e) => s + e.qtdAlunos);
    capacidade = escolas.fold(0, (s, e) => s + e.capacidade);
    turmas = escolas.fold(0, (s, e) => s + e.qtdTurmas);
    professores = escolas.fold(0, (s, e) => s + e.professores);
    professoresNecessarios = escolas.fold(
      0,
      (s, e) => s + e.professoresNecessarios,
    );
    aee = escolas.fold(0, (s, e) => s + e.alunosAee);
    bolsaFamilia = escolas.fold(0, (s, e) => s + e.alunosBolsaFamilia);
    refeicoesDia = escolas.fold(0, (s, e) => s + e.refeicoesDia);
    transportados = escolas.fold(0, (s, e) => s + e.alunosTransportados);
    solicitacoesAbertas = chamados.where((c) => c.status.emAberto).length;
    frequenciaMensal = [
      if (comDados.isNotEmpty)
        for (var m = 0; m < comDados.first.frequenciaMensal.length; m++)
          _ponderada(comDados, (e) => e.frequenciaMensal[m]),
    ];
    final fund = comDados.where((e) => e.aprovacao != null).toList();
    aprovacao = _ponderada(fund, (e) => e.aprovacao!);
    reprovacao = _ponderada(fund, (e) => e.reprovacao!);
    abandono = _ponderada(fund, (e) => e.abandono!);
    distorcao = _ponderada(fund, (e) => e.distorcaoIdadeSerie!);
    final comIdeb = escolas.where((e) => e.idebAnosIniciais != null);
    idebAnosIniciais = comIdeb.isEmpty
        ? 0
        : comIdeb.fold(0.0, (s, e) => s + e.idebAnosIniciais!) / comIdeb.length;
    censoConferido = _ponderada(comDados, (e) => e.censoConferido);
    presencaInformada = _ponderada(comDados, (e) => e.presencaInformada);
    for (final e in escolas) {
      for (final MapEntry(:key, :value) in e.matriculasPorEtapa.entries) {
        porEtapa[key] = (porEtapa[key] ?? 0) + value;
      }
    }
  }

  final List<EscolaMunicipal> escolas;
  late final int matriculas;
  late final int capacidade;
  late final int turmas;
  late final int professores;
  late final int professoresNecessarios;
  late final int aee;
  late final int bolsaFamilia;
  late final int refeicoesDia;
  late final int transportados;
  late final int solicitacoesAbertas;
  late final List<double> frequenciaMensal;
  late final double aprovacao;
  late final double reprovacao;
  late final double abandono;
  late final double distorcao;
  late final double idebAnosIniciais;
  late final double censoConferido;
  late final double presencaInformada;
  final porEtapa = <Etapa, int>{};

  double get frequencia => frequenciaMensal.isEmpty ? 0 : frequenciaMensal.last;

  int get creches => escolas.where((e) => e.tipo == TipoUnidade.creche).length;

  static double _ponderada(
    List<EscolaMunicipal> l,
    double Function(EscolaMunicipal) f,
  ) {
    final peso = l.fold(0, (s, e) => s + e.qtdAlunos);
    if (peso == 0) return 0;
    return l.fold(0.0, (s, e) => s + f(e) * e.qtdAlunos) / peso;
  }
}

/// Números da rede inteira (a escola também vê, pra se comparar).
final metricasRedeProvider = Provider<MetricasRede>(
  (ref) => MetricasRede(
    ref.watch(escolasRedeProvider),
    ref.watch(solicitacoesRedeProvider),
  ),
);

/// Números do que o usuário vê: a rede, ou só a unidade dele.
final metricasEscopoProvider = Provider<MetricasRede>(
  (ref) =>
      MetricasRede(ref.watch(escolasProvider), ref.watch(solicitacoesProvider)),
);

/// Pontos de atenção de uma escola (aparecem nos cartões e no painel).
List<String> alertasDaEscola(EscolaMunicipal e) => e.indicadoresPendentes
    ? const []
    : [
        if (e.frequenciaMedia < 85)
          'Frequência ${e.frequenciaMedia.toStringAsFixed(1).replaceAll('.', ',')}%',
        if ((e.distorcaoIdadeSerie ?? 0) > 10)
          'Distorção idade-série '
              '${e.distorcaoIdadeSerie!.toStringAsFixed(1).replaceAll('.', ',')}%',
        if (e.professoresNecessarios > e.professores)
          'Faltam ${e.professoresNecessarios - e.professores} professor'
              '${e.professoresNecessarios - e.professores > 1 ? 'es' : ''}',
        if (e.censoConferido < 80)
          'Censo ${e.censoConferido.round()}% conferido',
        if (e.presencaInformada < 85)
          'Sistema Presença ${e.presencaInformada.round()}%',
      ];
