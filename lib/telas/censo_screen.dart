import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';

/// Conferência do Educacenso: quanto cada unidade já conferiu e o que falta.
class CensoScreen extends ConsumerWidget {
  const CensoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final escolas = [...ref.watch(escolasProvider)]
      ..sort((a, b) => a.censoConferido.compareTo(b.censoConferido));
    final itens = ref.watch(itensCensoProvider);
    final m = ref.watch(metricasEscopoProvider);
    final pendentes = itens.where((i) => !i.concluido).toList();
    final registros = pendentes.fold(0, (s, i) => s + i.quantidadeRegistros);
    return PaginaGestao(
      titulo: 'Educacenso',
      subtitulo:
          'Conferência dos dados do Censo Escolar antes do envio ao Inep',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/matriculas'),
          icon: const Icon(Icons.table_view_rounded, size: 18),
          label: const Text('Mapa de matrículas'),
        ),
      ],
      children: [
        GradeGestao(
          larguraCard: 165,
          maxColunas: 3,
          children: [
            IndicadorGestao(
              rotulo: ref.watch(escopoEscolaProvider) == null
                  ? 'Rede conferida'
                  : 'Unidade conferida',
              valor: m.censoConferido,
              formato: (v) => fmtPct(v, 0),
              icone: Icons.fact_check_rounded,
              cor: CorGestao.ciano,
            ),
            IndicadorGestao(
              rotulo: 'Registros com pendência',
              valor: registros.toDouble(),
              detalhe: '${pendentes.length} tipos de pendência',
              icone: Icons.rule_rounded,
              cor: CorGestao.danger,
            ),
            IndicadorGestao(
              rotulo: 'Unidades 100% conferidas',
              valor: escolas
                  .where((e) => e.censoConferido >= 100)
                  .length
                  .toDouble(),
              detalhe: 'de ${escolas.length}',
              icone: Icons.verified_rounded,
              cor: CorGestao.success,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Entrada(
          indice: 3,
          child: CardGestao(
            titulo: 'Pendências',
            icone: Icons.rule_rounded,
            corIcone: CorGestao.danger,
            child: ListaComVerMais(
              children: [
                for (final i in itens)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      i.concluido
                          ? Icons.check_circle_rounded
                          : Icons.error_rounded,
                      color: i.concluido ? CorGestao.success : CorGestao.danger,
                    ),
                    title: Text(
                      i.titulo,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${i.tipoPendencia} · '
                      '${escolaPorId(escolas, i.escolaId)?.nome ?? ''}',
                    ),
                    trailing: i.concluido
                        ? const EtiquetaGestao(
                            'Resolvido',
                            cor: CorGestao.success,
                          )
                        : EtiquetaGestao(
                            '${i.quantidadeRegistros} registros',
                            cor: CorGestao.danger,
                          ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Entrada(
          indice: 4,
          child: CardGestao(
            titulo: 'Conferência por unidade',
            subtitulo: 'Da que mais falta pra que menos falta',
            icone: Icons.apartment_rounded,
            child: BarrasHorizontais(
              maximo: 100,
              itens: [
                for (final e in escolas)
                  ItemBarra(
                    e.nome,
                    e.censoConferido,
                    texto: fmtPct(e.censoConferido, 0),
                    cor: e.censoConferido >= 90
                        ? CorGestao.success
                        : e.censoConferido >= 75
                        ? CorGestao.warning
                        : CorGestao.danger,
                    onTap: () => context.go('/escolas/${e.id}'),
                  ),
              ],
            ),
          ),
        ),
        const AvisoExemplo(
          'Percentuais de conferência e pendências são exemplos para '
          'demonstração.',
        ),
      ],
    );
  }
}
