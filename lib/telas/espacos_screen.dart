import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart' show soDia;
import '../dados/espacos_gestao.dart';
import '../dados/estado_gestao.dart';
import '../exportar/baixar.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'espacos_calendario.dart';

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _nomeEspaco(EstadoEspacos e, String id) =>
    e.espacos.where((x) => x.id == id).firstOrNull?.nome ?? id;

/// Agendamento de espaços físicos (itens 65 a 113, 137 a 158).
class EspacosScreen extends ConsumerWidget {
  const EspacosScreen({super.key, this.aba});
  final String? aba;

  static const abasGestor = [
    ('painel', 'Painel', Icons.space_dashboard_outlined),
    ('reservas', 'Reservas', Icons.event_available_outlined),
    ('espacos', 'Espaços', Icons.meeting_room_outlined),
    ('equipamentos', 'Equipamentos', Icons.devices_other_outlined),
    ('bloqueios', 'Bloqueios e feriados', Icons.block_outlined),
    ('config', 'Parâmetros e termo', Icons.tune_rounded),
    ('relatorios', 'Relatórios', Icons.insights_outlined),
    ('auditoria', 'Auditoria', Icons.policy_outlined),
  ];
  static const abasSolicitante = [
    ('minhas', 'Minhas reservas', Icons.bookmark_outline_rounded),
    ('calendario', 'Calendário', Icons.calendar_view_month_rounded),
    ('convites', 'Convites e eventos', Icons.mail_outline_rounded),
    ('notificacoes', 'Notificações', Icons.notifications_none_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final abas = [if (u.daRede) ...abasGestor, ...abasSolicitante];
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    final e = ref.watch(espacosProvider);
    final naoLidas = e.notificacoes
        .where((n) => n.usuario == u.nome && !n.lida)
        .length;
    return PaginaGestao(
      titulo: 'Agendamento de espaços',
      subtitulo: 'Departamento Municipal de Educação de Guararapes',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => context.push('/espacos-publico'),
          icon: const Icon(Icons.public_rounded, size: 18),
          label: const Text('Área pública'),
        ),
        FilledButton.icon(
          onPressed: () => editarReserva(context, ref),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Nova reserva'),
        ),
      ],
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, x) in abas.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(x.$3, size: 18),
                    label: Text(
                      x.$1 == 'notificacoes' && naoLidas > 0
                          ? '${x.$2} ($naoLidas)'
                          : x.$2,
                    ),
                    selected: i == atual,
                    onSelected: (_) => context.replace('/espacos?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'painel' => const _Painel(),
          'reservas' => const _Reservas(),
          'espacos' => const _Espacos(),
          'equipamentos' => const _Equipamentos(),
          'bloqueios' => const _Bloqueios(),
          'config' => const _Config(),
          'relatorios' => const _Relatorios(),
          'auditoria' => const _Auditoria(),
          'calendario' => CalendarioEspacos(
            reservas: [
              for (final r in e.reservas)
                if (r.status != StatusReserva.rejeitada &&
                    r.status != StatusReserva.cancelada)
                  r,
            ],
            estado: e,
            onTap: (r) => detalheReserva(context, ref, r.id),
          ),
          'convites' => const _Convites(),
          'notificacoes' => const _Notificacoes(),
          _ => const _Minhas(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── painel (67) ──────────────────────────────────────────────────────────

class _Painel extends ConsumerWidget {
  const _Painel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(espacosProvider);
    final agora = DateTime.now();
    final pend = e.reservas
        .where((r) => r.status == StatusReserva.pendente)
        .length;
    final aprov =
        e.reservas
            .where(
              (r) => r.status == StatusReserva.aprovada && r.fim.isAfter(agora),
            )
            .toList()
          ..sort((a, b) => a.inicio.compareTo(b.inicio));
    final ocupacao = ocupacaoPorEspaco(
      e,
      DateTime(agora.year, agora.month),
      DateTime(agora.year, agora.month + 1, 0),
    );
    Widget n(String r, String v, IconData i) => SizedBox(
      width: 200,
      child: CardGestao(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(i, color: CorGestao.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    r,
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            n('Pendentes de aprovação', '$pend', Icons.hourglass_top_rounded),
            n(
              'Aprovadas a acontecer',
              '${aprov.length}',
              Icons.event_available_rounded,
            ),
            n(
              'Espaços ativos',
              '${e.espacos.where((x) => x.ativo).length}',
              Icons.meeting_room_rounded,
            ),
            n(
              'No-show no ano',
              '${e.reservas.where((r) => r.noShow).length}',
              Icons.person_off_rounded,
            ),
          ],
        ),
        const TituloSecao('Ocupação neste mês'),
        for (final MapEntry(key: id, value: pct) in ocupacao.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 260,
                  child: Text(
                    _nomeEspaco(e, id),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: (pct / 100).clamp(0, 1).toDouble(),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(width: 8),
                Text(fmtPct(pct)),
              ],
            ),
          ),
        const TituloSecao('Próximos eventos'),
        for (final r in aprov.take(5))
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => detalheReserva(context, ref, r.id),
            leading: const Icon(Icons.event_rounded, color: CorGestao.primary),
            title: Text(r.titulo),
            subtitle: Text(
              '${fmtData(r.inicio)} ${hora(r.inicio)} · ${_nomeEspaco(e, r.espacoId)}',
            ),
          ),
      ],
    );
  }
}

