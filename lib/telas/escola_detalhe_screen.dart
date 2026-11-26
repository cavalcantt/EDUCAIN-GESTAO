import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'solicitacoes_screen.dart';

const _corEtapa = {
  Etapa.creche: CorGestao.rosa,
  Etapa.preEscola: CorGestao.roxo,
  Etapa.anosIniciais: CorGestao.primary,
  Etapa.anosFinais: CorGestao.ciano,
  Etapa.eja: CorGestao.laranja,
};

/// Painel de uma unidade: matrículas, frequência, rendimento, IDEB, turmas,
/// alunos em alerta, programas e infraestrutura.
class EscolaDetalheScreen extends ConsumerWidget {
  const EscolaDetalheScreen({super.key, required this.escolaId});
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final escola = escolaPorId(ref.watch(escolasProvider), escolaId);
    if (escola == null) {
      return PaginaGestao(
        titulo: 'Unidade não encontrada',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Não achamos essa unidade',
            texto: 'O endereço pode estar errado ou a unidade foi removida.',
            acao: FilledButton(
              onPressed: () => context.go('/escolas'),
              child: const Text('Ver todas as unidades'),
            ),
          ),
        ],
      );
    }
    final e = escola;
    final m = ref.watch(metricasRedeProvider);
    final turmas = ref
        .watch(turmasProvider)
        .where((t) => t.escolaId == e.id)
        .toList();
    final alunos = ref
        .watch(alunosProvider)
        .where((a) => a.escolaId == e.id && a.situacao != SituacaoAluno.regular)
        .toList();
    final chamados = ref
        .watch(solicitacoesProvider)
        .where((c) => c.escolaId == e.id)
        .toList();
    final alertas = alertasDaEscola(e);
    final largo = ehLargo(context);
    final professores = [
      for (final p in ref.watch(professoresProvider))
        if (p.escolaId == e.id) p,
    ];
    final novo = e.indicadoresPendentes;
    // a secretaria escolar abre o sistema aqui: não tem pra onde voltar
    final daRede = ref.watch(escopoEscolaProvider) == null;
    final mats = [
      for (final m in ref.watch(matriculasRedeProvider))
        if (m.escolaId == e.id) m,
    ];
    final alunosRede = ref.watch(alunosRedeProvider);
    final ativas = mats.where((m) => m.ativa).toList();
    final pendentes = ativas
        .where(
          (m) => m
              .faltando(
                comLaudo: alunoPorId(alunosRede, m.alunoId)?.temAee ?? false,
              )
              .isNotEmpty,
        )
        .length;
    String ou(String v) => v.isEmpty ? 'a cadastrar' : v;

    Widget lado(Widget a, Widget b, {int fa = 1, int fb = 1}) => largo
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: fa, child: a),
              const SizedBox(width: 12),
              Expanded(flex: fb, child: b),
            ],
          )
        : Column(children: [a, const SizedBox(height: 12), b]);

    final matriculas = CardGestao(
      titulo: 'Matrículas por etapa',
      subtitulo:
          'Total de ${fmtInt(e.qtdAlunos)} · $fonteMatriculas '
          '(divisão estimada)',
      icone: Icons.stacked_bar_chart_rounded,
      corIcone: CorGestao.roxo,
      child: ColunasVerticais(
        itens: [
          for (final et in e.etapas)
            ItemBarra(
              et.curto,
              e.matriculasPorEtapa[et]!.toDouble(),
              cor: _corEtapa[et]!,
            ),
        ],
      ),
    );
    final cards = <Widget>[
      lado(
        CardGestao(
          titulo: 'Matrículas no sistema',
          subtitulo: 'Alunos com cadastro completo no EducaIN',
          icone: Icons.assignment_ind_rounded,
          corIcone: CorGestao.success,
          acao: TextButton(
            onPressed: () => context.go('/matriculas'),
            child: const Text('Abrir'),
          ),
          child: Column(
            children: [
              _LinhaPrograma(
                Icons.how_to_reg_rounded,
                'Ativas',
                '${ativas.length}',
              ),
              _LinhaPrograma(
                Icons.login_rounded,
                'Recebidas por transferência',
                '${mats.where((m) => m.tipo == TipoMatricula.transferenciaRede || m.tipo == TipoMatricula.transferenciaExterna).length}',
              ),
              _LinhaPrograma(
                Icons.logout_rounded,
                'Transferidas',
                '${mats.where((m) => m.situacao == SituacaoMatricula.transferida).length}',
              ),
              _LinhaPrograma(
                Icons.assignment_late_rounded,
                'Com documento pendente',
                '$pendentes',
                alerta: pendentes > 0,
              ),
            ],
          ),
        ),
        CardGestao(
          titulo: 'Cadastro da unidade',
          icone: Icons.apartment_rounded,
          acao: TextButton(
            onPressed: () => context.go('/escolas/${e.id}/editar'),
            child: const Text('Editar'),
          ),
          child: Column(
            children: [
              _LinhaPrograma(Icons.person_rounded, 'Direção', ou(e.diretor)),
              _LinhaPrograma(
                Icons.person_outline_rounded,
                'Vice-direção',
                ou(e.viceDiretor),
              ),
              _LinhaPrograma(
                Icons.menu_book_rounded,
                'Coordenação',
                ou(e.coordenador),
              ),
              _LinhaPrograma(
                Icons.badge_rounded,
                'Secretaria escolar',
                ou(e.secretarioEscolar),
              ),
              _LinhaPrograma(Icons.call_rounded, 'Telefone', ou(e.telefone)),
              _LinhaPrograma(Icons.mail_rounded, 'E-mail', ou(e.email)),
              _LinhaPrograma(
                Icons.schedule_rounded,
                'Turnos',
                e.turnos.isEmpty
                    ? 'a cadastrar'
                    : [
                        for (final t in turnosEscolares)
                          if (e.turnos.contains(t)) t,
                      ].join(', '),
              ),
              _LinhaPrograma(
                Icons.account_balance_rounded,
                'CNPJ da APM',
                ou(e.cnpj),
              ),
            ],
          ),
        ),
      ),
      if (novo)
        matriculas
      else
        lado(
          matriculas,
          CardGestao(
            titulo: 'Frequência mês a mês',
            subtitulo: 'Linha clara: média da rede',
            icone: Icons.show_chart_rounded,
            corIcone: CorGestao.frequencia(e.frequenciaMedia),
            child: CurvaMensal(
              valores: e.frequenciaMensal,
              comparacao: m.frequenciaMensal,
              cor: CorGestao.frequencia(e.frequenciaMedia),
              meta: 90,
            ),
          ),
          fb: 2,
        ),
      if (novo)
        const SizedBox.shrink()
      else if (e.aprovacao != null)
        lado(
          CardGestao(
            titulo: 'Rendimento',
            subtitulo: 'Situação dos alunos no ano anterior',
            icone: Icons.donut_large_rounded,
            corIcone: CorGestao.success,
            child: Rosca(
              centro: fmtPct(e.aprovacao!),
              legendaCentro: 'aprovação',
              tamanho: 140,
              fatias: [
                Fatia('Aprovação', e.aprovacao!, CorGestao.success),
                Fatia('Reprovação', e.reprovacao!, CorGestao.warning),
                Fatia('Abandono', e.abandono!, CorGestao.danger),
              ],
            ),
          ),
          CardGestao(
            titulo: 'IDEB',
            subtitulo: 'Resultado contra a meta (Saeb + aprovação)',
            icone: Icons.emoji_events_rounded,
            corIcone: CorGestao.accent,
            child: Column(
              children: [
                if (e.idebAnosIniciais != null)
                  ComparacaoMeta(
                    rotulo: 'Anos iniciais',
                    resultado: e.idebAnosIniciais!,
                    meta: e.metaAnosIniciais!,
                  ),
                if (e.idebAnosFinais != null) ...[
                  const Divider(height: 24),
                  ComparacaoMeta(
                    rotulo: 'Anos finais',
                    resultado: e.idebAnosFinais!,
                    meta: e.metaAnosFinais!,
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(child: Text('Distorção idade-série')),
                    EtiquetaGestao(
                      fmtPct(e.distorcaoIdadeSerie!),
                      cor: e.distorcaoIdadeSerie! > 10
                          ? CorGestao.danger
                          : CorGestao.success,
                    ),
                  ],
                ),
              ],
            ),
          ),
        )
      else
        CardGestao(
          titulo: 'Educação infantil',
          icone: Icons.child_care_rounded,
          corIcone: CorGestao.rosa,
          child: const Text(
            'Na creche e na pré-escola não há reprovação nem IDEB: o '
            'acompanhamento é por relatório descritivo do desenvolvimento e '
            'pela frequência.',
          ),
        ),
      lado(
        CardGestao(
          titulo: 'Turmas',
          subtitulo: '${e.qtdTurmas} turmas · exemplos abaixo',
          icone: Icons.class_rounded,
          child: turmas.isEmpty
              ? const Text('Nenhuma turma de exemplo cadastrada nesta unidade.')
              : ListaComVerMais(
                  children: [
                    for (final t in turmas)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.nome,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${t.turno} · ${t.professorRegente}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: CorGestao.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${t.qtdAlunos}/${t.capacidade} alunos',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  const SizedBox(height: 4),
                                  BarraProgresso(
                                    valor: t.frequenciaMedia / 100,
                                    cor: CorGestao.frequencia(
                                      t.frequenciaMedia,
                                    ),
                                    altura: 6,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'freq. ${fmtPct(t.frequenciaMedia)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: CorGestao.frequencia(
                                        t.frequenciaMedia,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        CardGestao(
          titulo: 'Alunos em acompanhamento',
          subtitulo: 'Busca ativa e educação especial',
          icone: Icons.person_search_rounded,
          corIcone: CorGestao.danger,
          child: alunos.isEmpty
              ? const Text('Nenhum aluno em alerta nos exemplos desta unidade.')
              : ListaComVerMais(
                  children: [
                    for (final a in alunos)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () => context.go('/alunos/${a.id}'),
                        leading: AvatarIniciais(
                          a.iniciais,
                          cor: a.situacao == SituacaoAluno.aee
                              ? CorGestao.roxo
                              : CorGestao.danger,
                        ),
                        title: Text(
                          a.nome,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          a.situacao == SituacaoAluno.aee
                              ? 'AEE'
                              : '${a.faltasConsecutivas} faltas seguidas',
                        ),
                        trailing: EtiquetaGestao(
                          fmtPct(a.frequenciaPercent),
                          cor: CorGestao.frequencia(a.frequenciaPercent),
                        ),
                      ),
                  ],
                ),
        ),
      ),
      CardGestao(
        titulo: 'Professores cadastrados',
        subtitulo:
            '${professores.length} no EducaIN · '
            '${e.professores} lotados segundo a Secretaria',
        icone: Icons.badge_rounded,
        corIcone: CorGestao.ciano,
        acao: TextButton.icon(
          onPressed: () => context.go('/professores/novo?escola=${e.id}'),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Cadastrar'),
        ),
        child: professores.isEmpty
            ? const Text('Nenhum professor cadastrado nesta unidade ainda.')
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in professores)
                    ActionChip(
                      avatar: CircleAvatar(
                        backgroundColor: CorGestao.primarySoft,
                        child: Text(
                          p.iniciais,
                          style: const TextStyle(fontSize: 9),
                        ),
                      ),
                      label: Text(
                        p.componente.isEmpty
                            ? '${p.nome} · ${p.funcao.rotulo}'
                            : '${p.nome} · ${p.componente}',
                      ),
                      onPressed: () =>
                          context.go('/professores/${p.id}/editar'),
                    ),
                ],
              ),
      ),
      lado(
        CardGestao(
          titulo: 'Programas e recursos',
          icone: Icons.volunteer_activism_rounded,
          corIcone: CorGestao.laranja,
          child: Column(
            children: [
              _LinhaPrograma(
                Icons.restaurant_rounded,
                'Alimentação escolar (PNAE)',
                '${fmtInt(e.refeicoesDia)} refeições/dia',
              ),
              _LinhaPrograma(
                Icons.family_restroom_rounded,
                'Bolsa Família · Sistema Presença',
                '${e.alunosBolsaFamilia} alunos · '
                    '${fmtPct(e.presencaInformada, 0)} informado',
                alerta: e.presencaInformada < 85,
              ),
              _LinhaPrograma(
                Icons.directions_bus_rounded,
                'Transporte escolar',
                e.alunosTransportados == 0
                    ? 'Não usa'
                    : '${e.alunosTransportados} alunos',
              ),
              _LinhaPrograma(
                Icons.savings_rounded,
                'Saldo do PDDE',
                fmtReais(e.saldoPdde),
              ),
              _LinhaPrograma(
                Icons.accessibility_new_rounded,
                'Educação especial (AEE)',
                '${e.alunosAee} alunos',
              ),
            ],
          ),
        ),
        CardGestao(
          titulo: 'Censo, infraestrutura e solicitações',
          icone: Icons.fact_check_rounded,
          corIcone: CorGestao.ciano,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AnelProgresso(
                    valor: e.censoConferido / 100,
                    texto: fmtPct(e.censoConferido, 0),
                    cor: e.censoConferido >= 90
                        ? CorGestao.success
                        : e.censoConferido >= 75
                        ? CorGestao.warning
                        : CorGestao.danger,
                    tamanho: 64,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'dos registros conferidos para o Censo Escolar desta '
                      'unidade',
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: [
                  AnelProgresso(
                    valor: e.infraAtendida,
                    texto: fmtPct(e.infraAtendida * 100, 0),
                    cor: e.infraAtendida >= .95
                        ? CorGestao.success
                        : e.infraAtendida >= .8
                        ? CorGestao.warning
                        : CorGestao.danger,
                    tamanho: 64,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'da infraestrutura esperada '
                      '(${e.infraEsperada.length - e.infraFaltando.length} '
                      'de ${e.infraEsperada.length} itens do Censo)',
                    ),
                  ),
                ],
              ),
              if (e.infraFaltando.isNotEmpty) ...[
                const SizedBox(height: 10),
                EtiquetasComVerMais(
                  titulo: 'Falta na unidade — ${e.nome}',
                  icone: Icons.construction_rounded,
                  etiquetas: [
                    for (final i in e.infraFaltando)
                      (i.nome, CorGestao.warning),
                  ],
                ),
              ],
              const Divider(height: 24),
              if (chamados.isEmpty)
                const Text('Nenhuma solicitação enviada à Secretaria.')
              else
                ListaComVerMais(
                  children: [
                    for (final c in chamados)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => context.go('/solicitacoes/${c.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(child: Text(c.titulo)),
                              const SizedBox(width: 8),
                              EtiquetaGestao(
                                c.status.rotulo,
                                cor: corDoStatus(c.status),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ];

    return PaginaGestao(
      titulo: e.nome,
      cabecalho: CabecalhoGradiente(
        voltar: daRede,
        sobrelinha: daRede
            ? '${e.tipo.rotulo} · ${e.bairro}'
            : '${e.tipo.rotulo} · ${e.bairro} · Secretaria escolar',
        titulo: e.nome,
        subtitulo:
            '${e.endereco} · INEP ${e.codigoInep.isEmpty ? 'a confirmar' : e.codigoInep}'
            ' · Direção ${e.diretor.isEmpty ? 'a cadastrar' : e.diretor}',
        chips: [for (final et in e.etapas) et.curto],
        acoes: [
          BotaoNoGradiente(
            rotulo: 'Editar cadastro',
            icone: Icons.edit_rounded,
            onPressed: () => context.go('/escolas/${e.id}/editar'),
          ),
          BotaoNoGradiente(
            rotulo: 'Turmas',
            icone: Icons.class_rounded,
            onPressed: () => context.push('/escolas/${e.id}/turmas'),
          ),
          BotaoNoGradiente(
            rotulo: 'Matricular aluno',
            icone: Icons.person_add_alt_1_rounded,
            onPressed: () => context.go('/alunos/novo?escola=${e.id}'),
          ),
          BotaoNoGradiente(
            rotulo: 'Matrículas',
            icone: Icons.assignment_ind_rounded,
            onPressed: () => context.go('/matriculas'),
          ),
          BotaoNoGradiente(
            rotulo: 'Documentos da unidade',
            icone: Icons.description_rounded,
            onPressed: () => _abrirDocumentos(context, e),
          ),
          BotaoNoGradiente(
            rotulo: 'Nova solicitação',
            icone: Icons.add_task_rounded,
            onPressed: () => context.go('/solicitacoes/nova?escola=${e.id}'),
          ),
        ],
      ),
      children: [
        if (novo)
          const AvisoExemplo(
            'Unidade recém-cadastrada: frequência, rendimento e os outros '
            'indicadores aparecem quando a escola começar a lançar o diário '
            'de classe.',
          ),
        if (alertas.isNotEmpty)
          Entrada(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CorGestao.dangerSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Pede atenção:',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: CorGestao.danger,
                    ),
                  ),
                  for (final a in alertas)
                    EtiquetaGestao(a, cor: CorGestao.danger),
                ],
              ),
            ),
          ),
        GradeGestao(
          larguraCard: 165,
          maxColunas: 5,
          children: [
            IndicadorGestao(
              rotulo: 'Matrículas',
              valor: e.qtdAlunos.toDouble(),
              detalhe:
                  '${fmtPct(e.ocupacao * 100, 0)} de ${fmtInt(e.capacidade)} '
                  'vagas',
              icone: Icons.groups_rounded,
            ),
            if (!novo)
              IndicadorGestao(
                rotulo: 'Frequência',
                valor: e.frequenciaMedia,
                formato: (v) => fmtPct(v),
                detalhe: 'Rede: ${fmtPct(m.frequencia)}',
                icone: Icons.event_available_rounded,
                cor: CorGestao.frequencia(e.frequenciaMedia),
                corValor: CorGestao.frequencia(e.frequenciaMedia),
              ),
            IndicadorGestao(
              rotulo: 'Professores',
              valor: e.professores.toDouble(),
              detalhe: e.professoresNecessarios > e.professores
                  ? 'Faltam ${e.professoresNecessarios - e.professores}'
                  : 'Quadro completo',
              icone: Icons.badge_rounded,
              cor: CorGestao.ciano,
            ),
            if (e.aprovacao != null)
              IndicadorGestao(
                rotulo: 'Aprovação',
                valor: e.aprovacao!,
                formato: (v) => fmtPct(v),
                detalhe: 'Abandono ${fmtPct(e.abandono!)}',
                icone: Icons.verified_rounded,
                cor: CorGestao.success,
              )
            else
              IndicadorGestao(
                rotulo: 'Turmas',
                valor: e.qtdTurmas.toDouble(),
                detalhe:
                    '${fmtDec(e.qtdAlunos / e.qtdTurmas)} crianças por turma',
                icone: Icons.class_rounded,
                cor: CorGestao.success,
              ),
            IndicadorGestao(
              rotulo: 'Alunos AEE',
              valor: e.alunosAee.toDouble(),
              detalhe: '${fmtPct(e.alunosAee / e.qtdAlunos * 100)} da unidade',
              icone: Icons.accessibility_new_rounded,
              cor: CorGestao.roxo,
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (i, c) in cards.indexed) ...[
          Entrada(indice: i + 2, child: c),
          const SizedBox(height: 12),
        ],
        const AvisoExemplo(avisoExemplo),
      ],
    );
  }

  void _abrirDocumentos(BuildContext context, EscolaMunicipal e) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (folha) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Documentos e relatórios da unidade',
                style: Theme.of(folha).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            for (final (id, titulo, icone) in const [
              ('boletim', 'Mapa de notas da turma', Icons.grading_rounded),
              (
                'ata_resultados',
                'Ata de resultados finais',
                Icons.history_edu_rounded,
              ),
              (
                'declaracao',
                'Declaração de matrícula',
                Icons.description_rounded,
              ),
              (
                'historico',
                'Histórico escolar (parcial)',
                Icons.school_rounded,
              ),
            ])
              ListTile(
                leading: Icon(icone, color: CorGestao.primary),
                title: Text(titulo),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(folha).pop();
                  context.go('/relatorios/$id?escola=${e.id}');
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _LinhaPrograma extends StatelessWidget {
  const _LinhaPrograma(
    this.icone,
    this.titulo,
    this.valor, {
    this.alerta = false,
  });
  final IconData icone;
  final String titulo;
  final String valor;
  final bool alerta;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(
          icone,
          size: 18,
          color: alerta ? CorGestao.danger : CorGestao.textSecondary,
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(titulo)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            valor,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: alerta ? CorGestao.danger : CorGestao.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
