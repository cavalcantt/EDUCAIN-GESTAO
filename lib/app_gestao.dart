import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'cores_gestao.dart';
import 'dados/estado_gestao.dart';
import 'dados/supervisao_gestao.dart' show acessoSupervisaoProfessorProvider;
import 'dados/modelos_gestao.dart';
import 'tema_gestao.dart';
import 'dados/pei_gestao.dart';
import 'dados/processos_gestao.dart' show rotasBloqueadasProvider;
import 'telas/almoxarifado_screen.dart';
import 'telas/atribuicao_screen.dart';
import 'telas/espacos_publico_screen.dart';
import 'telas/espacos_screen.dart';
import 'telas/eventos_screen.dart';
import 'telas/frequencia_screen.dart';
import 'telas/htpc_screen.dart';
import 'telas/quadro_screen.dart';
import 'telas/pedagogico_screen.dart';
import 'telas/pei_screen.dart';
import 'telas/portal_familia_screen.dart';
import 'telas/portfolio_screen.dart';
import 'telas/qualidade_screen.dart';
import 'telas/sed_screen.dart';
import 'telas/servicos_screen.dart';
import 'telas/selecao_screen.dart';
import 'telas/sistema_screen.dart';
import 'telas/supervisao_screen.dart';
import 'telas/suporte_screen.dart';
import 'telas/tarefas_screen.dart';
import 'telas/vaar_screen.dart';
import 'telas/diario_screen.dart';
import 'telas/central_vagas_screen.dart';
import 'telas/mapa_espera_screen.dart';
import 'telas/portal_vagas_screen.dart';
import 'telas/indicacoes_screen.dart';
import 'telas/turmas_screen.dart';
import 'telas/consistencia_screen.dart';
import 'telas/prontuario_screen.dart';
import 'telas/calendarios_screen.dart';
import 'telas/aluno_detalhe_screen.dart';
import 'telas/alunos_screen.dart';
import 'telas/busca_global.dart';
import 'telas/cadastros_gestao.dart';
import 'telas/censo_screen.dart';
import 'telas/dashboard_gestao.dart';
import 'telas/documentos_screen.dart';
import 'telas/escola_detalhe_screen.dart';
import 'dados/relatorios_gestao.dart';
import 'navegacao.dart';
import 'telas/escolas_screen.dart';
import 'telas/financeiro_gestao_screen.dart';
import 'telas/ia_gestao_screen.dart';
import 'telas/login_screen.dart';
import 'telas/lotacao_screen.dart';
import 'telas/matriculas_screen.dart';
import 'telas/notificacoes_screen.dart';
import 'telas/perfil_hub_screen.dart';
import 'telas/professor_detalhe_screen.dart';
import 'telas/professores_screen.dart';
import 'telas/relatorio_screen.dart';
import 'telas/relatorios_gerais_screen.dart';
import 'telas/relatorios_screen.dart';
import 'telas/alimentacao_screen.dart';
import 'telas/biblioteca_screen.dart';
import 'telas/noticias_screen.dart';
import 'telas/processos_screen.dart';
import 'telas/remocao_screen.dart';
import 'telas/rendimento_screen.dart';
import 'telas/solicitacoes_screen.dart';
import 'telas/transporte_screen.dart';
import 'telas/unidade_screen.dart';
import 'menu_gestao.dart';
import 'widgets_gestao.dart';

class _Secao {
  const _Secao(this.rota, this.rotulo, this.icone, this.iconeAtivo);
  final String rota;
  final String rotulo;
  final IconData icone;
  final IconData iconeAtivo;
}

const _principais = <_Secao>[
  _Secao(
    '/inicio',
    'Painel da rede',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
  ),
  _Secao(
    '/escolas',
    'Escolas',
    Icons.apartment_outlined,
    Icons.apartment_rounded,
  ),
  _Secao(
    '/alunos',
    'Alunos',
    Icons.people_outline_rounded,
    Icons.people_rounded,
  ),
  _Secao(
    '/relatorios',
    'Relatórios',
    Icons.assessment_outlined,
    Icons.assessment_rounded,
  ),
  _Secao(
    '/ia',
    'Copiloto IA',
    Icons.auto_awesome_outlined,
    Icons.auto_awesome_rounded,
  ),
];

