import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/suporte_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

/// Substituição de suporte pedagógico (1439 a 1445).
class SuporteScreen extends ConsumerWidget {
  const SuporteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(suporteProvider);
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(suporteProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    final eu = f.servidores
        .where((s) => s.professorId != null && s.professorId == u.professorId)
        .firstOrNull;
    final minha = eu == null
        ? null
        : e.inscricoes.where((i) => i.servidorId == eu.id).firstOrNull;
    return PaginaGestao(
      titulo: 'Suporte pedagógico',
      subtitulo:
          'Substituição de Diretor, Coordenador e Supervisor por docentes',
      children: [
        if (eu != null) ...[
          if (minha == null)
            CardGestao(
              titulo: 'Inscrever-me para substituição',
              icone: Icons.how_to_reg_rounded,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: () => _inscrever(context, ref, eu.id),
                  child: const Text('Fazer inscrição'),
                ),
              ),
            )
          else
            CardGestao(
              titulo: 'Minha inscrição · ${minha.cargos.join(', ')}',
              subtitulo: minha.validada
                  ? 'Pontuação final: ${fmtDec(minha.pontos, 3)}'
                  : 'Aguardando validação da comissão',
              icone: Icons.badge_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final d in minha.documentos)
                    Text(
                      '• ${d.tipo}: ${d.valido == null
                          ? 'em análise'
                          : d.valido!
                          ? 'validado'
                          : 'não validado'}',
                    ),
                  Text(
                    'Tempo de magistério (Ficha 100): ${minha.diasMagisterio} dias',
                  ),
                  if (minha.recurso.isNotEmpty)
                    Text(
                      'Recurso: ${minha.recurso}${minha.respostaRecurso.isEmpty ? '' : '\nResposta: ${minha.respostaRecurso}'}',
                    ),
                  if (minha.validada && minha.concordou == null)
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: () => _avisar(
                            context,
                            n.responder(minha.id, true) ?? 'Pontuação aceita',
                          ),
                          child: const Text('Concordo'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final t = await _texto(
                              context,
                              'Recurso',
                              'Fundamentação *',
                            );
                            if (t != null && context.mounted) {
                              _avisar(
                                context,
                                n.responder(minha.id, false, recurso: t) ??
                                    'Recurso enviado',
                              );
                            }
                          },
                          child: const Text('Recorrer'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ] else ...[
          const TituloSecao('Inscrições (comissão)'),
          if (e.inscricoes.isEmpty)
            const VazioGestao(
              titulo: 'Nenhuma inscrição',
              icone: Icons.how_to_reg_outlined,
            ),
          for (final i in e.inscricoes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardGestao(
                titulo: f.servidor(i.servidorId)?.nome ?? i.servidorId,
                subtitulo:
                    '${i.cargos.join(', ')} · ${fmtDec(i.pontos, 3)} pontos · ${i.validada ? 'validada' : 'em validação'}${i.concordou == false ? ' · RECURSO' : ''}',
                icone: Icons.person_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (k, d) in i.documentos.indexed)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${d.tipo} (${d.nome}) · ${fmtDec(pontosDocumento[d.tipo] ?? 0)} pt',
                            ),
                          ),
                          IconButton(
                            onPressed: () => n.validarDocumento(i.id, k, true),
                            icon: Icon(
                              Icons.check_circle,
                              size: 18,
                              color: d.valido == true
                                  ? CorGestao.success
                                  : CorGestao.border,
                            ),
                          ),
                          IconButton(
                            onPressed: () => n.validarDocumento(i.id, k, false),
                            icon: Icon(
                              Icons.cancel,
                              size: 18,
                              color: d.valido == false
                                  ? CorGestao.danger
                                  : CorGestao.border,
                            ),
                          ),
                        ],
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (!i.validada)
                          FilledButton.tonal(
                            onPressed: () => _avisar(
                              context,
                              n.concluirValidacao(i.id) ??
                                  'Pontuação publicada ao docente',
                            ),
                            child: const Text('Concluir validação'),
                          ),
                        if (i.concordou == false && i.respostaRecurso.isEmpty)
                          OutlinedButton(
                            onPressed: () async {
                              final t = await _texto(
                                context,
                                'Resposta ao recurso',
                                'Decisão *',
                              );
                              if (t != null && context.mounted) {
                                _avisar(
                                  context,
                                  n.julgarRecurso(i.id, t) ??
                                      'Recurso respondido',
                                );
                              }
                            },
                            child: const Text('Responder recurso'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          TituloSecao('Vagas e atribuição'),
          for (final v in e.vagas)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${v.cargo} · ${escolaPorId(escolas, v.escolaId)?.nome ?? ''}',
              ),
              subtitle: Text(
                '${fmtData(v.inicio)} a ${fmtData(v.fim)} · ${v.atribuidaA == null ? 'livre' : 'atribuída a ${f.servidor(v.atribuidaA!)?.nome}'}',
              ),
              trailing: v.atribuidaA == null
                  ? TextButton(
                      onPressed: () => _avisar(
                        context,
                        n.atribuir(v.id) ?? 'Atribuída ao 1º da classificação',
                      ),
                      child: const Text('Atribuir'),
                    )
                  : null,
            ),
          Wrap(
            spacing: 8,
            children: [
              for (final c in cargosSuporte)
                OutlinedButton(
                  onPressed: () => exportarTabela(
                    'Classificação — $c',
                    const ['Ordem', 'Docente', 'Pontos', 'Dias de magistério'],
                    [
                      for (final (k, i) in n.classificacao(c).indexed)
                        [
                          '${k + 1}º',
                          f.servidor(i.servidorId)?.nome ?? '',
                          fmtDec(i.pontos, 3),
                          '${i.diasMagisterio}',
                        ],
                    ],
                    excel: false,
                    unidade: 'Suporte pedagógico',
                  ),
                  child: Text('Classificação: ${c.split(' ').first}'),
                ),
              OutlinedButton(
                onPressed: () => exportarTabela(
                  'Ata de atribuição — suporte pedagógico',
                  const ['Cargo', 'Unidade', 'Período', 'Docente'],
                  [
                    for (final v in e.vagas)
                      if (v.atribuidaA != null)
                        [
                          v.cargo,
                          escolaPorId(escolas, v.escolaId)?.nome ?? '',
                          '${fmtData(v.inicio)} a ${fmtData(v.fim)}',
                          f.servidor(v.atribuidaA!)?.nome ?? '',
                        ],
                  ],
                  excel: false,
                  unidade: 'Suporte pedagógico',
                ),
                child: const Text('Ata de atribuição'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Pesos de exemplo: diploma 1, pós em gestão 2, mestrado 3, doutorado 5, curso 0,5; 0,001 por dia de magistério. A comissão aplica os do edital.',
            style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _inscrever(
    BuildContext context,
    WidgetRef ref,
    String servidorId,
  ) async {
    final cargos = <String>{};
    final docs = <DocSuporte>[];
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Inscrição'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Cargos de interesse'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final c in cargosSuporte)
                        FilterChip(
                          label: Text(c),
                          selected: cargos.contains(c),
                          onSelected: (v) =>
                              set(() => v ? cargos.add(c) : cargos.remove(c)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('Comprovantes'),
                  for (final t in pontosDocumento.keys)
                    TextButton.icon(
                      onPressed: () async {
                        final fs = await FilePicker.pickFiles(dialogTitle: t);
                        if (fs.isNotEmpty) {
                          set(() => docs.add(DocSuporte(t, fs.first.name)));
                        }
                      },
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: Text(t),
                    ),
                  for (final d in docs) Text('• ${d.tipo}: ${d.nome}'),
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
                final r = ref.read(suporteProvider.notifier).inscrever(
                  servidorId,
                  cargos,
                  [...docs],
                );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
  }
}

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
