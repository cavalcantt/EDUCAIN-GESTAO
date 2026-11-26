import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_calendario.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _nomeEscola(WidgetRef ref, String id) =>
    escolaPorId(ref.watch(escolasRedeProvider), id)?.nome ?? id;

/// O que está esperando este usuário: a supervisão ratifica os enviados,
/// a Secretaria homologa os ratificados, a escola corrige os devolvidos.
bool _aguardaVoce(UsuarioGestao u, CalendarioEscolar c) => switch (c.status) {
  StatusCalendario.enviado => u.supervisor,
  StatusCalendario.ratificado => u.secretarioEducacao,
  StatusCalendario.devolvido => !u.daRede,
  _ => false,
};

// ── lista ────────────────────────────────────────────────────────────────

class CalendariosScreen extends ConsumerWidget {
  const CalendariosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final legendas = ref.watch(legendasPorIdProvider);
    final todos = ref.watch(calendariosProvider);
    final aguardando = todos.where((c) => _aguardaVoce(u, c)).toList();
    final outros = todos.where((c) => !_aguardaVoce(u, c)).toList();

    Widget cartao(CalendarioEscolar c) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardGestao(
        onTap: () => context.push('/calendarios/${c.id}'),
        icone: Icons.calendar_month_rounded,
        corIcone: c.status.cor,
        titulo: c.nome,
        subtitulo: u.daRede
            ? _nomeEscola(ref, c.escolaId)
            : 'Ano letivo ${c.ano}',
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EtiquetaGestao(c.status.rotulo, cor: c.status.cor),
            Text(
              '${letivosNoAno(c, legendas)} dias letivos · '
              '${c.series.length} séries/anos',
              style: const TextStyle(color: CorGestao.textSecondary),
            ),
          ],
        ),
      ),
    );

    return PaginaGestao(
      titulo: 'Calendário escolar',
      subtitulo: u.daRede
          ? 'Calendários das unidades: ratificação pela supervisão e '
                'homologação pela Secretaria'
          : 'Calendários da sua unidade',
      acoes: [
        if (u.secretarioEducacao)
          OutlinedButton.icon(
            onPressed: () => context.push('/calendarios/legendas'),
            icon: const Icon(Icons.palette_outlined, size: 18),
            label: const Text('Legendas'),
          ),
        if (!u.supervisor)
          FilledButton.icon(
            onPressed: () => _novoCalendario(context, ref),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo calendário'),
          ),
      ],
      children: [
        if (aguardando.isNotEmpty) ...[
          TituloSecao(
            'Aguardando você (${aguardando.length})',
            subtitulo: u.supervisor
                ? 'Enviados pelas escolas para ratificar'
                : u.secretarioEducacao
                ? 'Ratificados pela supervisão para homologar'
                : 'Devolvidos para correção',
          ),
          for (final c in aguardando) cartao(c),
        ],
        TituloSecao(aguardando.isEmpty ? 'Calendários' : 'Demais calendários'),
        if (outros.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum calendário',
            texto:
                'Crie o calendário do ano letivo a partir do modelo da rede.',
            icone: Icons.calendar_month_outlined,
          )
        else
          for (final c in outros) cartao(c),
      ],
    );
  }
}

