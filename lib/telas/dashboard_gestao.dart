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
import 'painel_tarefas.dart';

/// Painel da rede municipal: os números que a Secretaria olha toda semana.
class DashboardGestaoScreen extends ConsumerWidget {
  const DashboardGestaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(metricasRedeProvider);
    final escolas = ref.watch(escolasProvider);
    final alunos = ref.watch(alunosProvider);
    final prazos = ref.watch(prazosProvider);
    final usuario = ref.watch(usuarioGestaoProvider);
    final largo = ehLargo(context);
    final emRisco =
        alunos.where((a) => a.situacao == SituacaoAluno.riscoEvasao).toList()
          ..sort((a, b) => a.frequenciaPercent.compareTo(b.frequenciaPercent));
    final comAlerta = [
      for (final e in escolas)
        if (alertasDaEscola(e).isNotEmpty) e,
    ]..sort((a, b) => alertasDaEscola(b).length - alertasDaEscola(a).length);

    final frequencia = CardGestao(
      titulo: 'Frequência da rede, mês a mês',
      subtitulo: 'Média ponderada pelas matrículas · meta municipal 90%',
      icone: Icons.show_chart_rounded,
      child: CurvaMensal(
        valores: m.frequenciaMensal,
        meta: 90,
        minimo: 80,
        maximo: 95,
      ),
    );
    final rendimento = CardGestao(
      titulo: 'Rendimento no fundamental',
      subtitulo: 'Aprovação, reprovação e abandono',
      icone: Icons.donut_large_rounded,
      corIcone: CorGestao.success,
      child: Rosca(
        centro: fmtPct(m.aprovacao),
        legendaCentro: 'aprovação',
        fatias: [
          Fatia('Aprovação', m.aprovacao, CorGestao.success),
          Fatia('Reprovação', m.reprovacao, CorGestao.warning),
          Fatia('Abandono', m.abandono, CorGestao.danger),
        ],
      ),
    );
    final etapas = CardGestao(
      titulo: 'Matrículas por etapa',
      subtitulo: fonteMatriculas,
      icone: Icons.stacked_bar_chart_rounded,
      corIcone: CorGestao.roxo,
      child: ColunasVerticais(
        itens: [
          for (final (i, e) in Etapa.values.indexed)
            if ((m.porEtapa[e] ?? 0) > 0)
              ItemBarra(
                e.curto,
                (m.porEtapa[e] ?? 0).toDouble(),
                cor: const [
                  CorGestao.rosa,
                  CorGestao.roxo,
                  CorGestao.primary,
                  CorGestao.ciano,
                  CorGestao.laranja,
                ][i],
              ),
        ],
      ),
    );

    return PaginaGestao(
      titulo: 'Painel da rede',
      cabecalho: CabecalhoGradiente(
        sobrelinha: usuario.secretaria,
        titulo: 'Rede municipal de ${usuario.municipio}',
        subtitulo: 'Ano letivo 2026 · 4º bimestre em andamento',
        chips: [
          '${escolas.length} unidades',
          '${m.creches} creches',
          '${fmtInt(m.matriculas)} matrículas',
          'Censo ${fmtPct(m.censoConferido, 0)} conferido',
        ],
        acoes: [
          BotaoNoGradiente(
            rotulo: 'Relatórios',
            icone: Icons.assessment_rounded,
            onPressed: () => context.go('/relatorios'),
          ),
        ],
      ),
      children: [
        const Entrada(child: AcoesRapidas()),
        const SizedBox(height: 14),
        GradeGestao(
          larguraCard: 165,
          maxColunas: 4,
          children: [
            IndicadorGestao(
              rotulo: 'Matrículas',
              valor: m.matriculas.toDouble(),
              detalhe:
                  '${fmtPct(m.matriculas / m.capacidade * 100, 0)} da '
                  'capacidade · Censo 2025',
              icone: Icons.groups_rounded,
              onTap: () => context.go('/relatorios/matriculas'),
            ),
            IndicadorGestao(
              rotulo: 'Frequência média',
              valor: m.frequencia,
              formato: (v) => fmtPct(v),
              detalhe: 'Mês de outubro',
              icone: Icons.event_available_rounded,
              cor: CorGestao.frequencia(m.frequencia),
              onTap: () => context.go('/relatorios/frequencia'),
            ),
            IndicadorGestao(
              rotulo: 'Aprovação (fundamental)',
              valor: m.aprovacao,
              formato: (v) => fmtPct(v),
              detalhe: 'Abandono ${fmtPct(m.abandono)}',
              icone: Icons.verified_rounded,
              cor: CorGestao.success,
              onTap: () => context.go('/relatorios/rendimento'),
            ),
            IndicadorGestao(
              rotulo: 'Distorção idade-série',
              valor: m.distorcao,
              formato: (v) => fmtPct(v),
              detalhe: 'Quanto menor, melhor',
              icone: Icons.trending_up_rounded,
              cor: CorGestao.warning,
              onTap: () => context.go('/relatorios/distorcao'),
            ),
            IndicadorGestao(
              rotulo: 'IDEB anos iniciais',
              valor: m.idebAnosIniciais,
              formato: (v) => fmtDec(v),
              detalhe: 'Média das escolas de fundamental',
              icone: Icons.emoji_events_rounded,
              cor: CorGestao.accent,
              onTap: () => context.go('/relatorios/ideb'),
            ),
            IndicadorGestao(
              rotulo: 'Educação especial (AEE)',
              valor: m.aee.toDouble(),
              detalhe: '${fmtPct(m.aee / m.matriculas * 100)} das matrículas',
              icone: Icons.accessibility_new_rounded,
              cor: CorGestao.roxo,
              onTap: () => context.go('/relatorios/aee'),
            ),
            IndicadorGestao(
              rotulo: 'Professores lotados',
              valor: m.professores.toDouble(),
              detalhe: m.professoresNecessarios > m.professores
                  ? 'Faltam ${m.professoresNecessarios - m.professores} '
                        'pra completar as turmas'
                  : 'Quadro completo',
              icone: Icons.badge_rounded,
              cor: CorGestao.ciano,
              onTap: () => context.go('/relatorios/lotacao'),
            ),
            IndicadorGestao(
              rotulo: 'Refeições por dia',
              valor: m.refeicoesDia.toDouble(),
              detalhe: 'Alimentação escolar (PNAE)',
              icone: Icons.restaurant_rounded,
              cor: CorGestao.laranja,
              onTap: () => context.go('/relatorios/pnae'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Entrada(indice: 2, child: PendenciasSemana()),
        const SizedBox(height: 12),
        if (largo)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: Entrada(indice: 2, child: frequencia)),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: Entrada(indice: 3, child: rendimento)),
            ],
          )
        else ...[
          Entrada(indice: 2, child: frequencia),
          const SizedBox(height: 12),
          Entrada(indice: 3, child: rendimento),
        ],
        const SizedBox(height: 12),
        Entrada(indice: 4, child: etapas),
        TituloSecao(
          'Unidades que pedem atenção',
          subtitulo:
              'Frequência, distorção, professores, Censo ou Sistema '
              'Presença fora do esperado',
          acao: TextButton(
            onPressed: () => context.go('/escolas'),
            child: const Text('Ver todas'),
          ),
        ),
        GradeGestao(
          larguraCard: 300,
          alturaCard: 132,
          children: [
            for (final e in comAlerta.take(6)) CartaoEscolaAlerta(escola: e),
          ],
        ),
        if (largo)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _BuscaAtiva(alunos: emRisco)),
              const SizedBox(width: 12),
              Expanded(child: _Prazos(prazos: prazos)),
            ],
          )
        else ...[
          _BuscaAtiva(alunos: emRisco),
          _Prazos(prazos: prazos),
        ],
        const AvisoExemplo(avisoExemplo),
      ],
    );
  }
}

