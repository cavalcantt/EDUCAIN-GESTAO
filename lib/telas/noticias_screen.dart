import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/eventos_gestao.dart';
import '../dados/noticias_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

/// Publicação das notícias do portal (Secretaria).
class NoticiasScreen extends ConsumerWidget {
  const NoticiasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(noticiasProvider);
    final n = ref.read(noticiasProvider.notifier);
    return PaginaGestao(
      titulo: 'Notícias e portal',
      subtitulo: 'O que aparece no portal público da Educação',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _nova(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova notícia'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/portal'),
              icon: const Icon(Icons.public_rounded, size: 18),
              label: const Text('Ver o portal'),
            ),
          ],
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma notícia',
            icone: Icons.newspaper_outlined,
          ),
        for (final x in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.newspaper_rounded),
            title: Text(x.titulo),
            subtitle: Text(
              '${x.publico.rotulo} · ${fmtData(x.em)} · ${x.autor}\n${x.texto}',
            ),
            trailing: IconButton(
              tooltip: 'Excluir',
              onPressed: () => n.excluir(x.id),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    final t = TextEditingController(), x = TextEditingController();
    var publico = PublicoNoticia.todos;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Nova notícia'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: t,
                  decoration: const InputDecoration(labelText: 'Título *'),
                ),
                TextField(
                  controller: x,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'Texto *'),
                ),
                DropdownButtonFormField<PublicoNoticia>(
                  isExpanded: true,
                  initialValue: publico,
                  decoration: const InputDecoration(labelText: 'Para quem'),
                  items: [
                    for (final p in PublicoNoticia.values)
                      DropdownMenuItem(value: p, child: Text(p.rotulo)),
                  ],
                  onChanged: (v) => set(() => publico = v ?? publico),
                ),
                if (erro != null)
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final r = ref
                    .read(noticiasProvider.notifier)
                    .publicar(t.text, x.text, publico);
                if (r == null) {
                  Navigator.pop(ctx);
                  _avisar(context, 'Notícia publicada no portal');
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Publicar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Portal público da Educação (item 21): notícias, próximos eventos e
/// acesso à vida escolar, sem login.
class PortalPublicoScreen extends ConsumerStatefulWidget {
  const PortalPublicoScreen({super.key});

  @override
  ConsumerState<PortalPublicoScreen> createState() =>
      _PortalPublicoScreenState();
}

class _PortalPublicoScreenState extends ConsumerState<PortalPublicoScreen> {
  PublicoNoticia? _publico;

  @override
  Widget build(BuildContext context) {
    final hoje = ref.watch(hojeGestaoProvider);
    final noticias = [
      for (final x in ref.watch(noticiasProvider))
        if (_publico == null ||
            x.publico == _publico ||
            x.publico == PublicoNoticia.todos)
          x,
    ];
    final eventos = [
      for (final e in ref.watch(eventosProvider).eventos)
        if (!e.fim.isBefore(hoje)) e,
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return PaginaGestao(
      titulo: 'Educação de Guararapes',
      subtitulo: 'Notícias, eventos e informações da rede municipal',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/familia'),
              icon: const Icon(Icons.family_restroom_rounded, size: 18),
              label: const Text('Vida escolar do aluno'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/eventos-publico'),
              icon: const Icon(Icons.event_rounded, size: 18),
              label: const Text('Inscrição em eventos'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/inscricao-vagas'),
              icon: const Icon(Icons.event_seat_rounded, size: 18),
              label: const Text('Vagas e lista de espera'),
            ),
          ],
        ),
        TituloSecao('Notícias'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: _publico == null,
              onSelected: (_) => setState(() => _publico = null),
            ),
            for (final p in PublicoNoticia.values.skip(1))
              ChoiceChip(
                label: Text(p.rotulo),
                selected: _publico == p,
                onSelected: (_) => setState(() => _publico = p),
              ),
          ],
        ),
        if (noticias.isEmpty)
          const VazioGestao(
            titulo: 'Sem notícias',
            icone: Icons.newspaper_outlined,
          ),
        for (final x in noticias)
          CardGestao(
            titulo: x.titulo,
            subtitulo: '${fmtData(x.em)} · ${x.publico.rotulo}',
            icone: Icons.newspaper_rounded,
            child: Text(x.texto),
          ),
        TituloSecao('Próximos eventos'),
        if (eventos.isEmpty)
          const Text(
            'Nenhum evento programado.',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        for (final e in eventos.take(6))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_rounded),
            title: Text(e.titulo),
            subtitle: Text(
              '${fmtData(e.inicio)}${e.local.isEmpty ? '' : ' · ${e.local}'}',
            ),
          ),
        const SizedBox(height: 32),
      ],
    );
  }
}
