import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:educain_gestao/app_gestao.dart';
import 'package:educain_gestao/dados/calendario_gestao.dart';
import 'package:educain_gestao/dados/demo_gestao.dart';
import 'package:educain_gestao/dados/almoxarifado_gestao.dart';
import 'package:educain_gestao/dados/atribuicao_gestao.dart';
import 'package:educain_gestao/dados/diario_gestao.dart';
import 'package:educain_gestao/dados/familia_gestao.dart';
import 'package:educain_gestao/dados/frequencia_gestao.dart';
import 'package:educain_gestao/dados/htpc_gestao.dart';
import 'package:educain_gestao/dados/lotacao_gestao.dart';
import 'package:educain_gestao/dados/portfolio_gestao.dart';
import 'package:educain_gestao/dados/qualidade_gestao.dart';
import 'package:educain_gestao/dados/simulados_gestao.dart';
import 'package:educain_gestao/dados/servicos_gestao.dart';
import 'package:educain_gestao/dados/remocao_gestao.dart';
import 'package:educain_gestao/dados/processos_gestao.dart';
import 'package:educain_gestao/dados/rotas_gestao.dart';
import 'package:educain_gestao/dados/unidade_gestao.dart';
import 'package:educain_gestao/dados/noticias_gestao.dart';
import 'package:educain_gestao/dados/transporte_gestao.dart';
import 'package:educain_gestao/dados/alimentacao_gestao.dart';
import 'package:educain_gestao/dados/biblioteca_gestao.dart';
import 'package:educain_gestao/dados/formacao_gestao.dart';
import 'package:educain_gestao/dados/curriculo_gestao.dart';
import 'package:educain_gestao/dados/rendimento_gestao.dart';
import 'package:educain_gestao/dados/sed_gestao.dart';
import 'package:educain_gestao/dados/selecao_gestao.dart';
import 'package:educain_gestao/dados/sistema_gestao.dart';
import 'package:educain_gestao/dados/vaar_gestao.dart';
import 'package:educain_gestao/dados/supervisao_gestao.dart';
import 'package:educain_gestao/dados/suporte_gestao.dart';
import 'package:educain_gestao/dados/tarefas_gestao.dart';
import 'package:educain_gestao/dados/espacos_gestao.dart';
import 'package:educain_gestao/dados/eventos_gestao.dart';
import 'package:educain_gestao/dados/pei_gestao.dart';
import 'package:educain_gestao/dados/quadro_gestao.dart';
import 'package:educain_gestao/dados/indicacoes_gestao.dart';
import 'package:educain_gestao/dados/estado_gestao.dart';
import 'package:educain_gestao/dados/modelos_gestao.dart';
import 'package:educain_gestao/dados/prontuario_gestao.dart';
import 'package:educain_gestao/dados/turmas_gestao.dart';
import 'package:educain_gestao/dados/vagas_gestao.dart';
import 'package:educain_gestao/telas/mapa_espera_screen.dart';
import 'package:educain_gestao/dados/relatorios_gestao.dart';
import 'package:educain_gestao/exportar/pdf_relatorio.dart';
import 'package:educain_gestao/exportar/xlsx.dart';
import 'package:educain_gestao/formato.dart';
import 'package:educain_gestao/telas/financeiro_gestao_screen.dart';
import 'package:educain_gestao/mascaras.dart';
import 'package:educain_gestao/menu_gestao.dart';
import 'package:educain_gestao/widgets_kanban.dart';
import 'package:educain_gestao/telas/solicitacoes_screen.dart';
import 'package:educain_gestao/telas/almoxarifado_screen.dart';

/// Abre a [rota] já logado como [usuario] (a Secretaria, se não disser), ou
/// sem login com [logado] falso.
Future<ProviderContainer> _abrir(
  WidgetTester tester, {
  required Size tamanho,
  required String rota,
  UsuarioGestao usuario = usuarioDemoGestao,
  bool logado = true,
}) async {
  tester.view.physicalSize = tamanho;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(
    // sem rede nos testes: o mapa não baixa os quadros do OpenStreetMap
    overrides: [mostrarTilesProvider.overrideWithValue(false)],
  );
  addTearDown(c.dispose);
  if (logado) c.read(sessaoProvider.notifier).entrarComo(usuario);
  c.read(roteadorGestaoProvider).go(rota);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const AppGestaoEscolar()),
  );
  await tester.pumpAndSettle();
  return c;
}

/// Secretaria escolar da EMEB Adelmo Almeida.
UsuarioGestao _escola03() =>
    usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-03'));

DadosRelatorio _dados() => DadosRelatorio(
  escolas: escolasDemo,
  turmas: turmasDemo,
  alunos: alunosDemo,
  solicitacoes: solicitacoesDemo,
  despesas: despesasDemo,
  censo: itensCensoDemo,
  contas: contasDemo(DateTime(2026, 10, 28)),
  professores: professoresDemo,
  hoje: DateTime(2026, 10, 28),
);