Future<void> _novoCalendario(BuildContext context, WidgetRef ref) async {
  final u = ref.read(usuarioGestaoProvider);
  final escolas = ref.read(escolasProvider);
  var escolaId = u.escolaId ?? escolas.first.id;
  final nome = TextEditingController(text: 'Calendário 2027 — Ensino regular');
  var ano = ref.read(hojeGestaoProvider).year + 1;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Novo calendário'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (u.daRede)
                DropdownButtonFormField<String>(
                  initialValue: escolaId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Unidade *'),
                  items: [
                    for (final e in escolas)
                      DropdownMenuItem(
                        value: e.id,
                        child: Text(e.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => escolaId = v ?? escolaId),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: nome,
                decoration: const InputDecoration(
                  labelText: 'Nome do calendário *',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: ano,
                decoration: const InputDecoration(labelText: 'Ano letivo'),
                items: [
                  for (final a in [ano - 1, ano, ano + 1])
                    DropdownMenuItem(value: a, child: Text('$a')),
                ],
                onChanged: (v) => set(() => ano = v ?? ano),
              ),
              const SizedBox(height: 12),
              const Text(
                'Começa pelo modelo da rede (dias letivos, feriados, recesso e '
                'bimestres). Depois é só ajustar.',
                style: TextStyle(color: CorGestao.textSecondary),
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
            onPressed: () {
              if (nome.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('Criar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final c = ref
      .read(calendariosRedeProvider.notifier)
      .criar(escolaId: escolaId, nome: nome.text.trim(), ano: ano);
  context.push('/calendarios/${c.id}');
}

// ── um calendário ────────────────────────────────────────────────────────

class CalendarioScreen extends ConsumerStatefulWidget {
  const CalendarioScreen({super.key, required this.calendarioId});
  final String calendarioId;

  @override
  ConsumerState<CalendarioScreen> createState() => _CalendarioState();
}

class _CalendarioState extends ConsumerState<CalendarioScreen> {
  /// Legenda do "pincel" (nula = apagar o dia).
  String? _pincel = 'letivo';

  CalendariosNotifier get _n => ref.read(calendariosRedeProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final c = ref
        .watch(calendariosProvider)
        .where((x) => x.id == widget.calendarioId)
        .firstOrNull;
    if (c == null) {
      return const PaginaGestao(
        titulo: 'Calendário não encontrado',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Calendário não encontrado',
            texto: 'Ele foi excluído ou é de outra unidade.',
          ),
        ],
      );
    }
    final u = ref.watch(usuarioGestaoProvider);
    final legendas = ref.watch(legendasProvider);
    final porId = ref.watch(legendasPorIdProvider);
    final podeEditar = c.status.editavel && !u.supervisor;
    final pendencias = pendenciasDoCalendario(c, porId);

    void editar(CalendarioEscolar novo) {
      if (!_n.editar(novo)) {
        _avisar(context, 'Este calendário não pode mais ser alterado');
      }
    }

    final acoes = <Widget>[
      OutlinedButton.icon(
        onPressed: () => _imprimir(c),
        icon: const Icon(Icons.print_outlined, size: 18),
        label: const Text('Imprimir'),
      ),
      if (podeEditar)
        FilledButton.icon(
          onPressed: () => _enviar(c, pendencias),
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Enviar para ratificação'),
        ),
      if (u.supervisor && c.status == StatusCalendario.enviado) ...[
        OutlinedButton.icon(
          onPressed: () => _devolver(c),
          icon: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Devolver'),
        ),
        FilledButton.icon(
          onPressed: () {
            _n.ratificar(c.id);
            _avisar(context, 'Calendário ratificado');
          },
          icon: const Icon(Icons.verified_rounded, size: 18),
          label: const Text('Ratificar'),
        ),
      ],
      if (u.secretarioEducacao && c.status == StatusCalendario.ratificado) ...[
        OutlinedButton.icon(
          onPressed: () => _devolver(c),
          icon: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Devolver'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: CorGestao.success),
          onPressed: () {
            _n.homologar(c.id);
            _avisar(context, 'Calendário homologado');
          },
          icon: const Icon(Icons.gavel_rounded, size: 18),
          label: const Text('Homologar'),
        ),
      ],
    ];

    final devolucao = c.status == StatusCalendario.devolvido
        ? c.historico.last.justificativa
        : null;

    return PaginaGestao(
      titulo: c.nome,
      subtitulo: '${_nomeEscola(ref, c.escolaId)} · ano letivo ${c.ano}',
      voltar: true,
      acoes: acoes,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EtiquetaGestao(c.status.rotulo, cor: c.status.cor),
            if (!podeEditar)
              const EtiquetaGestao(
                'Somente leitura',
                cor: CorGestao.textSecondary,
                icone: Icons.lock_outline_rounded,
              ),
          ],
        ),
        if (devolucao != null) ...[
          const SizedBox(height: 12),
          _Faixa(
            cor: CorGestao.danger,
            icone: Icons.undo_rounded,
            texto: 'Devolvido por ${c.historico.last.usuario}: $devolucao',
          ),
        ],
        if (podeEditar && pendencias.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Faixa(
            cor: CorGestao.warning,
            icone: Icons.info_outline_rounded,
            texto: 'Antes de enviar: ${pendencias.join(' · ')}',
          ),
        ],
        TituloSecao(
          'Dias letivos',
          subtitulo: 'Contados pela legenda de cada dia',
        ),
        _Resumo(c: c, legendas: porId),
        TituloSecao(
          'Calendário',
          subtitulo: podeEditar ? 'Escolha a legenda e toque nos dias' : null,
          acao: podeEditar
              ? TextButton.icon(
                  onPressed: () => _aplicarPeriodo(c, legendas),
                  icon: const Icon(Icons.date_range_rounded, size: 18),
                  label: const Text('Aplicar em período'),
                )
              : null,
        ),
        if (podeEditar)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in legendas)
                ChoiceChip(
                  avatar: CircleAvatar(backgroundColor: l.cor, radius: 7),
                  label: Text('${l.abreviacao} · ${l.titulo}'),
                  selected: _pincel == l.id,
                  onSelected: (_) => setState(() => _pincel = l.id),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.backspace_outlined, size: 16),
                label: const Text('Limpar dia'),
                selected: _pincel == null,
                onSelected: (_) => setState(() => _pincel = null),
              ),
            ],
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final l in legendas)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(backgroundColor: l.cor, radius: 6),
                    const SizedBox(width: 6),
                    Flexible(child: Text('${l.abreviacao} · ${l.titulo}')),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var m = 1; m <= 12; m++)
              _Mes(
                c: c,
                mes: m,
                legendas: porId,
                tocar: podeEditar
                    ? (d) => editar(c.aplicar(_pincel, d, d, fimDeSemana: true))
                    : null,
              ),
          ],
        ),
        TituloSecao('Bimestres e semestres'),
        _Periodos(
          c: c,
          legendas: porId,
          podeEditar: podeEditar,
          salvar: editar,
        ),
        TituloSecao('Séries/anos deste calendário'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in seriesRede)
              FilterChip(
                label: Text(s),
                selected: c.series.contains(s),
                onSelected: podeEditar
                    ? (v) => editar(
                        c.copiar(
                          series: v
                              ? {...c.series, s}
                              : {
                                  for (final x in c.series)
                                    if (x != s) x,
                                },
                        ),
                      )
                    : null,
              ),
          ],
        ),
        TituloSecao(
          'Reuniões, provas e eventos',
          acao: podeEditar
              ? TextButton.icon(
                  onPressed: () => _novoEvento(c),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Adicionar'),
                )
              : null,
        ),
        if (c.eventos.isEmpty)
          const Text(
            'Nenhum lançado.',
            style: TextStyle(color: CorGestao.textSecondary),
          )
        else
          for (final e in [
            ...c.eventos,
          ]..sort((a, b) => a.data.compareTo(b.data)))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(e.tipo.icone, color: CorGestao.primary),
              title: Text(e.titulo),
              subtitle: Text('${e.tipo.rotulo} · ${fmtData(e.data)}'),
              trailing: podeEditar
                  ? IconButton(
                      tooltip: 'Remover',
                      onPressed: () => editar(
                        c.copiar(
                          eventos: [
                            for (final x in c.eventos)
                              if (x.id != e.id) x,
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                    )
                  : null,
            ),
        TituloSecao('Observações'),
        TextFormField(
          key: ValueKey('obs-${c.id}-${c.status}'),
          initialValue: c.observacoes,
          enabled: podeEditar,
          minLines: 2,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Anotações do calendário (aparecem na impressão)',
          ),
          onChanged: (v) => editar(c.copiar(observacoes: v)),
        ),
        TituloSecao(
          'Tramitação',
          subtitulo: 'Cada mudança de fase, com quem fez e quando',
        ),
        _Historico(c: c),
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _imprimir(CalendarioEscolar c) async {
    final bytes = await gerarPdfCalendario(
      calendario: c,
      legendas: ref.read(legendasPorIdProvider),
      escola:
          escolaPorId(ref.read(escolasRedeProvider), c.escolaId)?.nome ?? '',
      emitidoEm: DateTime.now(),
    );
    baixarArquivo(
      bytes,
      'calendario-${c.ano}-${c.escolaId}.pdf',
      'application/pdf',
    );
  }

  Future<void> _enviar(CalendarioEscolar c, List<String> pendencias) async {
    if (pendencias.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Falta acertar'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final p in pendencias) Text('• $p')],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Entendi'),
            ),
          ],
        ),
      );
      return;
    }
    _n.enviar(c.id);
    _avisar(context, 'Enviado para a supervisão ratificar');
  }

  Future<void> _devolver(CalendarioEscolar c) async {
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Devolver para correção'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: motivo,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Justificativa *',
              hintText: 'O que a escola precisa corrigir',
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
              if (motivo.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('Devolver'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    _n.devolver(c.id, motivo.text);
    if (mounted) _avisar(context, 'Devolvido para a escola corrigir');
  }

  Future<void> _aplicarPeriodo(
    CalendarioEscolar c,
    List<LegendaCalendario> legendas,
  ) async {
    String? legenda = _pincel ?? legendas.first.id;
    DateTimeRange? periodo;
    var fimDeSemana = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Aplicar legenda em período'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: legenda,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Legenda'),
                  items: [
                    for (final l in legendas)
                      DropdownMenuItem(
                        value: l.id,
                        child: Text('${l.abreviacao} · ${l.titulo}'),
                      ),
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Limpar os dias'),
                    ),
                  ],
                  onChanged: (v) => set(() => legenda = v),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final r = await showDateRangePicker(
                      context: ctx,
                      firstDate: DateTime(c.ano),
                      lastDate: DateTime(c.ano, 12, 31),
                      initialDateRange: periodo,
                    );
                    if (r != null) set(() => periodo = r);
                  },
                  icon: const Icon(Icons.date_range_rounded),
                  label: Text(
                    periodo == null
                        ? 'Escolher período'
                        : '${fmtData(periodo!.start)} a ${fmtData(periodo!.end)}',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Incluir sábados e domingos'),
                  value: fimDeSemana,
                  onChanged: (v) => set(() => fimDeSemana = v),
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
              onPressed: periodo == null
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || periodo == null) return;
    if (_n.editar(
      c.aplicar(
        legenda,
        periodo!.start,
        periodo!.end,
        fimDeSemana: fimDeSemana,
      ),
    )) {
      if (mounted) _avisar(context, 'Legenda aplicada no período');
    }
  }

  Future<void> _novoEvento(CalendarioEscolar c) async {
    final titulo = TextEditingController();
    var tipo = TipoEventoCalendario.reuniao;
    DateTime? data;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Reunião, prova ou evento'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<TipoEventoCalendario>(
                  segments: [
                    for (final t in TipoEventoCalendario.values)
                      ButtonSegment(value: t, label: Text(t.rotulo)),
                  ],
                  selected: {tipo},
                  onSelectionChanged: (s) => set(() => tipo = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titulo,
                  decoration: const InputDecoration(labelText: 'Título *'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime(c.ano),
                      lastDate: DateTime(c.ano, 12, 31),
                    );
                    if (d != null) set(() => data = d);
                  },
                  icon: const Icon(Icons.event_rounded),
                  label: Text(
                    data == null ? 'Escolher data *' : fmtData(data!),
                  ),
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
              onPressed: () {
                if (titulo.text.trim().isNotEmpty && data != null) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || data == null) return;
    _n.editar(
      c.copiar(
        eventos: [
          ...c.eventos,
          EventoCalendario(
            id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
            data: data!,
            tipo: tipo,
            titulo: titulo.text.trim(),
          ),
        ],
      ),
    );
  }
}