/// Horas aprovadas/concluídas ÷ horas de funcionamento no período (149).
Map<String, double> ocupacaoPorEspaco(
  EstadoEspacos e,
  DateTime de,
  DateTime ate,
) => {
  for (final esp in e.espacos)
    if (esp.ativo)
      esp.id: () {
        var disponivel = 0.0;
        for (var d = de; !d.isAfter(ate); d = d.add(const Duration(days: 1))) {
          if (!esp.dias.contains(d.weekday)) continue;
          final a = esp.abre.split(':'), f = esp.fecha.split(':');
          disponivel +=
              (int.parse(f[0]) * 60 +
                  int.parse(f[1]) -
                  int.parse(a[0]) * 60 -
                  int.parse(a[1])) /
              60;
        }
        final usado = e.reservas
            .where(
              (r) =>
                  r.espacoId == esp.id &&
                  (r.status == StatusReserva.aprovada ||
                      r.status == StatusReserva.concluida) &&
                  !r.inicio.isBefore(de) &&
                  !r.inicio.isAfter(ate.add(const Duration(days: 1))),
            )
            .fold(0.0, (s, r) => s + r.fim.difference(r.inicio).inMinutes / 60);
        return disponivel == 0 ? 0.0 : usado / disponivel * 100;
      }(),
};

// ── reservas do gestor (81 a 93) ─────────────────────────────────────────

class _Reservas extends ConsumerStatefulWidget {
  const _Reservas();

  @override
  ConsumerState<_Reservas> createState() => _ReservasState();
}

class _ReservasState extends ConsumerState<_Reservas> {
  StatusReserva? _status;
  bool? _comunidade;
  DateTimeRange? _periodo;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(espacosProvider);
    final n = ref.read(espacosProvider.notifier);
    final lista = [
      for (final r in e.reservas)
        if ((_status == null || r.status == _status) &&
            (_comunidade == null || r.comunidade == _comunidade) &&
            (_periodo == null ||
                (!r.inicio.isBefore(_periodo!.start) &&
                    !r.inicio.isAfter(
                      _periodo!.end.add(const Duration(days: 1)),
                    ))))
          r,
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    final series = {
      for (final r in lista)
        if (r.serieId != null && r.status == StatusReserva.pendente) r.serieId!,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: _status == null,
              onSelected: (_) => setState(() => _status = null),
            ),
            for (final s in StatusReserva.values)
              ChoiceChip(
                label: Text(s.rotulo),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
            const SizedBox(width: 12),
            ChoiceChip(
              label: const Text('Qualquer origem'),
              selected: _comunidade == null,
              onSelected: (_) => setState(() => _comunidade = null),
            ),
            ChoiceChip(
              label: const Text('Sistema'),
              selected: _comunidade == false,
              onSelected: (_) => setState(() => _comunidade = false),
            ),
            ChoiceChip(
              label: const Text('Comunidade'),
              selected: _comunidade == true,
              onSelected: (_) => setState(() => _comunidade = true),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2025),
                  lastDate: DateTime(2030),
                );
                setState(() => _periodo = r);
              },
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: Text(
                _periodo == null
                    ? 'Período'
                    : '${fmtData(_periodo!.start)} a ${fmtData(_periodo!.end)}',
              ),
            ),
          ],
        ),
        if (series.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final s in series) ...[
                FilledButton.tonal(
                  onPressed: () => _avisar(
                    context,
                    '${n.lote(s, aprovar: true)} aprovada(s) da série',
                  ),
                  child: const Text('Aprovar série'),
                ),
                OutlinedButton(
                  onPressed: () => _avisar(
                    context,
                    '${n.lote(s, aprovar: false)} cancelada(s) da série',
                  ),
                  child: const Text('Cancelar série'),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 10),
        for (final r in lista) _LinhaReserva(r: r, gestor: true),
        if (lista.isEmpty)
          const VazioGestao(titulo: 'Nenhuma reserva com esses filtros'),
      ],
    );
  }
}