/// Todos os módulos dos grupos, na ordem do menu.
final _modulos = <_Secao>[
  for (final g in gruposMenu)
    for (final i in g.itens) _Secao(i.rota, i.rotulo, i.icone, i.iconeAtivo),
];

/// Submenu de Alunos: tudo que é da vida escolar do aluno. Os documentos
/// abrem a tela do relatório, que tem o filtro pra escolher o aluno.
const _subAlunos = <(String rota, String rotulo, IconData icone)>[
  ('/alunos', 'Visão geral', Icons.dashboard_outlined),
  ('/matriculas', 'Matrículas', Icons.assignment_ind_outlined),
  ('/alunos/consistencia', 'Consistência de dados', Icons.rule_rounded),
  ('/indicacoes', 'Indicação e matrícula antecipada', Icons.outbox_rounded),
  ('/relatorios/declaracao', 'Declarações', Icons.description_outlined),
  ('/relatorios/historico', 'Histórico escolar', Icons.history_edu_outlined),
  ('/relatorios/certificado', 'Certificados', Icons.workspace_premium_outlined),
  ('/relatorios/transferencia', 'Transferência', Icons.swap_horiz_rounded),
  ('/relatorios/boletim_aluno', 'Boletim', Icons.grading_outlined),
  ('/relatorios/busca_ativa', 'Busca ativa', Icons.person_search_outlined),
];

/// A [caminho] é do grupo Alunos? (a ficha /alunos/:id conta como visão
/// geral)
bool _noGrupoAlunos(String caminho) =>
    caminho.startsWith('/alunos') || _subAlunos.any((s) => s.$1 == caminho);

/// Item do submenu que está aberto.
bool _subAtivo(String rota, String caminho) =>
    rota == '/alunos' ? caminho.startsWith('/alunos') : caminho == rota;

/// Menu da secretaria escolar: a própria unidade no lugar do painel da rede
/// e da lista de escolas; sem o financeiro da rede.
List<_Secao> _principaisDe(UsuarioGestao u) => u.ehProfessor
    // o professor trabalha pelos grupos (Sala de aula abre com o diário)
    ? const []
    : u.daRede
    ? _principais
    : [
        _Secao(
          _inicioDe(u),
          'Minha escola',
          Icons.apartment_outlined,
          Icons.apartment_rounded,
        ),
        for (final s in _principais)
          if (s.rota != '/inicio' && s.rota != '/escolas') s,
      ];

String _inicioDe(UsuarioGestao u) => u.ehProfessor
    ? '/diario'
    : u.daRede
    ? '/inicio'
    : '/escolas/${u.escolaId}';

/// Quem não entrou vai pro login; a secretaria escolar só circula pela
/// própria unidade.
String? _redirecionar(UsuarioGestao? u, Uri uri) {
  final p = uri.path;
  if (p == '/inscricao-vagas' ||
      p == '/espacos-publico' ||
      p == '/portfolio-familia' ||
      p == '/eventos-publico' ||
      p == '/portal' ||
      p == '/eventos-presenca' ||
      p == '/validar-documento' ||
      p == '/familia' ||
      p == '/selecao-publico') {
    return null;
  }
  if (u == null) {
    if (p == '/entrar') return null;
    return p == '/' || p == '/inicio'
        ? '/entrar'
        : '/entrar?de=${Uri.encodeComponent(uri.toString())}';
  }
  final inicio = _inicioDe(u);
  if (p == '/entrar' || p == '/') return uri.queryParameters['de'] ?? inicio;
  // Infraestrutura virou Solicitações
  if (p.startsWith('/manutencao')) {
    return p == '/manutencao/novo' ? '/solicitacoes/nova' : '/solicitacoes';
  }
  // professor: só o diário, o calendário e o prontuário dos alunos
  if (u.ehProfessor) {
    final pode =
        p.startsWith('/diario') ||
        p.startsWith('/pei') ||
        p.startsWith('/portfolio') ||
        p.startsWith('/supervisao') ||
        p.startsWith('/atribuicao') ||
        p.startsWith('/tarefas') ||
        p.startsWith('/rendimento') ||
        p.startsWith('/htpc') ||
        p.startsWith('/remocao') ||
        p.startsWith('/formacao') ||
        p.startsWith('/curriculo-adaptado') ||
        p.startsWith('/suporte-pedagogico') ||
        p.startsWith('/calendarios') ||
        RegExp(r'^/alunos/[^/]+(/prontuario)?$').hasMatch(p);
    return pode ? null : inicio;
  }
  if (u.daRede) {
    return !u.secretarioEducacao && p.startsWith('/financeiro') ? inicio : null;
  }
  if (p == '/inicio' ||
      p == '/escolas' ||
      p.startsWith('/financeiro') ||
      p == '/integracao-sed' ||
      p == '/sistema') {
    return inicio;
  }
  if (p.startsWith('/escolas/') && p != inicio && !p.startsWith('$inicio/')) {
    return inicio;
  }
  final relatorio = p.startsWith('/relatorios/') ? p.substring(12) : null;
  if (relatoriosSoDaRede.contains(relatorio)) return '/relatorios';
  return null;
}