class _Faixa extends StatelessWidget {
  const _Faixa({required this.cor, required this.icone, required this.texto});
  final Color cor;
  final IconData icone;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: cor.withValues(alpha: .3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icone, color: cor, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(texto)),
      ],
    ),
  );
}

class _Resumo extends StatelessWidget {
  const _Resumo({required this.c, required this.legendas});
  final CalendarioEscolar c;
  final Map<String, LegendaCalendario> legendas;

  @override
  Widget build(BuildContext context) {
    final total = letivosNoAno(c, legendas);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _Numero(
          rotulo: 'No ano',
          valor: total,
          cor: total >= 200 ? CorGestao.success : CorGestao.danger,
          detalhe: 'mínimo 200 (LDB)',
        ),
        for (final (i, b) in c.bimestres.indexed)
          _Numero(
            rotulo: '${i + 1}º bimestre',
            valor: diasLetivos(c, legendas, b.inicio, b.fim),
            detalhe: '${fmtData(b.inicio)} a ${fmtData(b.fim)}',
          ),
      ],
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({
    required this.rotulo,
    required this.valor,
    required this.detalhe,
    this.cor = CorGestao.primary,
  });
  final String rotulo;
  final int valor;
  final String detalhe;
  final Color cor;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 168,
    child: CardGestao(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: const TextStyle(color: CorGestao.textSecondary)),
          Text(
            '$valor',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: cor,
            ),
          ),
          Text(
            detalhe,
            style: const TextStyle(
              fontSize: 12,
              color: CorGestao.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Um mês em grade (domingo na 1ª coluna); cada dia com a cor da legenda.
class _Mes extends StatelessWidget {
  const _Mes({
    required this.c,
    required this.mes,
    required this.legendas,
    required this.tocar,
  });
  final CalendarioEscolar c;
  final int mes;
  final Map<String, LegendaCalendario> legendas;
  final ValueChanged<DateTime>? tocar;

  @override
  Widget build(BuildContext context) {
    final vazios = DateTime(c.ano, mes).weekday % 7;
    final total = DateTime(c.ano, mes + 1, 0).day;
    final eventos = {for (final e in c.eventos) diaIso(e.data)};
    return SizedBox(
      width: 252,
      child: CardGestao(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    nomesMeses[mes - 1],
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${letivosNoMes(c, legendas, mes)} letivos',
                  style: const TextStyle(
                    fontSize: 12,
                    color: CorGestao.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
              children: [
                for (final d in const ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
                  Center(
                    child: Text(
                      d,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: CorGestao.textSecondary,
                      ),
                    ),
                  ),
                for (var i = 0; i < vazios; i++) const SizedBox(),
                for (var d = 1; d <= total; d++)
                  _Dia(
                    dia: DateTime(c.ano, mes, d),
                    legenda: legendas[c.dias[diaIso(DateTime(c.ano, mes, d))]],
                    temEvento: eventos.contains(
                      diaIso(DateTime(c.ano, mes, d)),
                    ),
                    tocar: tocar,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Dia extends StatelessWidget {
  const _Dia({
    required this.dia,
    required this.legenda,
    required this.temEvento,
    required this.tocar,
  });
  final DateTime dia;
  final LegendaCalendario? legenda;
  final bool temEvento;
  final ValueChanged<DateTime>? tocar;

  @override
  Widget build(BuildContext context) {
    final l = legenda;
    return Tooltip(
      message: '${fmtData(dia)}: ${l?.titulo ?? 'sem legenda'}',
      child: InkWell(
        onTap: tocar == null ? null : () => tocar!(dia),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          decoration: BoxDecoration(
            color: l?.cor ?? Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: temEvento
                ? Border.all(color: CorGestao.textPrimary, width: 2)
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            '${dia.day}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: l == null ? CorGestao.textSecondary : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _Periodos extends StatelessWidget {
  const _Periodos({
    required this.c,
    required this.legendas,
    required this.podeEditar,
    required this.salvar,
  });
  final CalendarioEscolar c;
  final Map<String, LegendaCalendario> legendas;
  final bool podeEditar;
  final ValueChanged<CalendarioEscolar> salvar;

  @override
  Widget build(BuildContext context) {
    Future<void> mudar(bool bimestre, int i) async {
      final lista = bimestre ? c.bimestres : c.semestres;
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(c.ano),
        lastDate: DateTime(c.ano, 12, 31),
        initialDateRange: i < lista.length
            ? DateTimeRange(start: lista[i].inicio, end: lista[i].fim)
            : null,
      );
      if (r == null) return;
      final nova = [...lista];
      final p = PeriodoLetivo(soDia(r.start), soDia(r.end));
      if (i < nova.length) {
        nova[i] = p;
      } else {
        nova.add(p);
      }
      salvar(bimestre ? c.copiar(bimestres: nova) : c.copiar(semestres: nova));
    }

    Widget linha(bool bimestre, int i) {
      final lista = bimestre ? c.bimestres : c.semestres;
      final p = i < lista.length ? lista[i] : null;
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: CorGestao.primarySoft,
          child: Text(
            '${i + 1}º',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: CorGestao.primary,
            ),
          ),
        ),
        title: Text('${i + 1}º ${bimestre ? 'bimestre' : 'semestre'}'),
        subtitle: Text(
          p == null
              ? 'Não informado'
              : '${fmtData(p.inicio)} a ${fmtData(p.fim)} · '
                    '${diasLetivos(c, legendas, p.inicio, p.fim)} dias letivos',
        ),
        trailing: podeEditar
            ? IconButton(
                tooltip: 'Alterar período',
                onPressed: () => mudar(bimestre, i),
                icon: const Icon(Icons.edit_calendar_rounded),
              )
            : null,
      );
    }

    return CardGestao(
      child: Column(
        children: [
          for (var i = 0; i < 4; i++) linha(true, i),
          const Divider(),
          for (var i = 0; i < 2; i++) linha(false, i),
        ],
      ),
    );
  }
}

class _Historico extends StatelessWidget {
  const _Historico({required this.c});
  final CalendarioEscolar c;

  @override
  Widget build(BuildContext context) => CardGestao(
    child: c.historico.isEmpty
        ? const Text(
            'Em elaboração pela unidade escolar. Ainda não foi enviado.',
            style: TextStyle(color: CorGestao.textSecondary),
          )
        : Column(
            children: [
              for (final p in c.historico.reversed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.circle, size: 14, color: p.status.cor),
                  title: Text(p.status.rotulo),
                  subtitle: Text(
                    '${p.usuario} · ${fmtData(p.quando)} às '
                    '${p.quando.hour.toString().padLeft(2, '0')}:'
                    '${p.quando.minute.toString().padLeft(2, '0')}'
                    '${p.justificativa.isEmpty ? '' : '\n${p.justificativa}'}',
                  ),
                ),
            ],
          ),
  );
}

// ── legendas (Secretaria) ────────────────────────────────────────────────

const _paleta = [
  Color(0xFF16A34A),
  Color(0xFF0891B2),
  Color(0xFF0D9488),
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
  Color(0xFFDC2626),
  Color(0xFFEA580C),
  Color(0xFFCA8A04),
  Color(0xFF6B6960),
];

class LegendasCalendarioScreen extends ConsumerWidget {
  const LegendasCalendarioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final legendas = ref.watch(legendasProvider);
    final pode = ref.watch(usuarioGestaoProvider).secretarioEducacao;
    return PaginaGestao(
      titulo: 'Legendas do calendário',
      subtitulo: 'Mudar a cor atualiza todos os calendários que usam a legenda',
      voltar: true,
      acoes: [
        if (pode)
          FilledButton.icon(
            onPressed: () => _editarLegenda(context, ref, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Nova legenda'),
          ),
      ],
      children: [
        const SizedBox(height: 8),
        for (final l in legendas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              onTap: pode ? () => _editarLegenda(context, ref, l) : null,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: l.cor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      l.abreviacao,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l.titulo,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  EtiquetaGestao(
                    l.letivo ? 'Conta como letivo' : 'Não letivo',
                    cor: l.letivo ? CorGestao.success : CorGestao.textSecondary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> _editarLegenda(
  BuildContext context,
  WidgetRef ref,
  LegendaCalendario? atual,
) async {
  final titulo = TextEditingController(text: atual?.titulo);
  final abrev = TextEditingController(text: atual?.abreviacao);
  var cor = atual?.cor ?? _paleta.first;
  var letivo = atual?.letivo ?? false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(atual == null ? 'Nova legenda' : 'Editar legenda'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titulo,
                decoration: const InputDecoration(labelText: 'Título *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: abrev,
                maxLength: 3,
                decoration: const InputDecoration(labelText: 'Abreviação *'),
              ),
              const Text('Cor'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _paleta)
                    InkWell(
                      onTap: () => set(() => cor = p),
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: p,
                        child: p == cor
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Conta como dia letivo'),
                value: letivo,
                onChanged: (v) => set(() => letivo = v),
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
            onPressed: () {
              if (titulo.text.trim().isNotEmpty &&
                  abrev.text.trim().isNotEmpty) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final n = ref.read(legendasProvider.notifier);
  n.salvar(
    LegendaCalendario(
      id: atual?.id ?? n.novoId(),
      titulo: titulo.text.trim(),
      abreviacao: abrev.text.trim().toUpperCase(),
      cor: cor,
      letivo: letivo,
    ),
  );
}
