import 'package:flutter/material.dart';

import 'cores_gestao.dart';

/// Coluna do quadro: um status do fluxo.
class ColunaKanban {
  const ColunaKanban(this.id, this.titulo, this.cor);
  final String id;
  final String titulo;
  final Color cor;
}

/// Quadro kanban genérico. Cada coluna só aceita os cartões cujo
/// [destinos] a inclui, então arrastar respeita as transições do fluxo.
/// No toque (tela estreita) o arraste é por pressão longa, e todo cartão
/// tem também o menu "Mover para".
class QuadroKanban<T extends Object> extends StatelessWidget {
  const QuadroKanban({
    super.key,
    required this.colunas,
    required this.itens,
    required this.colunaDe,
    required this.cartao,
    required this.destinos,
    required this.aoMover,
    this.aoTocar,
    this.largura = 272,
  });

  final List<ColunaKanban> colunas;
  final List<T> itens;
  final String Function(T) colunaDe;
  final Widget Function(T) cartao;
  final Set<String> Function(T) destinos;
  final Future<void> Function(T item, String destino) aoMover;
  final void Function(T)? aoTocar;
  final double largura;

  @override
  Widget build(BuildContext context) {
    final toque = MediaQuery.sizeOf(context).width < 700;
    return SizedBox(
      height: 560,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final c in colunas)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _Coluna<T>(
                coluna: c,
                quadro: this,
                toque: toque,
                itens: [
                  for (final i in itens)
                    if (colunaDe(i) == c.id) i,
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Coluna<T extends Object> extends StatelessWidget {
  const _Coluna({
    required this.coluna,
    required this.quadro,
    required this.toque,
    required this.itens,
  });

  final ColunaKanban coluna;
  final QuadroKanban<T> quadro;
  final bool toque;
  final List<T> itens;

  @override
  Widget build(BuildContext context) {
    final rotulos = {for (final c in quadro.colunas) c.id: c.titulo};
    return DragTarget<T>(
      onWillAcceptWithDetails: (d) =>
          quadro.colunaDe(d.data) != coluna.id &&
          quadro.destinos(d.data).contains(coluna.id),
      onAcceptWithDetails: (d) => quadro.aoMover(d.data, coluna.id),
      builder: (context, aceitos, recusados) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: quadro.largura,
        decoration: BoxDecoration(
          color: aceitos.isNotEmpty
              ? coluna.cor.withValues(alpha: .10)
              : CorGestao.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: aceitos.isNotEmpty
                ? coluna.cor
                : recusados.isNotEmpty
                ? CorGestao.danger.withValues(alpha: .4)
                : CorGestao.border,
            width: aceitos.isNotEmpty ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: coluna.cor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      coluna.titulo,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${itens.length}',
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                children: [for (final i in itens) _cartao(context, i, rotulos)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cartao(BuildContext context, T i, Map<String, String> rotulos) {
    final dest = [
      for (final c in quadro.colunas)
        if (c.id != coluna.id && quadro.destinos(i).contains(c.id)) c.id,
    ];
    final corpo = Material(
      color: CorGestao.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: quadro.aoTocar == null ? null : () => quadro.aoTocar!(i),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 2, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(color: coluna.cor, width: 3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: quadro.cartao(i)),
              if (dest.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: 'Mover para',
                  icon: const Icon(Icons.more_vert_rounded, size: 18),
                  onSelected: (d) => quadro.aoMover(i, d),
                  itemBuilder: (_) => [
                    for (final d in dest)
                      PopupMenuItem(
                        value: d,
                        child: Text('Mover para ${rotulos[d]}'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    final arrastando = Opacity(opacity: .35, child: corpo);
    final solto = Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(width: quadro.largura - 16, child: corpo),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: dest.isEmpty
          ? corpo
          : toque
          ? LongPressDraggable<T>(
              data: i,
              feedback: solto,
              childWhenDragging: arrastando,
              child: corpo,
            )
          : Draggable<T>(
              data: i,
              feedback: solto,
              childWhenDragging: arrastando,
              child: MouseRegion(cursor: SystemMouseCursors.grab, child: corpo),
            ),
    );
  }
}
