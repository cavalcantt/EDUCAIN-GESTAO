import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/remocao_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _sit(SituacaoRemocao s) => switch (s) {
  SituacaoRemocao.analise => 'Em análise',
  SituacaoRemocao.deferida => 'Deferida',
  SituacaoRemocao.indeferida => 'Indeferida',
};

Future<String?> _texto(
  BuildContext context,
  String titulo,
  String rotulo,
) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 400,
        child: TextField(
          controller: c,
          maxLines: 3,
          minLines: 1,
          decoration: InputDecoration(labelText: rotulo),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  return ok == true ? c.text : null;
}

/// Concurso de remoção (783 a 797).
class RemocaoScreen extends ConsumerWidget {
  const RemocaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(remocaoProvider);
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(remocaoProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    String nome(String id) => escolaPorId(escolas, id)?.nome ?? id;
    final eu = f.servidores
        .where((s) => s.professorId != null && s.professorId == u.professorId)
        .firstOrNull;
    final minha = eu == null
        ? null
        : e.inscricoes.where((i) => i.servidorId == eu.id).firstOrNull;
    final cargos = {for (final i in e.inscricoes) i.cargo};
    return PaginaGestao(
      titulo: 'Concurso de remoção',
      subtitulo: 'Inscrição de efetivos, classificação e remoção em cadeia',
      children: [
        if (eu != null) ...[
          if (minha == null)
            CardGestao(
              titulo: 'Inscrever-me',
              subtitulo: eu.vinculo.efetivo
                  ? (e.inscricoesAbertas
                        ? 'Inscrições abertas'
                        : 'Inscrições encerradas')
                  : 'Só profissionais efetivos',
              icone: Icons.how_to_reg_rounded,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: eu.vinculo.efetivo && e.inscricoesAbertas
                      ? () => _unidades(context, ref, eu, null)
                      : null,
                  child: const Text('Escolher unidades'),
                ),
              ),
            )
          else
            CardGestao(
              titulo: 'Inscrição ${minha.id} · ${_sit(minha.situacao)}',
              subtitulo:
                  '${fmtDec(n.pontos(minha), 2)} pontos (Ficha 100 e títulos)${minha.removidoPara == null ? '' : ' · REMOVIDO(A) PARA ${nome(minha.removidoPara!)}'}',
              icone: Icons.badge_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (k, x) in minha.unidades.indexed)
                    Text('${k + 1}ª opção: ${nome(x)}'),
                  if (minha.motivo.isNotEmpty)
                    Text(
                      'Motivo: ${minha.motivo}',
                      style: const TextStyle(color: CorGestao.danger),
                    ),
                  if (minha.recurso.isNotEmpty)
                    Text(
                      'Recurso: ${minha.recurso}${minha.respostaRecurso.isEmpty ? '' : '\nResposta: ${minha.respostaRecurso}'}',
                    ),
                  Text(
                    'Registro: ${minha.log.join(' · ')}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => _ficha(ref, minha, eu, nome),
                        child: const Text('Ficha de inscrição (PDF)'),
                      ),
                      if (minha.situacao == SituacaoRemocao.analise) ...[
                        OutlinedButton(
                          onPressed: () => _unidades(context, ref, eu, minha),
                          child: const Text('Alterar unidades'),
                        ),
                        TextButton(
                          onPressed: () => _avisar(
                            context,
                            n.cancelar(minha.id) ?? 'Inscrição excluída',
                          ),
                          child: const Text('Excluir inscrição'),
                        ),
                      ],
                      if (minha.situacao == SituacaoRemocao.indeferida &&
                          minha.recurso.isEmpty)
                        FilledButton.tonal(
                          onPressed: () async {
                            final t = await _texto(
                              context,
                              'Recurso',
                              'Fundamentação *',
                            );
                            if (t != null && context.mounted) {
                              _avisar(
                                context,
                                n.recorrer(minha.id, t) ?? 'Recurso enviado',
                              );
                            }
                          },
                          child: const Text('Recurso'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ] else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('Inscrições abertas'),
                selected: e.inscricoesAbertas,
                onSelected: n.periodo,
              ),
              FilledButton.icon(
                onPressed: () {
                  n.remover();
                  _avisar(context, 'Remoção processada pela classificação');
                },
                icon: const Icon(Icons.swap_calls_rounded, size: 18),
                label: const Text('Realizar remoção'),
              ),
              for (final c in cargos) ...[
                OutlinedButton(
                  onPressed: () => exportarTabela(
                    'Classificação — $c',
                    const ['Ordem', 'Servidor', 'Unidade de origem', 'Pontos'],
                    [
                      for (final (k, i) in n.classificacao(c).indexed)
                        [
                          '${k + 1}º',
                          f.servidor(i.servidorId)?.nome ?? '',
                          nome(f.servidor(i.servidorId)?.escolaId ?? ''),
                          fmtDec(n.pontos(i), 2),
                        ],
                    ],
                    excel: false,
                    unidade: 'Concurso de remoção',
                  ),
                  child: const Text('Classificação'),
                ),
                OutlinedButton(
                  onPressed: () => exportarTabela(
                    'Resultado final da remoção — $c',
                    const [
                      'Servidor',
                      'Unidade de origem',
                      'Unidade de remoção',
                    ],
                    [
                      for (final i in e.inscricoes)
                        if (i.cargo == c && i.removidoPara != null)
                          [
                            f.servidor(i.servidorId)?.nome ?? '',
                            nome(f.servidor(i.servidorId)?.escolaId ?? ''),
                            nome(i.removidoPara!),
                          ],
                    ],
                    excel: false,
                    unidade: 'Concurso de remoção',
                  ),
                  child: const Text('Resultado final'),
                ),
              ],
            ],
          ),
          TituloSecao('Vagas por unidade'),
          for (final MapEntry(key: k, value: v) in e.vagas.entries)
            Row(
              children: [
                Expanded(
                  child: Text('${nome(k.split('|')[0])} · ${k.split('|')[1]}'),
                ),
                IconButton(
                  onPressed: () => n.definirVagas(
                    k.split('|')[0],
                    k.split('|')[1],
                    (v - 1).clamp(0, 99),
                  ),
                  icon: const Icon(Icons.remove_rounded),
                ),
                Text('$v'),
                IconButton(
                  onPressed: () =>
                      n.definirVagas(k.split('|')[0], k.split('|')[1], v + 1),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          TituloSecao('Inscrições (${e.inscricoes.length})'),
          if (e.inscricoes.isEmpty)
            const VazioGestao(
              titulo: 'Nenhuma inscrição',
              icone: Icons.how_to_reg_outlined,
            ),
          for (final i in e.inscricoes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${f.servidor(i.servidorId)?.nome ?? ''} · ${_sit(i.situacao)} · ${fmtDec(n.pontos(i), 2)} pts',
              ),
              subtitle: Text(
                '${i.unidades.map(nome).join(' > ')}${i.recurso.isEmpty ? '' : '\nRecurso: ${i.recurso}'}${i.removidoPara == null ? '' : '\nRemovido(a) para ${nome(i.removidoPara!)}'}',
              ),
              trailing: Wrap(
                children: [
                  if (i.situacao == SituacaoRemocao.analise) ...[
                    IconButton(
                      tooltip: 'Deferir',
                      onPressed: () => _avisar(
                        context,
                        n.analisar(i.id, true) ?? 'Deferida',
                      ),
                      icon: const Icon(
                        Icons.check_circle_outline,
                        color: CorGestao.success,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Indeferir',
                      onPressed: () async {
                        final t = await _texto(
                          context,
                          'Indeferir',
                          'Motivo *',
                        );
                        if (t != null && context.mounted) {
                          _avisar(
                            context,
                            n.analisar(i.id, false, motivo: t) ?? 'Indeferida',
                          );
                        }
                      },
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: CorGestao.danger,
                      ),
                    ),
                  ],
                  if (i.recurso.isNotEmpty && i.respostaRecurso.isEmpty)
                    TextButton(
                      onPressed: () async {
                        final t = await _texto(
                          context,
                          'Julgar recurso (deferir)',
                          'Observação *',
                        );
                        if (t != null && context.mounted) {
                          _avisar(
                            context,
                            n.julgarRecurso(i.id, true, t) ??
                                'Recurso deferido',
                          );
                        }
                      },
                      child: const Text('Deferir recurso'),
                    ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _ficha(
    WidgetRef ref,
    InscricaoRemocao i,
    Servidor s,
    String Function(String) nome,
  ) async => baixarArquivo(
    await gerarPdfDocumento(
      orgao: orgaoEducacao,
      unidade: 'Concurso de remoção',
      titulo: 'Ficha de inscrição ${i.id}',
      texto: 'Declaro estar ciente das normas do edital do Concurso de Remoção e do Decreto de Remoção.',
      campos: [
        ('Servidor', s.nome),
        ('Cargo', s.cargo),
        ('Unidade atual', nome(s.escolaId)),
        for (final (k, u) in i.unidades.indexed) ('${k + 1}ª opção', nome(u)),
        ('Situação', _sit(i.situacao)),
      ],
      assinaturas: const ['Servidor(a)'],
      emitidoEm: DateTime.now(),
    ),
    'ficha-remocao-${i.id}.pdf',
    'application/pdf',
  );

  Future<void> _unidades(
    BuildContext context,
    WidgetRef ref,
    Servidor eu,
    InscricaoRemocao? atual,
  ) async {
    final escolas = [
      for (final e in ref.read(escolasRedeProvider))
        if (e.id != eu.escolaId) e,
    ];
    final ordem = [...?atual?.unidades];
    var ciente = atual != null;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Unidades de interesse (em ordem)'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (k, id) in ordem.indexed)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${k + 1}ª ${escolas.firstWhere((e) => e.id == id).nome}',
                          ),
                        ),
                        IconButton(
                          onPressed: k == 0
                              ? null
                              : () => set(
                                  () => ordem.insert(k - 1, ordem.removeAt(k)),
                                ),
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                          ),
                        ),
                        IconButton(
                          onPressed: () => set(() => ordem.removeAt(k)),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  const Divider(),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final e in escolas)
                        if (!ordem.contains(e.id))
                          ActionChip(
                            label: Text(e.nome),
                            onPressed: () => set(() => ordem.add(e.id)),
                          ),
                    ],
                  ),
                  if (atual == null)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: ciente,
                      onChanged: (v) => set(() => ciente = v ?? false),
                      title: const Text(
                        'Declaro estar ciente do edital e do Decreto de Remoção',
                      ),
                    ),
                  if (erro != null)
                    Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final n = ref.read(remocaoProvider.notifier);
                final r = atual == null
                    ? n.inscrever([...ordem], ciente: ciente)
                    : n.alterarUnidades(atual.id, [...ordem]);
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
