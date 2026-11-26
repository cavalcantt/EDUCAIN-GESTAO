import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'busca_global.dart';

/// Atalhos do que a secretaria mais faz no dia a dia.
class AcoesRapidas extends StatelessWidget {
  const AcoesRapidas({super.key});

  static const _acoes = [
    ('Matricular aluno', Icons.person_add_alt_1_rounded, '/alunos/novo'),
    ('Emitir documento', Icons.description_rounded, '/documentos'),
    ('Lançar conta', Icons.receipt_long_rounded, '/financeiro/nova'),
    ('Nova solicitação', Icons.add_task_rounded, '/solicitacoes/nova'),
    ('Novo professor', Icons.badge_rounded, '/professores/novo'),
    ('Relatórios', Icons.picture_as_pdf_rounded, '/relatorios'),
  ];

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ActionChip(
        avatar: const Icon(Icons.search_rounded, size: 18),
        label: Text(ehLargo(context) ? 'Buscar  (Ctrl + K)' : 'Buscar'),
        onPressed: () => abrirBuscaGlobal(context),
      ),
      for (final (rotulo, icone, rota) in _acoes)
        ActionChip(
          avatar: Icon(icone, size: 18, color: CorGestao.primary),
          label: Text(rotulo),
          onPressed: () => context.go(rota),
        ),
    ],
  );
}

class _Pendencia {
  const _Pendencia(this.texto, this.detalhe, this.icone, this.cor, this.rota);
  final String texto;
  final String detalhe;
  final IconData icone;
  final Color cor;
  final String rota;
}

String _s(int n, String sing, String plur) => n == 1 ? sing : plur;

/// O que precisa ser resolvido nos próximos dias, juntando todos os módulos.
class PendenciasSemana extends ConsumerWidget {
  const PendenciasSemana({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoje = ref.watch(hojeGestaoProvider);
    final contas = ref.watch(contasProvider);
    final chamados = ref.watch(solicitacoesProvider);
    final alunos = ref.watch(alunosProvider);
    final professores = ref.watch(professoresProvider);
    final censo = ref.watch(itensCensoProvider);
    final prazos = ref.watch(prazosProvider);

    Iterable<ContaFinanceira> de(TipoConta t, SituacaoConta s) =>
        contas.where((c) => c.tipo == t && c.situacao(hoje) == s);
    double soma(Iterable<ContaFinanceira> l) =>
        l.fold(0.0, (s, c) => s + c.valor);

    final vencidas = de(TipoConta.pagar, SituacaoConta.vencida);
    final vencendo = de(TipoConta.pagar, SituacaoConta.vencendo);
    final atrasados = de(TipoConta.receber, SituacaoConta.vencida);
    // urgentes primeiro
    final aguardando =
        chamados.where((c) => c.status.pendenteSecretaria).toList()
          ..sort((a, b) => b.prioridade.index.compareTo(a.prioridade.index));
    final risco = alunos.where((a) => a.situacao == SituacaoAluno.riscoEvasao);
    final semNis = alunos.where((a) => a.bolsaFamilia && a.nis.isEmpty);
    final docs = professores.where((p) => p.documentosFaltando.isNotEmpty);
    final faltosos = professores.where((p) => p.faltasInjustificadas >= 5);
    final censoAberto = censo.where((c) => !c.concluido);
    final prazo = prazos.isEmpty
        ? null
        : prazos.reduce((a, b) => a.diasRestantes <= b.diasRestantes ? a : b);

    final itens = [
      if (vencidas.isNotEmpty)
        _Pendencia(
          '${vencidas.length} ${_s(vencidas.length, 'conta vencida', 'contas vencidas')}',
          '${fmtReais(soma(vencidas))} a pagar com atraso',
          Icons.error_outline_rounded,
          CorGestao.danger,
          '/financeiro?aba=pagar',
        ),
      if (aguardando.isNotEmpty)
        _Pendencia(
          '${aguardando.length} ${_s(aguardando.length, 'solicitação aguardando', 'solicitações aguardando')} a Secretaria',
          aguardando.first.titulo,
          Icons.inbox_rounded,
          aguardando.first.prioridade == PrioridadeSolicitacao.urgente
              ? CorGestao.danger
              : CorGestao.warning,
          '/solicitacoes',
        ),
      if (risco.isNotEmpty)
        _Pendencia(
          '${risco.length} ${_s(risco.length, 'aluno', 'alunos')} em busca ativa',
          'Frequência abaixo de 75%: registrar contato com a família',
          Icons.person_search_rounded,
          CorGestao.danger,
          '/relatorios/busca_ativa',
        ),
      if (vencendo.isNotEmpty)
        _Pendencia(
          '${vencendo.length} ${_s(vencendo.length, 'conta vence', 'contas vencem')} em 7 dias',
          fmtReais(soma(vencendo)),
          Icons.schedule_rounded,
          CorGestao.warning,
          '/financeiro?aba=pagar',
        ),
      if (atrasados.isNotEmpty)
        _Pendencia(
          '${atrasados.length} ${_s(atrasados.length, 'repasse atrasado', 'repasses atrasados')}',
          '${fmtReais(soma(atrasados))} previstos e não recebidos',
          Icons.south_west_rounded,
          CorGestao.warning,
          '/financeiro?aba=receber',
        ),
      if (semNis.isNotEmpty)
        _Pendencia(
          '${semNis.length} ${_s(semNis.length, 'aluno', 'alunos')} do Bolsa Família sem NIS',
          'Sem o NIS a frequência não chega ao Sistema Presença',
          Icons.badge_outlined,
          CorGestao.warning,
          '/alunos',
        ),
      if (docs.isNotEmpty)
        _Pendencia(
          '${docs.length} ${_s(docs.length, 'professor', 'professores')} com documentos pendentes',
          docs.map((p) => p.nome).take(2).join(', '),
          Icons.folder_shared_rounded,
          CorGestao.warning,
          '/relatorios/professores',
        ),
      if (faltosos.isNotEmpty)
        _Pendencia(
          '${faltosos.length} ${_s(faltosos.length, 'professor', 'professores')} com 5+ faltas injustificadas',
          'Avisar o RH',
          Icons.event_busy_rounded,
          CorGestao.warning,
          '/professores/${faltosos.first.id}',
        ),
      if (censoAberto.isNotEmpty)
        _Pendencia(
          '${censoAberto.length} ${_s(censoAberto.length, 'pendência', 'pendências')} no Educacenso',
          '${censoAberto.fold(0, (s, c) => s + c.quantidadeRegistros)} registros pra corrigir',
          Icons.fact_check_rounded,
          CorGestao.ciano,
          '/censo',
        ),
      if (prazo != null)
        _Pendencia(
          'Próximo prazo: ${prazo.titulo}',
          '${prazo.orgao} · ${prazo.data} (${prazo.diasRestantes} dias)',
          Icons.flag_rounded,
          CorGestao.primary,
          '/relatorios/${prazo.relatorioId}',
        ),
    ];

    return CardGestao(
      titulo: 'Pendências da semana',
      subtitulo: 'O mais urgente primeiro · toque pra resolver',
      icone: Icons.checklist_rounded,
      corIcone: CorGestao.danger,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: itens.isEmpty
          ? const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: EtiquetaGestao(
                'Nada pendente. Bom trabalho!',
                cor: CorGestao.success,
                icone: Icons.check_circle_rounded,
              ),
            )
          : ListaComVerMais(
              children: [
                for (final p in itens)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => context.go(p.rota),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: p.cor.withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(p.icone, size: 18, color: p.cor),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.texto,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  p.detalhe,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: CorGestao.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: CorGestao.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
