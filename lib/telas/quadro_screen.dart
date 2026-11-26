import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/quadro_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

Color corProjecao(StatusProjecao s) => switch (s) {
  StatusProjecao.rascunho => CorGestao.textSecondary,
  StatusProjecao.finalizada => CorGestao.warning,
  StatusProjecao.deferida => CorGestao.success,
  StatusProjecao.indeferida => CorGestao.danger,
};

/// Projeção do quadro escolar (itens 439 a 450). A unidade projeta; a rede
/// valida.
class QuadroScreen extends ConsumerStatefulWidget {
  const QuadroScreen({super.key});

  @override
  ConsumerState<QuadroScreen> createState() => _QuadroState();
}

class _QuadroState extends ConsumerState<QuadroScreen> {
  String? _escola;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final ano = ref.watch(hojeGestaoProvider).year + 1;
    final escolas = ref.watch(escolasRedeProvider);
    final escolaId = u.escolaId ?? _escola;
    return PaginaGestao(
      titulo: 'Projeção do quadro escolar $ano',
      subtitulo: u.daRede
          ? 'Validação das projeções das unidades'
          : 'Turmas previstas pra o próximo ano letivo',
      children: [
        if (u.daRede && _escola == null) ...[
          for (final e in escolas)
            () {
              final p = ref.watch(quadroProvider.notifier).de(e.id, ano);
              ref.watch(quadroProvider);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardGestao(
                  onTap: () => setState(() => _escola = e.id),
                  titulo: e.nome,
                  icone: Icons.table_chart_outlined,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      EtiquetaGestao(
                        p.linhas.isEmpty && p.status == StatusProjecao.rascunho
                            ? 'Não iniciada'
                            : p.status.rotulo,
                        cor: corProjecao(p.status),
                      ),
                      Text('${p.linhas.length} turma(s) projetada(s)'),
                      if (p.turmasCriadas)
                        const EtiquetaGestao(
                          'Turmas criadas',
                          cor: CorGestao.primary,
                        ),
                    ],
                  ),
                ),
              );
            }(),
        ] else if (escolaId != null)
          _Projecao(
            escolaId: escolaId,
            ano: ano,
            voltar: u.daRede ? () => setState(() => _escola = null) : null,
          ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Projecao extends ConsumerWidget {
  const _Projecao({required this.escolaId, required this.ano, this.voltar});
  final String escolaId;
  final int ano;
  final VoidCallback? voltar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(quadroProvider);
    final n = ref.read(quadroProvider.notifier);
    final p = n.de(escolaId, ano);
    final u = ref.watch(usuarioGestaoProvider);
    final escola = escolaPorId(ref.watch(escolasRedeProvider), escolaId);
    final salas = [
      for (final s in ref.watch(dependenciasProvider))
        if (s.escolaId == escolaId && s.habilitadaAula) s,
    ];
    final pode = !u.daRede && p.status.editavel;
    final porTurno = <String, List<LinhaProjecao>>{};
    for (final l in p.linhas) {
      porTurno.putIfAbsent(l.turno, () => []).add(l);
    }

    Future<void> imprimir() async {
      final b = await gerarPdfDocumento(
        orgao: orgaoEducacao,
        unidade: escola?.nome ?? '',
        titulo: 'Quadro resumo — projeção $ano',
        texto:
            'Situação: ${p.status.rotulo}${p.observacao.isEmpty ? '' : ' · ${p.observacao}'}',
        campos: [
          for (final l in p.linhas)
            (
              '${l.turno} (${horarioDoTurno(l.turno).$1}–${horarioDoTurno(l.turno).$2}) · ${l.serie} ${l.letra}',
              '${l.alunosPrevistos} alunos previstos · ${salas.where((s) => s.id == l.dependenciaId).firstOrNull?.nome ?? '—'} '
                  '(capacidade ${salas.where((s) => s.id == l.dependenciaId).firstOrNull?.capacidade ?? '—'})',
            ),
        ],
        emitidoEm: DateTime.now(),
      );
      baixarArquivo(b, 'quadro-$escolaId-$ano.pdf', 'application/pdf');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (voltar != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: voltar,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(escola?.nome ?? ''),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EtiquetaGestao(p.status.rotulo, cor: corProjecao(p.status)),
            if (p.observacao.isNotEmpty)
              Text(
                'Observação${p.analisadoPor == null ? '' : ' de ${p.analisadoPor}'}: ${p.observacao}',
              ),
            OutlinedButton.icon(
              onPressed: imprimir,
              icon: const Icon(Icons.print_outlined, size: 18),
              label: const Text('Imprimir'),
            ),
            if (pode)
              FilledButton.icon(
                onPressed: () => _avisar(
                  context,
                  n.finalizar(escolaId, ano) ??
                      'Projeção enviada para validação',
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  p.status == StatusProjecao.indeferida
                      ? 'Corrigida — reenviar'
                      : 'Finalizar e enviar',
                ),
              ),
            if (u.daRede && p.status == StatusProjecao.finalizada) ...[
              FilledButton.icon(
                onPressed: () => _avisar(
                  context,
                  n.analisar(escolaId, ano, deferir: true) ??
                      'Projeção deferida',
                ),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Deferir'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final c = TextEditingController();
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Indeferir projeção'),
                      content: TextField(
                        controller: c,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Observação *',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Indeferir'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    _avisar(
                      context,
                      n.analisar(
                            escolaId,
                            ano,
                            deferir: false,
                            observacao: c.text,
                          ) ??
                          'Projeção indeferida',
                    );
                  }
                },
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Indeferir'),
              ),
            ],
            if (u.daRede &&
                p.status == StatusProjecao.deferida &&
                !p.turmasCriadas)
              FilledButton.icon(
                onPressed: () => _avisar(
                  context,
                  '${n.criarTurmas(escolaId, ano)} turma(s) criada(s) e autorizada(s)',
                ),
                icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                label: const Text('Criar turmas'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (pode)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: salas.isEmpty
                  ? null
                  : () => _linha(context, ref, salas),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Incluir turma'),
            ),
          ),
        for (final turno in turnos)
          if (porTurno[turno] case final ls?) ...[
            TituloSecao(
              '$turno · ${horarioDoTurno(turno).$1} às ${horarioDoTurno(turno).$2}',
            ),
            CardGestao(
              padding: EdgeInsets.zero,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Série')),
                    DataColumn(label: Text('Turma')),
                    DataColumn(label: Text('Previstos'), numeric: true),
                    DataColumn(label: Text('Capacidade física'), numeric: true),
                    DataColumn(label: Text('Sala')),
                    DataColumn(label: Text('')),
                  ],
                  rows: [
                    for (final l in ls)
                      () {
                        final s = salas
                            .where((x) => x.id == l.dependenciaId)
                            .firstOrNull;
                        return DataRow(
                          cells: [
                            DataCell(Text(l.serie)),
                            DataCell(Text(l.letra)),
                            DataCell(
                              Text(
                                '${l.alunosPrevistos}',
                                style: TextStyle(
                                  color:
                                      s != null &&
                                          l.alunosPrevistos > s.capacidade
                                      ? CorGestao.danger
                                      : null,
                                ),
                              ),
                            ),
                            DataCell(Text('${s?.capacidade ?? '—'}')),
                            DataCell(Text(s?.nome ?? '—')),
                            DataCell(
                              pode
                                  ? IconButton(
                                      tooltip: 'Remover',
                                      onPressed: () =>
                                          n.remover(escolaId, ano, l.id),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        );
                      }(),
                  ],
                ),
              ),
            ),
          ],
        if (p.linhas.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma turma projetada',
            icone: Icons.table_chart_outlined,
          ),
      ],
    );
  }

  Future<void> _linha(
    BuildContext context,
    WidgetRef ref,
    List<Dependencia> salas,
  ) async {
    var etapa = Etapa.anosIniciais;
    var serie = seriesPorEtapa[etapa]!.first;
    final letra = TextEditingController(text: 'A');
    var turno = turnos.first;
    var sala = salas.first.id;
    var previstos = 25;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final cap = salas.firstWhere((s) => s.id == sala).capacidade;
          return AlertDialog(
            title: const Text('Turma projetada'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Etapa>(
                    isExpanded: true,
                    initialValue: etapa,
                    decoration: const InputDecoration(labelText: 'Nível'),
                    items: [
                      for (final e in Etapa.values)
                        DropdownMenuItem(value: e, child: Text(e.nome)),
                    ],
                    onChanged: (v) => set(() {
                      etapa = v ?? etapa;
                      serie = seriesPorEtapa[etapa]!.first;
                    }),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: serie,
                          decoration: const InputDecoration(labelText: 'Série'),
                          items: [
                            for (final s in seriesPorEtapa[etapa]!)
                              DropdownMenuItem(value: s, child: Text(s)),
                          ],
                          onChanged: (v) => set(() => serie = v ?? serie),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: letra,
                          decoration: const InputDecoration(labelText: 'Turma'),
                        ),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: turno,
                    decoration: const InputDecoration(labelText: 'Período'),
                    items: [
                      for (final t in turnos)
                        DropdownMenuItem(
                          value: t,
                          child: Text(
                            '$t (${horarioDoTurno(t).$1}–${horarioDoTurno(t).$2})',
                          ),
                        ),
                    ],
                    onChanged: (v) => set(() => turno = v ?? turno),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: sala,
                    decoration: InputDecoration(
                      labelText: 'Sala',
                      helperText:
                          'Capacidade física: $cap (do cadastro de dependências)',
                    ),
                    items: [
                      for (final s in salas)
                        DropdownMenuItem(value: s.id, child: Text(s.nome)),
                    ],
                    onChanged: (v) => set(() => sala = v ?? sala),
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('Alunos previstos')),
                      IconButton(
                        onPressed: previstos > 1
                            ? () => set(() => previstos--)
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text(
                        '$previstos',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      IconButton(
                        onPressed: () => set(() => previstos++),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Incluir'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    final erro = ref
        .read(quadroProvider.notifier)
        .linha(
          escolaId,
          ano,
          LinhaProjecao(
            id: 'lp-${DateTime.now().microsecondsSinceEpoch}',
            serie: serie,
            etapa: etapa,
            letra: letra.text.trim().toUpperCase(),
            turno: turno,
            alunosPrevistos: previstos,
            dependenciaId: sala,
          ),
        );
    if (erro != null && context.mounted) _avisar(context, erro);
  }
}