class _LinhaReserva extends ConsumerWidget {
  const _LinhaReserva({required this.r, required this.gestor});
  final Reserva r;
  final bool gestor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(espacosProvider);
    final n = ref.read(espacosProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardGestao(
        onTap: () => detalheReserva(context, ref, r.id),
        icone: r.comunidade ? Icons.groups_rounded : Icons.badge_rounded,
        corIcone: corReserva(r),
        titulo: r.titulo,
        subtitulo:
            '${_nomeEspaco(e, r.espacoId)} · ${fmtData(r.inicio)} ${hora(r.inicio)}–${hora(r.fim)} · ${r.participantes} pessoas',
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EtiquetaGestao(r.status.rotulo, cor: corReserva(r)),
            EtiquetaGestao(
              r.comunidade ? 'Comunidade' : 'Sistema',
              cor: r.comunidade ? CorGestao.roxo : CorGestao.primary,
            ),
            if (r.serieId != null)
              const EtiquetaGestao('Recorrente', cor: CorGestao.ciano),
            if (r.noShow)
              const EtiquetaGestao('No-show', cor: CorGestao.danger),
            Text(
              r.solicitante,
              style: const TextStyle(color: CorGestao.textSecondary),
            ),
            if (gestor && r.status == StatusReserva.pendente) ...[
              FilledButton.tonal(
                onPressed: () =>
                    _avisar(context, n.aprovar(r.id) ?? 'Aprovada'),
                child: const Text('Aprovar'),
              ),
              OutlinedButton(
                onPressed: () async {
                  final j = await _texto(
                    context,
                    'Justificativa da rejeição *',
                  );
                  if (j != null && context.mounted) {
                    _avisar(context, n.rejeitar(r.id, j) ?? 'Rejeitada');
                  }
                },
                child: const Text('Rejeitar'),
              ),
            ],
            if (gestor && r.status == StatusReserva.aprovada) ...[
              FilledButton.tonal(
                onPressed: () =>
                    _avisar(context, n.checkin(r.id) ?? 'Check-in feito'),
                child: const Text('Check-in'),
              ),
              OutlinedButton(
                onPressed: () =>
                    _avisar(context, n.noShow(r.id) ?? 'No-show registrado'),
                child: const Text('No-show'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<String?> _texto(
  BuildContext context,
  String rotulo, {
  String inicial = '',
}) async {
  final c = TextEditingController(text: inicial);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: c,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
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
  return ok == true ? c.text.trim() : null;
}

// ── detalhe da reserva (82, 91, 108 a 111, 74) ───────────────────────────

Future<void> detalheReserva(
  BuildContext context,
  WidgetRef ref,
  String id,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final e = ref.watch(espacosProvider);
      final n = ref.read(espacosProvider.notifier);
      final r = n.reserva(id);
      final u = ref.watch(usuarioGestaoProvider);
      if (r == null) {
        return const SizedBox(
          height: 120,
          child: Center(child: Text('Reserva não encontrada')),
        );
      }
      final dono = r.solicitante == u.nome;
      final podeEditar =
          (dono && r.status == StatusReserva.pendente) ||
          (u.daRede &&
              (r.status == StatusReserva.pendente ||
                  r.status == StatusReserva.aprovada));
      final alocados = [
        for (final i in e.itens)
          if (i.reservaId == r.id) i,
      ];
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .8,
        builder: (ctx, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(r.titulo, style: Theme.of(ctx).textTheme.titleLarge),
            Text(
              '${_nomeEspaco(e, r.espacoId)} · ${fmtData(r.inicio)} ${hora(r.inicio)}–${hora(r.fim)} · ${r.participantes} pessoas',
            ),
            Text(
              '${r.status.rotulo} · ${r.comunidade ? 'comunidade' : 'sistema'} · ${r.solicitante}${r.justificativa.isEmpty ? '' : ' · ${r.justificativa}'}',
            ),
            if (r.motivo.isNotEmpty && r.motivo != r.titulo)
              Text('Motivo: ${r.motivo}'),
            if (r.observacoes.isNotEmpty) Text('Observações: ${r.observacoes}'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (podeEditar)
                  OutlinedButton.icon(
                    onPressed: () => editarReserva(ctx, ref, r),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                if ((dono || u.daRede) &&
                    (r.status == StatusReserva.pendente ||
                        r.status == StatusReserva.aprovada))
                  OutlinedButton.icon(
                    onPressed: () => _avisar(
                      ctx,
                      n.cancelar(r.id, peloSolicitante: dono) ?? 'Cancelada',
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Cancelar'),
                  ),
                if (r.serieId != null && (dono || u.daRede))
                  OutlinedButton.icon(
                    onPressed: () => _avisar(
                      ctx,
                      '${n.lote(r.serieId!, aprovar: false)} cancelada(s)',
                    ),
                    icon: const Icon(Icons.event_busy_rounded, size: 18),
                    label: const Text('Cancelar série'),
                  ),
                OutlinedButton.icon(
                  onPressed: () =>
                      n.seguir(r.id, u.nome, !r.seguidores.contains(u.nome)),
                  icon: Icon(
                    r.seguidores.contains(u.nome)
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 18,
                  ),
                  label: Text(
                    r.seguidores.contains(u.nome)
                        ? 'Deixar de seguir'
                        : 'Seguir evento',
                  ),
                ),
              ],
            ),
            const TituloSecao('Equipamentos'),
            Text(
              r.equipamentos.isEmpty
                  ? 'Nenhum pedido.'
                  : [
                      for (final MapEntry(key: t, value: q)
                          in r.equipamentos.entries)
                        '$q × ${e.tipos.where((x) => x.id == t).firstOrNull?.nome ?? t}',
                    ].join(' · '),
            ),
            for (final i in alocados)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Alocado: ${i.plaqueta}'),
                trailing: u.daRede
                    ? TextButton(
                        onPressed: () => n.recolher(i.id),
                        child: const Text('Recolher'),
                      )
                    : null,
              ),
            if (u.daRede)
              Wrap(
                spacing: 6,
                children: [
                  for (final i in e.itens)
                    if (i.reservaId == null &&
                        r.equipamentos.containsKey(i.tipoId))
                      ActionChip(
                        label: Text('Alocar ${i.plaqueta}'),
                        onPressed: () =>
                            _avisar(ctx, n.alocar(i.id, r.id) ?? 'Alocado'),
                      ),
                ],
              ),
            TituloSecao(
              'Documentos e atas',
              acao: dono || u.daRede
                  ? TextButton.icon(
                      onPressed: () async {
                        final fs = await FilePicker.pickFiles(
                          dialogTitle: 'Documento da reserva',
                        );
                        for (final f in fs) {
                          n.anexar(r.id, f.name, await f.readAsBytes());
                        }
                      },
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: const Text('Enviar'),
                    )
                  : null,
            ),
            for (final (nome, bytes) in r.documentos)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(nome),
                trailing: Wrap(
                  children: [
                    if (bytes != null)
                      IconButton(
                        tooltip: 'Baixar',
                        onPressed: () => baixarArquivo(
                          bytes,
                          nome,
                          'application/octet-stream',
                        ),
                        icon: const Icon(Icons.download_rounded),
                      ),
                    if (dono || u.daRede)
                      IconButton(
                        tooltip: 'Excluir',
                        onPressed: () => n.removerDocumento(r.id, nome),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                  ],
                ),
              ),
            TituloSecao(
              'Convites',
              acao: dono || u.daRede
                  ? TextButton.icon(
                      onPressed: () async {
                        final quem = await _texto(
                          ctx,
                          'Convidar (nome do usuário)',
                        );
                        if (quem != null && quem.isNotEmpty) {
                          n.convidar(r.id, quem);
                        }
                      },
                      icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                      label: const Text('Convidar'),
                    )
                  : null,
            ),
            for (final c in r.convites)
              Text(
                '${c.usuario}: ${switch (c.resposta) {
                  RespostaConvite.pendente => 'aguardando',
                  RespostaConvite.aceito => 'vai participar',
                  RespostaConvite.recusado => 'não vai',
                }}',
              ),
            const TituloSecao('Histórico'),
            for (final h in r.historico.reversed)
              Text(
                '${fmtData(h.em)} ${hora(h.em)} · ${h.usuario} · ${h.acao}${h.detalhe.isEmpty ? '' : ' (${h.detalhe})'}',
              ),
          ],
        ),
      );
    },
  ),
);