/// Troca de tela com "fade through" (Material motion).
Page<void> _pagina(GoRouterState s, Widget tela) => CustomTransitionPage<void>(
  key: s.pageKey,
  child: tela,
  transitionDuration: const Duration(milliseconds: 320),
  transitionsBuilder: (context, a, b, child) => FadeThroughTransition(
    animation: a,
    secondaryAnimation: b,
    fillColor: CorGestao.background,
    child: child,
  ),
);

GoRoute _rota(
  String caminho,
  Widget Function(GoRouterState) tela, {
  List<RouteBase> filhas = const [],
}) => GoRoute(
  path: caminho,
  pageBuilder: (_, s) => _pagina(s, tela(s)),
  routes: filhas,
);

final roteadorGestaoProvider = Provider<GoRouter>((ref) {
  // entrar e sair refazem o redirecionamento sem recriar o roteador
  final sessao = ValueNotifier(ref.read(sessaoProvider));
  ref.listen(sessaoProvider, (_, u) => sessao.value = u);
  ref.onDispose(sessao.dispose);
  final roteador = GoRouter(
    initialLocation: '/inicio',
    refreshListenable: sessao,
    redirect: (_, s) => _redirecionar(sessao.value, s.uri),
    routes: [
      GoRoute(
        path: '/entrar',
        pageBuilder: (_, s) => _pagina(s, const LoginScreen()),
      ),
      // candidatos dos processos seletivos (sem login)
      GoRoute(
        path: '/selecao-publico',
        pageBuilder: (_, s) => _pagina(s, const SelecaoPublicoScreen()),
      ),
      // portal da família e do aluno (sem login da gestão)
      GoRoute(
        path: '/familia',
        pageBuilder: (_, s) => _pagina(s, const PortalFamiliaScreen()),
      ),
      // validação pública de documentos pelo QR Code
      GoRoute(
        path: '/validar-documento',
        pageBuilder: (_, s) => _pagina(
          s,
          ValidarDocumentoScreen(codigo: s.uri.queryParameters['c']),
        ),
      ),
      // eventos: inscrição pública e operador de presença, sem login
      // portal público da Educação (notícias e eventos), sem login
      GoRoute(
        path: '/portal',
        pageBuilder: (_, s) => _pagina(s, const PortalPublicoScreen()),
      ),
      GoRoute(
        path: '/eventos-publico',
        pageBuilder: (_, s) => _pagina(s, const EventosPublicoScreen()),
      ),
      GoRoute(
        path: '/eventos-presenca',
        pageBuilder: (_, s) => _pagina(s, const EventosPresencaScreen()),
      ),
      // portal do responsável para o portfólio infantil: abre sem login
      GoRoute(
        path: '/portfolio-familia',
        pageBuilder: (_, s) => _pagina(s, const PortfolioFamiliaScreen()),
      ),
      // área pública dos espaços: abre sem login
      GoRoute(
        path: '/espacos-publico',
        pageBuilder: (_, s) => _pagina(s, const EspacosPublicoScreen()),
      ),
      // portal público da lista de espera: abre sem login
      GoRoute(
        path: '/inscricao-vagas',
        pageBuilder: (_, s) => _pagina(
          s,
          PortalVagasScreen(interno: s.uri.queryParameters['interno'] == '1'),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            _ShellGestao(caminho: state.uri.path, child: child),
        routes: [
          _rota('/inicio', (_) => const DashboardGestaoScreen()),
          _rota(
            '/escolas',
            (_) => const EscolasScreen(),
            filhas: [
              // "nova" antes de ":id" (senão vira o id de uma escola)
              _rota('nova', (_) => const CadastroEscolaScreen()),
              _rota(
                ':id',
                (s) => EscolaDetalheScreen(escolaId: s.pathParameters['id']!),
                filhas: [
                  _rota(
                    'editar',
                    (s) =>
                        CadastroEscolaScreen(escolaId: s.pathParameters['id']!),
                  ),
                  _rota(
                    'turmas',
                    (s) =>
                        TurmasEscolaScreen(escolaId: s.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          _rota(
            '/alunos',
            (_) => const AlunosScreen(),
            filhas: [
              _rota(
                'novo',
                (s) => CadastroAlunoScreen(
                  escolaId: s.uri.queryParameters['escola'],
                ),
              ),
              _rota('consistencia', (_) => const ConsistenciaScreen()),
              _rota(
                ':id',
                (s) => AlunoDetalheScreen(alunoId: s.pathParameters['id']!),
                filhas: [
                  _rota(
                    'editar',
                    (s) =>
                        CadastroAlunoScreen(alunoId: s.pathParameters['id']!),
                  ),
                  _rota(
                    'prontuario',
                    (s) => ProntuarioScreen(
                      alunoId: s.pathParameters['id']!,
                      aba: s.uri.queryParameters['aba'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          _rota(
            '/professores',
            (_) => const ProfessoresScreen(),
            filhas: [
              _rota(
                'novo',
                (s) => CadastroProfessorScreen(
                  escolaId: s.uri.queryParameters['escola'],
                ),
              ),
              _rota(
                ':id',
                (s) => ProfessorDetalheScreen(
                  professorId: s.pathParameters['id']!,
                ),
                filhas: [
                  _rota(
                    'editar',
                    (s) => CadastroProfessorScreen(
                      professorId: s.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          _rota('/documentos', (_) => const DocumentosScreen()),
          _rota(
            '/relatorios',
            (_) => const RelatoriosScreen(),
            filhas: [
              _rota(
                ':id',
                (s) => RelatorioScreen(
                  relatorioId: s.pathParameters['id']!,
                  escolaId: s.uri.queryParameters['escola'],
                  alunoId: s.uri.queryParameters['aluno'],
                ),
              ),
            ],
          ),
          _rota('/ia', (_) => const IaGestaoScreen()),
          _rota('/censo', (_) => const CensoScreen()),
          _rota(
            '/turmas/:id',
            (s) => ListaTurmaScreen(turmaId: s.pathParameters['id']!),
          ),
          _rota('/enderecos', (_) => const EnderecosScreen()),
          _rota('/quadro-escolar', (_) => const QuadroScreen()),
          _rota('/relatorios-gerais', (_) => const RelatoriosGeraisScreen()),
          _rota('/htpc', (_) => const HtpcScreen()),
          _rota('/remocao', (_) => const RemocaoScreen()),
          _rota('/formacao', (_) => const FormacaoScreen()),
          _rota('/curriculo-adaptado', (_) => const CurriculoScreen()),
          _rota('/simulados', (_) => const SimuladosScreen()),
          _rota(
            '/servicos',
            (s) => ServicosScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota('/suporte-pedagogico', (_) => const SuporteScreen()),
          _rota(
            '/lotacao',
            (s) => LotacaoScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/rendimento',
            (s) => RendimentoScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/selecao',
            (s) => SelecaoScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/tarefas',
            (s) => TarefasScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/sistema',
            (s) => SistemaScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/eventos',
            (s) => EventosScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/atribuicao',
            (s) => AtribuicaoScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/vaar',
            (s) => VaarScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota('/integracao-sed', (_) => const SedScreen()),
          _rota('/unidade', (_) => const UnidadeScreen()),
          _rota('/noticias', (_) => const NoticiasScreen()),
          _rota('/transporte', (_) => const TransporteScreen()),
          _rota('/alimentacao', (_) => const AlimentacaoScreen()),
          _rota('/biblioteca', (_) => const BibliotecaScreen()),
          _rota(
            '/processos',
            (_) => ProcessosScreen(
              modulos: [
                for (final s in [..._principais, ..._modulos])
                  if (s.rota != '/inicio' && s.rota != '/processos')
                    (s.rota, s.rotulo),
              ],
            ),
          ),
          _rota(
            '/frequencia',
            (s) => FrequenciaScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/supervisao',
            (s) => SupervisaoScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
            filhas: [
              _rota(
                'termo/:id',
                (s) => TermoVisitaScreen(id: s.pathParameters['id']!),
              ),
            ],
          ),
          _rota(
            '/portfolio',
            (s) => PortfolioScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
            filhas: [
              _rota(
                ':id',
                (s) => PortfolioDetalheScreen(id: s.pathParameters['id']!),
              ),
            ],
          ),
          _rota(
            '/qualidade',
            (s) => QualidadeScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
            filhas: [
              _rota(
                'avaliar/:periodo',
                (s) => QuestionarioQualidadeScreen(
                  periodoId: s.pathParameters['periodo']!,
                ),
              ),
            ],
          ),
          _rota(
            '/almoxarifado',
            (s) => AlmoxarifadoScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/espacos',
            (s) => EspacosScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/pei',
            (_) => const PeiScreen(),
            filhas: [
              _rota(
                'registro',
                (s) => PeiRegistroScreen(
                  tipo: TipoPei.values.byName(
                    s.uri.queryParameters['tipo'] ?? 'planejamento',
                  ),
                  turmaId: s.uri.queryParameters['turma'] ?? '',
                  alunoId: s.uri.queryParameters['aluno'] ?? '',
                  periodo:
                      int.tryParse(s.uri.queryParameters['per'] ?? '') ?? 1,
                ),
              ),
            ],
          ),
          _rota(
            '/diario',
            (_) => const DiarioScreen(),
            filhas: [
              _rota(
                ':turma',
                (s) => DiarioTurmaScreen(
                  key: ValueKey(s.uri.queryParameters['aba']),
                  turmaId: s.pathParameters['turma']!,
                  aba: s.uri.queryParameters['aba'],
                ),
              ),
            ],
          ),
          _rota(
            '/central-vagas',
            (s) => CentralVagasScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
            filhas: [_rota('mapa', (_) => const MapaEsperaScreen())],
          ),
          _rota(
            '/indicacoes',
            (s) => IndicacoesScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
          ),
          _rota(
            '/calendarios',
            (_) => const CalendariosScreen(),
            filhas: [
              // "legendas" antes de ":id"
              _rota('legendas', (_) => const LegendasCalendarioScreen()),
              _rota(
                ':id',
                (s) => CalendarioScreen(calendarioId: s.pathParameters['id']!),
              ),
            ],
          ),
          _rota(
            '/financeiro',
            (s) => FinanceiroGestaoScreen(
              // a aba muda a tela: chave nova pra não reaproveitar o estado
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
            filhas: [
              _rota(
                'nova',
                (s) => CadastroContaScreen(
                  tipo: s.uri.queryParameters['tipo'] == 'receber'
                      ? TipoConta.receber
                      : TipoConta.pagar,
                ),
              ),
            ],
          ),
          _rota(
            '/solicitacoes',
            (s) => SolicitacoesScreen(
              key: ValueKey(s.uri.queryParameters['aba']),
              aba: s.uri.queryParameters['aba'],
            ),
            filhas: [
              // "nova" antes de ":id"
              _rota(
                'nova',
                (s) => NovaSolicitacaoScreen(
                  escolaId: s.uri.queryParameters['escola'],
                ),
              ),
              _rota(
                ':id',
                (s) => SolicitacaoDetalheScreen(
                  solicitacaoId: s.pathParameters['id']!,
                ),
              ),
            ],
          ),
          _rota('/matriculas', (_) => const MatriculasScreen()),
          _rota('/notificacoes', (_) => const NotificacoesGestaoScreen()),
          _rota('/perfil', (_) => const PerfilHubScreen()),
        ],
      ),
    ],
  );
  HistoricoNavegacao.acompanhar(roteador);
  return roteador;
});

class AppGestaoEscolar extends ConsumerWidget {
  const AppGestaoEscolar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'EducaIN — Gestão da rede municipal',
    debugShowCheckedModeBanner: false,
    theme: temaGestao(),
    routerConfig: ref.watch(roteadorGestaoProvider),
  );
}

class _ShellGestao extends ConsumerWidget {
  const _ShellGestao({required this.caminho, required this.child});
  final String caminho;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final naoLidas = ref.watch(contagemNotificacoesNaoLidasProvider);
    final usuario = ref.watch(usuarioGestaoProvider);
    // módulos bloqueados para o usuário somem do menu e não abrem
    final bloqueadas = ref.watch(rotasBloqueadasProvider);
    final principais = [
      for (final s in _principaisDe(usuario))
        if (!bloqueadas.contains(s.rota)) s,
    ];
    final grupos = gruposDe(
      usuario,
      termo: ref.watch(acessoSupervisaoProfessorProvider),
      bloqueadas: bloqueadas,
    );
    final corpo =
        bloqueadas.any((r) => caminho == r || caminho.startsWith('$r/'))
        ? const VazioGestao(
            titulo: 'Módulo bloqueado',
            texto: 'A Secretaria de Educação desligou este módulo para você.',
            icone: Icons.lock_outline_rounded,
          )
        : child;
    final grupoAlunos = _noGrupoAlunos(caminho);
    // um documento do aluno (/relatorios/certificado) acende Alunos, não
    // Relatórios
    bool ativo(_Secao s) => s.rota == '/alunos'
        ? grupoAlunos
        : caminho.startsWith(s.rota) && !grupoAlunos;
    void sair() => ref.read(sessaoProvider.notifier).sair();

    // Ctrl + K (ou Cmd + K) abre a busca de qualquer tela
    Widget comAtalho(Widget w) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            abrirBuscaGlobal(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            abrirBuscaGlobal(context),
      },
      child: Focus(autofocus: true, child: w),
    );

    if (ehLargo(context)) {
      return comAtalho(
        Scaffold(
          body: Row(
            children: [
              Material(
                color: CorGestao.surface,
                shape: const Border(right: BorderSide(color: CorGestao.border)),
                child: SizedBox(
                  width: 248,
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ListView(
                            padding: EdgeInsets.zero,
                            children: [
                              const Padding(
                                padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
                                child: MarcaEducain(),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  0,
                                  12,
                                  12,
                                ),
                                child: _BotaoBusca(
                                  onTap: () => abrirBuscaGlobal(context),
                                ),
                              ),
                              for (final s in principais) ...[
                                _ItemMenu(
                                  secao: s,
                                  ativo: ativo(s),
                                  expandido: s.rota == '/alunos'
                                      ? grupoAlunos
                                      : null,
                                  onTap: () => context.go(s.rota),
                                ),
                                if (s.rota == '/alunos')
                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    alignment: Alignment.topCenter,
                                    child: grupoAlunos
                                        ? Column(
                                            children: [
                                              for (final (rota, rotulo, icone)
                                                  in _subAlunos)
                                                _ItemSubmenu(
                                                  rotulo: rotulo,
                                                  icone: icone,
                                                  ativo: _subAtivo(
                                                    rota,
                                                    caminho,
                                                  ),
                                                  onTap: () => context.go(rota),
                                                ),
                                            ],
                                          )
                                        : const SizedBox(width: 248),
                                  ),
                              ],
                              const Padding(
                                padding: EdgeInsets.fromLTRB(24, 18, 20, 6),
                                child: Text(
                                  'ÁREAS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                    color: CorGestao.textSecondary,
                                  ),
                                ),
                              ),
                              _MenuGrupos(
                                grupos: grupos,
                                caminho: caminho,
                                bloqueado: grupoAlunos,
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          selected: caminho.startsWith('/notificacoes'),
                          leading: Badge(
                            isLabelVisible: naoLidas > 0,
                            label: Text('$naoLidas'),
                            child: const Icon(Icons.notifications_outlined),
                          ),
                          title: const Text(
                            'Notificações',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onTap: () => context.go('/notificacoes'),
                        ),
                        ListTile(
                          selected: caminho.startsWith('/perfil'),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: CorGestao.primarySoft,
                            child: Icon(
                              usuario.daRede
                                  ? Icons.account_balance_rounded
                                  : Icons.school_rounded,
                              size: 16,
                              color: CorGestao.primary,
                            ),
                          ),
                          title: Text(
                            usuario.daRede
                                ? usuario.municipio
                                : usuario.secretaria,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            usuario.daRede
                                ? usuario.secretaria
                                : usuario.perfil.rotulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            tooltip: 'Sair',
                            onPressed: sair,
                            icon: const Icon(Icons.logout_rounded, size: 20),
                          ),
                          onTap: () => context.go('/perfil'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: corpo),
            ],
          ),
        ),
      );
    }

    final abas = usuario.ehProfessor
        ? const ['/diario', '/pei', '/portfolio']
        : usuario.daRede
        ? const ['/inicio', '/escolas', '/alunos', '/relatorios', '/ia']
        : [_inicioDe(usuario), '/alunos', '/professores', '/relatorios', '/ia'];
    final noCelular = [
      for (final r in abas)
        ...[...principais, ..._modulos].where((s) => s.rota == r).take(1),
    ];
    final i = noCelular.indexWhere(ativo);
    final noInicio = caminho == _inicioDe(usuario);
    return Scaffold(
      // no celular o submenu de Alunos vira uma faixa de abas no topo
      body: grupoAlunos
          ? Column(
              children: [
                _AbasAlunos(caminho: caminho),
                // as abas já descontaram a barra de status
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: corpo,
                  ),
                ),
              ],
            )
          : corpo,
      appBar: !noInicio
          ? null
          : AppBar(
              backgroundColor: CorGestao.surface,
              surfaceTintColor: Colors.transparent,
              titleSpacing: 16,
              title: const MarcaEducain(),
              actions: [
                IconButton(
                  tooltip: 'Buscar',
                  onPressed: () => abrirBuscaGlobal(context),
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  tooltip: 'Notificações',
                  onPressed: () => context.go('/notificacoes'),
                  icon: Badge(
                    isLabelVisible: naoLidas > 0,
                    label: Text('$naoLidas'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                ),
                IconButton(
                  tooltip: usuario.daRede ? 'Secretaria' : 'Perfil',
                  onPressed: () => context.go('/perfil'),
                  icon: const Icon(Icons.account_balance_outlined),
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i < 0 ? 0 : i,
        indicatorColor: i < 0 ? Colors.transparent : null,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (n) => context.go(noCelular[n].rota),
        destinations: [
          for (final s in noCelular)
            NavigationDestination(
              icon: Icon(s.icone),
              selectedIcon: Icon(s.iconeAtivo),
              label: switch (s.rotulo) {
                'Painel da rede' => 'Início',
                'Minha escola' => 'Escola',
                'Copiloto IA' => 'IA',
                _ => s.rotulo,
              },
            ),
        ],
      ),
    );
  }
}

/// Marca: ícone com gradiente + "EducaIN" e a Secretaria.
class MarcaEducain extends StatelessWidget {
  const MarcaEducain({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: CorGestao.gradiente,
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Icon(Icons.school_rounded, size: 20, color: Colors.white),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              const TextSpan(
                children: [
                  TextSpan(text: 'Educa'),
                  TextSpan(
                    text: 'IN',
                    style: TextStyle(color: CorGestao.primary),
                  ),
                ],
              ),
              maxLines: 1,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900, height: 1.1),
            ),
            const Text(
              'Guararapes · SP',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: CorGestao.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Campo falso de busca no menu: abre a busca global.
class _BotaoBusca extends StatelessWidget {
  const _BotaoBusca({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: CorGestao.background,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: CorGestao.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              size: 20,
              color: CorGestao.textSecondary,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Buscar',
                style: TextStyle(color: CorGestao.textSecondary),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: CorGestao.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: CorGestao.border),
              ),
              child: const Text(
                'Ctrl K',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: CorGestao.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ItemMenu extends StatelessWidget {
  const _ItemMenu({
    required this.secao,
    required this.ativo,
    required this.onTap,
    this.expandido,
  });
  final _Secao secao;
  final bool ativo;
  final VoidCallback onTap;

  /// Item com submenu: aberto ou fechado (nulo = não tem submenu).
  final bool? expandido;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: ativo ? CorGestao.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    ativo ? secao.iconeAtivo : secao.icone,
                    key: ValueKey(ativo),
                    color: ativo ? CorGestao.primary : CorGestao.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    secao.rotulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ativo ? CorGestao.primary : CorGestao.textPrimary,
                    ),
                  ),
                ),
                if (expandido != null)
                  AnimatedRotation(
                    turns: expandido! ? .5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: ativo
                          ? CorGestao.primary
                          : CorGestao.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Grupos da administração como submenus recolhíveis. O grupo da tela
/// aberta começa aberto; grupo com um só módulo vira item direto.
class _MenuGrupos extends StatefulWidget {
  const _MenuGrupos({
    required this.grupos,
    required this.caminho,
    required this.bloqueado,
  });
  final List<GrupoMenuGestao> grupos;
  final String caminho;

  /// Numa tela do grupo Alunos nada daqui fica marcado.
  final bool bloqueado;

  @override
  State<_MenuGrupos> createState() => _MenuGruposState();
}

class _MenuGruposState extends State<_MenuGrupos> {
  final _abertos = <String>{};

  @override
  void didUpdateWidget(_MenuGrupos old) {
    super.didUpdateWidget(old);
    // ao navegar para um módulo, o grupo dele abre
    if (old.caminho != widget.caminho) _abrirAtual();
  }

  @override
  void initState() {
    super.initState();
    _abrirAtual();
  }

  void _abrirAtual() {
    for (final g in widget.grupos) {
      if (!widget.bloqueado && g.contem(widget.caminho)) _abertos.add(g.titulo);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool ativo(String rota) =>
        !widget.bloqueado &&
        (widget.caminho == rota || widget.caminho.startsWith('$rota/'));
    return Column(
      children: [
        for (final g in widget.grupos)
          if (g.itens.length == 1)
            _ItemMenu(
              secao: _Secao(
                g.itens.single.rota,
                g.itens.single.rotulo,
                g.itens.single.icone,
                g.itens.single.iconeAtivo,
              ),
              ativo: ativo(g.itens.single.rota),
              onTap: () => context.go(g.itens.single.rota),
            )
          else ...[
            _ItemMenu(
              secao: _Secao(g.titulo, g.titulo, g.icone, g.iconeAtivo),
              ativo:
                  !_abertos.contains(g.titulo) &&
                  g.itens.any((i) => ativo(i.rota)),
              expandido: _abertos.contains(g.titulo),
              onTap: () => setState(
                () => _abertos.contains(g.titulo)
                    ? _abertos.remove(g.titulo)
                    : _abertos.add(g.titulo),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _abertos.contains(g.titulo)
                  ? Column(
                      children: [
                        for (final i in g.itens)
                          _ItemSubmenu(
                            rotulo: i.rotulo,
                            icone: ativo(i.rota) ? i.iconeAtivo : i.icone,
                            ativo: ativo(i.rota),
                            onTap: () => context.go(i.rota),
                          ),
                      ],
                    )
                  : const SizedBox(width: 248),
            ),
          ],
      ],
    );
  }
}

/// Item do submenu (recuado, com uma linha-guia à esquerda).
class _ItemSubmenu extends StatelessWidget {
  const _ItemSubmenu({
    required this.rotulo,
    required this.icone,
    required this.ativo,
    required this.onTap,
  });
  final String rotulo;
  final IconData icone;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(34, 1, 12, 1),
    child: Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: ativo ? CorGestao.primary : CorGestao.border,
            width: 2,
          ),
        ),
      ),
      padding: const EdgeInsets.only(left: 6),
      child: Material(
        color: ativo ? CorGestao.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  icone,
                  size: 18,
                  color: ativo ? CorGestao.primary : CorGestao.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    rotulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: ativo ? FontWeight.w800 : FontWeight.w600,
                      color: ativo ? CorGestao.primary : CorGestao.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// No celular: o submenu de Alunos como abas roláveis no topo.
class _AbasAlunos extends StatelessWidget {
  const _AbasAlunos({required this.caminho});
  final String caminho;

  @override
  Widget build(BuildContext context) => Material(
    color: CorGestao.surface,
    shape: const Border(bottom: BorderSide(color: CorGestao.border)),
    child: SafeArea(
      bottom: false,
      child: SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          children: [
            for (final (rota, rotulo, icone) in _subAlunos)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(icone, size: 16),
                  label: Text(rotulo),
                  selected: _subAtivo(rota, caminho),
                  showCheckmark: false,
                  onSelected: (_) => context.go(rota),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