/// Cartão compacto de uma escola com seus alertas.
class CartaoEscolaAlerta extends ConsumerWidget {
  const CartaoEscolaAlerta({super.key, required this.escola});
  final EscolaMunicipal escola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertas = alertasDaEscola(escola);
    final text = Theme.of(context).textTheme;
    return CardGestao(
      onTap: () => context.go('/escolas/${escola.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnelProgresso(
            valor: escola.frequenciaMedia / 100,
            texto: fmtPct(escola.frequenciaMedia, 0),
            legenda: 'freq.',
            cor: CorGestao.frequencia(escola.frequenciaMedia),
            tamanho: 58,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  escola.nome,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  '${fmtInt(escola.qtdAlunos)} matrículas · ${escola.bairro}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: CorGestao.textSecondary,
                  ),
                ),
                const Spacer(),
                EtiquetasComVerMais(
                  titulo: 'Pontos de atenção — ${escola.nome}',
                  icone: Icons.error_outline_rounded,
                  etiquetas: [for (final a in alertas) (a, CorGestao.danger)],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuscaAtiva extends ConsumerWidget {
  const _BuscaAtiva({required this.alunos});
  final List<AlunoEscolar> alunos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final escolas = ref.watch(escolasProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Entrada(
        indice: 5,
        child: CardGestao(
          titulo: 'Busca ativa',
          subtitulo: 'Alunos abaixo de 75% de frequência',
          icone: Icons.person_search_rounded,
          corIcone: CorGestao.danger,
          acao: TextButton(
            onPressed: () => context.go('/relatorios/busca_ativa'),
            child: const Text('Relatório'),
          ),
          child: ListaComVerMais(
            children: [
              for (final a in alunos)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => context.go('/alunos/${a.id}'),
                  leading: AvatarIniciais(a.iniciais, cor: CorGestao.danger),
                  title: Text(
                    a.nome,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${escolaPorId(escolas, a.escolaId)?.nome ?? ''} · '
                    '${a.faltasConsecutivas} faltas seguidas',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: EtiquetaGestao(
                    fmtPct(a.frequenciaPercent),
                    cor: CorGestao.danger,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Prazos extends StatelessWidget {
  const _Prazos({required this.prazos});
  final List<PrazoOficial> prazos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Entrada(
      indice: 6,
      child: CardGestao(
        titulo: 'Próximos prazos oficiais',
        subtitulo: 'Datas de referência — confirme no calendário de cada órgão',
        icone: Icons.event_note_rounded,
        corIcone: CorGestao.warning,
        child: ListaComVerMais(
          children: [
            for (final p in prazos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => context.go('/relatorios/${p.relatorioId}'),
                leading: Container(
                  width: 46,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color:
                        (p.diasRestantes <= 35
                                ? CorGestao.warning
                                : CorGestao.primary)
                            .withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${p.diasRestantes}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: p.diasRestantes <= 35
                              ? CorGestao.warning
                              : CorGestao.primary,
                        ),
                      ),
                      const Text('dias', style: TextStyle(fontSize: 10)),
                    ],
                  ),
                ),
                title: Text(
                  p.titulo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${p.orgao} · ${p.data}'),
              ),
          ],
        ),
      ),
    ),
  );
}