/// Rola até o widget e espera a tela assentar antes de tocar.
Future<void> _tocar(WidgetTester tester, Finder f) async {
  // o campo com foco puxa a rolagem de volta pra ele
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const rotas = [
    '/inicio',
    '/escolas',
    '/escolas/esc-01',
    '/escolas/esc-04',
    '/escolas/nao-existe',
    '/alunos',
    '/alunos/al-2',
    '/alunos/al-8',
    '/alunos/nao-existe',
    '/relatorios',
    '/relatorios/matriculas',
    '/relatorios/boletim',
    '/relatorios/declaracao?aluno=al-1',
    '/relatorios/nao-existe',
    '/professores',
    '/professores/novo',
    '/professores/prof-01/editar',
    '/professores/prof-01',
    '/professores/prof-07',
    '/professores/nao-existe',
    '/financeiro?aba=pagar',
    '/financeiro?aba=receber',
    '/financeiro/nova',
    '/solicitacoes?aba=infraestrutura',
    '/solicitacoes/nova',
    '/solicitacoes/sol-1',
    '/solicitacoes/sol-3',
    '/relatorios/solicitacoes',
    '/relatorios/contas',
    '/relatorios/infraestrutura',
    '/relatorios/professores',
    '/documentos',
    '/escolas/nova',
    '/escolas/esc-03/editar',
    '/alunos/novo',
    '/alunos/al-1/editar',
    '/relatorios/certificado?aluno=al-7',
    '/relatorios/transferencia?aluno=al-2',
    '/relatorios/boletim_aluno?aluno=al-1',
    '/ia',
    '/censo',
    '/financeiro',
    '/solicitacoes',
    '/notificacoes',
    '/perfil',
    '/matriculas',
    '/calendarios',
    '/calendarios/legendas',
    '/calendarios/cal-1',
    '/calendarios/cal-3',
    '/calendarios/nao-existe',
    '/alunos/consistencia',
    '/espacos?aba=painel',
    '/espacos?aba=reservas',
    '/espacos?aba=espacos',
    '/espacos?aba=equipamentos',
    '/espacos?aba=bloqueios',
    '/espacos?aba=config',
    '/espacos?aba=relatorios',
    '/espacos?aba=auditoria',
    '/espacos?aba=minhas',
    '/espacos?aba=calendario',
    '/espacos?aba=convites',
    '/espacos?aba=notificacoes',
    '/espacos-publico',
    '/pei',
    '/servicos?aba=consumos',
    '/servicos?aba=ti',
    '/remocao',
    '/unidade',
    '/noticias',
    '/portal',
    '/transporte',
    '/alimentacao',
    '/biblioteca',
    '/processos',
    '/formacao',
    '/curriculo-adaptado',
    '/simulados',
    '/htpc',
    '/suporte-pedagogico',
    '/lotacao?aba=turmas',
    '/lotacao?aba=baixas',
    '/lotacao?aba=horario',
    '/lotacao?aba=substituicoes',
    '/rendimento?aba=lancamento',
    '/rendimento?aba=ata',
    '/rendimento?aba=analise',
    '/rendimento?aba=hipoteses',
    '/rendimento?aba=quadro',
    '/rendimento?aba=dependencias',
    '/relatorios-gerais',
    '/selecao?aba=inscricoes',
    '/selecao?aba=recursos',
    '/selecao?aba=provas',
    '/selecao?aba=classificacao',
    '/selecao?aba=relatorios',
    '/selecao?aba=processos',
    '/selecao-publico',
    '/tarefas?aba=tarefas',
    '/tarefas?aba=relatorios',
    '/tarefas?aba=comunicados',
    '/familia',
    '/sistema?aba=acessos',
    '/sistema?aba=usuarios',
    '/sistema?aba=carteirinhas',
    '/sistema?aba=mapa',
    '/sistema?aba=email',
    '/sistema?aba=documentos',
    '/validar-documento',
    '/eventos?aba=eventos',
    '/eventos?aba=autorizados',
    '/eventos?aba=inscricoes',
    '/eventos?aba=presenca',
    '/eventos?aba=usuarios',
    '/eventos?aba=emails',
    '/eventos?aba=log',
    '/eventos-publico',
    '/eventos-presenca',
    '/atribuicao?aba=inscricoes',
    '/atribuicao?aba=classificacao',
    '/atribuicao?aba=classes',
    '/atribuicao?aba=certificados',
    '/atribuicao?aba=funcionarios',
    '/atribuicao?aba=ficha',
    '/atribuicao?aba=afastados',
    '/vaar?aba=painel',
    '/vaar?aba=aprendizagem',
    '/vaar?aba=acompanhamento',
    '/vaar?aba=regras',
    '/integracao-sed',
    '/frequencia?aba=boletim',
    '/frequencia?aba=faltaaula',
    '/frequencia?aba=banco',
    '/frequencia?aba=htpc',
    '/frequencia?aba=substituicoes',
    '/frequencia?aba=ficha100',
    '/frequencia?aba=fechamento',
    '/frequencia?aba=relatorios',
    '/frequencia?aba=tipos',
    '/supervisao?aba=escolas',
    '/supervisao?aba=termos',
    '/supervisao?aba=supervisores',
    '/supervisao?aba=templates',
    '/supervisao?aba=auditoria',
    '/supervisao/termo/tv-1',
    '/portfolio?aba=painel',
    '/portfolio?aba=consulta',
    '/portfolio?aba=campos',
    '/portfolio?aba=parametros',
    '/portfolio?aba=auditoria',
    '/portfolio-familia',
    '/qualidade?aba=painel',
    '/qualidade?aba=periodos',
    '/qualidade?aba=unidades',
    '/qualidade?aba=relatorios',
    '/qualidade?aba=historico',
    '/almoxarifado?aba=solicitacoes',
    '/almoxarifado?aba=central',
    '/almoxarifado?aba=escolas',
    '/almoxarifado?aba=catalogo',
    '/almoxarifado?aba=inteligente',
    '/almoxarifado?aba=relatorios',
    '/almoxarifado?aba=patrimonio',
    '/almoxarifado?aba=config',
    '/almoxarifado?aba=auditoria',
    '/almoxarifado?aba=avisos',
    '/quadro-escolar',
    '/diario',
    '/diario/t-01-5a?aba=frequencia',
    '/diario/t-01-5a?aba=rendimento',
    '/diario/t-01-5a?aba=final',
    '/diario/t-01-5a?aba=atividades',
    '/diario/t-01-5a?aba=ocorrencias',
    '/diario/t-01-5a?aba=reuniao',
    '/diario/t-01-5a?aba=antropometria',
    '/diario/t-01-5a?aba=escrita',
    '/diario/t-04-bII?aba=atividades',
    '/central-vagas?aba=inscricoes',
    '/central-vagas?aba=fila',
    '/central-vagas?aba=compatibilizar',
    '/central-vagas?aba=unidade',
    '/central-vagas?aba=criterios',
    '/central-vagas?aba=relatorios',
    '/central-vagas/mapa',
    '/inscricao-vagas',
    '/indicacoes?aba=indicar',
    '/indicacoes?aba=recebidos',
    '/indicacoes?aba=fora',
    '/alunos/al-3/prontuario?aba=complementares',
    '/escolas/esc-01/turmas',
    '/turmas/t-01-5a',
    '/turmas/t-01-2a-27',
    '/turmas/nao-existe',
    '/enderecos',
    '/alunos/al-1/prontuario?aba=ficha',
    '/alunos/al-1/prontuario?aba=contatos',
    '/alunos/al-1/prontuario?aba=familia',
    '/alunos/al-1/prontuario?aba=foto',
    '/alunos/al-1/prontuario?aba=declaracoes',
    '/alunos/al-1/prontuario?aba=documentos',
    '/alunos/al-1/prontuario?aba=digital',
    '/alunos/al-1/prontuario?aba=uniforme',
    '/alunos/al-1/prontuario?aba=dispensas',
    '/alunos/al-1/prontuario?aba=adicionais',
    '/alunos/al-1/prontuario?aba=portal',
  ];

  // o que a secretaria escolar abre (o resto redireciona)
  const rotasEscola = [
    '/escolas/esc-03',
    '/escolas/esc-03/editar',
    '/matriculas',
    '/alunos',
    '/alunos/al-2',
    '/alunos/novo',
    '/professores',
    '/relatorios',
    '/relatorios/matriculas',
    '/documentos',
    '/censo',
    '/solicitacoes',
    '/solicitacoes/sol-1',
    '/solicitacoes/nova',
    '/ia',
    '/perfil',
    '/calendarios',
    '/calendarios/cal-1',
    '/indicacoes?aba=recebidos',
    '/pei',
    '/quadro-escolar',
    '/espacos?aba=minhas',
    '/almoxarifado?aba=minhas',
    '/almoxarifado?aba=estoque',
    '/almoxarifado?aba=patrimonio',
    '/almoxarifado?aba=avisos',
    '/qualidade',
    '/portfolio',
    '/supervisao',
    '/supervisao?aba=termos',
    '/vaar',
    '/servicos',
    '/servicos?aba=ti',
    '/formacao',
    '/curriculo-adaptado',
    '/simulados',
    '/lotacao',
    '/htpc',
    '/suporte-pedagogico',
    '/relatorios-gerais',
    '/tarefas',
    '/tarefas?aba=comunicados',
    '/atribuicao',
    '/atribuicao?aba=classes',
    '/frequencia',
    '/frequencia?aba=ficha100',
    '/frequencia?aba=htpc',
  ];

  for (final (nome, tamanho) in const [
    ('celular', Size(390, 844)),
    ('computador', Size(1366, 860)),
  ]) {
    testWidgets('todas as telas abrem sem estouro ($nome)', (tester) async {
      for (final rota in rotas) {
        await _abrir(tester, tamanho: tamanho, rota: rota);
        expect(tester.takeException(), isNull, reason: '$rota no $nome');
      }
      await _abrir(tester, tamanho: tamanho, rota: '/x', logado: false);
      expect(tester.takeException(), isNull, reason: 'login no $nome');
    });

    testWidgets('telas da secretaria escolar abrem sem estouro ($nome)', (
      tester,
    ) async {
      for (final rota in rotasEscola) {
        await _abrir(
          tester,
          tamanho: tamanho,
          rota: rota,
          usuario: _escola03(),
        );
        expect(tester.takeException(), isNull, reason: '$rota no $nome');
      }
    });
  }

  testWidgets('sem login cai na entrada; senha errada avisa; certa entra', (
    tester,
  ) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/alunos',
      logado: false,
    );
    expect(find.text('ACESSO DE DEMONSTRAÇÃO'), findsOneWidget);
    expect(
      find.text('Visão geral por turma · todas as unidades'),
      findsNothing,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      emailSecretariaDemo,
    );
    await tester.enterText(find.widgetWithText(TextField, 'Senha'), 'errada');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('E-mail ou senha incorretos'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Senha'), senhaDemo);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    // volta pra tela que tinha pedido
    expect(
      find.text('Visão geral por turma · todas as unidades'),
      findsOneWidget,
    );
  });

  testWidgets('secretaria escolar entra no perfil da escola e só vê ela', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/',
      logado: false,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      emailEscolaDemo('esc-03'),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Senha'), senhaDemo);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('EMEB Adelmo Almeida'), findsWidgets);
    expect(find.text('Matrículas no sistema'), findsOneWidget);
    expect(find.text('Minha escola'), findsOneWidget);
    expect(find.text('Painel da rede'), findsNothing);
    expect(find.text('Financeiro'), findsNothing);

    // outra escola, a lista de escolas e o financeiro voltam pro perfil
    for (final rota in [
      '/escolas/esc-01',
      '/escolas',
      '/inicio',
      '/financeiro',
      '/escolas/nova',
    ]) {
      c.read(roteadorGestaoProvider).go(rota);
      await tester.pumpAndSettle();
      expect(find.text('Matrículas no sistema'), findsOneWidget, reason: rota);
    }

    // só os dados da unidade
    expect(c.read(escolasProvider).map((e) => e.id), ['esc-03']);
    expect(c.read(alunosProvider).every((a) => a.escolaId == 'esc-03'), isTrue);
    expect(c.read(despesasProvider), isEmpty);
    c.read(roteadorGestaoProvider).go('/alunos/al-1'); // aluno da esc-01
    await tester.pumpAndSettle();
    expect(find.text('Não achamos esse aluno'), findsOneWidget);
    c.read(roteadorGestaoProvider).go('/relatorios/fundeb');
    await tester.pumpAndSettle();
    expect(find.text('Relatórios'), findsWidgets);
    expect(find.text('Execução orçamentária (FUNDEB/MDE)'), findsNothing);

    // sair volta pra entrada
    c.read(sessaoProvider.notifier).sair();
    await tester.pumpAndSettle();
    expect(find.text('ACESSO DE DEMONSTRAÇÃO'), findsOneWidget);
  });

  test('transferência fecha a matrícula de origem e abre outra no destino', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final n = c.read(matriculasRedeProvider.notifier);
    final origem = matriculaAtivaDe(c.read(matriculasRedeProvider), 'al-1')!;
    expect(origem.escolaId, 'esc-01');

    n.transferir(id: origem.id, escolaDestinoId: 'esc-02', motivo: 'Mudança');

    final todas = c.read(matriculasRedeProvider);
    final antiga = todas.firstWhere((m) => m.id == origem.id);
    final nova = matriculaAtivaDe(todas, 'al-1')!;
    expect(antiga.situacao, SituacaoMatricula.transferida);
    expect(antiga.destino, contains('Ivete'));
    expect(nova.escolaId, 'esc-02');
    expect(nova.tipo, TipoMatricula.transferenciaRede);
    expect(nova.numero, isNot(origem.numero));
    final aluno = alunoPorId(c.read(alunosRedeProvider), 'al-1')!;
    expect(aluno.escolaId, 'esc-02');
    expect(aluno.matricula, nova.numero);

    // a escola de origem guarda o histórico, mas o aluno passa pra outra
    final esc01 = escolasDemo.firstWhere((e) => e.id == 'esc-01');
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
    expect(c.read(alunosProvider).any((a) => a.id == 'al-1'), isFalse);
    expect(c.read(matriculasProvider).any((m) => m.id == origem.id), isTrue);
    final esc02 = escolasDemo.firstWhere((e) => e.id == 'esc-02');
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc02));
    expect(c.read(alunosProvider).any((a) => a.id == 'al-1'), isTrue);
  });

  test('vagas da turma contam as matrículas novas e as saídas', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final turma = turmasDemo.firstWhere((t) => t.id == 't-01-5a');
    int ocupadas() => ocupadasNaTurma(turma, c.read(matriculasRedeProvider));
    expect(ocupadas(), turma.qtdAlunos);
    final m = matriculaAtivaDe(c.read(matriculasRedeProvider), 'al-1')!;
    c
        .read(matriculasRedeProvider.notifier)
        .encerrar(m.id, SituacaoMatricula.abandono, 'Sem contato');
    expect(ocupadas(), turma.qtdAlunos - 1);
  });

  testWidgets('matrículas: vagas, pendências e transferência pela tela', (
    tester,
  ) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/matriculas',
      usuario: _escola03(),
    );
    expect(find.text('Vagas por turma'), findsOneWidget);
    await _tocar(tester, find.text('Documentos pendentes').last);
    expect(find.text('Falta: Carteira de vacinação'), findsOneWidget);

    await _tocar(tester, find.text('Ativas').last);
    await _tocar(tester, find.byTooltip('Ações da matrícula').first);
    await _tocar(tester, find.text('Transferir'));
    await _tocar(tester, find.text('Fora da rede'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Escola de destino *'),
      'EE Exemplo — Araçatuba/SP',
    );
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilledButton, 'Transferir'));
    expect(find.textContaining('Transferência registrada'), findsOneWidget);
    await _tocar(tester, find.text('Transferidas'));
    expect(find.textContaining('EE Exemplo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a rede de Guararapes bate com o Censo 2025: 17 unidades, 2.875', () {
    expect(escolasDemo, hasLength(17));
    final m = MetricasRede(escolasDemo, solicitacoesDemo);
    expect(m.matriculas, 2875);
    expect(fmtInt(m.matriculas), '2.875');
    // cada unidade com o total do levantamento
    int total(String nome) =>
        escolasDemo.firstWhere((e) => e.nome.contains(nome)).qtdAlunos;
    expect(total('Antônio Pinto'), 490);
    expect(total('Adelmo Almeida'), 386);
    expect(total('Neyde Arruda'), 96);
    expect(total('Aimone Sala'), 57);
  });

  test('todo relatório gera sem erro, e o CSV tem cabeçalho', () {
    final d = _dados();
    for (final r in relatoriosGestao) {
      final alvo = switch (r.escopo) {
        EscopoRelatorio.rede => null,
        EscopoRelatorio.escola => 'esc-01',
        EscopoRelatorio.aluno => 'al-1',
      };
      final res = r.gerar(d, alvo);
      if (res.ehDocumento) {
        expect(res.documento, contains('Lucas'), reason: r.id);
      } else {
        expect(res.csv.split('\n').first, res.colunas.join(';'), reason: r.id);
      }
    }
    final mapa = relatorioPorId('matriculas')!.gerar(d, null);
    expect(mapa.total!.contains('2.875'), isTrue);
  });

  testWidgets('aluno ou escola que não existe avisa, não mostra outro', (
    tester,
  ) async {
    await _abrir(tester, tamanho: const Size(390, 844), rota: '/alunos/xx');
    expect(find.text('Não achamos esse aluno'), findsOneWidget);
    expect(find.text('Lucas Gabriel Silveira'), findsNothing);

    await _abrir(tester, tamanho: const Size(390, 844), rota: '/escolas/xx');
    expect(find.text('Não achamos essa unidade'), findsOneWidget);
  });

  testWidgets('painel por escola mostra os números e os documentos', (
    tester,
  ) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 860),
      rota: '/escolas/esc-03',
    );
    expect(find.text('EMEB Adelmo Almeida'), findsWidgets);
    expect(find.text('386'), findsWidgets); // matrículas do Censo
    expect(find.text('Matrículas por etapa'), findsOneWidget);
    expect(find.text('IDEB'), findsOneWidget);
    await tester.tap(find.text('Documentos da unidade'));
    await tester.pumpAndSettle();
    expect(find.text('Ata de resultados finais'), findsOneWidget);
    await tester.tap(find.text('Ata de resultados finais'));
    await tester.pumpAndSettle();
    expect(find.text('Copiar CSV'), findsOneWidget);
  });

  testWidgets('Alunos abre o submenu; certificado pede o aluno no filtro', (
    tester,
  ) async {
    await _abrir(tester, tamanho: const Size(1366, 900), rota: '/inicio');
    expect(find.text('Certificados'), findsNothing);

    await tester.tap(find.text('Alunos').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Visão geral por turma'), findsOneWidget);
    expect(find.text('5º ano A · Manhã'), findsWidgets); // a sala de aula
    for (final t in [
      'Visão geral',
      'Matrículas',
      'Declarações',
      'Histórico escolar',
      'Certificados',
      'Boletim',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }

    await tester.tap(find.text('Certificados'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha o aluno'), findsOneWidget);
    await _tocar(tester, find.text('Miguel Antunes Prado'));
    expect(
      find.textContaining('CERTIFICADO DE CONCLUSÃO', findRichText: true),
      findsOneWidget,
    );
    // o submenu continua aberto, com Certificados marcado
    expect(find.text('Declarações'), findsOneWidget);
  });

  testWidgets('voltar retorna pra tela que chamou, não pra tela pai', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/alunos',
    );
    Future<void> voltar() => _tocar(tester, find.byTooltip('Voltar').first);
    String onde() => c
        .read(roteadorGestaoProvider)
        .routerDelegate
        .currentConfiguration
        .uri
        .toString();

    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar por nome ou matrícula'),
      'Lucas Gabriel',
    );
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Lucas Gabriel Silveira').first);
    expect(onde(), '/alunos/al-1');
    await _tocar(tester, find.text('Histórico'));
    expect(onde(), '/relatorios/historico?aluno=al-1');
    await voltar();
    expect(onde(), '/alunos/al-1'); // a ficha, não Relatórios
    await voltar();
    expect(onde(), '/alunos');

    // depois de salvar a edição, o voltar da ficha não reabre o formulário
    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar por nome ou matrícula'),
      'Lucas Gabriel',
    );
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Lucas Gabriel Silveira').first);
    await _tocar(tester, find.text('Editar'));
    await _tocar(tester, find.text('Salvar'));
    expect(onde(), '/alunos/al-1');
    await voltar();
    expect(onde(), '/alunos');

    // link aberto direto, sem histórico: sobe um nível
    c.read(roteadorGestaoProvider).go('/alunos/al-2');
    await tester.pumpAndSettle();
    await voltar();
    expect(onde(), '/alunos');
  });

  testWidgets('no celular o submenu de Alunos vira abas', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/alunos',
      usuario: _escola03(),
    );
    // as abas rolam de lado: as primeiras estão na tela
    expect(find.widgetWithText(ChoiceChip, 'Visão geral'), findsOneWidget);
    await _tocar(tester, find.widgetWithText(ChoiceChip, 'Matrículas'));
    expect(find.text('Vagas por turma'), findsOneWidget);
    final aba = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Matrículas'),
    );
    expect(aba.selected, isTrue);
  });

  testWidgets('relatório copia o CSV', (tester) async {
    String? copiado;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (chamada) async {
        if (chamada.method == 'Clipboard.setData') {
          copiado = (chamada.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    await _abrir(
      tester,
      tamanho: const Size(1366, 860),
      rota: '/relatorios/matriculas',
    );
    await tester.tap(find.text('Copiar CSV'));
    await tester.pumpAndSettle();
    expect(copiado, startsWith('Unidade;Creche;Pré-escola'));
    expect(copiado, contains('EMEB Dr. Antônio Pinto de Oliveira'));
  });

  testWidgets('menu: lateral no computador, 5 abas no celular', (tester) async {
    // a lateral rola; numa tela alta cabe tudo
    await _abrir(tester, tamanho: const Size(1366, 2600), rota: '/inicio');
    for (final t in [
      'Painel da rede',
      'Escolas',
      'Alunos',
      'Relatórios',
      'Copiloto IA',
      for (final g in gruposMenu) g.titulo,
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    // os módulos ficam dentro dos grupos recolhidos
    expect(find.text('Financeiro'), findsNothing);
    await _tocar(tester, find.text('Secretaria e sistema'));
    expect(find.text('Financeiro'), findsOneWidget);
    // abrir um módulo abre o grupo dele
    await _tocar(tester, find.text('Financeiro'));
    expect(find.text('Sistema'), findsWidgets);

    await _abrir(tester, tamanho: const Size(390, 844), rota: '/inicio');
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Relatórios'));
    await tester.pumpAndSettle();
    expect(find.text('Mapa de matrículas'), findsOneWidget);
  });

  testWidgets('copiloto mostra negrito sem asteriscos', (tester) async {
    await _abrir(tester, tamanho: const Size(390, 844), rota: '/ia');
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(
      find.textContaining('modelos prontos', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('cadastra uma unidade nova e ela aparece sem indicadores', (
    tester,
  ) async {
    await _abrir(tester, tamanho: const Size(1366, 900), rota: '/escolas/nova');
    Future<void> escrever(String rotulo, String texto) async {
      final campo = find.widgetWithText(TextFormField, rotulo);
      await tester.ensureVisible(campo);
      await tester.enterText(campo, texto);
    }

    // sem preencher: avisa
    await _tocar(tester, find.text('Cadastrar unidade'));
    expect(find.text('Preencha este campo'), findsWidgets);

    await escrever('Nome da unidade *', 'EMEB Nova Esperança');
    await escrever('Rua e número *', 'R. das Flores, 10');
    await escrever('Bairro *', 'Jardim Novo');
    await escrever('Capacidade (vagas) *', '120');
    await escrever('Turmas *', '5');
    await escrever('Pré-escola (4 e 5 anos)', '98');
    await _tocar(tester, find.text('Cadastrar unidade'));

    expect(find.text('EMEB Nova Esperança'), findsWidgets);
    expect(find.textContaining('Unidade recém-cadastrada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('matricula um aluno e cadastra um professor', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/alunos/novo?escola=esc-01',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome completo *'),
      'Ana Clara Souza',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Data de nascimento *'),
      '10/03/2018',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome do responsável *'),
      'Marcos Souza',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Telefone *'),
      '(18) 99999-0000',
    );
    await _tocar(tester, find.text('Matricular'));
    expect(find.text('Ana Clara Souza'), findsWidgets);
    expect(find.textContaining('Sem turma'), findsOneWidget);

    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/professores/novo?escola=esc-02',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome completo *'),
      'Prof.ª Laura Mendes',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Matrícula funcional *'),
      'PMG-2001',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Graduação *'),
      'Pedagogia',
    );
    await _tocar(tester, find.text('Cadastrar'));
    // depois de salvar abre a ficha do professor
    expect(find.text('Prof.ª Laura Mendes'), findsWidgets);
    expect(find.text('Documentação'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('certificado só sai pra concluinte (9º ano ou EJA)', () {
    final d = _dados();
    final r = relatorioPorId('certificado')!;
    expect(r.gerar(d, 'al-7').documento, contains('CERTIFICADO DE CONCLUSÃO'));
    expect(r.gerar(d, 'al-1').documento, contains('ainda não é concluinte'));
  });

  test('máscaras e CPF', () {
    TextEditingValue digita(MascaraNumerica m, String t) =>
        m.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: t));
    expect(digita(MascaraNumerica.cpf, '52998224725').text, '529.982.247-25');
    expect(
      digita(MascaraNumerica.telefone, '1836060000').text,
      '(18) 3606-0000',
    );
    expect(
      digita(MascaraNumerica.telefone, '18999990000').text,
      '(18) 99999-0000',
    );
    expect(digita(MascaraNumerica.data, '10032018').text, '10/03/2018');
    expect(cpfValido('529.982.247-25'), isTrue);
    expect(cpfValido('529.982.247-24'), isFalse);
    expect(cpfValido('111.111.111-11'), isFalse);
    expect(lerReais('1.234,56'), 1234.56);
    expect(lerData('31/02/2026'), isNull);
  });

  test('contas: situação pelo vencimento', () {
    final hoje = DateTime(2026, 10, 28);
    final contas = contasDemo(hoje);
    final cp1 = contas.firstWhere((c) => c.id == 'cp-1');
    expect(cp1.situacao(hoje), SituacaoConta.vencida);
    expect(cp1.quitar(hoje).situacao(hoje), SituacaoConta.paga);
    expect(
      contas.firstWhere((c) => c.id == 'cp-2').situacao(hoje),
      SituacaoConta.vencendo,
    );
    expect(
      contas.firstWhere((c) => c.id == 'cr-3').situacao(hoje),
      SituacaoConta.aberta,
    );
  });

  test('infraestrutura: creche não conta quadra nem laboratório', () {
    final creche = escolasDemo.firstWhere((e) => e.id == 'esc-11');
    expect(creche.infraEsperada, isNot(contains(ItemInfra.quadra)));
    expect(creche.infraFaltando, contains(ItemInfra.avcb));
    expect(creche.infraAtendida, inInclusiveRange(0, 1));
  });

  test('relatórios novos geram resumo', () {
    final d = _dados();
    for (final id in ['contas', 'infraestrutura', 'professores']) {
      final r = relatorioPorId(id)!;
      final res = r.gerar(d, null);
      expect(res.linhas, isNotEmpty, reason: id);
      expect(resumoDoRelatorio(r, res), isNotEmpty, reason: id);
    }
  });

  test('PDF e planilha de todos os relatórios', () async {
    final d = _dados();
    for (final r in relatoriosGestao) {
      final res = r.gerar(d, switch (r.escopo) {
        EscopoRelatorio.rede => null,
        EscopoRelatorio.escola => 'esc-01',
        EscopoRelatorio.aluno => 'al-1',
      });
      final pdf = await gerarPdfRelatorio(
        relatorio: r,
        resultado: res,
        orgao: 'Secretaria Municipal de Educação · Guararapes',
        emitidoEm: DateTime(2026, 10, 28),
      );
      expect(ascii.decode(pdf.sublist(0, 4)), '%PDF', reason: r.id);
      if (res.ehDocumento) continue;
      final xlsx = gerarXlsx(
        titulo: r.titulo,
        subtitulo: 'teste',
        colunas: res.colunas,
        linhas: res.linhas,
        total: res.total,
        aba: r.titulo,
      );
      final zip = ZipDecoder().decodeBytes(xlsx);
      final planilha = utf8.decode(
        zip.findFile('xl/worksheets/sheet1.xml')!.content,
      );
      expect(planilha, contains(res.colunas.first), reason: r.id);
    }
    // valor em reais vira número na planilha
    final x = gerarXlsx(
      titulo: 't',
      subtitulo: 's',
      colunas: const ['Item', 'Valor', 'Taxa'],
      linhas: const [
        ['A', r'R$ 1.234,50', '91,2%'],
      ],
    );
    final sheet = utf8.decode(
      ZipDecoder().decodeBytes(x).findFile('xl/worksheets/sheet1.xml')!.content,
    );
    expect(sheet, contains('<v>1234.5</v>'));
    expect(sheet, contains('<v>0.912</v>'));
    expect(latin1('Prof.ª — “ok” …'), 'Prof.ª - "ok" ...');
  });

  testWidgets('relatório tem botões de PDF e Excel', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/relatorios/contas',
    );
    expect(find.text('Resumo'), findsOneWidget);
    await tester.tap(find.text('Excel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Planilha gerada'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
  });

  testWidgets('paga uma conta e lança outra', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/financeiro?aba=pagar',
    );
    expect(find.byType(CartaoConta), findsWidgets);
    await _tocar(tester, find.text('Pagar').first);
    await tester.tap(find.text('Marcar como paga'));
    await tester.pumpAndSettle();
    expect(find.text('Conta paga'), findsOneWidget);

    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/financeiro/nova?tipo=pagar',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descrição *'),
      'Gás de cozinha',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Fornecedor *'),
      'Revenda Exemplo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Valor *'),
      '1.250,00',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Vencimento *'),
      '10122026',
    );
    await _tocar(tester, find.text('Lançar conta'));
    expect(find.text('Gás de cozinha'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('escola pede, Secretaria libera a verba, vira conta a pagar', (
    tester,
  ) async {
    // a escola abre a solicitação com um orçamento anexado
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/solicitacoes/nova',
      usuario: _escola03(),
    );
    await _tocar(tester, find.text('Limpeza e higienização'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'O que precisa ser feito *'),
      'Dedetização do refeitório',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Detalhes *'),
      'Baratas na cozinha e no refeitório.',
    );
    await _tocar(tester, find.text('Adicionar orçamento'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Fornecedor *'),
      'Dedetiza Já',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Valor *'), '450');
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilledButton, 'Anexar'));
    expect(find.text('Dedetiza Já'), findsOneWidget);
    await _tocar(tester, find.text('Enviar à Secretaria'));
    expect(find.text('Solicitação enviada com 1 orçamento.'), findsOneWidget);
    // a escola não decide
    expect(find.text('Liberar verba'), findsNothing);
    final id = c
        .read(solicitacoesRedeProvider)
        .firstWhere((s) => s.titulo == 'Dedetização do refeitório')
        .id;

    // a Secretaria abre e libera
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    await tester.pumpAndSettle();
    c.read(roteadorGestaoProvider).go('/solicitacoes');
    await tester.pumpAndSettle();
    expect(find.text('Dedetização do refeitório'), findsOneWidget);
    await _tocar(tester, find.text('Dedetização do refeitório'));
    await _tocar(tester, find.text('Liberar verba'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Liberar'));
    final s = c.read(solicitacoesRedeProvider).firstWhere((s) => s.id == id);
    expect(s.status, StatusSolicitacao.aprovada);
    expect(s.valorLiberado, 450);
    final conta = c
        .read(contasRedeProvider)
        .firstWhere((x) => x.id == s.contaId);
    expect(conta.tipo, TipoConta.pagar);
    expect(conta.favorecido, 'Dedetiza Já');
    expect(conta.escolaId, 'esc-03');

    // de volta à escola: inicia e conclui
    c.read(sessaoProvider.notifier).entrarComo(_escola03());
    await tester.pumpAndSettle();
    c.read(roteadorGestaoProvider).go('/solicitacoes/$id');
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Iniciar serviço'));
    await _tocar(tester, find.text('Concluir serviço'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Confirmar'));
    expect(
      c.read(solicitacoesRedeProvider).firstWhere((s) => s.id == id).status,
      StatusSolicitacao.concluida,
    );
    // contas a pagar e a receber: só a Secretaria vê
    expect(c.read(contasProvider), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Secretaria devolve pra ajustes e a escola reenvia', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/solicitacoes/sol-1',
    );
    await _tocar(tester, find.text('Devolver'));
    await tester.enterText(
      find.byType(TextField).last,
      'Falta o terceiro orçamento',
    );
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilledButton, 'Confirmar'));
    expect(find.textContaining('Falta o terceiro orçamento'), findsOneWidget);

    c.read(sessaoProvider.notifier).entrarComo(_escola03());
    await tester.pumpAndSettle();
    c.read(roteadorGestaoProvider).go('/solicitacoes/sol-1');
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Reenviar'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Confirmar'));
    expect(
      c
          .read(solicitacoesRedeProvider)
          .firstWhere((s) => s.id == 'sol-1')
          .status,
      StatusSolicitacao.enviada,
    );
    // a escola não vê a solicitação de outra
    c.read(roteadorGestaoProvider).go('/solicitacoes/sol-3');
    await tester.pumpAndSettle();
    expect(find.text('Não achamos essa solicitação'), findsOneWidget);
  });

  testWidgets('lista longa mostra 5 e abre o resto no "Ver mais"', (
    tester,
  ) async {
    await _abrir(tester, tamanho: const Size(1366, 1400), rota: '/inicio');
    final mais = find.textContaining('Ver mais (');
    expect(mais, findsWidgets);
    // as pendências passam de 5: o próximo prazo fica escondido
    expect(find.textContaining('Próximo prazo:'), findsNothing);
    await _tocar(tester, mais.first);
    expect(find.textContaining('Próximo prazo:'), findsOneWidget);
    expect(find.text('Ver menos'), findsOneWidget);
  });

  testWidgets('Ctrl+K busca aluno e abre a ficha', (tester) async {
    await _abrir(tester, tamanho: const Size(1366, 900), rota: '/inicio');
    expect(find.text('Pendências da semana'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'beatriz');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beatriz Vasconcelos Lima').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('2026.0388'), findsWidgets);
  });

  test('calendário conta os dias letivos pela legenda', () {
    final c = calendarioModelo(id: 'x', escolaId: 'esc-01');
    final l = {for (final x in legendasPadrao) x.id: x};
    expect(letivosNoAno(c, l), 204);
    expect(pendenciasDoCalendario(c, l), isEmpty);
    // fevereiro: 16 e 17 carnaval, 19 e 20 planejamento (Res. SEDUC 125/2025)
    expect(letivosNoMes(c, l, 2), 16);
    expect(pascoa(2026), DateTime(2026, 4, 5));
    expect(pascoa(2027), DateTime(2027, 3, 28));
    // a legenda deixa de contar → os dias somem da conta
    final semLetivo = {...l, 'letivo': l['letivo']!.copiar(letivo: false)};
    expect(letivosNoAno(c, semLetivo), 0);
    // replicar a legenda num período pula o fim de semana
    final sabado = c.aplicar(
      'feriado',
      DateTime(2026, 3, 2),
      DateTime(2026, 3, 8),
    );
    expect(letivosNoMes(sabado, l, 3), letivosNoMes(c, l, 3) - 5);
  });

  testWidgets('calendário: escola corrige e envia, supervisão ratifica, '
      'Secretaria homologa', (tester) async {
    // escola com o calendário devolvido
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 860),
      rota: '/calendarios',
      usuario: usuarioEscolaDemo(
        escolasDemo.firstWhere((e) => e.id == 'esc-02'),
      ),
    );
    expect(find.textContaining('Aguardando você (1)'), findsOneWidget);
    await _tocar(tester, find.text('Calendário 2026 — Educação infantil'));
    expect(find.textContaining('Incluir a reunião de pais'), findsWidgets);
    await _tocar(
      tester,
      find.widgetWithText(FilledButton, 'Enviar para ratificação'),
    );
    final n = c.read(calendariosRedeProvider);
    expect(
      n.firstWhere((x) => x.id == 'cal-3').status,
      StatusCalendario.enviado,
    );
    // enviado: a escola não edita mais
    expect(find.text('Somente leitura'), findsOneWidget);

    // supervisão ratifica
    c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
    c.read(roteadorGestaoProvider).go('/calendarios');
    await tester.pumpAndSettle();
    expect(find.textContaining('Aguardando você (2)'), findsOneWidget);
    c.read(roteadorGestaoProvider).push('/calendarios/cal-3');
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilledButton, 'Ratificar'));
    expect(
      c.read(calendariosRedeProvider).firstWhere((x) => x.id == 'cal-3').status,
      StatusCalendario.ratificado,
    );
    // supervisão não vê o financeiro
    c.read(roteadorGestaoProvider).go('/financeiro');
    await tester.pumpAndSettle();
    expect(c.read(roteadorGestaoProvider).state.uri.path, '/inicio');

    // Secretaria homologa
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    c.read(roteadorGestaoProvider).go('/calendarios/cal-3');
    await tester.pumpAndSettle();
    await _tocar(tester, find.widgetWithText(FilledButton, 'Homologar'));
    final cal = c
        .read(calendariosRedeProvider)
        .firstWhere((x) => x.id == 'cal-3');
    expect(cal.status, StatusCalendario.homologado);
    expect(
      cal.historico.map((p) => p.usuario),
      contains('Supervisão de Ensino'),
    );
  });

  testWidgets('supervisão devolve com justificativa obrigatória', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 860),
      rota: '/calendarios/cal-2',
      usuario: usuarioSupervisaoDemo,
    );
    await _tocar(tester, find.widgetWithText(OutlinedButton, 'Devolver'));
    // sem justificativa não devolve
    await _tocar(tester, find.widgetWithText(FilledButton, 'Devolver'));
    expect(find.text('Devolver para correção'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'Faltou o sábado letivo.',
    );
    await _tocar(tester, find.widgetWithText(FilledButton, 'Devolver'));
    final cal = c
        .read(calendariosRedeProvider)
        .firstWhere((x) => x.id == 'cal-2');
    expect(cal.status, StatusCalendario.devolvido);
    expect(cal.historico.last.justificativa, 'Faltou o sábado letivo.');
  });

  test('validadores oficiais: CNS, NIS e certidão', () {
    // CNS definitivo: soma ponderada (15..1) múltipla de 11
    String cnsCom(String base14) {
      for (var d = 0; d < 10; d++) {
        if (cnsValido('$base14$d')) return '$base14$d';
      }
      return '';
    }

    expect(cnsCom('70000000000000'), isNotEmpty);
    expect(cnsValido('123'), isFalse);
    expect(cnsValido('300000000000000'), isFalse); // começa com 3
    // NIS 120.66734.51-6 (pesos 3 2 9 8 7 6 5 4 3 2)
    var soma = 0;
    const base = '1206673451';
    const pesos = [3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    for (var i = 0; i < 10; i++) {
      soma += int.parse(base[i]) * pesos[i];
    }
    final dv = (11 - soma % 11) >= 10 ? 0 : 11 - soma % 11;
    expect(nisValido('$base$dv'), isTrue);
    expect(nisValido('$base${(dv + 1) % 10}'), isFalse);
    // certidão: 32 dígitos com ano de registro nas posições 11 a 14
    expect(
      matriculaCertidaoValida(
        '1234560155'
        '2015'
        '1000120030000123'
        '45',
      ),
      isTrue,
    );
    expect(matriculaCertidaoValida('123'), isFalse);
  });

  testWidgets('CEP completa rua e bairro no cadastro do aluno', (tester) async {
    tester.view.physicalSize = const Size(1366, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(
      overrides: [
        buscarCepProvider.overrideWithValue(
          (cep) async => cep == '16700131'
              ? const EnderecoCep(
                  cep: '16700-131',
                  logradouro: 'Rua Duque de Caxias',
                  bairro: 'Jardim Dom Luiz Orione I',
                  cidade: 'Guararapes',
                  uf: 'SP',
                )
              : null,
        ),
      ],
    );
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    c.read(roteadorGestaoProvider).go('/alunos/novo');
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const AppGestaoEscolar()),
    );
    await tester.pumpAndSettle();
    final cep = find.widgetWithText(TextFormField, 'CEP');
    await tester.ensureVisible(cep);
    await tester.enterText(cep, '16700131');
    await tester.pumpAndSettle();
    expect(find.text('Rua Duque de Caxias, '), findsOneWidget);
    expect(find.text('Jardim Dom Luiz Orione I'), findsOneWidget);
    expect(find.text('Guararapes/SP'), findsOneWidget);
  });

  testWidgets('aluno sigiloso: só a própria escola e a Secretaria veem', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 860),
      rota: '/alunos/al-2/prontuario',
    );
    await _tocar(
      tester,
      find.widgetWithText(SwitchListTile, 'Aluno com dados sigilosos'),
    );
    expect(c.read(sigilososProvider), contains('al-2'));
    expect(c.read(alunosProvider).any((a) => a.id == 'al-2'), isTrue);
    c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
    expect(c.read(alunosProvider).any((a) => a.id == 'al-2'), isFalse);
    c.read(sessaoProvider.notifier).entrarComo(_escola03());
    expect(c.read(alunosProvider).any((a) => a.id == 'al-2'), isTrue);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    expect(c.read(alunosProvider).any((a) => a.id == 'al-2'), isFalse);
  });

  testWidgets('prontuário: contato, familiar, uniforme, dispensa e portal', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 860),
      rota: '/alunos/al-3/prontuario?aba=contatos',
    );
    ProntuarioAluno p() => c.read(prontuarioProvider('al-3'));

    await _tocar(tester, find.text('Adicionar'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome *'),
      'Ana Ferreira',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Telefone'),
      '(18) 99700-1122',
    );
    await _tocar(tester, find.widgetWithText(FilledButton, 'Salvar'));
    expect(p().maisContatos.single.nome, 'Ana Ferreira');

    c.read(roteadorGestaoProvider).go('/alunos/al-3/prontuario?aba=familia');
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Incluir'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome *'),
      'Rui Ferreira',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Parentesco *'),
      'Tio',
    );
    await _tocar(tester, find.widgetWithText(FilledButton, 'Incluir'));
    expect(p().familiaExtensa.single.parentesco, 'Tio');

    c.read(roteadorGestaoProvider).go('/alunos/al-3/prontuario?aba=uniforme');
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Registrar entrega'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Registrar'));
    expect(p().uniformes, hasLength(1));

    c.read(roteadorGestaoProvider).go('/alunos/al-3/prontuario?aba=dispensas');
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Nova dispensa'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Salvar dispensa'));
    expect(p().dispensas.single.disciplina, 'Educação Física');

    c.read(roteadorGestaoProvider).go('/alunos/al-1/prontuario?aba=portal');
    await tester.pumpAndSettle();
    expect(find.text('Usuário: tereza.silveira'), findsOneWidget);
    await _tocar(tester, find.widgetWithText(OutlinedButton, 'Zerar acesso'));
    await _tocar(tester, find.widgetWithText(FilledButton, 'Zerar acesso'));
    expect(c.read(prontuarioProvider('al-1')).portalUsuario, isEmpty);
  });

  test('relatório quantitativo de deficiência conta por unidade e bairro', () {
    final r = relatorioPorId('deficiencia_quantitativo')!.gerar(_dados(), null);
    expect(r.total!.last, '2');
    expect(r.linhas.where((l) => l.first == 'Bairro'), isNotEmpty);
    final n = relatorioPorId('deficiencia_nominal')!.gerar(_dados(), null);
    expect(
      n.linhas.map((l) => l.first),
      containsAll(['Enzo Gabriel Ferreira']),
    );
  });

  test(
    'turmas: coleta sem choque de sala, exclusão, remanejamento e baixa',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final turmas = c.read(turmasRedeProvider.notifier);
      TurmaEscolar nova(
        String id,
        String nome,
        String turno,
        String sala, {
        bool multi = false,
      }) => TurmaEscolar(
        id: id,
        escolaId: 'esc-01',
        nome: nome,
        etapa: Etapa.anosIniciais,
        turno: turno,
        professorRegente: '',
        qtdAlunos: 0,
        capacidade: 25,
        frequenciaMedia: 0,
        dependenciaId: sala,
        multisseriada: multi,
      );
      // a Sala 1 já tem o 1º ano A de manhã (item 499)
      expect(
        turmas.coletar(nova('x1', '4º ano A', 'Manhã', 'dep-esc-01-1')),
        isNotNull,
      );
      // a Sala 2 está livre à tarde
      expect(
        turmas.coletar(nova('x2', '5º ano B', 'Tarde', 'dep-esc-01-2')),
        isNull,
      );
      // turma com aluno não sai (item 501); a de 2027, vazia, sai
      expect(turmas.excluir('t-01-5a'), contains('aluno'));
      expect(turmas.excluir('t-01-2a-27'), isNull);

      // 26 na lista do 5º ano A, em ordem; o número é a posição
      final lista = c.read(listaDaTurmaProvider('t-01-5a'));
      expect(lista, hasLength(26));
      final ids = [for (final a in lista) a.id];
      c.read(ordemChamadaProvider.notifier).definir('t-01-5a', [
        ids.last,
        ...ids.take(25),
      ]);
      expect(c.read(listaDaTurmaProvider('t-01-5a')).first.id, ids.last);

      // remanejamento só pra mesma série, com datas (itens 463 e 464)
      final r = c.read(remanejamentosProvider.notifier);
      expect(
        r.remanejar(
          alunoId: 'al-1',
          paraTurmaId: 't-01-3b',
          saida: DateTime(2026, 5, 4),
          entrada: DateTime(2026, 5, 5),
        ),
        contains('5º ano'),
      );
      expect(
        r.remanejar(
          alunoId: 'al-1',
          paraTurmaId: 'x2',
          saida: DateTime(2026, 5, 4),
          entrada: DateTime(2026, 5, 5),
        ),
        isNull,
      );
      expect(c.read(listaDaTurmaProvider('x2')).single.id, 'al-1');
      expect(c.read(remanejamentosProvider).single.saida, DateTime(2026, 5, 4));

      // baixa por falecimento, com data (item 465)
      final m = c
          .read(matriculasRedeProvider)
          .firstWhere((x) => x.alunoId == 'al-3' && x.ativa);
      c
          .read(matriculasRedeProvider.notifier)
          .encerrar(
            m.id,
            SituacaoMatricula.falecimento,
            'Falecimento',
            data: DateTime(2026, 6, 10),
          );
      expect(
        c.read(listaDaTurmaProvider('t-01-5a')).any((a) => a.id == 'al-3'),
        isFalse,
      );
    },
  );

  test('matrícula coletiva só em turma autorizada e sem duplicar', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final turmas = c.read(turmasRedeProvider.notifier);
    final alunos = [
      for (final a in c.read(listaDaTurmaProvider('t-01-5a'))) a.id,
    ];
    expect(
      turmas.matriculaColetiva(alunos: alunos, turmaDestinoId: 't-01-2a-27'),
      0,
    );
    turmas.autorizar('t-01-2a-27', true);
    expect(
      turmas.matriculaColetiva(alunos: alunos, turmaDestinoId: 't-01-2a-27'),
      26,
    );
    // de novo: ninguém fica com duas matrículas no mesmo ano (item 477)
    expect(
      turmas.matriculaColetiva(alunos: alunos, turmaDestinoId: 't-01-2a-27'),
      0,
    );
  });

  testWidgets('autoriza turma e põe a lista em ordem alfabética pela tela', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/escolas/esc-01/turmas',
    );
    await _tocar(tester, find.text('2027'));
    await _tocar(tester, find.byType(Switch).first);
    expect(
      c
          .read(turmasRedeProvider)
          .firstWhere((t) => t.id == 't-01-2a-27')
          .autorizada,
      isTrue,
    );
    c.read(roteadorGestaoProvider).go('/turmas/t-01-2a-27');
    await tester.pumpAndSettle();
    expect(find.text('Lista provisória (em formação)'), findsOneWidget);
    await _tocar(
      tester,
      find.widgetWithText(FilledButton, 'Tornar definitiva'),
    );
    expect(find.text('Lista definitiva (período ativo)'), findsOneWidget);
  });

  test('bairros e ruas: base real e sem repetir', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(enderecosProvider.notifier);
    expect(
      c.read(enderecosProvider).bairros,
      contains('Jardim Dom Luiz Orione I'),
    );
    expect(n.novoBairro('Centro'), isFalse);
    expect(n.novoBairro('Jardim Novo Horizonte'), isTrue);
    expect(
      n.novaRua(
        const Logradouro(
          cep: '16700-000',
          nome: 'Rua Nova',
          bairro: 'Jardim Novo Horizonte',
        ),
      ),
      isTrue,
    );
  });

  test('distância em linha reta entre ruas reais de Guararapes', () {
    final d = distanciaKm(
      coordenadasRuas['Rua Duque de Caxias']!,
      coordenadasEscolas['esc-01']!,
    );
    expect(d, inInclusiveRange(0.5, 1.5));
    expect(
      distanciaKm(coordenadasEscolas['esc-09']!, coordenadasEscolas['esc-15']!),
      0,
    );
  });

  test('indicação coletiva, troca de destino e matrícula antecipada', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(indicacoesProvider.notifier);
    final alunos = [
      for (final a in c.read(listaDaTurmaProvider('t-01-5a')).take(5)) a.id,
    ];
    // quem já estava indicado só troca de destino; os outros entram
    expect(
      n.indicar(alunos: alunos, destinoEscolaId: 'esc-04', anoLetivo: 2027),
      5,
    );
    final doAno = c.read(indicacoesProvider).where((i) => i.anoLetivo == 2027);
    expect(
      doAno
          .where((i) => alunos.contains(i.alunoId))
          .every((i) => i.destinoEscolaId == 'esc-04'),
      isTrue,
    );
    expect(
      doAno.firstWhere((i) => i.alunoId == alunos.first).serieDestino,
      '6º ano',
    );
    // volta pra esc-03 e matricula no 6º ano A de 2027
    n.indicar(alunos: alunos, destinoEscolaId: 'esc-03', anoLetivo: 2027);
    final ids = [
      for (final i in c.read(indicacoesProvider))
        if (alunos.contains(i.alunoId)) i.id,
    ];
    expect(n.matricular(ids, 't-03-6a-27'), 5);
    expect(
      c
          .read(indicacoesProvider)
          .where((i) => ids.contains(i.id))
          .every((i) => i.matriculado),
      isTrue,
    );
    // depois de matriculado não troca mais de unidade
    expect(
      n.indicar(alunos: alunos, destinoEscolaId: 'esc-04', anoLetivo: 2027),
      0,
    );
  });

  test('complementar não pode ser no turno da turma regular', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(complementaresProvider.notifier);
    MatriculaComplementar m(String turno) => MatriculaComplementar(
      id: 'x-$turno',
      alunoId: 'al-1',
      tipo: TipoComplementar.recuperacao,
      turno: turno,
      descricao: '',
      anoLetivo: 2026,
    );
    expect(n.matricular(m('Manhã')), contains('turma regular'));
    expect(n.matricular(m('Tarde')), isNull);
    expect(n.matricular(m('Tarde')), contains('já tem'));
  });

  testWidgets('nova matrícula avisa que o aluno já tem cadastro', (
    tester,
  ) async {
    await _abrir(tester, tamanho: const Size(1366, 900), rota: '/alunos/novo');
    expect(find.text('Este aluno já tem cadastro na rede'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome completo *'),
      'Lucas Gabriel Silveira',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Data de nascimento *'),
      '14052015',
    );
    await tester.pumpAndSettle();
    expect(find.text('Este aluno já tem cadastro na rede'), findsOneWidget);
  });

  test('fila: prioridade legal, pontos, idade e inscrição; só validadas', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final f = fila(
      c.read(listaEsperaProvider),
      'esc-07',
      'Maternal I',
      c.read(criteriosVagaProvider),
    );
    // le-2 tem deficiência (prioridade 1); le-1 CadÚnico (20) antes de le-3
    // (10); le-8 veio do portal e ainda não foi validada
    expect([for (final i in f) i.id], ['le-2', 'le-1', 'le-3']);
    c.read(listaEsperaProvider.notifier).validar('le-8', true);
    expect(
      fila(
        c.read(listaEsperaProvider),
        'esc-07',
        'Maternal I',
        c.read(criteriosVagaProvider),
      ),
      hasLength(4),
    );
  });

  test('compatibilização chama pela ordem e a unidade homologa', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(listaEsperaProvider.notifier);
    final chamadas = n.compatibilizar();
    expect(
      chamadas.map((x) => x.inscricaoId),
      containsAll(['le-2', 'le-1', 'le-5', 'le-6']),
    );
    expect(n.avisos.length, chamadas.length);
    expect(n.de('le-2')!.situacao, SituacaoEspera.chamado);
    // sem vaga sobrando, rodar de novo não chama ninguém a mais
    expect(n.compatibilizar().where((x) => x.escolaId == 'esc-07'), isEmpty);

    final antes = c.read(alunosRedeProvider).length;
    expect(n.homologar('le-2', 'esc-07'), isNull);
    expect(c.read(alunosRedeProvider).length, antes + 1);
    expect(n.de('le-2')!.situacao, SituacaoEspera.matriculado);
    expect(c.read(matriculasRedeProvider).last.origem, 'Lista de espera');
  });

  test('inscrição: série pela idade e sem repetir criança', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(listaEsperaProvider.notifier);
    expect(n.serieDaIdade(DateTime(2021, 10, 4)), 'Pré I');
    expect(n.serieDaIdade(DateTime(2023, 6, 12)), 'Maternal I');
    expect(n.serieDaIdade(DateTime(2021, 3, 31)), 'Pré II');
    final dup = n.de('le-1')!;
    expect(n.inscrever(dup), contains('já está'));
  });

  testWidgets('portal público abre sem login e mostra só o número', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/inscricao-vagas',
      logado: false,
    );
    c.read(roteadorGestaoProvider).go('/inscricao-vagas');
    await tester.pumpAndSettle();
    expect(find.text('Lista de espera — Guararapes'), findsOneWidget);
    await _tocar(tester, find.text('Lista pública'));
    expect(find.textContaining('Inscrição 2026'), findsWidgets);
    expect(find.text('Helena Silva Santos'), findsNothing);
  });

  UsuarioGestao professora() => usuarioProfessorDemo(
    professoresDemo.firstWhere((p) => p.id == 'prof-01'),
    escola: 'EMEB Dr. Antônio Pinto de Oliveira',
  );

  test('diário: média ponderada + somadas, faltas e sugestão final', () {
    const d = DiarioDados(
      avaliacoes: [
        AvaliacaoDiario(
          id: 'p',
          turmaId: 't',
          disciplina: 'Matemática',
          bimestre: 1,
          sigla: 'P',
          nome: 'Prova',
          tipo: TipoAvaliacao.calculada,
          peso: 2,
        ),
        AvaliacaoDiario(
          id: 'tr',
          turmaId: 't',
          disciplina: 'Matemática',
          bimestre: 1,
          sigla: 'T',
          nome: 'Trabalho',
          tipo: TipoAvaliacao.calculada,
          peso: 1,
        ),
        AvaliacaoDiario(
          id: 'pe',
          turmaId: 't',
          disciplina: 'Matemática',
          bimestre: 1,
          sigla: 'PE',
          nome: 'Participação',
          tipo: TipoAvaliacao.somada,
          peso: 0,
        ),
      ],
      notas: {
        'p': {'a': 6},
        'tr': {'a': 9},
        'pe': {'a': .5},
      },
      faltas: {
        't': {
          '2026-03-02': {'a'},
          '2026-03-03': {'a'},
          '2026-04-01': {'a'},
        },
      },
    );
    // (6×2 + 9)/3 = 7 + 0,5
    expect(mediaBimestre(d, 't', 'Matemática', 1, 'a'), 7.5);
    expect(
      faltasNoPeriodo(d, 't', 'a', DateTime(2026, 3), DateTime(2026, 3, 31)),
      2,
    );
    expect(
      sugestaoFinal(
        frequencia: 70,
        minimoFrequencia: 75,
        mediaAnual: 9,
        mediaMinima: 5,
      ),
      RendimentoFinal.retidoFrequencia,
    );
    expect(
      sugestaoFinal(
        frequencia: 90,
        minimoFrequencia: 75,
        mediaAnual: 4,
        mediaMinima: 5,
      ),
      RendimentoFinal.retidoRendimento,
    );
    expect(
      sugestaoFinal(
        frequencia: 90,
        minimoFrequencia: 75,
        mediaAnual: 7,
        mediaMinima: 5,
      ),
      RendimentoFinal.promovido,
    );
  });

  testWidgets('professora só vê o diário das turmas dela', (tester) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/diario',
      usuario: professora(),
    );
    expect(c.read(turmasDoDiarioProvider).map((t) => t.id), ['t-01-5a']);
    expect(find.text('Meu diário de classe'), findsOneWidget);
    // fora do diário volta pro diário
    c.read(roteadorGestaoProvider).go('/financeiro');
    await tester.pumpAndSettle();
    expect(c.read(roteadorGestaoProvider).state.uri.path, '/diario');
    c.read(roteadorGestaoProvider).go('/diario/t-03-7a');
    await tester.pumpAndSettle();
    expect(find.text('Você não tem acesso a esta turma'), findsOneWidget);
  });

  testWidgets('chamada em lote e bloqueio depois da validação', (tester) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/diario/t-01-5a',
      usuario: professora(),
    );
    await _tocar(tester, find.text('Todos ausentes'));
    await _tocar(tester, find.text('Salvar chamada'));
    final d = c.read(diarioProvider);
    final ultimo = d.chamadas['t-01-5a']!.reduce(
      (a, b) => a.compareTo(b) > 0 ? a : b,
    );
    expect(d.faltas['t-01-5a']![ultimo], hasLength(26));
    // 1º bimestre já validado pela coordenação: só leitura pra professora
    await _tocar(tester, find.text('1º bimestre'));
    expect(find.textContaining('validado pela gestão'), findsOneWidget);
  });

  test('coordenação comenta e valida; professor vê', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(usuarioCoordenacaoDemo(escolasDemo.first));
    final n = c.read(diarioProvider.notifier);
    n.comentar('t-01-5a', 3, 'Faltam as notas de Ciências.');
    n.validar('t-01-5a', 3, true);
    final s = c.read(diarioProvider).situacoes['t-01-5a|3']!;
    expect(s.comentarios.last.autor, 'Coordenação pedagógica');
    expect(s.validado, isTrue);
  });

  test(
    'PEI: professor salva, coordenação e supervisão validam em duas camadas',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(peiProvider.notifier);
      final enzo = c.read(alunosRedeProvider).firstWhere((a) => a.id == 'al-3');
      final turma = c
          .read(turmasRedeProvider)
          .firstWhere((t) => t.id == 't-01-5a');
      expect(elegivelPei(enzo), isTrue);

      c.read(sessaoProvider.notifier).entrarComo(professora());
      String? salvar(Map<String, String> campos) => n.salvar(
        tipo: TipoPei.planejamento,
        aluno: enzo,
        turma: turma,
        disciplina: 'Polivalente',
        periodo: 4,
        matricula: '2026.0157',
        campos: campos,
      );
      expect(salvar({'Objetivos': 'Ler frases curtas'}), isNull);
      expect(salvar({'Objetivos': 'Ler frases curtas com apoio'}), isNull);
      // um só registro por contexto
      final r = c
          .read(peiProvider)
          .where((x) => x.tipo == TipoPei.planejamento && x.periodo == 4)
          .toList();
      expect(r, hasLength(1));
      expect(r.single.historico.map((e) => e.acao), ['Criou', 'Atualizou']);

      // supervisão não age antes da coordenação
      c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
      expect(
        n.supervisionar(r.single.id, StatusPei.aprovado),
        contains('coordenação'),
      );

      c
          .read(sessaoProvider.notifier)
          .entrarComo(usuarioCoordenacaoDemo(escolasDemo.first));
      expect(
        n.coordenar(r.single.id, StatusPei.recusado),
        contains('obrigatório'),
      );
      expect(
        n.coordenar(
          r.single.id,
          StatusPei.recusado,
          comentario: 'Incluir recursos',
        ),
        isNull,
      );
      expect(n.de(r.single.id)!.editavelPeloProfessor, isTrue);

      c.read(sessaoProvider.notifier).entrarComo(professora());
      expect(n.reenviar(r.single.id), isNull);
      expect(n.de(r.single.id)!.coordenacao.status, StatusPei.pendente);

      c
          .read(sessaoProvider.notifier)
          .entrarComo(usuarioCoordenacaoDemo(escolasDemo.first));
      expect(n.coordenar(r.single.id, StatusPei.aprovado), isNull);
      expect(n.de(r.single.id)!.editavelPeloProfessor, isFalse);
      expect(n.de(r.single.id)!.pendenteSupervisao, isTrue);

      c.read(sessaoProvider.notifier).entrarComo(professora());
      expect(
        salvar({'Objetivos': 'mudança tardia'}),
        contains('não pode ser editado'),
      );

      c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
      expect(
        n.supervisionar(r.single.id, StatusPei.invalidado),
        contains('obrigatório'),
      );
      expect(n.supervisionar(r.single.id, StatusPei.aprovado), isNull);
      final h = n.de(r.single.id)!.historico;
      expect(h.last.usuario, 'Supervisão de Ensino');
    },
  );

  testWidgets('professora abre o PEI do aluno elegível', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/pei',
      usuario: professora(),
    );
    expect(find.text('Enzo Gabriel Ferreira'), findsOneWidget);
    await _tocar(tester, find.text('Enzo Gabriel Ferreira'));
    expect(find.textContaining('PEI — Planejamento'), findsOneWidget);
    expect(find.text('Objetivos'), findsOneWidget);
  });

  test(
    'projeção do quadro: envia, indefere, reenvia, defere e cria turmas',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(quadroProvider.notifier);
      final esc3 = escolasDemo.firstWhere((e) => e.id == 'esc-03');
      c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc3));
      expect(n.finalizar('esc-03', 2027), contains('ao menos'));
      n.linha(
        'esc-03',
        2027,
        const LinhaProjecao(
          id: 'x',
          serie: '6º ano',
          etapa: Etapa.anosFinais,
          letra: 'B',
          turno: 'Tarde',
          alunosPrevistos: 30,
          dependenciaId: 'dep-esc-03-2',
        ),
      );
      expect(n.finalizar('esc-03', 2027), isNull);
      // enviada: bloqueia alteração
      expect(
        n.linha(
          'esc-03',
          2027,
          const LinhaProjecao(
            id: 'y',
            serie: '7º ano',
            etapa: Etapa.anosFinais,
            letra: 'A',
            turno: 'Manhã',
            alunosPrevistos: 30,
            dependenciaId: 'dep-esc-03-1',
          ),
        ),
        isNotNull,
      );

      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      expect(n.analisar('esc-03', 2027, deferir: false), contains('motivo'));
      expect(
        n.analisar('esc-03', 2027, deferir: false, observacao: 'Rever a sala'),
        isNull,
      );
      expect(n.finalizar('esc-03', 2027), isNull);
      expect(n.analisar('esc-03', 2027, deferir: true), isNull);
      expect(n.criarTurmas('esc-03', 2027), 1);
      final nova = c
          .read(turmasRedeProvider)
          .firstWhere((t) => t.id == 't-esc-03-2027-x');
      expect(nova.autorizada, isTrue);
      expect(n.criarTurmas('esc-03', 2027), 0);
    },
  );

  /// Próximo dia útil sem feriado, daqui a [dias] dias.
  DateTime util(int dias, int h) {
    var d = DateTime.now().add(Duration(days: dias));
    final f = feriadosGuararapes(d.year);
    while (d.weekday > 5 ||
        f.any((x) => x.month == d.month && x.day == d.day)) {
      d = d.add(const Duration(days: 1));
    }
    return DateTime(d.year, d.month, d.day, h);
  }

  /// Início de uma série semanal de [vezes] dias úteis sem feriado.
  DateTime utilSerie(int dias, int h, int vezes) {
    var n = dias;
    var d = util(n, h);
    bool livre(DateTime x) =>
        [for (var k = 0; k < vezes; k++) x.add(Duration(days: 7 * k))].every(
          (y) =>
              !feriadosGuararapes(y.year)
                  .any((f) => f.month == y.month && f.day == y.day),
        );
    while (!livre(d)) {
      d = util(++n, h);
    }
    return d;
  }

  Reserva pedido(
    String id,
    DateTime ini, {
    int horas = 2,
    int part = 20,
    String esp = 'esp-form',
    bool comunidade = false,
    String cpf = '',
  }) => Reserva(
    id: id,
    espacoId: esp,
    titulo: 'Teste $id',
    motivo: '',
    inicio: ini,
    fim: ini.add(Duration(hours: horas)),
    participantes: part,
    solicitante: 'Equipe da Secretaria',
    comunidade: comunidade,
    cpf: cpf,
  );

  test('espaços: validações antes de criar e aprovar', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final e = c.read(espacosProvider);
    final agora = DateTime.now();
    expect(validarReserva(e, pedido('a', util(5, 9)), agora: agora), isEmpty);
    expect(
      validarReserva(e, pedido('b', util(5, 9), part: 41), agora: agora).join(),
      contains('capacidade'),
    );
    expect(
      validarReserva(
        e,
        pedido('c', DateTime.now().add(const Duration(hours: 2))),
        agora: agora,
      ).join(),
      contains('Antecedência mínima'),
    );
    expect(
      validarReserva(
        e,
        pedido('d', util(5, 9), horas: 10),
        agora: agora,
      ).join(),
      contains('Duração máxima'),
    );
    expect(
      validarReserva(e, pedido('e', util(5, 5)), agora: agora).join(),
      contains('horário de funcionamento'),
    );
    // o 1º de maio é feriado todo ano
    final maio = DateTime(agora.year + (agora.month >= 5 ? 1 : 0), 5, 1, 9);
    expect(
      validarReserva(
        e,
        pedido('f', maio),
        agora: agora.subtract(const Duration(days: 400)),
      ).join(),
      contains('Feriado'),
    );
    // conflito com aprovada
    final aprovada = e.reservas.firstWhere((r) => r.id == 'rs-1');
    expect(
      validarReserva(
        e,
        pedido('g', aprovada.inicio, esp: 'esp-aud'),
        agora: agora,
      ).join(),
      contains('Conflita'),
    );
  });

  test(
    'espaços: série recorrente, aprovação, check-in, no-show e auditoria',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      final n = c.read(espacosProvider.notifier);
      expect(
        n.solicitar(
          pedido('x', utilSerie(3, 14, 4)),
          recorrencia: Recorrencia.semanal,
          vezes: 4,
        ),
        isEmpty,
      );
      final serie = c
          .read(espacosProvider)
          .reservas
          .where((r) => r.titulo == 'Teste x')
          .toList();
      expect(serie, hasLength(4));
      expect(serie.map((r) => r.serieId).toSet(), hasLength(1));
      expect(n.lote(serie.first.serieId!, aprovar: true), 4);
      // nova série em cima da aprovada: barra tudo
      expect(n.solicitar(pedido('y', serie.first.inicio)), isNotEmpty);

      expect(n.rejeitar('rs-2', ''), contains('Justificativa'));
      expect(n.rejeitar('rs-2', 'Sala em reforma'), isNull);
      expect(n.checkin(serie.first.id), isNull);
      expect(n.reserva(serie.first.id)!.status, StatusReserva.concluida);
      expect(n.noShow(serie[1].id), isNull);
      expect(
        n.reserva(serie[1].id)!.historico.map((h) => h.acao),
        contains('Marcou no-show'),
      );

      // patrimônio: aloca e recolhe com movimentação
      expect(n.alocar('it-5', serie[2].id), isNull);
      expect(n.alocar('it-5', serie[3].id), contains('já alocado'));
      n.recolher('it-5');
      expect(c.read(espacosProvider).movimentos.map((m) => m.alocacao), [
        true,
        false,
      ]);
      expect(
        c.read(espacosProvider).auditoria.where((a) => a.tabela == 'reservas'),
        isNotEmpty,
      );
    },
  );

  test('comunidade: CPF e e-mail validados e limite por CPF', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(
      validarSolicitante(
        nome: 'Ana',
        cpf: '529.982.247-25',
        telefone: '(18) 99700-1122',
        email: 'a@b.com',
      ),
      contains('nome completo'),
    );
    expect(
      validarSolicitante(
        nome: 'Ana Souza',
        cpf: '111.111.111-11',
        telefone: '(18) 99700-1122',
        email: 'a@b.com',
      ),
      contains('CPF'),
    );
    expect(
      validarSolicitante(
        nome: 'Ana Souza',
        cpf: '529.982.247-25',
        telefone: '(18) 99700-1122',
        email: 'ab.com',
      ),
      contains('E-mail'),
    );
    expect(
      validarSolicitante(
        nome: 'Ana Souza',
        cpf: '529.982.247-25',
        telefone: '(18) 99700-1122',
        email: 'a@b.com',
      ),
      isNull,
    );
    final n = c.read(espacosProvider.notifier);
    for (var i = 0; i < 3; i++) {
      expect(
        n.solicitar(
          pedido(
            'c$i',
            util(10 + i * 7, 9),
            comunidade: true,
            cpf: '52998224725',
          ),
        ),
        isEmpty,
      );
    }
    expect(
      n
          .solicitar(
            pedido('c9', util(40, 9), comunidade: true, cpf: '52998224725'),
          )
          .join(),
      contains('Limite'),
    );
  });

  testWidgets('área pública abre sem login e esconde o pedido da comunidade', (
    tester,
  ) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/espacos-publico',
      logado: false,
    );
    c.read(roteadorGestaoProvider).go('/espacos-publico');
    await tester.pumpAndSettle();
    expect(find.text('Espaços da Educação — Guararapes'), findsOneWidget);
    expect(find.text('Pedir um espaço (comunidade)'), findsNothing);
    c
        .read(espacosProvider.notifier)
        .configurar(c.read(espacosProvider).config.copiar(comunitario: true));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Pedir um espaço (comunidade)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pedir um espaço (comunidade)'), findsOneWidget);
  });

  test('almoxarifado: código único, categoria em uso e lote obrigatório', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final n = c.read(almoxProvider.notifier);
    final e = c.read(almoxProvider);
    expect(n.excluirCategoria('c1'), isNotNull);
    final p1 = e.produto('p1')!;
    expect(
      n.salvarProduto(
        Produto(
          id: 'px',
          codigo: p1.codigo,
          nome: 'X',
          categoriaId: 'c1',
          unidade: 'un',
        ),
      ),
      isNotNull,
    );
    expect(e.proximoCodigo(), isNot(p1.codigo));
    final comValidade = e.produtos.firstWhere(
      (p) => p.validade == TipoValidade.obrigatoria,
    );
    expect(n.loteDeEntrada(comValidade), isNotNull);
    final antes = c.read(almoxProvider).saldo(central, 'p1');
    expect(
      n.movimentar(
        local: central,
        produtoId: 'p1',
        quantidade: 10,
        tipo: TipoMovimento.compra,
        lote: n.lotePara(p1),
      ),
      isNull,
    );
    expect(c.read(almoxProvider).saldo(central, 'p1'), antes + 10);
    // não deixa o estoque negativo
    expect(
      n.movimentar(
        local: central,
        produtoId: 'p1',
        quantidade: antes + 999,
        tipo: TipoMovimento.perda,
        lote: n.lotePara(p1),
      ),
      isNotNull,
    );
  });

  test('almoxarifado: estorno com justificativa, uma vez e só pelo perfil autorizado', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final n = c.read(almoxProvider.notifier);
    final p1 = c.read(almoxProvider).produto('p1')!;
    n.movimentar(
      local: central,
      produtoId: 'p1',
      quantidade: 5,
      tipo: TipoMovimento.doacao,
      lote: n.lotePara(p1),
    );
    final m = c.read(almoxProvider).movimentos.last;
    final saldo = c.read(almoxProvider).saldo(central, 'p1');
    expect(n.estornar(m.id, ''), contains('Justificativa'));
    expect(n.estornar(m.id, 'Lançado em dobro'), isNull);
    expect(c.read(almoxProvider).saldo(central, 'p1'), saldo - 5);
    expect(n.estornar(m.id, 'de novo'), contains('já estornada'));
    final est = c.read(almoxProvider).movimentos.last;
    expect(est.tipo, TipoMovimento.estorno);
    expect(n.estornar(est.id, 'x'), contains('estorno'));
    expect(c.read(almoxProvider).auditoria, isNotEmpty);
    final esc01 = escolasDemo.firstWhere((e) => e.id == 'esc-01');
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
    n.movimentar(
      local: 'esc-01',
      produtoId: 'p1',
      quantidade: 1,
      tipo: TipoMovimento.ajusteEntrada,
      lote: n.lotePara(p1),
    );
    expect(
      n.estornar(c.read(almoxProvider).movimentos.last.id, 'x'),
      contains('perfil'),
    );
  });

  test(
    'almoxarifado: fluxo da solicitação com envio, duas etapas e divergência',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(almoxProvider.notifier);
      final esc01 = escolasDemo.firstWhere((e) => e.id == 'esc-01');
      c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
      expect(
        n.solicitar('esc-01', 'Teste', const [
          ItemSolicitacao(produtoId: 'p1', solicitado: 4),
          ItemSolicitacao(produtoId: 'p4', solicitado: 2),
        ]),
        isNull,
      );
      final id = c.read(almoxProvider).solicitacoes.last.id;
      expect(
        c.read(almoxProvider).avisos.where((a) => a.para == 'sme'),
        isNotEmpty,
      );

      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      expect(n.enviar(id), isNotNull); // antes de atender, não envia
      expect(n.negar(id, ''), isNotNull);
      expect(n.emAnalise(id), isNull);
      expect(n.atender(id, aprovados: {'p1': 3, 'p4': 2}), isNull);
      expect(n.sol(id)!.status, StatusSolicitacaoMaterial.atendidaParcial);
      final central0 = c.read(almoxProvider).saldo(central, 'p1');
      expect(n.enviar(id), isNull);
      expect(c.read(almoxProvider).saldo(central, 'p1'), central0 - 3);
      n.configurar(c.read(almoxProvider).config.copiar(duasEtapas: {'esc-01'}));

      c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
      final escola0 = c.read(almoxProvider).saldo('esc-01', 'p1');
      expect(
        n.conferir(id, conferente: 'Ana', recebidos: const {}),
        contains('recebimento físico'),
      );
      expect(n.receberFisico(id, 'Ana Souza', '529.982.247-25'), isNull);
      expect(
        c.read(almoxProvider).saldo('esc-01', 'p1'),
        escola0,
      ); // ainda não credita
      expect(
        n.conferir(id, conferente: 'José', recebidos: const {'p1': 2}),
        contains('justificativa'),
      );
      expect(
        n.conferir(
          id,
          conferente: 'José',
          recebidos: const {'p1': 2},
          observacao: 'Uma resma molhada',
        ),
        isNull,
      );
      expect(c.read(almoxProvider).saldo('esc-01', 'p1'), escola0 + 2);
      expect(n.sol(id)!.status, StatusSolicitacaoMaterial.recebida);
      expect(n.cancelar(id), isNotNull); // recebida não aceita mais ação
      expect(
        c
            .read(almoxProvider)
            .avisos
            .where((a) => a.texto.contains('divergência')),
        isNotEmpty,
      );
    },
  );

  test(
    'almoxarifado: período bloqueia pedido e o inteligente gera sugestões',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      final n = c.read(almoxProvider.notifier);
      final ontem = DateTime.now().subtract(const Duration(days: 10));
      n.configurar(
        c
            .read(almoxProvider)
            .config
            .copiar(
              periodoInicio: ontem.subtract(const Duration(days: 5)),
              periodoFim: ontem,
            ),
      );
      expect(
        n.solicitar('esc-01', 'x', const [
          ItemSolicitacao(produtoId: 'p1', solicitado: 1),
        ]),
        contains('período'),
      );
      final ia = analisar(c.read(almoxProvider), c.read(hojeGestaoProvider));
      expect(ia.values.map((x) => x.classe).toSet(), containsAll(['A', 'C']));
      expect(ia.values.every((x) => x.pontoPedido >= x.seguranca), isTrue);
      n.configurar(
        c.read(almoxProvider).config.copiar(estoqueInteligente: true),
      );
      final qtd = n.gerarSugestoes();
      expect(qtd, greaterThanOrEqualTo(0));
      if (qtd > 0) {
        final s = c.read(almoxProvider).sugestoes.first;
        expect(n.decidirSugestao(s.id, StatusSugestao.rejeitada), isNotNull);
        expect(n.decidirSugestao(s.id, StatusSugestao.aprovada), isNull);
      }
    },
  );

  test('kanban: cada perfil só move para os status permitidos', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final e = c.read(almoxProvider);
    final pendente = e.solicitacoes.firstWhere((x) => x.id == 'sm-1');
    final enviada = e.solicitacoes.firstWhere((x) => x.id == 'sm-2');
    final esc = usuarioEscolaDemo(
      escolasDemo.firstWhere((x) => x.id == 'esc-01'),
    );
    expect(
      destinosMaterial(usuarioDemoGestao, pendente),
      contains(StatusSolicitacaoMaterial.analise),
    );
    expect(destinosMaterial(esc, pendente), {
      StatusSolicitacaoMaterial.cancelada,
    });
    expect(destinosMaterial(usuarioDemoGestao, enviada), isEmpty);
    expect(destinosMaterial(esc, enviada), {
      StatusSolicitacaoMaterial.recebida,
    });

    final infra = c
        .read(solicitacoesRedeProvider)
        .firstWhere((x) => x.status == StatusSolicitacao.enviada);
    expect(
      destinosSolicitacao(daRede: true, secretario: true, s: infra),
      contains(StatusSolicitacao.aprovada),
    );
    expect(
      destinosSolicitacao(daRede: true, secretario: false, s: infra),
      isNot(contains(StatusSolicitacao.aprovada)),
    );
    expect(
      destinosSolicitacao(daRede: false, secretario: false, s: infra),
      isEmpty,
    );
  });

  testWidgets(
    'kanban do almoxarifado: arrastar e "Mover para" mudam o status',
    (tester) async {
      final c = await _abrir(
        tester,
        tamanho: const Size(1366, 1000),
        rota: '/almoxarifado?aba=solicitacoes',
      );
      expect(find.byType(QuadroKanban<SolicitacaoMaterial>), findsOneWidget);
      // arrasta a 2026/0041 (pendente) para "Em análise"
      final g = await tester.startGesture(
        tester.getCenter(find.text('2026/0041')),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await g.moveBy(const Offset(40, 0));
      await tester.pump();
      await g.moveTo(tester.getCenter(find.text('Em análise').last));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(
        c
            .read(almoxProvider)
            .solicitacoes
            .firstWhere((x) => x.id == 'sm-1')
            .status,
        StatusSolicitacaoMaterial.analise,
      );
      // pelo menu: atender total
      await tester.tap(find.byTooltip('Mover para').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mover para Atendida total'));
      await tester.pumpAndSettle();
      expect(
        c
            .read(almoxProvider)
            .solicitacoes
            .firstWhere((x) => x.id == 'sm-1')
            .status,
        StatusSolicitacaoMaterial.atendidaTotal,
      );
    },
  );

  test('qualidade: nota sem N/A e faixas de fatura do modelo paulista', () {
    final n = calcularNota({
      'a': Conceito.otimo,
      'b': Conceito.bom,
      'c': Conceito.na,
      'd': Conceito.ruim,
    });
    expect(n.total, 3);
    expect(n.soma, 210);
    expect(n.nota, 70);
    expect(percentualFatura(100), 100);
    expect(percentualFatura(90), 100);
    expect(percentualFatura(89.9), 90);
    expect(percentualFatura(70), 90);
    expect(percentualFatura(69.9), 80);
    expect(percentualFatura(60), 80);
    expect(percentualFatura(59), 65);
    expect(percentualFatura(50), 65);
    expect(percentualFatura(49.9), 50);
  });

  test('qualidade: período único, regra individual prevalece e histórico', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final n = c.read(qualidadeProvider.notifier);
    final ano = DateTime.now().year + 1;
    expect(n.criarPeriodo(ano, 3, DateTime(ano, 4, 10)), isNull);
    expect(n.criarPeriodo(ano, 3, DateTime(ano, 4, 12)), contains('Já existe'));
    final id = 'pq-$ano-03';
    n.abrirFechar(id, false);
    final agora = DateTime(ano, 4, 1);
    expect(
      c.read(qualidadeProvider).bloqueio(id, 'esc-01', agora),
      contains('fechado'),
    );
    n.regraEscola(id, 'esc-01', aberto: true, limite: DateTime(ano, 4, 20));
    expect(c.read(qualidadeProvider).bloqueio(id, 'esc-01', agora), isNull);
    expect(
      c.read(qualidadeProvider).bloqueio(id, 'esc-01', DateTime(ano, 4, 21)),
      contains('limite'),
    );
    expect(
      c.read(qualidadeProvider).bloqueio(id, 'esc-03', agora),
      contains('fechado'),
    );
    n.removerRegra(id, 'esc-01');
    expect(
      c.read(qualidadeProvider).bloqueio(id, 'esc-01', agora),
      contains('fechado'),
    );
    final h = c
        .read(qualidadeProvider)
        .historico
        .where((x) => x.periodoId == id)
        .toList();
    expect(
      h.map((x) => x.acao),
      containsAll([
        'Criou o período',
        'Fechou o período',
        'Regra individual da escola',
      ]),
    );
    final regra = h.firstWhere((x) => x.acao == 'Regra individual da escola');
    expect(
      (regra.antes, regra.depois, regra.limiteAntes, regra.limiteDepois),
      ('fechado', 'aberto', DateTime(ano, 4, 10), DateTime(ano, 4, 20)),
    );
    // escola não liberada fica de fora
    n.liberar('esc-01', false);
    expect(
      c.read(qualidadeProvider).bloqueio(id, 'esc-01', agora),
      contains('não liberada'),
    );
    expect(
      c.read(qualidadeProvider).liberacoes['esc-01']!.por.nome,
      usuarioDemoGestao.nome,
    );
  });

  test('qualidade: rascunho, mínimo, finalização, bloqueio e estorno', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-03')),
        );
    final n = c.read(qualidadeProvider.notifier);
    final aberto = c
        .read(qualidadeProvider)
        .periodos
        .firstWhere((p) => p.aberto)
        .id;
    expect(c.read(qualidadeProvider).avaliacao(aberto, 'esc-03'), isNull);
    final poucos = {
      for (var j = 0; j < 5; j++) chaveItem('amb', j): Conceito.otimo,
    };
    expect(n.salvarRascunho(aberto, 'esc-03', poucos), isNull);
    expect(
      c.read(qualidadeProvider).avaliacao(aberto, 'esc-03')!.status,
      StatusAvaliacao.rascunho,
    );
    expect(n.finalizar(aberto, 'esc-03', poucos), contains('ao menos'));
    expect(
      n.salvarRascunho(aberto, 'esc-03', {'xyz#0': Conceito.bom}),
      contains('catálogo'),
    );
    final resp = {
      for (var j = 0; j < 19; j++) chaveItem('amb', j): Conceito.otimo,
      for (var j = 0; j < 6; j++) chaveItem('san', j): Conceito.regular,
      chaveItem('san', 7): Conceito.na,
    };
    expect(n.finalizar(aberto, 'esc-03', resp), isNull);
    final a = c.read(qualidadeProvider).avaliacao(aberto, 'esc-03')!;
    expect(a.status, StatusAvaliacao.finalizada);
    expect(a.totalItens, 25);
    expect(a.nota, (19 * 100 + 6 * 50) / 25);
    expect(a.percentualFatura, 90);
    expect(n.salvarRascunho(aberto, 'esc-03', resp), contains('finalizada'));

    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    n.abrirFechar(aberto, false);
    expect(n.estornar(a.id, null), contains('motivo'));
    expect(
      n.estornar(
        a.id,
        MotivoEstorno.erroPreenchimento,
        observacao: 'item duplicado',
      ),
      isNull,
    );
    final e = c.read(qualidadeProvider);
    final b = e.avaliacao(aberto, 'esc-03')!;
    expect(b.id, a.id);
    expect(b.respostas, isEmpty);
    expect(
      (
        b.status,
        b.nota,
        b.somaPontos,
        b.totalItens,
        b.percentualFatura,
        b.observacao,
      ),
      (StatusAvaliacao.rascunho, 0.0, 0, 0, 0.0, ''),
    );
    expect(e.periodo(aberto)!.aberto, isFalse); // estorno não reabre
    expect(e.historico.last.motivo, contains('item duplicado'));
    expect(n.estornar(a.id, MotivoEstorno.outro), contains('finalizada'));
    expect(e.bloqueio(aberto, 'esc-03', DateTime.now()), isNotNull);
  });

  testWidgets('escola preenche o questionário pela tela', (tester) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/qualidade',
      usuario: _escola03(),
    );
    expect(find.text('Preencher'), findsWidgets);
    final aberto = c
        .read(qualidadeProvider)
        .periodos
        .firstWhere((p) => p.aberto)
        .id;
    c.read(roteadorGestaoProvider).go('/qualidade/avaliar/$aberto');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Ótimo').first);
    await tester.pump();
    await tester.ensureVisible(find.text('Salvar rascunho'));
    await tester.tap(find.text('Salvar rascunho'));
    await tester.pumpAndSettle();
    expect(
      c.read(qualidadeProvider).avaliacao(aberto, 'esc-03')!.respostas.values,
      [Conceito.otimo],
    );
  });

  UsuarioGestao debora() => usuarioProfessorDemo(
    professoresDemo.firstWhere((p) => p.id == 'prof-10'),
    escola: 'EMEB Luzia Deangelo Sanches',
  );
  final esc13 = escolasDemo.firstWhere((e) => e.id == 'esc-13');

  test('portfólio: série pela data de nascimento e regras por série', () {
    const ano = 2026;
    final pre1 = alunosInfantisDemo
        .take(9)
        .map((a) => serieReal(a, ano, mapaSeriesPadrao))
        .toSet();
    final pre2 = alunosInfantisDemo
        .skip(9)
        .map((a) => serieReal(a, ano, mapaSeriesPadrao))
        .toSet();
    expect(pre1, {SeriePortfolio.e1});
    expect(pre2, {SeriePortfolio.e2});
    expect(
      [for (final s in SeriePortfolio.values) (s.producoes(1), s.producoes(2))],
      [(1, 1), (1, 2), (2, 2), (2, 2)],
    );
    expect(limiteImagem(SeriePortfolio.m1, TipoImagem.grafismo, 1), 1);
    expect(limiteImagem(SeriePortfolio.e1, TipoImagem.grafismo, 1), 0);
    expect(limiteImagem(SeriePortfolio.e1, TipoImagem.escritaNome, 2), 1);
    expect(limiteImagem(SeriePortfolio.e2, TipoImagem.sondagem, 1), 1);
    expect(limiteImagem(SeriePortfolio.e2, TipoImagem.sondagem, 2), 1);
    expect(limiteImagem(SeriePortfolio.e1, TipoImagem.sondagem, 1), 0);
  });

  test('portfólio: docente → coordenação → direção → responsável', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(portfolioProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year;
    final sem = c
        .read(alunosRedeProvider)
        .firstWhere(
          (a) =>
              a.turmaId == 't-13-pI' &&
              serieReal(a, ano, mapaSeriesPadrao) != null &&
              c.read(portfolioProvider).doAluno(a.id, 't-13-pI', ano) == null,
        );
    // só o docente da turma cria
    c.read(sessaoProvider.notifier).entrarComo(usuarioCoordenacaoDemo(esc13));
    expect(n.abrir(sem.id, 't-13-pI'), contains('docente'));
    c.read(sessaoProvider.notifier).entrarComo(debora());
    final antes = c.read(portfolioProvider).portfolios.length;
    expect(n.abrir(sem.id, 't-13-pI'), isNull);
    expect(n.abrir(sem.id, 't-13-pI'), isNull);
    expect(c.read(portfolioProvider).portfolios.length, antes + 1);
    final id = c.read(portfolioProvider).doAluno(sem.id, 't-13-pI', ano)!.id;
    final serie = c.read(portfolioProvider).porId(id)!.serie;

    expect(
      n.salvarSemestre(
        id,
        1,
        diasLetivos: 100,
        faltas: 3,
        relatorio: 'x',
        campos: {'eu', 'corpo', 'tracos', 'escuta'},
      ),
      contains('No máximo'),
    );
    expect(
      n.salvarSemestre(
        id,
        1,
        diasLetivos: 10,
        faltas: 30,
        relatorio: 'x',
        campos: {'eu'},
      ),
      contains('Faltas'),
    );
    expect(
      n.adicionarImagem(
        id,
        1,
        serie == SeriePortfolio.e1 ? TipoImagem.sondagem : TipoImagem.grafismo,
      ),
      contains('não se aplica'),
    );
    expect(n.enviar(id), contains('Falta'));
    const rel =
        'Participa das rodas de conversa e das brincadeiras, explora materiais e conta histórias.';
    for (final s in [1, 2]) {
      expect(
        n.salvarSemestre(
          id,
          s,
          diasLetivos: 100,
          faltas: 4,
          relatorio: rel,
          campos: {'eu', 'computacao'},
        ),
        isNull,
      );
      for (var k = 0; k < serie.producoes(s); k++) {
        expect(
          n.adicionarImagem(id, s, TipoImagem.producao, legenda: 'Produção $k'),
          isNull,
        );
      }
      expect(n.adicionarImagem(id, s, TipoImagem.producao), contains('Limite'));
      expect(n.adicionarImagem(id, s, TipoImagem.autorretrato), isNull);
      if (serie.escritaNome) {
        expect(n.adicionarImagem(id, s, TipoImagem.escritaNome), isNull);
      }
      if (serie.sondagem) {
        expect(
          n.adicionarImagem(
            id,
            s,
            TipoImagem.sondagem,
            hipotese: HipoteseEscrita.silabicoComValor,
          ),
          isNull,
        );
      }
      expect(
        n.adicionarImagem(id, s, TipoImagem.foto, legenda: 'Pátio'),
        isNull,
      );
    }
    final foto = c
        .read(portfolioProvider)
        .porId(id)!
        .s1
        .doTipo(TipoImagem.foto)
        .first;
    expect(n.legenda(id, 1, foto.id, 'Circuito no pátio'), isNull);
    // excluir imagem não mexe nos dados do semestre
    expect(n.removerImagem(id, 1, foto.id), isNull);
    expect(c.read(portfolioProvider).porId(id)!.s1.relatorio, rel);
    expect(
      pendencias(
        c.read(portfolioProvider).porId(id)!,
        c.read(portfolioProvider),
      ),
      isEmpty,
    );
    expect(n.enviar(id), isNull);
    expect(
      n.salvarSemestre(
        id,
        1,
        diasLetivos: 1,
        faltas: 0,
        relatorio: rel,
        campos: {'eu'},
      ),
      contains('não dá para editar'),
    );
    expect(
      n.paraFamilia(
        c.read(portfolioProvider).porId(id)!.codigo,
        sem.dataNascimento,
      ),
      isNull,
    );

    // direção não libera antes da validação
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc13));
    expect(n.liberar(id), contains('validado'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioCoordenacaoDemo(esc13));
    expect(n.devolver(id, ''), contains('motivo'));
    expect(n.validar(id), isNull);
    expect(n.devolver(id, 'Corrigir a legenda'), isNull);
    expect(
      c.read(portfolioProvider).porId(id)!.status,
      StatusPortfolio.devolvido,
    );
    c.read(sessaoProvider.notifier).entrarComo(debora());
    expect(n.enviar(id), isNull);
    c.read(sessaoProvider.notifier).entrarComo(usuarioCoordenacaoDemo(esc13));
    expect(n.validar(id), isNull);
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc13));
    expect(n.liberar(id), isNull);

    final p = c.read(portfolioProvider).porId(id)!;
    expect(n.paraFamilia(p.codigo, '01/01/2000'), isNull);
    expect(n.paraFamilia(p.codigo, sem.dataNascimento)?.id, id);
    expect(n.assinar(id, nome: 'Ana', documento: '123'), isNotNull);
    expect(
      n.assinar(id, nome: 'Ana Souza', documento: '529.982.247-25'),
      isNull,
    );
    expect(
      n.assinar(id, nome: 'Ana Souza', documento: '529.982.247-25'),
      contains('já foi assinado'),
    );
    final f = c.read(portfolioProvider).porId(id)!;
    expect(f.status, StatusPortfolio.assinado);
    expect(f.assinatura!.comprovante, isNotEmpty);
    final passos = [
      for (final h in f.historico)
        if (h.antes.isNotEmpty) '${h.antes} → ${h.depois}',
    ];
    expect(
      passos,
      containsAllInOrder([
        'Rascunho → Enviado ao coordenador',
        'Validado → Devolvido para ajustes',
        'Validado → Liberado ao responsável',
        'Liberado ao responsável → Assinado',
      ]),
    );
  });

  test(
    'portfólio: cada perfil vê só o que é seu e campo inativo não entra',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(professora());
      expect(c.read(portfoliosVisiveisProvider), isEmpty);
      c
          .read(sessaoProvider.notifier)
          .entrarComo(
            usuarioCoordenacaoDemo(
              escolasDemo.firstWhere((e) => e.id == 'esc-01'),
            ),
          );
      expect(c.read(portfoliosVisiveisProvider), isEmpty);
      c.read(sessaoProvider.notifier).entrarComo(usuarioCoordenacaoDemo(esc13));
      expect(c.read(portfoliosVisiveisProvider), isNotEmpty);
      expect(
        c.read(portfoliosVisiveisProvider).every((p) => p.escolaId == 'esc-13'),
        isTrue,
      );

      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      c.read(portfolioProvider.notifier).alternarCampo('espacos');
      c.read(sessaoProvider.notifier).entrarComo(debora());
      final r = c
          .read(portfolioProvider)
          .portfolios
          .firstWhere((p) => p.status == StatusPortfolio.rascunho);
      expect(
        c
            .read(portfolioProvider.notifier)
            .salvarSemestre(
              r.id,
              2,
              diasLetivos: 90,
              faltas: 1,
              relatorio: 'x',
              campos: {'espacos'},
            ),
        contains('inativo'),
      );
      expect(
        c
            .read(portfolioProvider)
            .auditoria
            .any((a) => a.acao.contains('Desativou')),
        isTrue,
      );
    },
  );

  testWidgets(
    'portfólio abre para docente, coordenação e família sem estouro',
    (tester) async {
      for (final tam in const [Size(390, 844), Size(1366, 900)]) {
        final c = await _abrir(
          tester,
          tamanho: tam,
          rota: '/portfolio',
          usuario: debora(),
        );
        expect(find.text('Turma multisseriada'), findsOneWidget);
        final p = c
            .read(portfolioProvider)
            .portfolios
            .firstWhere((p) => p.status == StatusPortfolio.rascunho);
        c.read(roteadorGestaoProvider).go('/portfolio/${p.id}');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Para enviar ao coordenador falta'), findsOneWidget);
        await _abrir(
          tester,
          tamanho: tam,
          rota: '/portfolio',
          usuario: usuarioCoordenacaoDemo(esc13),
        );
        expect(tester.takeException(), isNull);
        await _abrir(
          tester,
          tamanho: tam,
          rota: '/portfolio',
          usuario: usuarioEscolaDemo(esc13),
        );
        expect(tester.takeException(), isNull);
      }
      final c = await _abrir(
        tester,
        tamanho: const Size(390, 844),
        rota: '/portfolio-familia',
        logado: false,
      );
      final p = c
          .read(portfolioProvider)
          .portfolios
          .firstWhere((p) => p.status == StatusPortfolio.liberado);
      final a = c.read(alunosRedeProvider).firstWhere((a) => a.id == p.alunoId);
      await tester.enterText(find.byType(TextField).at(0), p.codigo);
      await tester.enterText(find.byType(TextField).at(1), a.dataNascimento);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Assinar ciência'), 300);
      expect(find.text('Ciência do responsável'), findsWidgets);
    },
  );

  final sup1 = usuarioSupervisorDemo(supervisoresDemo.first);
  final esc03 = escolasDemo.firstWhere((e) => e.id == 'esc-03');

  test(
    'supervisão: template clona o ano anterior e trava depois de publicado',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(supervisaoProvider.notifier);
      final ano = c.read(hojeGestaoProvider).year;
      c.read(sessaoProvider.notifier).entrarComo(sup1);
      expect(n.editarTemplate(ano + 1, (t) => t), contains('supervisão geral'));
      c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
      final t = n.templateDoAno(ano + 1);
      expect((t.clonadoDe, t.publicado), (ano, false));
      expect(
        t.checklists.length,
        c.read(supervisaoProvider).template(ano)!.checklists.length,
      );
      expect(
        n.editarTemplate(
          ano + 1,
          (x) => x.copiar(
            itensObservacao: [...x.itensObservacao, 'Uso da biblioteca'],
          ),
        ),
        isNull,
      );
      expect(n.publicar(ano + 1), isNull);
      expect(n.editarTemplate(ano + 1, (x) => x), contains('publicado'));
      expect(
        c.read(supervisaoProvider).template(ano + 1)!.itensObservacao.last,
        'Uso da biblioteca',
      );
      // vínculo libera e revoga o acesso do supervisor
      for (final e in [...c.read(supervisaoProvider).escolasDo('sup-2')]) {
        n.vincular('sup-2', e, false);
      }
      expect(c.read(supervisaoProvider).supervisorTemAcesso('sup-2'), isFalse);
      n.vincular('sup-2', 'esc-07', true);
      expect(c.read(supervisaoProvider).supervisorTemAcesso('sup-2'), isTrue);
    },
  );

  test('supervisão: checklist em cascata e reset ao editar', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(supervisaoProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year;
    final coord = usuarioCoordenacaoDemo(esc03);
    final dir = usuarioEscolaDemo(esc03);
    c.read(sessaoProvider.notifier).entrarComo(coord);
    for (var i = 0; i < 6; i++) {
      expect(
        n.responder('esc-03', ano, 'ped', i, RespostaChecklist.sim),
        isNull,
      );
    }
    final id = c.read(supervisaoProvider).checklist('esc-03', ano, 'ped')!.id;
    expect(n.validarChecklist(id, true), contains('todos os itens'));
    expect(n.responder('esc-03', ano, 'ped', 6, RespostaChecklist.na), isNull);
    c.read(sessaoProvider.notifier).entrarComo(dir);
    expect(n.validarChecklist(id, true), contains('coordenador'));
    c.read(sessaoProvider.notifier).entrarComo(coord);
    expect(n.validarChecklist(id, false), contains('Justificativa'));
    expect(
      n.validarChecklist(id, false, justificativa: 'Falta a ata de agosto'),
      isNull,
    );
    expect(
      n.validarChecklist(id, true),
      isNull,
    ); // a etapa recusada pode ser refeita
    c.read(sessaoProvider.notifier).entrarComo(sup1);
    expect(n.validarChecklist(id, true), contains('diretor'));
    c.read(sessaoProvider.notifier).entrarComo(dir);
    expect(n.validarChecklist(id, true), isNull);
    c.read(sessaoProvider.notifier).entrarComo(sup1);
    expect(n.validarChecklist(id, true), isNull);
    expect(
      statusEtapas(
        c.read(supervisaoProvider).checklist('esc-03', ano, 'ped')!.etapas,
      ),
      'Concluído',
    );
    // qualquer edição volta tudo para pendente
    c.read(sessaoProvider.notifier).entrarComo(dir);
    expect(n.responder('esc-03', ano, 'ped', 0, RespostaChecklist.nao), isNull);
    expect(
      c
          .read(supervisaoProvider)
          .checklist('esc-03', ano, 'ped')!
          .etapas
          .every((e) => e.situacao == SituacaoEtapa.pendente),
      isTrue,
    );
    expect(
      c.read(supervisaoProvider).log.where((l) => l.alvo == id),
      isNotEmpty,
    );
  });

  test('supervisão: termo de visita em 4 etapas e acesso do professor', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(supervisaoProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year;
    final prof = professoresDemo.firstWhere((p) => p.escolaId == 'esc-03');
    c.read(sessaoProvider.notifier).entrarComo(sup1);
    expect(n.criarTermo('esc-05', prof.id, ano), contains('não vinculada'));
    expect(c.read(supervisaoProvider).professorTemAcesso(prof.id), isFalse);
    expect(n.criarTermo('esc-03', prof.id, ano), isNull);
    var id = c.read(supervisaoProvider).termos.last.id;
    expect(c.read(supervisaoProvider).professorTemAcesso(prof.id), isTrue);
    expect(n.excluirTermo(id), isNull);
    expect(c.read(supervisaoProvider).professorTemAcesso(prof.id), isFalse);
    expect(n.criarTermo('esc-03', prof.id, ano), isNull);
    id = c.read(supervisaoProvider).termos.last.id;
    expect(n.assinar(id), contains('Preencha'));
    expect(
      n.salvarTermo(
        id,
        (t) => t.copiar(
          campos: {
            'data': DateTime(ano, 10, 5),
            'horario': '13:00–14:40',
            'interlocutores': 'Professor e coordenação',
          },
        ),
      ),
      isNull,
    );
    expect(n.anexar(id, 'foto-lousa.jpg', null), isNull);
    expect(n.assinar(id), isNull);

    c.read(sessaoProvider.notifier).entrarComo(usuarioCoordenacaoDemo(esc03));
    expect(n.validarTermo(id, true), contains('supervisor'));
    c.read(sessaoProvider.notifier).entrarComo(sup1);
    expect(n.validarTermo(id, true), isNull);
    expect(n.excluirTermo(id), contains('validação'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioCoordenacaoDemo(esc03));
    expect(n.validarTermo(id, false), contains('Justificativa'));
    expect(n.validarTermo(id, true), isNull);
    c.read(sessaoProvider.notifier).entrarComo(usuarioProfessorDemo(prof));
    expect(c.read(acessoSupervisaoProfessorProvider), isTrue);
    expect(
      n.validarTermo(
        id,
        false,
        justificativa: 'Não houve correção coletiva naquele dia',
      ),
      isNull,
    );
    expect(n.validarTermo(id, true), isNull);
    c.read(sessaoProvider.notifier).entrarComo(sup1);
    expect(n.validarTermo(id, true), contains('supervisão geral'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
    expect(n.validarTermo(id, true), isNull);
    expect(c.read(supervisaoProvider).termo(id)!.concluido, isTrue);
  });

  testWidgets('supervisão abre para supervisor, professor e sem acesso', (
    tester,
  ) async {
    for (final tam in const [Size(390, 844), Size(1366, 900)]) {
      await _abrir(tester, tamanho: tam, rota: '/supervisao', usuario: sup1);
      expect(find.text('Minhas escolas'), findsWidgets);
      expect(tester.takeException(), isNull);
      await _abrir(
        tester,
        tamanho: tam,
        rota: '/supervisao?aba=termos',
        usuario: sup1,
      );
      expect(tester.takeException(), isNull);
      await _abrir(
        tester,
        tamanho: tam,
        rota: '/supervisao/termo/tv-1',
        usuario: professora(),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Termo de visita'), findsWidgets);
    }
    final c = await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/supervisao',
      usuario: usuarioProfessorDemo(
        professoresDemo.firstWhere((p) => p.id == 'prof-02'),
      ),
    );
    expect(find.text('Sem acesso'), findsOneWidget);
    expect(c.read(acessoSupervisaoProfessorProvider), isFalse);
  });

  test('frequência: limites, ausência prolongada e fechamento do mês', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(frequenciaProvider.notifier);
    final hoje = c.read(hojeGestaoProvider);
    final (ano, mes) = (hoje.year, hoje.month);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    const sid = 'sv-prof-01';
    expect(
      n.lancar(sid, 'FA', DateTime(ano, mes, 3), DateTime(ano, mes, 3)),
      isNull,
    );
    expect(
      n.lancar(sid, 'FA', DateTime(ano, mes, 4), DateTime(ano, mes, 4)),
      contains('por mês'),
    );
    expect(
      n.lancar(sid, 'FJ', DateTime(ano, mes, 3), DateTime(ano, mes, 3)),
      contains('Já há lançamento'),
    );
    expect(
      n.lancar(sid, 'FJ', DateTime(ano, mes, 5), DateTime(ano, mes, 6)),
      isNull,
    );
    expect(
      c
          .read(frequenciaProvider)
          .contagem(sid, DateTime(ano, mes), DateTime(ano, mes, 28)),
      {'FA': 1, 'FJ': 2},
    );
    // coletivo por cargo
    expect(
      n.lancarColetivo(
        'esc-01',
        {'Merendeira'},
        'FJ',
        DateTime(ano, mes, 10),
        DateTime(ano, mes, 10),
      ),
      greaterThan(0),
    );

    // ausência prolongada: só administrador, e bloqueia outros lançamentos
    expect(
      n.prolongada(sid, 'LS', DateTime(ano, mes, 12), DateTime(ano, mes, 20)),
      contains('administrador'),
    );
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(
      n.prolongada(sid, 'LS', DateTime(ano, mes, 12), DateTime(ano, mes, 20)),
      isNull,
    );
    expect(
      c.read(frequenciaProvider).siglaDoDia(sid, DateTime(ano, mes, 15)),
      'LS',
    );
    expect(
      n.lancar(sid, 'FJ', DateTime(ano, mes, 15), DateTime(ano, mes, 15)),
      contains('Já há lançamento'),
    );

    // finalizar bloqueia a escola; só o administrador reabre
    n.fechar('esc-01', ano, mes);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    expect(
      n.lancar(sid, 'FJ', DateTime(ano, mes, 25), DateTime(ano, mes, 25)),
      contains('fechado'),
    );
    expect(n.reabrir('esc-01', ano, mes), contains('administrador'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.reabrir('esc-01', ano, mes), isNull);
    expect(
      n.lancar(sid, 'FJ', DateTime(ano, mes, 25), DateTime(ano, mes, 25)),
      isNull,
    );
  });

  test('frequência: falta aula até 49% do dia, agrupamento e HTPC', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(frequenciaProvider.notifier);
    final hoje = c.read(hojeGestaoProvider);
    final (ano, mes) = (hoje.year, hoje.month);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    const sid = 'sv-prof-01'; // 30 h por semana → 6 h por dia → teto 2,94 h
    expect(n.faltaAula(sid, DateTime(ano, mes, 2), 'atraso', 2), isNull);
    expect(
      n.faltaAula(sid, DateTime(ano, mes, 2), 'saida', 1),
      contains('49%'),
    );
    expect(n.faltaAula(sid, DateTime(ano, mes, 3), 'aula', 2), isNull);
    expect(n.faltaAula(sid, DateTime(ano, mes, 4), 'aula', 2), isNull);
    expect(n.saldoFaltaAula(sid), 6);
    expect(n.agrupar(sid, 4, 'FJ', DateTime(ano, mes, 9)), contains('6.0 h'));
    expect(n.agrupar(sid, 6, 'FJ', DateTime(ano, mes, 9)), isNull);
    expect(n.saldoFaltaAula(sid), 0);
    expect(
      c.read(frequenciaProvider).siglaDoDia(sid, DateTime(ano, mes, 9)),
      'FJ',
    );
    final agrupada = c
        .read(frequenciaProvider)
        .faltasAula
        .firstWhere((f) => f.servidorId == sid);
    expect(n.excluirFaltaAula(agrupada.id), contains('agrupada'));

    // HTPC: ausência vira falta aula; presença desfaz; leitor pela matrícula
    final ev = c.read(frequenciaProvider).eventos.first;
    final part = n.participantes(ev);
    expect(part.every((s) => ev.escolas.contains(s.escolaId)), isTrue);
    final x = part.firstWhere((s) => s.id != sid);
    expect(n.presenca(ev.id, {x.id: false}, agora: ev.data), isNull);
    expect(
      c
          .read(frequenciaProvider)
          .faltasAula
          .where((f) => f.eventoId == ev.id && f.servidorId == x.id),
      hasLength(1),
    );
    expect(n.lerCodigo(ev.id, x.matricula), isNull);
    expect(
      c
          .read(frequenciaProvider)
          .faltasAula
          .where((f) => f.eventoId == ev.id && f.servidorId == x.id),
      isEmpty,
    );
    expect(n.lerCodigo(ev.id, 'XYZ'), contains('não pertence'));
  });

  test('frequência: banco de horas, gratificação e Ficha 100', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(frequenciaProvider.notifier);
    final hoje = c.read(hojeGestaoProvider);
    final (ano, mes) = (hoje.year, hoje.month);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    const sid = 'sv-prof-01';
    final antes = c.read(frequenciaProvider).saldoBanco(sid);
    expect(
      n.bancoHoras(
        sid,
        origensBancoHoras.first,
        true,
        DateTime(ano, mes, 5),
        17 * 60,
        19 * 60,
      ),
      isNull,
    );
    expect(
      n.bancoHoras(
        sid,
        origensBancoHoras.first,
        false,
        DateTime(ano, mes, 6),
        8 * 60,
        8 * 60 + 30,
      ),
      isNull,
    );
    expect(
      n.bancoHoras(
        sid,
        origensBancoHoras.first,
        false,
        DateTime(ano, mes, 6),
        9 * 60,
        8 * 60,
      ),
      isNotNull,
    );
    expect(c.read(frequenciaProvider).saldoBanco(sid), antes + 90);
    expect(
      n.excluirBanco(c.read(frequenciaProvider).banco.last.id),
      contains('administrador'),
    );

    // gratificação: frequente integral; férias parcial; FI perde; contratado fora
    expect(
      n.lancar(sid, 'FE', DateTime(ano, mes, 2), DateTime(ano, mes, 6)),
      isNull,
    );
    final quem = c
        .read(frequenciaProvider)
        .servidores
        .firstWhere((s) => s.escolaId == 'esc-01' && s.vinculo == Vinculo.qae);
    expect(
      n.lancar(quem.id, 'FI', DateTime(ano, mes, 2), DateTime(ano, mes, 2)),
      isNull,
    );
    final g = gratificacao(c.read(frequenciaProvider), ano, mes);
    final linha = g.firstWhere((x) => x.servidor.id == sid);
    expect(
      (linha.integral, linha.diasParciais, linha.valor),
      (false, 5, 250.0),
    );
    expect(g.any((x) => x.servidor.id == quem.id), isFalse);
    expect(
      g.every(
        (x) =>
            x.servidor.vinculo == Vinculo.qm ||
            x.servidor.vinculo == Vinculo.qae,
      ),
      isTrue,
    );

    // Ficha 100: FI desconta do líquido e da UE; FE não
    final e = c.read(frequenciaProvider);
    final m = ficha100(e, e.servidor(quem.id)!, ano)[mes - 1];
    expect(m.bruto, diasNoMes(ano, mes));
    expect(m.afastamentos['FI'], 1);
    expect(m.liquido, m.bruto - 1);
    final fe = ficha100(e, e.servidor(sid)!, ano)[mes - 1];
    expect(fe.afastamentos['FE'], 5);
    expect(fe.liquido, fe.bruto);
    // transferência zera a contagem de UE
    n.novaUe(quem.id, DateTime(ano, mes, 15));
    final ue = ficha100(
      c.read(frequenciaProvider),
      c.read(frequenciaProvider).servidor(quem.id)!,
      ano,
    )[mes - 1];
    expect(ue.ue, diasNoMes(ano, mes) - 14);
  });

  test('frequência: retirar e incluir no boletim e tempo carregado do ano anterior', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(frequenciaProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year;
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    expect(n.excluirServidor('sv-prof-01'), contains('administrador'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.excluirServidor('sv-prof-01'), isNull);
    expect(c.read(frequenciaProvider).fora, contains('sv-prof-01'));
    expect(n.incluirServidor('sv-prof-01'), isNull);
    expect(n.incluirServidor('sv-prof-01'), contains('já está'));
    final s = c.read(frequenciaProvider).servidor('sv-prof-01')!;
    final ant = acumuladoAnterior(c.read(frequenciaProvider), s, ano);
    // exercício desde 03/02/2014: só a contagem bruta até 31/12 do ano anterior
    expect(ant.bruto, DateTime(ano).difference(DateTime(2014, 2, 3)).inDays);
    expect(ant.liquido, lessThanOrEqualTo(ant.bruto));
  });

  test('frequência: retirar e incluir no boletim; Ficha 100 carrega o ano anterior', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(frequenciaProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year;
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    expect(n.excluirServidor('sv-prof-01'), contains('administrador'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.incluirServidor('sv-prof-01'), contains('já está'));
    expect(n.excluirServidor('sv-prof-01'), isNull);
    expect(c.read(frequenciaProvider).fora, contains('sv-prof-01'));
    expect(n.incluirServidor('sv-prof-01'), isNull);
    expect(c.read(frequenciaProvider).fora, isEmpty);
    final e = c.read(frequenciaProvider);
    final s = e.servidor('sv-prof-01')!;
    final ant = acumuladoAnterior(e, s, ano);
    // do início do exercício até 31/12 do ano anterior, dia a dia
    expect(
      ant.bruto,
      DateTime(ano)
          .difference(
            DateTime(
              s.inicioContrato.year,
              s.inicioContrato.month,
              s.inicioContrato.day,
            ),
          )
          .inDays,
    );
    expect(acumuladoAnterior(e, s, s.inicioContrato.year).bruto, 0);
  });

  AlunoEscolar alunoVaar({double freq = 90, double nota = 8}) => AlunoEscolar(
    id: 'x',
    matricula: 'x',
    nome: 'Teste',
    escolaId: 'esc-01',
    turmaId: 't-01-5a',
    dataNascimento: '01/01/2015',
    responsavelNome: '',
    responsavelContato: '',
    frequenciaPercent: freq,
    situacao: SituacaoAluno.regular,
    faltasConsecutivas: 0,
    notasPorDisciplina: {'Língua Portuguesa': nota, 'Matemática': nota},
  );

  test('VAAR: classificação do rendimento final', () {
    const e = EstadoVaar();
    expect(
      classificar(alunoVaar(freq: 70), '5º ano', e),
      ResultadoVaar.retidoFrequencia,
    );
    expect(
      classificar(alunoVaar(nota: 4), '2º ano', e),
      ResultadoVaar.continuidade,
    );
    expect(
      classificar(alunoVaar(nota: 5), '5º ano', e),
      ResultadoVaar.retidoRendimento,
    );
    expect(
      classificar(
        alunoVaar(nota: 5),
        '5º ano',
        const EstadoVaar(conselho: {'x'}),
      ),
      ResultadoVaar.promovidoConselho,
    );
    expect(
      classificar(
        alunoVaar(nota: 5),
        '4º ano',
        const EstadoVaar(config: ConfigVaar(seriesProgressao: {'4º ano'})),
      ),
      ResultadoVaar.progressao,
    );
    expect(classificar(alunoVaar(), '5º ano', e), ResultadoVaar.promovido);
    expect(serieDaTurma('5º ano A'), '5º ano');
    expect(grupoRaca('Indígena'), 'Indígena');
    expect(grupoRaca(''), 'Não declarada');

    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final rede = c.read(linhasVaarProvider);
    expect(rede, isNotEmpty);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    expect(
      c.read(linhasVaarProvider).every((l) => l.escolaId == 'esc-01'),
      isTrue,
    );
  });

  test(
    'SED: simulado responde com os dados da rede e registra a chamada',
    () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      final n = c.read(sedProvider.notifier);
      final al = c.read(alunosRedeProvider).firstWhere((a) => a.id == 'al-1');
      final ficha = await n.chamar('NCA003', {'ra': raDe(al)});
      expect(ficha.status, 200);
      expect(ficha.resposta, contains(al.nome));
      expect((await n.chamar('NCA003', {'ra': 'nao-existe'})).status, 404);
      expect((await n.chamar('NCA003', {'ra': ''})).status, 400);
      final turma = await n.chamar('NCA009', {'turma': 't-01-5a'});
      expect(turma.resposta, contains('outAlunos'));
      final grava = await n.chamar('NCA035', {
        'matricula': '2026.0142',
        'motivo': 'Transferência',
      });
      expect(grava.resposta, contains('Nada foi gravado'));
      expect(
        servicosSed.map((s) => s.codigo).toSet(),
        hasLength(servicosSed.length),
      );
      expect(servicosSed.length, 51);
      expect(c.read(sedProvider).chamadas, hasLength(5));

      // modo SED: sem configuração não chama; com configuração usa o token
      n.configurar(const ConfigSed(modo: ModoSed.sed));
      expect(
        (await n.chamar('NCA003', {'ra': '1'})).resposta,
        contains('Configure'),
      );
      n.configurar(
        const ConfigSed(
          modo: ModoSed.sed,
          baseUrl: 'https://sed.exemplo',
          usuario: 'u',
          senha: 's',
          caminhos: {'login': '/login', 'NCA003': '/aluno/ficha'},
        ),
      );
      final cli = MockClient((r) async {
        if (r.url.path == '/login') {
          return http.Response('{"outAutenticacao":"tok"}', 200);
        }
        expect(r.headers['Authorization'], 'Bearer tok');
        expect(r.url.queryParameters['ra'], '123');
        return http.Response('{"outNomeAluno":"Fulano"}', 200);
      });
      final real = await n.chamar('NCA003', {'ra': '123'}, cliente: cli);
      expect((real.status, real.resposta), (200, '{"outNomeAluno":"Fulano"}'));
    },
  );

  test(
    'atribuição: pontuação com 3 casas por parcela e títulos homologados',
    () {
      const p = Pontuacao(
        diasFuncao: 1234,
        diasCargo: 1234,
        diasAnterior: 100,
        diasUe: 900,
        titulos: 1.1,
        pesos: PesosAtribuicao(),
      );
      expect((p.funcao, p.cargo, p.anterior, p.ue), (1.234, 6.17, .2, .9));
      expect(p.total, 9.6);
      const w = PesosAtribuicao();
      final base = DateTime(2026);
      Certificado cert(
        TipoFormacao t,
        StatusCertificado sme, {
        int ch = 40,
        DateTime? fim,
      }) => Certificado(
        id: '$t$sme',
        servidorId: 's',
        curso: 'c',
        ies: 'i',
        cargaHoraria: ch,
        tipo: t,
        inicio: DateTime(2024),
        fim: fim ?? DateTime(2025),
        statusSme: sme,
      );
      expect(
        pontosTitulos(
          [
            cert(TipoFormacao.mestrado, StatusCertificado.homologado),
            cert(TipoFormacao.mestrado, StatusCertificado.enviado),
          ],
          w,
          base,
        ),
        3,
      );
      // curso abaixo da carga mínima ou vencido não conta; cursos têm teto
      expect(
        pontosTitulos(
          [cert(TipoFormacao.extensao, StatusCertificado.homologado, ch: 20)],
          w,
          base,
        ),
        0,
      );
      expect(
        pontosTitulos(
          [
            cert(
              TipoFormacao.extensao,
              StatusCertificado.homologado,
              fim: DateTime(2015),
            ),
          ],
          w,
          base,
        ),
        0,
      );
      expect(
        pontosTitulos(
          [
            for (var i = 0; i < 5; i++)
              cert(TipoFormacao.aperfeicoamento, StatusCertificado.homologado),
          ],
          w,
          base,
        ),
        1,
      );
    },
  );

  test('atribuição: inscrição, análise, recurso, classificação e lotação', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(atribuicaoProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year + 1;
    final esc01 = escolasDemo.firstWhere((e) => e.id == 'esc-01');
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(n.inscrever(ano), isNull);
    expect(n.inscrever(ano), contains('já está'));
    final contratado = professoresDemo
        .where((p) => p.vinculo == VinculoProfessor.contratado)
        .firstOrNull;
    if (contratado != null) {
      c
          .read(sessaoProvider.notifier)
          .entrarComo(usuarioProfessorDemo(contratado));
      expect(n.inscrever(ano), contains('efetivos'));
    }
    final i = c.read(atribuicaoProvider).inscricoes.last;
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(n.recorrer(i.id, 'x'), contains('depois da análise'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
    expect(n.analisar(i.id), isNull);
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(n.recorrer(i.id, 'Faltou o tempo de eventual'), isNull);
    c.read(sessaoProvider.notifier).entrarComo(usuarioSupervisaoDemo);
    expect(n.julgar(i.id, true, 'ok'), contains('administrador'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final antes = n.total(c.read(atribuicaoProvider).inscricoes.last);
    expect(n.julgar(i.id, true, 'Tempo comprovado', ajuste: .5), isNull);
    final depois = c.read(atribuicaoProvider).inscricoes.last;
    expect(depois.status, StatusInscricao.deferido);
    expect(n.total(depois), closeTo(antes + .5, .001));
    expect(n.classificacao('esc-01', ano).map((x) => x.id), [i.id]);

    // vaga para efetivos: só o primeiro da classificação; gera a lotação
    c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
    expect(n.abrirVaga('esc-01', 't-01-5a', TipoVaga.efetivos, ano), isNull);
    expect(
      n.abrirVaga('esc-01', 't-01-5a', TipoVaga.efetivos, ano),
      contains('já cadastrada'),
    );
    final vaga = c.read(atribuicaoProvider).vagas.last;
    final outro = c
        .read(frequenciaProvider)
        .servidores
        .firstWhere((s) => s.id != i.servidorId && s.escolaId == 'esc-01');
    expect(n.atribuir(vaga.id, outro.id), contains('a vez é de'));
    expect(n.atribuir(vaga.id, i.servidorId), isNull);
    final nome = c.read(frequenciaProvider).servidor(i.servidorId)!.nome;
    expect(
      c
          .read(turmasRedeProvider)
          .firstWhere((t) => t.id == 't-01-5a')
          .professorRegente,
      nome,
    );
    expect(n.atribuir(vaga.id, i.servidorId), contains('já atribuída'));
  });

  test('atribuição: certificado passa pela escola antes da SME', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(atribuicaoProvider.notifier);
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(
      n.enviarCertificado(
        Certificado(
          id: 'novo',
          servidorId: 'sv-prof-01',
          curso: 'BNCC na prática',
          ies: 'IES',
          cargaHoraria: 60,
          tipo: TipoFormacao.aperfeicoamento,
          inicio: DateTime(2026, 2),
          fim: DateTime(2026, 5),
        ),
      ),
      isNull,
    );
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.decidirCertificado('novo', true), contains('unidade escolar'));
    expect(n.decidirCertificado('novo', false), contains('motivo'));
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
        );
    expect(n.decidirCertificado('novo', true), isNull);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(
      n.decidirCertificado('novo', true, progressao: 'Evolução funcional'),
      isNull,
    );
    final cert = c
        .read(atribuicaoProvider)
        .certificados
        .firstWhere((x) => x.id == 'novo');
    expect(
      (cert.statusUe, cert.statusSme, cert.progressao, cert.homologadoPor),
      (
        StatusCertificado.homologado,
        StatusCertificado.homologado,
        'Evolução funcional',
        usuarioDemoGestao.nome,
      ),
    );
  });

  testWidgets('atribuição abre para o professor sem estouro', (tester) async {
    for (final tam in const [Size(390, 844), Size(1366, 900)]) {
      await _abrir(
        tester,
        tamanho: tam,
        rota: '/atribuicao',
        usuario: professora(),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Atribuição e pessoal'), findsWidgets);
      await _abrir(
        tester,
        tamanho: tam,
        rota: '/atribuicao?aba=certificados',
        usuario: professora(),
      );
      expect(tester.takeException(), isNull);
    }
  });

  test('eventos: inscrição validada, comprovante único e e-mail', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(eventosProvider.notifier);
    expect(telefoneValido('(18) 99700-1122'), isTrue);
    expect(telefoneValido('99700-1122'), isFalse);
    expect(cpfMascarado('52998224725'), '***.982.247-**');
    expect(
      n
          .inscrever(
            'ev-1',
            '529.982.247-25',
            '01/01/2000',
            'a@b.com',
            '(18) 99700-1122',
          )
          .erro,
      contains('autorizados'),
    );
    expect(
      n
          .inscrever(
            'ev-1',
            '529.982.247-25',
            '12/04/1986',
            'ab.com',
            '(18) 99700-1122',
          )
          .erro,
      contains('e-mail'),
    );
    expect(
      n
          .inscrever(
            'ev-1',
            '529.982.247-25',
            '12/04/1986',
            'a@b.com',
            '99700-1122',
          )
          .erro,
      contains('DDD'),
    );
    final r = n.inscrever(
      'ev-1',
      '529.982.247-25',
      '12/04/1986',
      'juliana@exemplo.com',
      '(18) 99700-1122',
    );
    expect((r.erro, r.jaExistia), (null, false));
    expect(r.inscricao!.hash, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(c.read(eventosProvider).emails.single.para, 'juliana@exemplo.com');
    final deNovo = n.inscrever(
      'ev-1',
      '52998224725',
      '12/04/1986',
      'outro@exemplo.com',
      '(18) 99700-1122',
    );
    expect((deNovo.jaExistia, deNovo.inscricao!.id), (true, r.inscricao!.id));
    expect(c.read(eventosProvider).ocupadas('ev-1'), 1);
    expect(n.reenviar(r.inscricao!.id, captchaOk: false), contains('números'));
    expect(n.reenviar(r.inscricao!.id, captchaOk: true), isNull);
    expect(c.read(eventosProvider).emails, hasLength(2));
    // o seminário já fechou as inscrições
    expect(
      n
          .inscrever(
            'ev-2',
            '11144477735',
            '03/09/1990',
            'a@b.com',
            '(18) 99700-1122',
          )
          .jaExistia,
      isTrue,
    );
  });

  test('eventos: presença por QR Code, uma por dia; cancelada não vale', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(eventosProvider.notifier);
    final ins = c
        .read(eventosProvider)
        .inscricoes
        .firstWhere((i) => i.eventoId == 'ev-2');
    expect(n.presenca('qualquer', 'op').erro, contains('não reconhecido'));
    final p = n.presenca(ins.hash, 'op');
    expect((p.erro, p.nome), (null, 'Renata Camargo'));
    expect(n.presenca(ins.hash, 'op').erro, contains('já registrada'));
    expect(
      n
          .presenca(
            ins.hash,
            'op',
            agora: DateTime.now().add(const Duration(days: 3)),
          )
          .erro,
      contains('não acontece'),
    );
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.cancelar(ins.id, ''), contains('motivo'));
    expect(n.cancelar(ins.id, 'Pedido do servidor'), isNull);
    expect(n.presenca(ins.hash, 'op').erro, contains('cancelada'));
    expect(c.read(eventosProvider).log.last.acao, contains('Cancelou'));
  });

  test('eventos: importação incremental CSV e XLSX; bloqueios de exclusão', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(eventosProvider.notifier);
    expect(
      n.autorizar(
        const PessoaAutorizada(
          eventoId: 'ev-1',
          nome: 'X',
          cpf: '52998224725',
          nascimento: '01/01/2000',
          cargo: '',
          local: '',
        ),
      ),
      contains('SME'),
    );
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final csv = lerCsv(
      'nome;cpf;nascimento;cargo;local\nJuliana Prado;529.982.247-25;12/04/1986;Professor(a);EMEB A\nNovo Nome;390.533.447-05;20/02/1980;Agente;EMEB B\nSem CPF;123;01/01/1990;x;y',
    );
    final r = n.importar('ev-1', csv);
    expect((r.novos, r.existentes.length, r.invalidas.length), (1, 1, 1));
    expect(
      c.read(eventosProvider).autorizado('ev-1', '39053344705')!.nome,
      'Novo Nome',
    );
    // XLSX mínimo: strings compartilhadas + data como número de série
    final arq = Archive()
      ..add(
        ArchiveFile.string(
          'xl/sharedStrings.xml',
          '<sst><si><t>nome</t></si><si><t>cpf</t></si><si><t>nascimento</t></si><si><t>Ana Lima</t></si><si><t>11144477735</t></si></sst>',
        ),
      )
      ..add(
        ArchiveFile.string(
          'xl/worksheets/sheet1.xml',
          '<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c><c r="C1" t="s"><v>2</v></c></row><row r="2"><c r="A2" t="s"><v>3</v></c><c r="B2" t="s"><v>4</v></c><c r="C2"><v>36526</v></c></row></sheetData></worksheet>',
        ),
      );
    final linhas = lerXlsx(Uint8List.fromList(ZipEncoder().encode(arq)));
    expect(linhas[1], ['Ana Lima', '11144477735', '36526']);
    expect(dataPlanilha('36526'), '01/01/2000');
    expect(
      n.importar('ev-1', linhas).existentes,
      hasLength(1),
    ); // Renata já estava, com o mesmo CPF
    expect(
      c.read(eventosProvider).autorizado('ev-1', '11144477735')!.nome,
      'Renata Camargo',
    );
    // bloqueios
    expect(n.excluirEvento('ev-2'), contains('inscrições'));
    expect(n.removerAutorizado('ev-2', '11144477735'), contains('inscrição'));
    expect(
      n.salvarEvento(
        Evento(
          id: 'novo',
          titulo: 'T',
          descricao: 'D',
          inicio: DateTime(2027),
          fim: DateTime(2027),
          inscricaoInicio: DateTime(2026),
          inscricaoFim: DateTime(2026, 12),
          vagas: 10,
        ),
      ),
      contains('banner'),
    );
    expect(
      n.salvarEvento(
        Evento(
          id: 'novo',
          titulo: 'T',
          descricao: 'D',
          inicio: DateTime(2027),
          fim: DateTime(2027),
          inscricaoInicio: DateTime(2026),
          inscricaoFim: DateTime(2026, 12),
          vagas: 10,
          banner: Uint8List(4),
        ),
      ),
      isNull,
    );
    expect(
      n.salvarOperador(
        const OperadorEvento(
          servidorId: 'x',
          nome: 'X',
          papel: PapelEvento.presenca,
          pin: '12',
        ),
      ),
      contains('PIN'),
    );
    expect(
      n.entrarOperador('sv-esc-01-0', '4321')?.papel,
      PapelEvento.presenca,
    );
    expect(utf8.decode(utf8.encode('ok')), 'ok');
  });

  testWidgets('eventos: área pública lista e abre a inscrição', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/eventos-publico',
      logado: false,
    );
    expect(find.text('Eventos da Educação'), findsOneWidget);
    await tester.tap(find.text('Formação: alfabetização na idade certa'));
    await tester.pumpAndSettle();
    expect(find.text('Inscrever'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('sistema: auditoria de logon, validação de documento e e-mail', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(
      c
          .read(sessaoProvider.notifier)
          .entrar('secretaria@educain.app', 'errada'),
      isNotNull,
    );
    expect(c.read(sistemaProvider).logons, isEmpty);
    expect(
      c
          .read(sessaoProvider.notifier)
          .entrar('secretaria@educain.app', 'educain'),
      isNull,
    );
    final l = c.read(sistemaProvider).logons.single;
    expect(
      (l.email, l.nome),
      ('secretaria@educain.app', usuarioDemoGestao.nome),
    );
    final n = c.read(sistemaProvider.notifier);
    final cod = n.emitir('Histórico escolar', 'Aluno X', 'Secretaria');
    expect(cod, matches(RegExp(r'^[0-9A-F]{12}$')));
    expect(n.validar(cod.toLowerCase())?.titulo, 'Histórico escolar');
    expect(n.validar('000000000000'), isNull);
    expect(
      n.enviarEmail(const [], 'a', '', const [], 'x'),
      contains('destinatário'),
    );
    expect(
      n.enviarEmail(const ['a@b.com'], ' ', '', const [], 'x'),
      contains('assunto'),
    );
    expect(
      n.enviarEmail(
        const ['a@b.com', 'invalido'],
        'Aviso',
        'texto',
        const [],
        'x',
      ),
      isNull,
    );
    expect(c.read(sistemaProvider).emails.single.para, ['a@b.com']);
  });

  testWidgets('validação pública de documento pelo código', (tester) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/inicio',
    );
    final cod = c
        .read(sistemaProvider.notifier)
        .emitir('Declaração', '', 'Secretaria');
    c.read(roteadorGestaoProvider).go('/validar-documento?c=$cod');
    await tester.pumpAndSettle();
    expect(find.text('Documento autêntico'), findsOneWidget);
  });

  test(
    'família: acesso só com dependente matriculado; frequência e mensagens',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(familiaProvider.notifier);
      expect(
        n.cadastrar(
          cpf: '111.444.777-35',
          nome: 'Tereza Silveira',
          senha: '123456',
          ra: '2026.0142',
          nascimento: '01/01/2015',
        ),
        contains('Não encontramos'),
      );
      expect(
        n.cadastrar(
          cpf: '111.444.777-35',
          nome: 'Outra Pessoa',
          senha: '123456',
          ra: '2026.0142',
          nascimento: '14/05/2015',
        ),
        contains('não conferem'),
      );
      expect(
        n.cadastrar(
          cpf: '111.444.777-35',
          nome: 'Tereza Cristina Silveira',
          senha: '123',
          ra: '2026.0142',
          nascimento: '14/05/2015',
        ),
        contains('senha'),
      );
      expect(
        n.cadastrar(
          cpf: '111.444.777-35',
          nome: 'Tereza Cristina Silveira',
          senha: '123456',
          ra: '2026.0142',
          nascimento: '14/05/2015',
        ),
        isNull,
      );
      expect(n.entrar('11144477735', '123456')?.alunos, {'al-1'});
      expect(n.entrar('11144477735', 'errada'), isNull);
      final a = c.read(alunosRedeProvider).firstWhere((x) => x.id == 'al-1');
      final freq = frequenciaDoAluno(c.read(diarioProvider), a);
      expect(freq, isNotEmpty);
      final msgs = mensagensDoAluno(
        c.read(diarioProvider),
        c.read(familiaProvider),
        a,
      );
      expect(
        msgs.where((m) => m.tipo == TipoMensagem.comunicado),
        hasLength(2),
      );
      expect(
        msgs.where((m) => m.tipo == TipoMensagem.ausencia).length,
        freq.values.where((p) => !p).length,
      );
      expect(
        n.foto('11144477735', 'al-3', Uint8List(4)),
        contains('não vinculado'),
      );
      expect(n.foto('11144477735', 'al-1', Uint8List(4)), isNull);
      expect(n.entrarAluno('2026.0142', '14/05/2015')?.id, 'al-1');
    },
  );

  test('tarefas: publicar, responder no prazo, corrigir e enviar à série', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(tarefasProvider.notifier);
    final a = c.read(alunosRedeProvider).firstWhere((x) => x.id == 'al-1');
    c.read(sessaoProvider.notifier).entrarComo(professora());
    final base = Tarefa(
      id: 'nova',
      titulo: 'Leitura',
      autor: '',
      escolaId: 'esc-01',
      prazo: DateTime.now().add(const Duration(days: 3)),
      criadaEm: DateTime.now(),
    );
    expect(n.salvar(base), contains('turma'));
    expect(n.salvar(base.copiar(turmas: {'t-01-5a'})), contains('questão'));
    expect(
      n.salvar(
        base.copiar(
          turmas: {'t-01-5a'},
          questoes: const [
            Questao(
              id: 'a',
              enunciado: 'x',
              tipo: TipoQuestao.alternativas,
              alternativas: ['só uma'],
            ),
          ],
        ),
      ),
      contains('2 opções'),
    );
    expect(
      n.salvar(
        base.copiar(
          turmas: {'t-01-5a'},
          questoes: const [
            Questao(
              id: 'q',
              enunciado: 'Resuma o texto',
              tipo: TipoQuestao.dissertativa,
            ),
          ],
        ),
      ),
      isNull,
    );
    final t = c.read(tarefasProvider).tarefas.last;
    expect(
      n.responder(t.id, a, const {'q': RespostaQuestao(texto: 'oi')}),
      contains('não disponível'),
    );
    expect(n.publicar(t.id), isNull);
    expect(n.responder(t.id, a, const {}), contains('todas'));
    expect(
      n.responder(t.id, a, const {
        'q': RespostaQuestao(texto: 'oi'),
      }, agora: DateTime.now().add(const Duration(days: 9))),
      contains('Prazo'),
    );
    expect(
      n.responder(t.id, a, const {
        'q': RespostaQuestao(texto: 'Resumo do texto'),
      }),
      isNull,
    );
    expect(n.corrigir(t.id, a.id, const {}, ''), contains('todas'));
    expect(
      n.corrigir(t.id, a.id, const {
        'q': Correcao.parcial,
      }, 'Faltou a conclusão'),
      isNull,
    );
    expect(c.read(tarefasProvider).entrega(t.id, a.id)!.aproveitamento, 50);
    expect(
      n.responder(t.id, a, const {'q': RespostaQuestao(texto: 'nova')}),
      contains('corrigida'),
    );
    // gabarito sugere a correção das alternativas
    const q = Questao(
      id: 'x',
      enunciado: 'e',
      tipo: TipoQuestao.alternativas,
      alternativas: ['a', 'b'],
      correta: 1,
    );
    expect(
      sugestao(q, const RespostaQuestao(alternativa: 1)),
      Correcao.correta,
    );
    expect(
      sugestao(q, const RespostaQuestao(alternativa: 0)),
      Correcao.incorreta,
    );
    // professor não envia para a série; coordenação sim
    expect(n.centralizar(t, 'esc-01', '5º ano'), contains('coordenador'));
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioCoordenacaoDemo(
            escolasDemo.firstWhere((e) => e.id == 'esc-01'),
          ),
        );
    expect(n.centralizar(t, 'esc-01', '5º ano'), isNull);
    final cent = c.read(tarefasProvider).tarefas.last;
    expect(
      (cent.centralizada, cent.publicada, cent.turmas.contains('t-01-5a')),
      (true, true, true),
    );
  });

  testWidgets('portal da família: entra com a conta de exemplo e vê o resumo', (
    tester,
  ) async {
    await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/familia',
      logado: false,
    );
    await tester.enterText(find.byType(TextField).at(0), '529.982.247-25');
    await tester.enterText(find.byType(TextField).at(1), 'familia');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Olá! Aqui está o resumo'), findsOneWidget);
    for (final aba in ['Frequência', 'Boletim', 'Mensagens', 'Escola']) {
      await tester.tap(find.text(aba).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: aba);
    }
  });

  test('seleção: cadastro reserva defere e contrata eventual; próximo processo barra', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    final n = c.read(selecaoProvider.notifier);
    final ano = c.read(hojeGestaoProvider).year;
    const docs = [
      DocumentoCandidato('Documento com foto (frente)', 'f.jpg'),
      DocumentoCandidato('Documento com foto (verso)', 'v.jpg'),
    ];
    ({Candidatura? candidatura, String? erro}) insc(
      String proc, {
      String cpf = '390.533.447-05',
      List<DocumentoCandidato> d = docs,
      String def = '',
      bool ciente = true,
      String email2 = 'm@exemplo.com',
    }) => n.inscrever(
      processoId: proc,
      funcaoId: c.read(selecaoProvider).processo(proc)!.funcoes.first.id,
      ciente: ciente,
      nome: 'Marcos Antônio Reis',
      cpf: cpf,
      rg: '11.222.333-4',
      nascimento: '05/05/1990',
      email: 'm@exemplo.com',
      emailConfirmacao: email2,
      telefone: '(18) 99111-2233',
      endereco: 'Rua Minas Gerais, 10',
      documentos: d,
      deficiencia: def,
    );
    final res = 'ps-res-$ano';
    expect(insc(res, ciente: false).erro, contains('ciente'));
    expect(insc(res, email2: 'outro@x.com').erro, contains('e-mail'));
    expect(insc(res, d: const []).erro, contains('frente e verso'));
    expect(insc(res, def: 'Auditiva').erro, contains('laudo'));
    final r = insc(res);
    expect(r.candidatura!.numero, 'CRE-$ano-0001');
    expect(insc(res).erro, contains('já inscrito'));
    expect(n.acessar('cre-$ano-0001', '39053344705')?.numero, 'CRE-$ano-0001');
    expect(n.analisar('CRE-$ano-0001', false), contains('motivo'));
    expect(n.analisar('CRE-$ano-0001', true), isNull);
    final ev = c.read(frequenciaProvider).servidor('sv-CRE-$ano-0001');
    expect((ev?.vinculo, ev?.nome), (Vinculo.eventual, 'Marcos Antônio Reis'));
    // novo processo do ano seguinte: quem participou do anterior não entra
    expect(
      n.criarProcesso(
        ProcessoSelecao(
          id: 'novo',
          tipo: TipoProcesso.reserva,
          titulo: 'Novo',
          ano: ano + 1,
          edital: '',
          funcoes: const [FuncaoSelecao('ev', 'Eventual')],
          inscricaoAte: DateTime.now().add(const Duration(days: 5)),
        ),
      ),
      isNull,
    );
    expect(insc('novo').erro, contains('processo anterior'));
    expect(insc('novo', cpf: '529.982.247-25').erro, isNull);
  });

  test(
    'seleção externa: boleto, isenção, recursos, ensalamento e classificação',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      final n = c.read(selecaoProvider.notifier);
      final ano = c.read(hojeGestaoProvider).year;
      final a = 'PSE-$ano-0001', j = 'PSE-$ano-0002';
      expect(n.analisar(j, true), contains('boleto'));
      expect(n.decidirIsencao(j, true), isNull);
      expect(c.read(selecaoProvider).candidatura(j)!.boleto, Boleto.isento);
      expect(n.analisar(j, false, motivo: 'Falta diploma'), isNull);
      expect(n.recorrer(j, FaseRecurso.gabarito, 'x'), contains('deferidas'));
      expect(
        n.recorrer(j, FaseRecurso.inscricao, 'Diploma anexado no recurso'),
        isNull,
      );
      expect(
        n.recorrer(j, FaseRecurso.inscricao, 'de novo'),
        contains('já enviado'),
      );
      expect(
        n.julgarRecurso(j, FaseRecurso.inscricao, true, 'Documento aceito'),
        isNull,
      );
      expect(
        c.read(selecaoProvider).candidatura(j)!.situacao,
        Situacao.deferido,
      );
      expect(n.analisar(a, true), isNull);
      // ensalamento: condição especial primeiro, na sala 1
      expect(n.ensalar('ps-ext-$ano'), isNull);
      expect(c.read(selecaoProvider).candidatura(j)!.sala, contains('Sala 1'));
      // provas e desempate por idade
      expect(n.lancarRespostas(a, 'ABC'), contains('10 questões'));
      expect(n.lancarRespostas(a, 'ABCDEABCDE'), isNull);
      expect(n.lancarRespostas(j, 'ABCDEABCDE'), isNull);
      final e = c.read(selecaoProvider);
      final p = e.processo('ps-ext-$ano')!;
      expect(acertos(e.candidatura(a)!, p), 10);
      final cl = classificarCandidatos([
        e.candidatura(a)!,
        e.candidatura(j)!,
      ], p);
      expect(cl.first.numero, j); // mesma nota; José nasceu antes (1979)
      n.pontuar(a, pratica: 1);
      expect(
        classificarCandidatos([
          for (final x in c.read(selecaoProvider).candidaturas)
            if (x.processoId == p.id) x,
        ], p).first.numero,
        a,
      );
      expect(
        codigoBoleto(e.candidatura(a)!, p.funcoes.first),
        matches(RegExp(r'^\d{44}$')),
      );
    },
  );

  testWidgets('relatórios gerais: troca de relatório e colunas sem estouro', (
    tester,
  ) async {
    await _abrir(
      tester,
      tamanho: const Size(1366, 900),
      rota: '/relatorios-gerais',
    );
    expect(find.text('Relatórios gerais'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'adelmo');
    await tester.pumpAndSettle();
    expect(find.textContaining('Inep'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test(
    'rendimento: quadro estatístico, exportação ao histórico e dependências',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      final t = c.read(turmasRedeProvider).firstWhere((x) => x.id == 't-01-5a');
      final n = c.read(rendimentoProvider.notifier);
      final ano = c.read(hojeGestaoProvider).year;
      expect(faixaDe(4.9), 'Abaixo de 5');
      expect(faixaDe(10), '9 a 10');
      expect(n.exportarHistorico(t, ano), contains('Falta o rendimento final'));
      for (final a in c.read(listaDaTurmaProvider(t.id))) {
        c
            .read(diarioProvider.notifier)
            .rendimentoFinal(t.id, a.id, RendimentoFinal.promovido);
      }
      expect(n.exportarHistorico(t, ano), isNull);
      final h = c.read(rendimentoProvider).historico;
      expect(h.length, c.read(listaDaTurmaProvider(t.id)).length);
      expect(h.first.resultado, 'Promovido');
      expect(h.first.notas, isNotEmpty);
      final q = quadroEstatistico(
        t: t,
        matriculas: c.read(matriculasRedeProvider),
        remanejamentos: const [],
        d: c.read(diarioProvider),
        inicioAno: DateTime(ano, 2),
      );
      expect(q['Promovido'], h.length);
      final al = c.read(listaDaTurmaProvider(t.id)).first;
      expect(
        n.dependencia(
          DependenciaDisciplinar(
            alunoId: al.id,
            disciplina: 'Matemática',
            serieOrigem: '4º ano',
            ano: ano,
          ),
        ),
        isNull,
      );
      expect(
        n.dependencia(
          DependenciaDisciplinar(
            alunoId: al.id,
            disciplina: 'Matemática',
            serieOrigem: '4º ano',
            ano: ano,
          ),
        ),
        contains('já cadastrada'),
      );
      n.cumprir(al.id, 'Matemática');
      expect(c.read(rendimentoProvider).dependencias.single.cumprida, isTrue);
    },
  );

  testWidgets('rendimento abre para a professora da turma', (tester) async {
    for (final tam in const [Size(390, 844), Size(1366, 900)]) {
      await _abrir(
        tester,
        tamanho: tam,
        rota: '/rendimento',
        usuario: professora(),
      );
      expect(find.text('Rendimento escolar'), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });

  test(
    'lotação: inclusão, baixa, horário sem choque, falta e substituto eventual',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final esc01 = escolasDemo.firstWhere((e) => e.id == 'esc-01');
      c.read(sessaoProvider.notifier).entrarComo(usuarioEscolaDemo(esc01));
      final n = c.read(lotacaoProvider.notifier);
      final lt = c
          .read(lotacaoProvider)
          .lotacoes
          .firstWhere((l) => l.turmaId == 't-01-5a');
      expect(lt.servidorId, 'sv-prof-01');
      expect(
        n.incluir(
          't-01-5a',
          'sv-prof-01',
          disciplina: lt.disciplina,
          funcao: 'Regente',
          periodo: 'Manhã',
          inicio: DateTime.now(),
        ),
        contains('já lotado'),
      );
      expect(
        n.incluir(
          't-01-5a',
          'sv-prof-01',
          disciplina: 'Química',
          funcao: 'Regente',
          periodo: 'Manhã',
          inicio: DateTime.now(),
        ),
        contains('não cadastrada'),
      );
      expect(n.corrigir(lt.id, periodo: 'Tarde'), contains('SME'));
      expect(n.corrigir(lt.id, disciplina: 'Matemática'), isNull);
      // horário: mesma aula em outra turma do mesmo turno é barrada
      final outra = c
          .read(turmasRedeProvider)
          .firstWhere(
            (t) =>
                t.id != 't-01-5a' &&
                t.turno == 'Manhã' &&
                (t.etapa == Etapa.anosIniciais || t.etapa == Etapa.anosFinais),
          );
      expect(
        n.incluir(
          outra.id,
          'sv-prof-01',
          disciplina: 'Arte',
          funcao: 'Professor(a) de área',
          periodo: 'Manhã',
          inicio: DateTime.now(),
        ),
        isNull,
      );
      expect(n.aula('t-01-5a', 1, 1, 'sv-prof-01', 'Matemática'), isNull);
      expect(
        n.aula(outra.id, 1, 1, 'sv-prof-01', 'Arte'),
        contains('já tem aula'),
      );
      expect(n.aula(outra.id, 1, 2, 'sv-prof-01', 'Arte'), isNull);
      expect(
        n.aula('t-01-5a', 2, 1, 'sv-prof-02', 'Arte'),
        contains('não está lotado'),
      );
      // falta vai ao boletim
      final ano = c.read(hojeGestaoProvider).year,
          mes = c.read(hojeGestaoProvider).month;
      expect(
        n.falta(
          'sv-prof-01',
          'FJ',
          DateTime(ano, mes, 20),
          DateTime(ano, mes, 20),
          anexo: 'atestado.pdf',
        ),
        isNull,
      );
      expect(
        c
            .read(frequenciaProvider)
            .siglaDoDia('sv-prof-01', DateTime(ano, mes, 20)),
        'FJ',
      );
      expect(
        c.read(lotacaoProvider).anexosFalta.values,
        contains('atestado.pdf'),
      );
      // substituto só eventual; aceite e validação da SME
      expect(
        n.substituir(
          turmaId: 't-01-5a',
          titularId: 'sv-prof-01',
          eventualId: 'sv-prof-02',
          inicio: DateTime.now(),
          fim: DateTime.now(),
          horas: 5,
          justificativa: 'LS',
        ),
        contains('eventual'),
      );
      c
          .read(frequenciaProvider.notifier)
          .incluirNovo(
            Servidor(
              id: 'ev-x',
              nome: 'Eventual X',
              escolaId: 'rede',
              cargo: 'Professor(a) eventual',
              funcao: 'PEB I',
              vinculo: Vinculo.eventual,
              cargaSemanal: 0,
              matricula: 'EV-X',
              registro: 'EV-X',
              inicioContrato: DateTime.now(),
            ),
          );
      expect(
        n.substituir(
          turmaId: 't-01-5a',
          eventualId: 'ev-x',
          inicio: DateTime.now(),
          fim: DateTime.now(),
          horas: 5,
          justificativa: 'Turma livre',
        ),
        isNull,
      );
      final sub = c.read(lotacaoProvider).substituicoes.single;
      expect(n.validar(sub.id), contains('SME'));
      n.responder(sub.id, true);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      expect(n.validar(sub.id), isNull);
      expect(
        c.read(lotacaoProvider).substituicoes.single.status,
        StatusSubstituicao.validada,
      );
      expect(n.baixar(lt.id, ''), contains('motivo'));
      expect(n.baixar(lt.id, 'Remoção'), isNull);
      expect(
        c.read(lotacaoProvider).lotacoes.firstWhere((l) => l.id == lt.id).ativa,
        isFalse,
      );
    },
  );

  test(
    'HTPC: critérios, replicação, frequência em lote e parcial, relatórios',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c
          .read(sessaoProvider.notifier)
          .entrarComo(
            usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-01')),
          );
      final n = c.read(htpcProvider.notifier);
      final hoje = c.read(hojeGestaoProvider);
      final dia = DateTime(hoje.year, hoje.month, 2);
      expect(
        n.criar(
          titulo: 'x',
          data: dia,
          horas: 2,
          escolaId: 'esc-01',
          criterios: const CriteriosHtpc(sede: 'esc-01', disciplina: 'Química'),
        ),
        contains('Nenhum docente'),
      );
      expect(
        n.criar(
          titulo: 'HTPC 5º ano',
          data: dia,
          horas: 2,
          escolaId: 'esc-01',
          criterios: const CriteriosHtpc(sede: 'esc-01', serie: '5º ano'),
        ),
        isNull,
      );
      final h = c.read(htpcProvider).htpcs.single;
      expect(h.integrantes, contains('sv-prof-01'));
      expect(n.replicar(h.id, dia.add(const Duration(days: 7))), isNull);
      expect(c.read(htpcProvider).htpcs, hasLength(2));
      expect(
        n.frequencia(
          h.id,
          h.integrantes,
          SituacaoHtpc.parcial,
          horasCumpridas: 3,
        ),
        contains('parcial'),
      );
      expect(
        n.frequencia(
          h.id,
          h.integrantes,
          SituacaoHtpc.parcial,
          horasCumpridas: 1,
        ),
        isNull,
      );
      expect(
        c
            .read(frequenciaProvider)
            .faltasAula
            .where((f) => f.eventoId == h.id && f.servidorId == 'sv-prof-01')
            .single
            .horas,
        1,
      );
      expect(n.excluir(h.id), contains('frequência'));
      n.incluir(h.id, 'sv-prof-02');
      expect(
        n.lerCodigo(
          h.id,
          c.read(frequenciaProvider).servidor('sv-prof-02')!.matricula,
        ),
        isNull,
      );
      expect(
        c.read(htpcProvider).htpc(h.id)!.frequencia['sv-prof-02']!.situacao,
        SituacaoHtpc.presente,
      );
      n.excluirIntegrantes(h.id, {'sv-prof-02'});
      expect(
        c.read(htpcProvider).htpc(h.id)!.integrantes.contains('sv-prof-02'),
        isFalse,
      );
      final docentes = [
        for (final s in c.read(frequenciaProvider).servidores)
          if (s.professorId != null && s.escolaId == 'esc-01') s,
      ];
      expect(
        semHtpc(
          c.read(htpcProvider),
          docentes,
          DateTime(hoje.year, hoje.month),
          DateTime(hoje.year, hoje.month + 1, 0),
        ).any((s) => s.id == 'sv-prof-01'),
        isFalse,
      );
      // mesmo docente em dois HTPCs no mesmo dia
      expect(
        n.criar(
          titulo: 'Outro',
          data: dia,
          horas: 1,
          escolaId: 'esc-01',
          criterios: const CriteriosHtpc(sede: 'esc-01'),
        ),
        isNull,
      );
      expect(
        duplicados(
          c.read(htpcProvider),
          docentes,
        ).any((d) => d.$1.id == 'sv-prof-01'),
        isTrue,
      );
      expect(c.read(htpcProvider).auditoria.length, greaterThanOrEqualTo(4));
    },
  );

  test('suporte pedagógico: inscrição, validação, recurso e atribuição pela classificação', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(suporteProvider.notifier);
    expect(n.inscrever('sv-prof-01', const {}, const []), contains('cargo'));
    expect(
      n.inscrever(
        'sv-prof-01',
        {'Coordenador Pedagógico'},
        const [
          DocSuporte('Mestrado', 'm.pdf'),
          DocSuporte('Doutorado', 'd.pdf'),
        ],
      ),
      isNull,
    );
    expect(
      n.inscrever(
        'sv-prof-02',
        {'Coordenador Pedagógico'},
        const [DocSuporte('Mestrado', 'm.pdf')],
      ),
      isNull,
    );
    final a = c.read(suporteProvider).inscricoes[0],
        b = c.read(suporteProvider).inscricoes[1];
    expect(n.concluirValidacao(a.id), contains('todos'));
    n.validarDocumento(a.id, 0, true);
    n.validarDocumento(a.id, 1, false);
    n.validarDocumento(b.id, 0, true);
    expect(n.concluirValidacao(a.id), isNull);
    expect(n.concluirValidacao(b.id), isNull);
    final pa = c.read(suporteProvider).inscricoes[0].pontos;
    expect(pa, closeTo(3 + a.diasMagisterio * pontosPorDia, 1e-9));
    expect(n.responder(a.id, false), contains('recurso'));
    expect(n.responder(a.id, false, recurso: 'Doutorado concluído'), isNull);
    expect(
      n.julgarRecurso(a.id, 'Diploma aceito', revalidarTudo: true),
      isNull,
    );
    expect(c.read(suporteProvider).inscricoes[0].pontos, closeTo(pa + 5, 1e-9));
    expect(n.responder(b.id, true), isNull);
    expect(n.classificacao('Coordenador Pedagógico').first.id, a.id);
    expect(n.atribuir('vs-1'), isNull);
    expect(c.read(suporteProvider).vagas.first.atribuidaA, 'sv-prof-01');
    expect(n.atribuir('vs-1'), contains('já atribuída'));
  });

  test('consumos e suporte de TI', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioEscolaDemo(escolasDemo.firstWhere((e) => e.id == 'esc-03')),
        );
    final cn = c.read(consumoProvider.notifier);
    expect(
      cn.cadastrar(
        const PontoConsumo(
          id: 'x',
          escolaId: 'esc-03',
          tipo: TipoConsumo.telefone,
          codigo: '(18) 3606-0001',
        ),
      ),
      contains('Já'),
    );
    expect(
      cn.cadastrar(
        const PontoConsumo(
          id: 't3',
          escolaId: 'esc-03',
          tipo: TipoConsumo.telefone,
          codigo: '(18) 3606-0333',
        ),
      ),
      isNull,
    );
    expect(cn.lancar('t3', 2026, 3, 99.5), isNull);
    expect(c.read(consumoProvider).valor('t3', 2026, 3), 99.5);
    final n = c.read(osProvider.notifier);
    expect(n.abrir('esc-03', ''), contains('defeito'));
    expect(n.abrir('esc-03', 'Computador não liga'), isNull);
    final os = c.read(osProvider).last;
    expect(n.iniciar(os.id), contains('responsável'));
    n.editar(os.id, responsavel: 'Técnico');
    expect(n.excluir(os.id), isNull);
    expect(n.abrir('esc-03', 'Projetor'), isNull);
    final o2 = c.read(osProvider).last;
    n.editar(o2.id, responsavel: 'Técnico', previsao: DateTime.now());
    expect(c.read(osProvider).last.status, StatusOs.agendado);
    expect(n.excluir(o2.id), contains('não atendida'));
    expect(n.concluir(o2.id, 'ok'), contains('Inicie'));
    expect(n.iniciar(o2.id), isNull);
    expect(n.concluir(o2.id, ''), contains('observações'));
    expect(n.concluir(o2.id, 'Lâmpada trocada'), isNull);
    expect(n.reabrir(o2.id, StatusOs.andamento), isNull);
  });

  test('remoção: inscrição de efetivo, análise e remoção em cadeia', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(remocaoProvider.notifier);
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(n.inscrever(['esc-03'], ciente: false), contains('ciente'));
    expect(n.inscrever(['esc-01'], ciente: true), contains('atual'));
    expect(n.inscrever(['esc-03', 'esc-02'], ciente: true), isNull);
    final i = c.read(remocaoProvider).inscricoes.single;
    expect(n.alterarUnidades(i.id, ['esc-02', 'esc-03']), isNull);
    expect(c.read(remocaoProvider).inscricoes.single.log, hasLength(2));
    expect(n.analisar(i.id, true), contains('SME'));
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.analisar(i.id, true), isNull);
    n.remover();
    expect(c.read(remocaoProvider).inscricoes.single.removidoPara, 'esc-02');
  });

  test('formação: turma, gestor, frequência pelo tempo, fórum e avaliação', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(formacaoProvider.notifier);
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(n.criarTurma('X', 'A'), contains('coordenador'));
    expect(
      n.incluirAluno('tf-1', 'sv-prof-04'),
      isNull,
    ); // prof-01 é a gestora da turma
    final aula = c.read(formacaoProvider).aulas.first;
    n.assistir(aula.id, 'sv-prof-01', 10 * 60);
    expect(c.read(formacaoProvider).presente(aula, 'sv-prof-01'), isFalse);
    n.assistir(aula.id, 'sv-prof-01', 5 * 60);
    expect(c.read(formacaoProvider).presente(aula, 'sv-prof-01'), isTrue);
    expect(n.perguntar(aula.id, 'Como aplicar?'), isNull);
    expect(
      n.responder(
        c.read(formacaoProvider).forum.single.id,
        'Em roda de leitura',
      ),
      isNull,
    );
    expect(n.avaliar(aula.id, 'sv-prof-01', [0]), 1);
  });

  test('currículo adaptado: anamnese restrita e registros por perfil', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(curriculoProvider.notifier);
    c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
    expect(n.anamnese('al-3'), isNotNull);
    expect(n.excluirPsicopedagogo('pp-1'), contains('inative'));
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(n.anamnese('al-3'), isNull);
    expect(
      n.registrar(
        'al-3',
        TipoRegistro.relatorioAee,
        PerfilRegistro.regular,
        'x',
      ),
      contains('não é preenchido'),
    );
    expect(
      n.registrar(
        'al-3',
        TipoRegistro.competencias,
        PerfilRegistro.regular,
        'Lê frases curtas com apoio',
      ),
      isNull,
    );
    expect(
      n.registrar(
        'al-1',
        TipoRegistro.competencias,
        PerfilRegistro.regular,
        'x',
      ),
      contains('não indicado'),
    );
    c
        .read(sessaoProvider.notifier)
        .entrarComo(
          usuarioCoordenacaoDemo(
            escolasDemo.firstWhere((e) => e.id == 'esc-01'),
          ),
        );
    expect(
      n.prazo('esc-01', DateTime.now().subtract(const Duration(days: 3))),
      isNull,
    );
    c.read(sessaoProvider.notifier).entrarComo(professora());
    expect(
      n.registrar(
        'al-3',
        TipoRegistro.acompanhamento,
        PerfilRegistro.regular,
        'y',
      ),
      contains('Prazo'),
    );
  });

  test('simulados: gabarito de 45 questões, apuração e bloqueio de edição', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(simuladosProvider.notifier);
    final s = c.read(simuladosProvider).simulados.single;
    expect(s.questoes, hasLength(45));
    final gab = s.questoes.map((q) => q.gabarito).join();
    expect(resultado(s, gab).pct, 100);
    expect(n.lancar(s.id, 'al-1', gab), isNull);
    expect(n.importar(s.id, 'al-3;${'A' * 45}\nlixo'), 1);
    expect(n.salvar(s), contains('respostas lançadas'));
    expect(
      n.salvar(
        Simulado(
          id: 'novo',
          nome: 'P2',
          data: DateTime.now(),
          serie: '5º ano',
          questoes: const [QuestaoSimulado(1, 'F', 'D1', 'LP')],
        ),
      ),
      contains('Gabarito'),
    );
  });

  test('unidade: telefone principal, uniforme, lista em PDF e manutenção', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(unidadeProvider.notifier);
    expect(
      n.telefone(
        const TelefoneUnidade(
          escolaId: 'esc-01',
          ddd: '1',
          numero: '1',
          uso: '',
        ),
      ),
      contains('DDD'),
    );
    expect(
      n.telefone(
        const TelefoneUnidade(
          escolaId: 'esc-01',
          ddd: '18',
          numero: '3606-0002',
          uso: 'Direção',
          principal: true,
        ),
      ),
      isNull,
    );
    final tels = c.read(unidadeProvider).telefones;
    expect(tels.where((t) => t.principal).single.numero, '3606-0002');
    expect(
      n.uniforme(const UniformeAluno(alunoId: 'al-1', ano: 2026, tamanhos: {})),
      isNotNull,
    );
    expect(
      n.uniforme(
        const UniformeAluno(
          alunoId: 'al-1',
          ano: 2026,
          tamanhos: {'Camiseta': '10'},
        ),
      ),
      isNull,
    );
    n.entregar('al-1', 2026, true);
    expect(c.read(unidadeProvider).uniformes.single.recebido, isTrue);
    final r = n.novaReuniao('tur-01', DateTime(2026, 3, 10));
    n.presenca(r, 'al-1', true);
    expect(n.anexarLista(r, 'lista.jpg', null), contains('PDF'));
    expect(n.anexarLista(r, 'lista.pdf', null), isNull);
    n.excluirLista(r, 0);
    final reu = c.read(unidadeProvider).reunioes.single;
    expect(reu.presentes, {'al-1'});
    expect(reu.listas, isEmpty);
    expect(
      n.avaliarManutencao(
        'sol-1',
        const AvaliacaoManutencao(realizada: false, descricao: ' '),
      ),
      contains('Justifique'),
    );
    expect(
      n.avaliarManutencao(
        'sol-1',
        const AvaliacaoManutencao(
          realizada: true,
          descricao: 'Telhado trocado',
          qualidade: 6,
        ),
      ),
      contains('1 a 5'),
    );
    expect(
      n.avaliarManutencao(
        'sol-1',
        const AvaliacaoManutencao(
          realizada: true,
          descricao: 'Telhado trocado',
          qualidade: 5,
          servidor: 4,
          tempo: 3,
        ),
      ),
      isNull,
    );
  });

  test(
    'processos: tramitação, comissão de acúmulo, certificado e bloqueio',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      final n = c.read(processosProvider.notifier);
      expect(n.abrir(' ', 'Gabinete', 'Jurídico'), isNotNull);
      expect(n.abrir('Compra de livros', 'Gabinete', 'Jurídico'), isNull);
      final id = c.read(processosProvider).processos.single.id;
      expect(
        n.tramitar(id, 'Gabinete', StatusProcesso.deferido),
        contains('parecer'),
      );
      expect(
        n.tramitar(id, 'Recursos humanos', StatusProcesso.analise),
        isNull,
      );
      expect(
        c.read(processosProvider).processos.single.localAtual,
        'Recursos humanos',
      );
      expect(
        n.tramitar(
          id,
          'Gabinete',
          StatusProcesso.deferido,
          parecer: 'De acordo',
        ),
        isNull,
      );
      final p = c.read(processosProvider).processos.single;
      expect(p.status, StatusProcesso.deferido);
      expect(p.tramites.last.de, 'Recursos humanos');

      expect(
        n.requererAcumulo('s1', '', [('Professor', 'Rede', 30, 'a.pdf')]),
        contains('dois'),
      );
      expect(
        n.requererAcumulo('s1', '', [
          ('Professor', 'Rede', 40, 'a.pdf'),
          ('Professor', 'Estado', 40, 'b.pdf'),
        ]),
        contains('limite'),
      );
      expect(
        n.requererAcumulo('s1', 'Port. 1/2026', [
          ('Professor', 'Rede', 30, 'a.pdf'),
          ('Professor', 'Estado', 24, 'b.pdf'),
        ]),
        isNull,
      );
      final a = c.read(processosProvider).acumulos.single;
      expect(
        n.parecer(a.id, comissaoAcumulo.first, ParecerComissao.devolvido),
        isNotNull,
      );
      for (final i in comissaoAcumulo) {
        n.parecer(a.id, i, ParecerComissao.assinado);
      }
      expect(n.validado(c.read(processosProvider).acumulos.single), isTrue);

      expect(
        n.certificado(
          CertificadoRede(
            id: 'C1',
            titulo: 'Formação BNCC',
            nome: 'Participante',
            rg: '',
            cpf: '',
            cargaHoraria: 0,
            data: DateTime(2026),
            mesInicio: 'março',
            mesFim: 'junho',
            ano: 2026,
          ),
        ),
        isNotNull,
      );

      n.bloquear(emailEscolaDemo('esc-03'), '/financeiro', true);
      c.read(sessaoProvider.notifier).entrarComo(_escola03());
      expect(c.read(rotasBloqueadasProvider), {'/financeiro'});
      expect(c.read(processosProvider).log, isNotEmpty);
    },
  );

  test('histórico: anos da rede e de fora, ordenados', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(processosProvider.notifier);
    expect(
      n.linhaExterna(
        const LinhaHistorico(
          alunoId: 'al-1',
          ano: 2019,
          serie: '',
          escola: 'X',
          notas: {},
          resultado: '',
        ),
      ),
      isNotNull,
    );
    expect(
      n.linhaExterna(
        const LinhaHistorico(
          alunoId: 'al-1',
          ano: 2019,
          serie: '1º ano',
          escola: 'Escola estadual de exemplo',
          notas: {'Matemática': 7},
          resultado: 'Aprovado',
          foraDaRede: true,
        ),
      ),
      isNull,
    );
    final h = historicoDoAluno(
      c.read(rendimentoProvider),
      c.read(processosProvider),
      'al-1',
    );
    expect(h.first.ano, 2019);
    expect(h.first.foraDaRede, isTrue);
    for (var i = 1; i < h.length; i++) {
      expect(h[i].ano >= h[i - 1].ano, isTrue);
    }
  });

  test('rota: estimativa pela linha reta e escola mais próxima', () {
    final casa = coordenadasEscolas['esc-01']!;
    final r = rotaEstimada(casa, coordenadasEscolas['esc-03']!, ModoRota.pe);
    expect(r.estimada, isTrue);
    expect(r.minutos, closeTo(r.km / 5 * 60, .001));
    expect(escolasMaisProximas(casa, escolasDemo).first.$1.id, 'esc-01');
  });

  testWidgets('módulo bloqueado some do menu e não abre', (tester) async {
    final c = await _abrir(
      tester,
      tamanho: const Size(1366, 2600),
      rota: '/escolas/esc-03',
      usuario: _escola03(),
    );
    await _tocar(tester, find.text('Prédio e materiais'));
    expect(find.text('Unidade escolar'), findsWidgets);
    c
        .read(processosProvider.notifier)
        .bloquear(emailEscolaDemo('esc-03'), '/unidade', true);
    await tester.pumpAndSettle();
    expect(find.text('Unidade escolar'), findsNothing);
    c.read(roteadorGestaoProvider).go('/unidade');
    await tester.pumpAndSettle();
    expect(find.text('Módulo bloqueado'), findsOneWidget);
  });

  testWidgets('unidade e processos: todas as abas abrem sem estouro', (
    tester,
  ) async {
    for (final (rota, abas) in const [
      (
        '/unidade',
        [
          'Cadastro',
          'APM',
          'Uniformes',
          'Não docentes',
          'Reunião de pais',
          'Frequência diária',
          'Manutenções',
        ],
      ),
      (
        '/processos',
        [
          'Tramitação',
          'Acúmulo de cargo',
          'Certificados',
          'Histórico escolar',
          'Carteirinhas',
          'Permissões',
          'Registro de alterações',
        ],
      ),
    ]) {
      for (final tam in const [Size(390, 844), Size(1366, 900)]) {
        await _abrir(tester, tamanho: tam, rota: rota);
        for (final a in abas) {
          await _tocar(tester, find.widgetWithText(ChoiceChip, a));
          expect(tester.takeException(), isNull, reason: '$rota $a $tam');
        }
      }
    }
  });

  test(
    'transporte: requisição aceita entra na viagem; km calculado sozinho',
    () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(transporteProvider.notifier);
      c.read(sessaoProvider.notifier).entrarComo(_escola03());
      expect(n.requisitar('al-4', 'esc-03', ' '), contains('motivo'));
      expect(n.requisitar('al-4', 'esc-03', 'Zona rural'), isNull);
      final id = c.read(transporteProvider).requisicoes.last.id;
      expect(n.aceitar(id, 'V01'), contains('Secretaria'));
      c.read(sessaoProvider.notifier).entrarComo(usuarioDemoGestao);
      expect(n.recusar('rq-1', ''), contains('Justifique'));
      expect(n.recusar('rq-1', 'Mora a menos de 2 km'), isNull);
      expect(n.aceitar(id, 'V01'), isNull);
      final e = c.read(transporteProvider);
      expect(e.viagemDoAluno('al-4')?.id, 'V01');
      expect(
        e.requisicoes.firstWhere((r) => r.id == id).status,
        StatusRequisicao.aceita,
      );

      final km = kmRota(e.rota('R01')!);
      expect(km.util, greaterThan(0));
      expect(km.ocioso, greaterThan(0));
      expect(km.total, closeTo(km.util + km.ocioso, 1e-9));
      expect(n.excluirRota('R01'), contains('viagem'));
      expect(
        n.salvarViagem(
          const Viagem(
            id: 'V09',
            rota: 'R01',
            patrimonio: 'PAT-0101',
            motoristaId: 'mot-2',
            idaInicio: '06:00',
            idaFim: '06:40',
            voltaInicio: '12:00',
            voltaFim: '12:40',
          ),
        ),
        contains('vencido'),
      );
      expect(
        n.salvarViagem(
          const Viagem(
            id: 'V09',
            rota: 'R01',
            patrimonio: 'PAT-0101',
            motoristaId: 'mot-1',
            idaInicio: '07:00',
            idaFim: '06:40',
            voltaInicio: '12:00',
            voltaFim: '12:40',
          ),
        ),
        contains('depois'),
      );
      expect(
        n.salvarMotorista(
          Motorista(
            id: 'm',
            nome: 'X',
            categoriaCnh: 'B',
            validadeCnh: DateTime(2030),
            validadeCurso: DateTime(2030),
          ),
        ),
        contains('art. 138'),
      );
      final v = c.read(transporteProvider).viagens.first;
      expect(
        statusVeiculo(
          v,
          (-21.25, -50.64),
          (-21.25, -50.64),
          DateTime(2026, 3, 2, 6, 30),
        ),
        StatusVeiculo.parado,
      );
      expect(
        statusVeiculo(
          v,
          (-21.25, -50.64),
          (-21.26, -50.64),
          DateTime(2026, 3, 2, 7, 30),
        ),
        StatusVeiculo.atrasado,
      );
      expect(
        statusVeiculo(v, null, (-21.26, -50.64), DateTime(2026, 3, 2, 14)),
        StatusVeiculo.finalizado,
      );
    },
  );

  test('alimentação: TACO, receita, cardápio, unicidade e estoque', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(alimentacaoProvider.notifier);
    final e = c.read(alimentacaoProvider);
    // arroz com feijão: 90 g de arroz e 70 g de feijão (TACO) + óleo e sal
    final p = e.porcao(e.receita('rc-1')!);
    expect(p.n.kcal, closeTo(128 * .9 + 76 * .7 + 884 * .03, .01));
    expect(p.n.sodio, closeTo(1 * .9 + 2 * .7 + 39340 * .008, .01));
    final r = e.resumo(e.cardapios.single);
    expect(r.total, closeTo(r.semanal * 4, 1e-6));
    expect(referenciaPnae['Ensino fundamental (6 a 10 anos)']![20]!.$1, 329);
    expect(
      n.salvarProduto(
        const ProdutoAlimento(
          codigo: 'AL001',
          nome: 'Outro',
          unidade: 'kg',
          tipo: '',
          embalagem: '',
          valor: 1,
          por100g: Nutrientes(),
        ),
      ),
      contains('Código'),
    );
    expect(
      n.salvarProduto(
        const ProdutoAlimento(
          codigo: 'AL999',
          nome: 'arroz tipo 1 (cozido)',
          unidade: 'kg',
          tipo: '',
          embalagem: '',
          valor: 1,
          por100g: Nutrientes(),
        ),
      ),
      contains('Nome'),
    );
    expect(n.tipoReceita('Salada'), isNotNull);
    expect(n.tipoReceita('Sopa'), isNull);
    expect(n.entrada('AL003', 5), contains('validade'));
    expect(n.entrada('AL003', 5, validade: DateTime(2030)), isNull);
    expect(
      n.saida('AL001', 999, DestinoSaida.unidade),
      contains('insuficiente'),
    );
    expect(n.saida('AL001', 5, DestinoSaida.cozinhaPiloto), isNull);
    expect(c.read(alimentacaoProvider).movimentos, hasLength(2));
    expect(
      alertasEstoque(c.read(alimentacaoProvider), c.read(hojeGestaoProvider)),
      isNotEmpty,
    );
  });

  test('biblioteca: ISBN, tombo único, empréstimo, renovação e reserva', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(bibliotecaProvider.notifier);
    // exemplos da ISO 2108 / Agência ISBN
    expect(isbnValido('978-0-306-40615-7'), isTrue);
    expect(isbnValido('0-306-40615-2'), isTrue);
    expect(isbnValido('978-0-306-40615-6'), isFalse);
    expect(
      n.salvarObra(
        const Obra(id: 'x', titulo: 'T', autores: ['A'], isbn: '9780306406156'),
      ),
      contains('ISBN'),
    );
    expect(
      n.tombar(
        const Exemplar(
          tombo: '000001',
          obraId: 'ob-1',
          bibliotecaId: 'esc-01',
          localizacao: '',
        ),
      ),
      contains('Tombo'),
    );
    expect(n.proximoTombo(), '000005');
    // leitor da comunidade está com empréstimo atrasado
    expect(n.emprestar('000001', 'le-1'), contains('atraso'));
    expect(n.renovar('000003'), contains('atrasado'));
    expect(n.devolver('000003'), isNull);
    expect(n.emprestar('000004', 'le-1'), contains('não circulante'));
    expect(n.emprestar('000001', 'le-1'), isNull);
    expect(n.emprestar('000001', 'le-1'), contains('emprestado'));
    expect(n.renovar('000001'), isNull);
    expect(n.renovar('000001'), contains('Limite'));
    expect(
      n.salvarLeitor(
        const Leitor(
          id: 'le-2',
          nome: 'Aluno',
          grupo: GrupoLeitor.aluno,
          origemId: 'al-1',
        ),
      ),
      isNull,
    );
    expect(
      n.salvarLeitor(
        const Leitor(
          id: 'le-3',
          nome: 'Aluno',
          grupo: GrupoLeitor.aluno,
          origemId: 'al-1',
        ),
      ),
      contains('Já cadastrado'),
    );
    expect(n.reservar('ob-3', 'le-2'), contains('disponível'));
    expect(n.emprestar('000003', 'le-1'), isNull);
    expect(n.reservar('ob-3', 'le-2'), isNull);
    expect(n.renovar('000003'), contains('reservada'));
  });

  testWidgets('transporte, alimentação e biblioteca: abas sem estouro', (
    tester,
  ) async {
    for (final (rota, abas) in const [
      (
        '/transporte',
        [
          'Requisições',
          'Rotas',
          'Viagens',
          'Frota e motoristas',
          'Mapa ao vivo',
          'Manutenção e abastecimento',
          'Relatórios',
        ],
      ),
      (
        '/alimentacao',
        ['Cardápios', 'Receitas', 'Produtos', 'Estoque', 'Alunos atendidos'],
      ),
      ('/biblioteca', ['Acervo', 'Circulação', 'Leitores', 'Relatórios']),
    ]) {
      for (final tam in const [Size(390, 844), Size(1366, 900)]) {
        await _abrir(tester, tamanho: tam, rota: rota);
        for (final a in abas) {
          await _tocar(tester, find.widgetWithText(ChoiceChip, a));
          expect(tester.takeException(), isNull, reason: '$rota $a $tam');
        }
      }
    }
  });

  test('menu: 39 módulos em 8 grupos; a escola não vê os da rede', () {
    final todas = [
      for (final g in gruposMenu)
        for (final i in g.itens) i.rota,
    ];
    expect(gruposMenu, hasLength(8));
    expect(todas, hasLength(39));
    expect(todas.toSet(), hasLength(39));
    final escola = [
      for (final g in gruposDe(_escola03()))
        for (final i in g.itens) i.rota,
    ];
    for (final r in [
      '/selecao',
      '/vaar',
      '/integracao-sed',
      '/sistema',
      '/financeiro',
    ]) {
      expect(escola, isNot(contains(r)), reason: r);
    }
    expect(escola, contains('/unidade'));
    final prof = gruposDe(professora());
    expect(prof.map((g) => g.titulo), [
      'Sala de aula',
      'Equipe escolar',
      'Formação e eventos',
    ]);
    expect(prof.expand((g) => g.itens).map((i) => i.rota).toSet(), {
      '/diario',
      '/pei',
      '/portfolio',
      '/tarefas',
      '/rendimento',
      '/formacao',
      '/curriculo-adaptado',
      '/calendarios',
      '/atribuicao',
      '/htpc',
      '/remocao',
      '/suporte-pedagogico',
    });
    expect(
      gruposDe(
        usuarioDemoGestao,
        bloqueadas: {
          '/sistema',
          '/financeiro',
          '/processos',
          '/integracao-sed',
        },
      ).map((g) => g.titulo),
      isNot(contains('Secretaria e sistema')),
    );
  });

  test('PoC: ficha do não docente, brasão, notícias e geolocalização', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final u = c.read(unidadeProvider.notifier);
    expect(
      u.salvarFicha('s1', {'CPF': '12345678901', 'Nome': 'X'}, null),
      contains('CPF'),
    );
    expect(
      u.salvarFicha('s1', {'CPF': '123.456.789-01', 'Nome': ''}, null),
      contains('nome'),
    );
    expect(
      u.salvarFicha('s1', {
        'CPF': '123.456.789-01',
        'Nome': 'Funcionário de exemplo',
      }, Uint8List(10)),
      isNull,
    );
    expect(c.read(unidadeProvider).fichas['s1']!.$2, hasLength(10));
    u.definirLogo(Uint8List.fromList([1, 2, 3]));
    expect(c.read(unidadeProvider).logo, isNotNull);

    final n = c.read(noticiasProvider.notifier);
    expect(n.publicar('', 'x', PublicoNoticia.todos), isNotNull);
    expect(n.publicar('Aviso', 'Texto', PublicoNoticia.comunidade), isNull);
    expect(c.read(noticiasProvider).first.titulo, 'Aviso');

    // a geolocalização informada na ficha não se perde em outra edição
    final pr = c.read(prontuariosProvider.notifier);
    pr.mudar('al-1', (x) => x.copiar(latitude: -21.25, longitude: -50.64));
    pr.mudar('al-1', (x) => x.copiar(complemento: 'Fundos'));
    final p = c.read(prontuarioProvider('al-1'));
    expect(p.latitude, -21.25);
    expect(p.temGeolocalizacao, isTrue);
  });

  test('PoC: frequência diária por disciplina não mistura com a da turma', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final d = c.read(diarioProvider.notifier);
    final dia = DateTime(2026, 3, 2);
    d.chamada('tur-01|Matemática', dia, {'al-1'});
    final e = c.read(diarioProvider);
    expect(e.faltas['tur-01|Matemática']![diaIso(dia)], {'al-1'});
    expect(
      e.faltas['tur-01']?[diaIso(dia)]?.contains('al-1') ?? false,
      isFalse,
    );
  });

  testWidgets('portal público abre sem login', (tester) async {
    await _abrir(
      tester,
      tamanho: const Size(390, 844),
      rota: '/portal',
      logado: false,
    );
    expect(find.text('Educação de Guararapes'), findsWidgets);
    expect(find.text('Vida escolar do aluno'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