// ── nova/editar reserva (101 a 103, 105, 108) ────────────────────────────

Future<void> editarReserva(
  BuildContext context,
  WidgetRef ref, [
  Reserva? atual,
]) async {
  final e = ref.read(espacosProvider);
  final u = ref.read(usuarioGestaoProvider);
  final ativos = [
    for (final x in e.espacos)
      if (x.ativo) x,
  ];
  var espaco = atual?.espacoId ?? ativos.first.id;
  final titulo = TextEditingController(text: atual?.titulo);
  final motivo = TextEditingController(text: atual?.motivo);
  final obs = TextEditingController(text: atual?.observacoes);
  var dia = atual == null
      ? soDia(DateTime.now().add(const Duration(days: 3)))
      : soDia(atual.inicio);
  var ini = atual == null
      ? const TimeOfDay(hour: 14, minute: 0)
      : TimeOfDay.fromDateTime(atual.inicio);
  var fim = atual == null
      ? const TimeOfDay(hour: 16, minute: 0)
      : TimeOfDay.fromDateTime(atual.fim);
  var participantes = atual?.participantes ?? 20;
  final equip = {...?atual?.equipamentos};
  var rec = Recorrencia.nenhuma;
  var vezes = 4;
  var publica = atual?.publica ?? false;
  List<String> erros = const [];
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final doDia = [
          for (final r in ref.read(espacosProvider).reservas)
            if (r.espacoId == espaco &&
                soDia(r.inicio) == dia &&
                (r.status == StatusReserva.aprovada ||
                    r.status == StatusReserva.pendente) &&
                r.id != atual?.id)
              r,
        ]..sort((a, b) => a.inicio.compareTo(b.inicio));
        DateTime em(TimeOfDay t) =>
            DateTime(dia.year, dia.month, dia.day, t.hour, t.minute);
        return AlertDialog(
          title: Text(atual == null ? 'Nova reserva' : 'Editar reserva'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: espaco,
                    decoration: const InputDecoration(labelText: 'Espaço'),
                    items: [
                      for (final x in ativos)
                        DropdownMenuItem(
                          value: x.id,
                          child: Text(
                            '${x.nome} (até ${x.capacidade})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: atual != null
                        ? null
                        : (v) => set(() => espaco = v ?? espaco),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: titulo,
                    decoration: const InputDecoration(labelText: 'Título *'),
                  ),
                  TextField(
                    controller: motivo,
                    decoration: const InputDecoration(labelText: 'Motivo'),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () async {
                          final x = await showDatePicker(
                            context: ctx,
                            initialDate: dia,
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 365),
                            ),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (x != null) set(() => dia = x);
                        },
                        child: Text('Data: ${fmtData(dia)}'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          final x = await showTimePicker(
                            context: ctx,
                            initialTime: ini,
                          );
                          if (x != null) set(() => ini = x);
                        },
                        child: Text('Início: ${hora(em(ini))}'),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          final x = await showTimePicker(
                            context: ctx,
                            initialTime: fim,
                          );
                          if (x != null) set(() => fim = x);
                        },
                        child: Text('Fim: ${hora(em(fim))}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    doDia.isEmpty
                        ? 'Espaço livre o dia todo.'
                        : 'Ocupado: ${doDia.map((r) => '${hora(r.inicio)}–${hora(r.fim)}').join(', ')}',
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('Participantes estimados')),
                      IconButton(
                        onPressed: participantes > 1
                            ? () => set(() => participantes--)
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text(
                        '$participantes',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      IconButton(
                        onPressed: () => set(() => participantes++),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  TextField(
                    controller: obs,
                    decoration: const InputDecoration(labelText: 'Observações'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Equipamentos',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  for (final t in e.tipos)
                    Row(
                      children: [
                        Expanded(child: Text(t.nome)),
                        IconButton(
                          onPressed: (equip[t.id] ?? 0) > 0
                              ? () => set(() => equip[t.id] = equip[t.id]! - 1)
                              : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        Text('${equip[t.id] ?? 0}'),
                        IconButton(
                          onPressed: () =>
                              set(() => equip[t.id] = (equip[t.id] ?? 0) + 1),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  if (atual == null) ...[
                    DropdownButtonFormField<Recorrencia>(
                      isExpanded: true,
                      initialValue: rec,
                      decoration: const InputDecoration(labelText: 'Repetir'),
                      items: const [
                        DropdownMenuItem(
                          value: Recorrencia.nenhuma,
                          child: Text('Não repete'),
                        ),
                        DropdownMenuItem(
                          value: Recorrencia.semanal,
                          child: Text('Toda semana'),
                        ),
                        DropdownMenuItem(
                          value: Recorrencia.quinzenal,
                          child: Text('A cada 15 dias'),
                        ),
                        DropdownMenuItem(
                          value: Recorrencia.mensal,
                          child: Text('Todo mês'),
                        ),
                      ],
                      onChanged: (v) => set(() => rec = v ?? rec),
                    ),
                    if (rec != Recorrencia.nenhuma)
                      Row(
                        children: [
                          const Expanded(child: Text('Quantas vezes')),
                          IconButton(
                            onPressed: vezes > 2
                                ? () => set(() => vezes--)
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          Text('$vezes'),
                          IconButton(
                            onPressed: vezes < 24
                                ? () => set(() => vezes++)
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                  ],
                  if (u.daRede)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mostrar no calendário público'),
                      value: publica,
                      onChanged: (v) => set(() => publica = v),
                    ),
                  for (final x in erros)
                    Text(
                      '• $x',
                      style: const TextStyle(color: CorGestao.danger),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
            FilledButton(
              onPressed: () {
                if (titulo.text.trim().isEmpty) {
                  set(() => erros = const ['Informe o título']);
                  return;
                }
                final n = ref.read(espacosProvider.notifier);
                final base = Reserva(
                  id: atual?.id ?? '',
                  espacoId: espaco,
                  titulo: titulo.text.trim(),
                  motivo: motivo.text.trim(),
                  inicio: em(ini),
                  fim: em(fim),
                  participantes: participantes,
                  solicitante: atual?.solicitante ?? u.nome,
                  observacoes: obs.text.trim(),
                  equipamentos: {
                    for (final MapEntry(key: k, value: v) in equip.entries)
                      if (v > 0) k: v,
                  },
                  publica: publica,
                  status: atual?.status ?? StatusReserva.pendente,
                );
                final r = atual == null
                    ? n.solicitar(base, recorrencia: rec, vezes: vezes)
                    : n.editar(
                        atual.copiar(
                          titulo: base.titulo,
                          motivo: base.motivo,
                          inicio: base.inicio,
                          fim: base.fim,
                          participantes: base.participantes,
                          observacoes: base.observacoes,
                          equipamentos: base.equipamentos,
                          publica: publica,
                        ),
                        peloGestor: u.daRede,
                      );
                if (r.isEmpty) {
                  Navigator.pop(ctx);
                  _avisar(
                    context,
                    atual == null
                        ? 'Reserva solicitada — aguarda aprovação'
                        : 'Reserva atualizada',
                  );
                } else {
                  set(() => erros = r);
                }
              },
              child: Text(atual == null ? 'Solicitar' : 'Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

// ── espaços (68 a 71, 79) ────────────────────────────────────────────────

class _Espacos extends ConsumerWidget {
  const _Espacos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(espacosProvider);
    final n = ref.read(espacosProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _editarEspaco(context, ref, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo espaço'),
          ),
        ),
        const SizedBox(height: 10),
        for (final x in e.espacos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              icone: Icons.meeting_room_rounded,
              corIcone: x.ativo ? CorGestao.primary : CorGestao.textSecondary,
              titulo: x.nome,
              subtitulo:
                  '${x.localizacao} · até ${x.capacidade} pessoas · ${x.abre}–${x.fecha}',
              acao: Wrap(
                children: [
                  IconButton(
                    tooltip: 'Editar',
                    onPressed: () => _editarEspaco(context, ref, x),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Excluir',
                    onPressed: () => _avisar(
                      context,
                      n.excluirEspaco(x.id) ?? 'Espaço excluído',
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Switch(
                    value: x.ativo,
                    onChanged: (v) => n.salvarEspaco(x.copiar(ativo: v)),
                  ),
                  Text(x.ativo ? 'Ativo' : 'Inativo'),
                  for (final r in x.recursos)
                    Chip(label: Text(r), visualDensity: VisualDensity.compact),
                  if (x.foto != null)
                    SelectableText(
                      'Foto: ${x.urlFoto}',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _editarEspaco(
    BuildContext context,
    WidgetRef ref,
    EspacoFisico? x,
  ) async {
    final c = {
      'nome': TextEditingController(text: x?.nome),
      'descricao': TextEditingController(text: x?.descricao),
      'local': TextEditingController(
        text: x?.localizacao ?? 'Rua João Batistela, 715 — Guararapes/SP',
      ),
      'cap': TextEditingController(text: '${x?.capacidade ?? 30}'),
      'abre': TextEditingController(text: x?.abre ?? '07:00'),
      'fecha': TextEditingController(text: x?.fecha ?? '22:00'),
      'recursos': TextEditingController(text: x?.recursos.join(', ')),
    };
    final dias = {
      ...x?.dias ?? {1, 2, 3, 4, 5},
    };
    var foto = x?.foto;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(x == null ? 'Novo espaço' : 'Editar espaço'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: c['nome'],
                    decoration: const InputDecoration(labelText: 'Nome *'),
                  ),
                  TextField(
                    controller: c['descricao'],
                    decoration: const InputDecoration(labelText: 'Descrição'),
                  ),
                  TextField(
                    controller: c['local'],
                    decoration: const InputDecoration(labelText: 'Localização'),
                  ),
                  TextField(
                    controller: c['cap'],
                    decoration: const InputDecoration(
                      labelText: 'Capacidade máxima',
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: c['abre'],
                          decoration: const InputDecoration(
                            labelText: 'Abre (HH:MM)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: c['fecha'],
                          decoration: const InputDecoration(
                            labelText: 'Fecha (HH:MM)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final (i, d) in const [
                        'Seg',
                        'Ter',
                        'Qua',
                        'Qui',
                        'Sex',
                        'Sáb',
                        'Dom',
                      ].indexed)
                        FilterChip(
                          label: Text(d),
                          selected: dias.contains(i + 1),
                          onSelected: (v) => set(
                            () => v ? dias.add(i + 1) : dias.remove(i + 1),
                          ),
                        ),
                    ],
                  ),
                  TextField(
                    controller: c['recursos'],
                    decoration: const InputDecoration(
                      labelText: 'Recursos fixos (separe por vírgula)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final fs = await FilePicker.pickFiles(
                        type: FileType.image,
                      );
                      if (fs.isNotEmpty) {
                        final b = await fs.first.readAsBytes();
                        set(() => foto = b);
                      }
                    },
                    icon: const Icon(Icons.photo_outlined),
                    label: Text(
                      foto == null ? 'Enviar foto' : 'Foto enviada — trocar',
                    ),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || c['nome']!.text.trim().isEmpty) return;
    ref
        .read(espacosProvider.notifier)
        .salvarEspaco(
          EspacoFisico(
            id: x?.id ?? 'esp-${DateTime.now().microsecondsSinceEpoch}',
            nome: c['nome']!.text.trim(),
            descricao: c['descricao']!.text.trim(),
            localizacao: c['local']!.text.trim(),
            capacidade: int.tryParse(c['cap']!.text) ?? 30,
            abre: c['abre']!.text.trim(),
            fecha: c['fecha']!.text.trim(),
            dias: dias,
            ativo: x?.ativo ?? true,
            recursos: [
              for (final r in c['recursos']!.text.split(','))
                if (r.trim().isNotEmpty) r.trim(),
            ],
            foto: foto,
          ),
        );
  }
}

// ── equipamentos e patrimônio (72 a 75) ──────────────────────────────────

class _Equipamentos extends ConsumerWidget {
  const _Equipamentos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(espacosProvider);
    final n = ref.read(espacosProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () async {
              final nome = await _texto(context, 'Nome do equipamento *');
              if (nome != null && nome.isNotEmpty) {
                n.salvarTipo(
                  TipoEquipamento(
                    id: 'eq-${DateTime.now().microsecondsSinceEpoch}',
                    nome: nome,
                  ),
                );
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo equipamento'),
          ),
        ),
        const SizedBox(height: 10),
        for (final t in e.tipos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: t.nome,
              acao: Wrap(
                children: [
                  IconButton(
                    tooltip: 'Novo item de patrimônio',
                    onPressed: () async {
                      final p = await _texto(
                        context,
                        'Plaqueta de patrimônio *',
                      );
                      if (p != null && p.isNotEmpty) n.novoItem(t.id, p);
                    },
                    icon: const Icon(Icons.add_box_outlined),
                  ),
                  IconButton(
                    tooltip: 'Excluir equipamento',
                    onPressed: () => n.excluirTipo(t.id),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final i in e.itens)
                    if (i.tipoId == t.id)
                      Chip(
                        avatar: Icon(
                          i.reservaId == null
                              ? Icons.inventory_2_outlined
                              : Icons.outbox_rounded,
                          size: 16,
                        ),
                        label: Text(
                          '${i.plaqueta}${i.reservaId == null ? '' : ' · em uso'}',
                        ),
                      ),
                ],
              ),
            ),
          ),
        const TituloSecao('Movimentações de patrimônio'),
        if (e.movimentos.isEmpty)
          const Text(
            'Nenhuma movimentação.',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        for (final m in e.movimentos.reversed)
          Text(
            '${fmtData(m.em)} ${hora(m.em)} · ${m.alocacao ? 'Alocou' : 'Recolheu'} '
            '${e.itens.where((i) => i.id == m.itemId).firstOrNull?.plaqueta ?? m.itemId} · '
            '${ref.read(espacosProvider.notifier).reserva(m.reservaId)?.titulo ?? m.reservaId} · ${m.usuario}',
          ),
      ],
    );
  }
}

// ── bloqueios e feriados (76, 77) ────────────────────────────────────────

class _Bloqueios extends ConsumerWidget {
  const _Bloqueios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(espacosProvider);
    final n = ref.read(espacosProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSecao(
          'Bloqueios de espaço',
          acao: TextButton.icon(
            onPressed: () async {
              var esp = e.espacos.first.id;
              final r = await showDateRangePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (r == null || !context.mounted) return;
              final motivo = await _texto(context, 'Motivo do bloqueio *');
              if (motivo == null || motivo.isEmpty || !context.mounted) return;
              final escolhido = await showDialog<String>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('Espaço'),
                  children: [
                    for (final x in e.espacos)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(ctx, x.id),
                        child: Text(x.nome),
                      ),
                  ],
                ),
              );
              esp = escolhido ?? esp;
              n.bloquear(
                Bloqueio(
                  id: 'bl-${DateTime.now().microsecondsSinceEpoch}',
                  espacoId: esp,
                  inicio: r.start,
                  fim: DateTime(r.end.year, r.end.month, r.end.day, 23, 59),
                  motivo: motivo,
                ),
              );
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Bloquear'),
          ),
        ),
        for (final b in e.bloqueios)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.block_rounded, color: CorGestao.danger),
            title: Text('${_nomeEspaco(e, b.espacoId)} — ${b.motivo}'),
            subtitle: Text('${fmtData(b.inicio)} a ${fmtData(b.fim)}'),
            trailing: IconButton(
              tooltip: 'Remover',
              onPressed: () => n.desbloquear(b.id),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
        TituloSecao(
          'Feriados',
          subtitulo: 'Base: feriados nacionais, estadual (9/7) e municipal (6/6) de Guararapes',
          acao: TextButton.icon(
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                firstDate: DateTime(2025),
                lastDate: DateTime(2030),
              );
              if (d == null || !context.mounted) return;
              final nome = await _texto(context, 'Nome do feriado *');
              if (nome != null && nome.isNotEmpty) {
                n.feriado(Feriado(data: d, nome: nome));
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Feriado'),
          ),
        ),
        for (final f in e.feriados)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${fmtData(f.data)} · ${f.nome}'),
            subtitle: Text(f.anual ? 'Repete todo ano' : 'Só neste ano'),
            trailing: IconButton(
              tooltip: 'Remover',
              onPressed: () => n.removerFeriado(f),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
      ],
    );
  }
}

// ── parâmetros e termo (78, 80, 132) ─────────────────────────────────────

class _Config extends ConsumerWidget {
  const _Config();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(espacosProvider).config;
    final n = ref.read(espacosProvider.notifier);
    Widget num(String r, int v, ConfigAgendamento Function(int) f) => Row(
      children: [
        Expanded(child: Text(r)),
        IconButton(
          onPressed: v > 0 ? () => n.configurar(f(v - 1)) : null,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 50,
          child: Text(
            '$v',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          onPressed: () => n.configurar(f(v + 1)),
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Parâmetros da Secretaria',
          child: Column(
            children: [
              num(
                'Antecedência mínima (horas)',
                c.antecedenciaMinHoras,
                (v) => c.copiar(antecedenciaMinHoras: v),
              ),
              num(
                'Antecedência máxima (dias)',
                c.antecedenciaMaxDias,
                (v) => c.copiar(antecedenciaMaxDias: v),
              ),
              num(
                'Duração mínima (minutos)',
                c.duracaoMinMinutos,
                (v) => c.copiar(duracaoMinMinutos: v),
              ),
              num(
                'Duração máxima (minutos)',
                c.duracaoMaxMinutos,
                (v) => c.copiar(duracaoMaxMinutos: v),
              ),
              num(
                'Limite de reservas simultâneas (comunidade, por CPF)',
                c.limiteSimultaneas,
                (v) => c.copiar(limiteSimultaneas: v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Considerar feriados'),
                value: c.consideraFeriados,
                onChanged: (v) => n.configurar(c.copiar(consideraFeriados: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Agendamento comunitário'),
                subtitle: const Text(
                  'Libera a solicitação pela área pública (desligado por padrão)',
                ),
                value: c.comunitario,
                onChanged: (v) => n.configurar(c.copiar(comunitario: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Termo de uso dos espaços',
          child: TextFormField(
            initialValue: c.termo,
            minLines: 4,
            maxLines: 10,
            onChanged: (v) => n.configurar(c.copiar(termo: v)),
          ),
        ),
      ],
    );
  }
}

// ── relatórios (149 a 153) ───────────────────────────────────────────────

class _Relatorios extends ConsumerWidget {
  const _Relatorios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(espacosProvider);
    final agora = DateTime.now();
    final oc = ocupacaoPorEspaco(
      e,
      DateTime(agora.year, agora.month),
      DateTime(agora.year, agora.month + 1, 0),
    );
    final porUsuario = <String, int>{};
    final porEspaco = <String, int>{};
    for (final r in e.reservas) {
      porUsuario.update(r.solicitante, (x) => x + 1, ifAbsent: () => 1);
      porEspaco.update(
        _nomeEspaco(e, r.espacoId),
        (x) => x + 1,
        ifAbsent: () => 1,
      );
    }
    final noShows = [
      for (final r in e.reservas)
        if (r.noShow) r,
    ];
    final usoEquip = <String, int>{};
    for (final r in e.reservas) {
      for (final MapEntry(key: t, value: q) in r.equipamentos.entries) {
        usoEquip.update(
          e.tipos.where((x) => x.id == t).firstOrNull?.nome ?? t,
          (x) => x + q,
          ifAbsent: () => q,
        );
      }
    }
    void exportar() {
      final csv = [
        'Título;Espaço;Início;Fim;Participantes;Solicitante;Origem;Status;No-show',
        for (final r in e.reservas)
          '${r.titulo};${_nomeEspaco(e, r.espacoId)};${r.inicio};${r.fim};${r.participantes};${r.solicitante};${r.comunidade ? 'comunidade' : 'sistema'};${r.status.rotulo};${r.noShow ? 'sim' : 'não'}',
      ].join('\n');
      baixarArquivo(utf8.encode(csv), 'reservas.csv', 'text/csv');
    }

    List<Widget> ranking(Map<String, int> m) => [
      for (final x
          in (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
              .take(5))
        Text('${x.key}: ${x.value}'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: exportar,
            icon: const Icon(Icons.table_view_rounded, size: 18),
            label: const Text('Exportar reservas (planilha)'),
          ),
        ),
        const TituloSecao('Taxa de ocupação — mês atual'),
        for (final MapEntry(key: id, value: pct) in oc.entries)
          Text('${_nomeEspaco(e, id)}: ${fmtPct(pct)}'),
        const TituloSecao('Mais usados'),
        Wrap(
          spacing: 40,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Usuários',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                ...ranking(porUsuario),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Espaços',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                ...ranking(porEspaco),
              ],
            ),
          ],
        ),
        TituloSecao('No-show (${noShows.length})'),
        for (final r in noShows)
          Text(
            '${fmtData(r.inicio)} · ${r.titulo} · ${_nomeEspaco(e, r.espacoId)} · ${r.solicitante}',
          ),
        const TituloSecao('Uso de equipamentos'),
        for (final MapEntry(key: k, value: v) in usoEquip.entries)
          Text(
            '$k: $v pedido(s) · ${e.movimentos.where((m) => m.alocacao && e.itens.any((i) => i.id == m.itemId && e.tipos.any((t) => t.id == i.tipoId && t.nome == k))).length} alocação(ões)',
          ),
      ],
    );
  }
}

// ── auditoria (155, 156) ─────────────────────────────────────────────────

class _Auditoria extends ConsumerWidget {
  const _Auditoria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(espacosProvider).auditoria;
    if (a.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhuma ação registrada ainda',
        icone: Icons.policy_outlined,
      );
    }
    return CardGestao(
      child: Column(
        children: [
          for (final x in a.reversed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${x.tabela} · ${x.acao} · ${x.usuario}'),
              subtitle: Text(
                '${fmtData(x.em)} ${hora(x.em)}${x.antes.isEmpty ? '' : ' · antes: ${x.antes}'}${x.depois.isEmpty ? '' : ' · depois: ${x.depois}'}',
              ),
            ),
        ],
      ),
    );
  }
}

// ── solicitante (97, 104 a 113, 144 a 148) ───────────────────────────────

class _Minhas extends ConsumerWidget {
  const _Minhas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(espacosProvider);
    final minhas = [
      for (final r in e.reservas)
        if (r.solicitante == u.nome) r,
    ]..sort((a, b) => b.inicio.compareTo(a.inicio));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloSecao('Espaços disponíveis'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final x in e.espacos)
              if (x.ativo)
                SizedBox(
                  width: 280,
                  child: CardGestao(
                    titulo: x.nome,
                    subtitulo: 'até ${x.capacidade} · ${x.abre}–${x.fecha}',
                    icone: Icons.meeting_room_outlined,
                    child: Text(x.recursos.join(', ')),
                  ),
                ),
          ],
        ),
        TituloSecao('Minhas reservas (${minhas.length})'),
        for (final r in minhas) _LinhaReserva(r: r, gestor: false),
        if (minhas.isEmpty)
          const Text(
            'Você ainda não pediu nenhum espaço.',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
      ],
    );
  }
}

class _Convites extends ConsumerWidget {
  const _Convites();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(espacosProvider);
    final n = ref.read(espacosProvider.notifier);
    final convites = [
      for (final r in e.reservas)
        for (final c in r.convites)
          if (c.usuario == u.nome) (r, c),
    ];
    final proximos = [
      for (final r in e.reservas)
        if (r.status == StatusReserva.aprovada &&
            r.inicio.isAfter(DateTime.now()))
          r,
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloSecao('Convites recebidos'),
        if (convites.isEmpty)
          const Text(
            'Nenhum convite.',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        for (final (r, c) in convites)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(r.titulo),
            subtitle: Text(
              '${fmtData(r.inicio)} ${hora(r.inicio)} · ${_nomeEspaco(e, r.espacoId)}',
            ),
            trailing: Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Vou'),
                  selected: c.resposta == RespostaConvite.aceito,
                  onSelected: (_) =>
                      n.responder(r.id, u.nome, RespostaConvite.aceito),
                ),
                ChoiceChip(
                  label: const Text('Não vou'),
                  selected: c.resposta == RespostaConvite.recusado,
                  onSelected: (_) =>
                      n.responder(r.id, u.nome, RespostaConvite.recusado),
                ),
              ],
            ),
          ),
        const TituloSecao('Próximos eventos'),
        for (final r in proximos.take(10))
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => detalheReserva(context, ref, r.id),
            title: Text(r.titulo),
            subtitle: Text(
              '${fmtData(r.inicio)} ${hora(r.inicio)} · ${_nomeEspaco(e, r.espacoId)}',
            ),
            trailing: IconButton(
              tooltip: r.seguidores.contains(u.nome)
                  ? 'Deixar de seguir'
                  : 'Seguir',
              onPressed: () =>
                  n.seguir(r.id, u.nome, !r.seguidores.contains(u.nome)),
              icon: Icon(
                r.seguidores.contains(u.nome)
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
              ),
            ),
          ),
      ],
    );
  }
}

class _Notificacoes extends ConsumerWidget {
  const _Notificacoes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final n = ref.read(espacosProvider.notifier);
    final lista = [
      for (final x in ref.watch(espacosProvider).notificacoes)
        if (x.usuario == u.nome) x,
    ].reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => n.lerTodas(u.nome),
            child: const Text('Marcar todas como lidas'),
          ),
        ),
        if (lista.isEmpty)
          const Text(
            'Sem notificações.',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        for (final x in lista)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              x.lida
                  ? Icons.notifications_none_rounded
                  : Icons.notifications_active_rounded,
              color: x.lida ? null : CorGestao.primary,
            ),
            title: Text(
              x.texto,
              style: TextStyle(fontWeight: x.lida ? null : FontWeight.w700),
            ),
            subtitle: Text('${fmtData(x.em)} ${hora(x.em)}'),
            onTap: () => n.lerNotificacao(x.id),
          ),
      ],
    );
  }
}
