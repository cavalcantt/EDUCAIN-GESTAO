import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/relatorios_gestao.dart';
import '../widgets_gestao.dart';

/// Central de relatórios: o que a Secretaria e a secretaria escolar usam,
/// agrupado, com periodicidade e o órgão/sistema de referência.
class RelatoriosScreen extends ConsumerStatefulWidget {
  const RelatoriosScreen({super.key});

  @override
  ConsumerState<RelatoriosScreen> createState() => _RelatoriosScreenState();
}

class _RelatoriosScreenState extends ConsumerState<RelatoriosScreen> {
  var _busca = '';

  @override
  Widget build(BuildContext context) {
    final relatoriosGestao = relatoriosPara(
      daRede: ref.watch(escopoEscolaProvider) == null,
    );
    final b = _busca.toLowerCase();
    bool acha(Relatorio r) =>
        b.isEmpty ||
        r.titulo.toLowerCase().contains(b) ||
        r.descricao.toLowerCase().contains(b) ||
        r.fonte.toLowerCase().contains(b);
    return PaginaGestao(
      titulo: 'Relatórios',
      subtitulo:
          '${relatoriosGestao.length} relatórios da Secretaria, da secretaria '
          'escolar e de prestação de contas',
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Buscar (ex.: Censo, Bolsa Família, histórico, PNAE)',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => setState(() => _busca = v.trim()),
        ),
        for (final g in GrupoRelatorio.values)
          if (relatoriosGestao.any((r) => r.grupo == g && acha(r))) ...[
            TituloSecao(g.titulo, subtitulo: g.descricao),
            GradeGestao(
              key: ValueKey('$g|$_busca'),
              larguraCard: 320,
              alturaCard: 178,
              children: [
                for (final r in relatoriosGestao)
                  if (r.grupo == g && acha(r)) CartaoRelatorio(relatorio: r),
              ],
            ),
          ],
        if (!relatoriosGestao.any(acha))
          const VazioGestao(
            titulo: 'Nenhum relatório com esse nome',
            texto: 'Tente "frequência", "matrícula" ou "FUNDEB".',
          ),
      ],
    );
  }
}

Color corDoGrupo(GrupoRelatorio g) => switch (g) {
  GrupoRelatorio.rede => CorGestao.primary,
  GrupoRelatorio.escolar => CorGestao.roxo,
  GrupoRelatorio.prestacao => CorGestao.success,
};

class CartaoRelatorio extends StatelessWidget {
  const CartaoRelatorio({super.key, required this.relatorio});
  final Relatorio relatorio;

  @override
  Widget build(BuildContext context) {
    final r = relatorio;
    final text = Theme.of(context).textTheme;
    final cor = corDoGrupo(r.grupo);
    return CardGestao(
      onTap: () => context.go('/relatorios/${r.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(r.icone, color: cor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  r.titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: CorGestao.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // a descrição usa o espaço que sobrar (o card tem altura fixa)
          Expanded(
            child: ClipRect(
              child: Text(
                r.descricao,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: CorGestao.textSecondary),
              ),
            ),
          ),
          const SizedBox(height: 8),
          EtiquetasComVerMais(
            titulo: r.titulo,
            etiquetas: [
              (r.periodicidade, cor),
              (r.fonte, CorGestao.textSecondary),
            ],
          ),
        ],
      ),
    );
  }
}
