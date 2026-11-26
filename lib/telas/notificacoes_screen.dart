import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../widgets_gestao.dart';

(IconData, Color) _estilo(TipoNotificacaoGestao t) => switch (t) {
  TipoNotificacaoGestao.alertaEvasao => (
    Icons.person_search_rounded,
    CorGestao.danger,
  ),
  TipoNotificacaoGestao.censoEscolar => (
    Icons.fact_check_rounded,
    CorGestao.ciano,
  ),
  TipoNotificacaoGestao.fechamentoBimestre => (
    Icons.event_note_rounded,
    CorGestao.warning,
  ),
  TipoNotificacaoGestao.manutencao => (
    Icons.handyman_rounded,
    CorGestao.laranja,
  ),
  TipoNotificacaoGestao.geral => (Icons.campaign_rounded, CorGestao.primary),
};

class NotificacoesGestaoScreen extends ConsumerWidget {
  const NotificacoesGestaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(notificacoesGestaoProvider);
    final naoLidas = lista.where((n) => !n.lida).length;
    return PaginaGestao(
      titulo: 'Notificações',
      subtitulo: naoLidas == 0
          ? 'Tudo lido'
          : '$naoLidas ${naoLidas == 1 ? 'nova' : 'novas'}',
      acoes: [
        if (naoLidas > 0)
          TextButton.icon(
            onPressed: () => ref
                .read(notificacoesGestaoProvider.notifier)
                .marcarTodasComoLidas(),
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text('Marcar todas como lidas'),
          ),
      ],
      children: [
        for (final (i, n) in lista.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Entrada(
              indice: i,
              child: CardGestao(
                onTap: () => ref
                    .read(notificacoesGestaoProvider.notifier)
                    .marcarComoLida(n.id),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: _estilo(n.tipo).$2.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _estilo(n.tipo).$1,
                        color: _estilo(n.tipo).$2,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  n.titulo,
                                  style: TextStyle(
                                    fontWeight: n.lida
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                  ),
                                ),
                              ),
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 250),
                                opacity: n.lida ? 0 : 1,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    color: CorGestao.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            n.mensagem,
                            style: const TextStyle(
                              fontSize: 13,
                              color: CorGestao.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            n.data,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: CorGestao.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
