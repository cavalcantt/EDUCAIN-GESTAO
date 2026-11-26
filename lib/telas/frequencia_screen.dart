import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_frequencia.dart';
import '../exportar/xlsx.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

const _nomesMes = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];
String _hm(int min) =>
    '${(min.abs() ~/ 60).toString().padLeft(2, '0')}:${(min.abs() % 60).toString().padLeft(2, '0')}';
String _saldo(int min) => '${min < 0 ? '-' : '+'}${_hm(min)}';

const _xlsx =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Planilha ou PDF de uma tabela de frequência.
Future<void> _exportar(
  String titulo,
  String sub,
  List<String> cols,
  List<List<String>> linhas, {
  required bool excel,
  String legenda = '',
}) async {
  final nome = titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-');
  if (excel) {
    baixarArquivo(
      gerarXlsx(titulo: titulo, subtitulo: sub, colunas: cols, linhas: linhas),
      '$nome.xlsx',
      _xlsx,
    );
  } else {
    baixarArquivo(
      await gerarPdfTabelaFrequencia(
        orgao: orgaoEducacao,
        titulo: titulo,
        subtitulo: sub,
        colunas: cols,
        linhas: linhas,
        legenda: legenda,
      ),
      '$nome.pdf',
      'application/pdf',
    );
  }
}

Widget _botoesExportar(
  String titulo,
  String sub,
  List<String> cols,
  List<List<String>> linhas, {
  String legenda = '',
}) => Wrap(
  children: [
    TextButton(
      onPressed: () =>
          _exportar(titulo, sub, cols, linhas, excel: false, legenda: legenda),
      child: const Text('PDF'),
    ),
    TextButton(
      onPressed: () =>
          _exportar(titulo, sub, cols, linhas, excel: true, legenda: legenda),
      child: const Text('Excel'),
    ),
  ],
);

class FrequenciaScreen extends ConsumerStatefulWidget {
  const FrequenciaScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<FrequenciaScreen> createState() => _FrequenciaScreenState();
}

class _FrequenciaScreenState extends ConsumerState<FrequenciaScreen> {
  late final _hoje = ref.read(hojeGestaoProvider);
  late int _ano = _hoje.year, _mes = _hoje.month;
  String? _escola;

  static const abasEscola = [
    ('boletim', 'Boletim de frequência', Icons.calendar_view_month_rounded),
    ('faltaaula', 'Falta aula', Icons.timer_outlined),
    ('banco', 'Banco de horas', Icons.savings_outlined),
    ('htpc', 'HTPC', Icons.groups_outlined),
    ('substituicoes', 'Substituições', Icons.swap_horiz_rounded),
    ('ficha100', 'Ficha 100', Icons.badge_outlined),
  ];
  static const abasSme = [
    ...abasEscola,
    ('fechamento', 'Fechamento', Icons.lock_clock_outlined),
    ('relatorios', 'Relatórios', Icons.summarize_outlined),
    ('tipos', 'Tipos de falta', Icons.tune_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final abas = u.daRede ? abasSme : abasEscola;
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    final aba = abas[atual].$1;
    final esc = u.escolaId ?? _escola ?? 'esc-01';
    final semMes = aba == 'fechamento' || aba == 'tipos' || aba == 'ficha100';
    return PaginaGestao(
      titulo: 'Frequência dos servidores',
      subtitulo: u.daRede
          ? 'Boletim SME: todas as unidades'
          : escolaPorId(escolas, esc)?.nome ?? '',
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
                    label: Text(x.$2),
                    selected: i == atual,
                    onSelected: (_) =>
                        context.replace('/frequencia?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (u.daRede &&
                aba != 'fechamento' &&
                aba != 'tipos' &&
                aba != 'relatorios')
              SizedBox(
                width: 300,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: esc,
                  decoration: const InputDecoration(
                    labelText: 'Unidade escolar',
                  ),
                  items: [
                    for (final x in escolas)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(x.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
            if (!semMes) ...[
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _mes,
                  decoration: const InputDecoration(labelText: 'Mês'),
                  items: [
                    for (var m = 1; m <= 12; m++)
                      DropdownMenuItem(value: m, child: Text(_nomesMes[m - 1])),
                  ],
                  onChanged: (v) => setState(() => _mes = v ?? _mes),
                ),
              ),
            ],
            SizedBox(
              width: 110,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _ano,
                decoration: const InputDecoration(labelText: 'Ano'),
                items: [
                  for (var a = _hoje.year - 2; a <= _hoje.year; a++)
                    DropdownMenuItem(value: a, child: Text('$a')),
                ],
                onChanged: (v) => setState(() => _ano = v ?? _ano),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        switch (aba) {
          'faltaaula' => _FaltaAula(escolaId: esc, ano: _ano, mes: _mes),
          'banco' => _Banco(escolaId: esc),
          'htpc' => _Htpc(escolaId: u.daRede ? null : esc),
          'substituicoes' => _Substituicoes(
            escolaId: esc,
            ano: _ano,
            mes: _mes,
          ),
          'ficha100' => _Ficha100(escolaId: esc, ano: _ano),
          'fechamento' => _Fechamento(ano: _ano),
          'relatorios' => _Relatorios(ano: _ano, mes: _mes),
          'tipos' => const _Tipos(),
          _ => _Boletim(escolaId: esc, ano: _ano, mes: _mes),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── boletim (729 a 742) ──────────────────────────────────────────────────

class _Boletim extends ConsumerStatefulWidget {
  const _Boletim({
    required this.escolaId,
    required this.ano,
    required this.mes,
  });
  final String escolaId;
  final int ano, mes;

  @override
  ConsumerState<_Boletim> createState() => _BoletimState();
}

class _BoletimState extends ConsumerState<_Boletim> {
  String? _cargo;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final (ano, mes) = (widget.ano, widget.mes);
    final dias = diasNoMes(ano, mes);
    final fechado = e.fechado(widget.escolaId, ano, mes);
    final todos = [
      for (final s in e.servidores)
        if (s.escolaId == widget.escolaId && !e.fora.contains(s.id)) s,
    ];
    final retirados = [
      for (final s in e.servidores)
        if (s.escolaId == widget.escolaId && e.fora.contains(s.id)) s,
    ];
    final cargos = {for (final s in todos) s.cargo};
    final lista = [
      for (final s in todos)
        if (_cargo == null || s.cargo == _cargo) s,
    ]..sort((a, b) => a.nome.compareTo(b.nome));
    final linhasRel = [
      for (final s in lista)
        for (final l in e.lancamentos.where(
          (l) =>
              l.servidorId == s.id &&
              l.inicio.month <= mes &&
              l.fim.month >= mes &&
              l.inicio.year == ano,
        ))
          [
            s.matricula,
            s.nome,
            s.cpf,
            '${s.cargo} / ${s.funcao}',
            '${s.cargaMensal}',
            l.sigla,
            fmtData(l.inicio),
            fmtData(l.fim),
            s.vinculo.sigla,
            l.observacao,
          ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EtiquetaGestao(
              fechado ? 'Mês finalizado' : 'Mês aberto para lançamentos',
              cor: fechado ? CorGestao.success : CorGestao.warning,
            ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _cargo,
                decoration: const InputDecoration(labelText: 'Cargo'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos')),
                  for (final c in cargos)
                    DropdownMenuItem(
                      value: c,
                      child: Text(c, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _cargo = v),
              ),
            ),
            if (u.secretarioEducacao && retirados.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () async {
                  final s = await _escolherServidor(context, retirados);
                  if (s != null && context.mounted) {
                    _avisar(
                      context,
                      n.incluirServidor(s.id) ?? '${s.nome} voltou ao boletim',
                    );
                  }
                },
                icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                label: Text('Incluir servidor (${retirados.length})'),
              ),
            if (!fechado) ...[
              OutlinedButton.icon(
                onPressed: () => _coletivo(context, cargos),
                icon: const Icon(Icons.groups_rounded, size: 18),
                label: const Text('Lançamento coletivo'),
              ),
              if (u.secretarioEducacao)
                OutlinedButton.icon(
                  onPressed: () => _prolongada(context, todos),
                  icon: const Icon(Icons.event_busy_rounded, size: 18),
                  label: const Text('Ausência prolongada'),
                ),
              FilledButton.icon(
                onPressed: () {
                  n.fechar(widget.escolaId, ano, mes);
                  _avisar(
                    context,
                    'Mês finalizado — a unidade não altera mais',
                  );
                },
                icon: const Icon(Icons.lock_rounded, size: 18),
                label: const Text('Finalizar mês'),
              ),
            ] else if (u.secretarioEducacao)
              OutlinedButton.icon(
                onPressed: () => _avisar(
                  context,
                  n.reabrir(widget.escolaId, ano, mes) ??
                      'Finalização cancelada',
                ),
                icon: const Icon(Icons.lock_open_rounded, size: 18),
                label: const Text('Cancelar finalização'),
              ),
            _botoesExportar(
              'Frequência da unidade escolar',
              '${escolaPorId(ref.read(escolasRedeProvider), widget.escolaId)?.nome ?? ''} · ${_nomesMes[mes - 1]}/$ano',
              const [
                'Matrícula',
                'Nome',
                'CPF',
                'Cargo/Função',
                'CH mensal',
                'Falta',
                'Início',
                'Fim',
                'Vínculo',
                'Observação',
              ],
              linhasRel,
              legenda: legendaSiglas(e.tipos),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Todos entram como frequentes (·). Toque num dia para lançar falta.',
          style: const TextStyle(
            color: CorGestao.textSecondary,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 6),
        CardGestao(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 260,
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Servidor',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    for (var d = 1; d <= dias; d++)
                      SizedBox(
                        width: 30,
                        child: Text(
                          '$d',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: DateTime(ano, mes, d).weekday > 5
                                ? CorGestao.textSecondary
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
                for (final s in lista)
                  Row(
                    children: [
                      SizedBox(
                        width: 260,
                        child: ListTile(
                          dense: true,
                          title: Text(
                            s.nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${s.matricula} · ${s.cargo} · ${s.vinculo.sigla} · ${s.cargaMensal} h/mês',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Ações',
                            onSelected: (v) async {
                              if (v == 'periodo') {
                                await _lancar(
                                  context,
                                  s,
                                  DateTime(ano, mes, 1),
                                );
                              }
                              if (v == 'carga' && context.mounted) {
                                await _carga(context, s);
                              }
                              if (v == 'excluir' && context.mounted) {
                                _avisar(
                                  context,
                                  n.excluirServidor(s.id) ??
                                      'Servidor retirado do boletim',
                                );
                              }
                              if (v == 'contrato' && context.mounted) {
                                _contrato(context, s);
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'contrato',
                                child: Text('Contrato e situação'),
                              ),
                              if (!fechado)
                                const PopupMenuItem(
                                  value: 'periodo',
                                  child: Text('Lançar falta por período'),
                                ),
                              if (u.secretarioEducacao)
                                const PopupMenuItem(
                                  value: 'carga',
                                  child: Text('Alterar carga horária'),
                                ),
                              if (u.secretarioEducacao)
                                const PopupMenuItem(
                                  value: 'excluir',
                                  child: Text('Retirar do boletim'),
                                ),
                            ],
                          ),
                        ),
                      ),
                      for (var d = 1; d <= dias; d++)
                        () {
                          final dia = DateTime(ano, mes, d);
                          final sig = e.siglaDoDia(s.id, dia);
                          final fds = dia.weekday > 5;
                          return InkWell(
                            onTap: fechado || sig != null || fds
                                ? null
                                : () => _lancar(context, s, dia),
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              margin: const EdgeInsets.all(.5),
                              color: sig != null
                                  ? CorGestao.warningSoft
                                  : fds
                                  ? CorGestao.background
                                  : null,
                              child: Text(
                                sig ?? (fds ? '' : '·'),
                                style: TextStyle(
                                  fontSize: sig == null ? 14 : 10,
                                  fontWeight: FontWeight.w700,
                                  color: sig != null
                                      ? CorGestao.warning
                                      : CorGestao.textSecondary,
                                ),
                              ),
                            ),
                          );
                        }(),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Legenda: ${legendaSiglas(e.tipos)}',
          style: const TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        TituloSecao('Ausências prolongadas'),
        for (final p in e.prolongadas)
          if (todos.any((s) => s.id == p.servidorId))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy_rounded),
              title: Text('${e.servidor(p.servidorId)?.nome} · ${p.sigla}'),
              subtitle: Text(
                '${fmtData(p.inicio)} a ${fmtData(p.fim)}${p.observacao.isEmpty ? '' : ' · ${p.observacao}'}',
              ),
              trailing: u.secretarioEducacao
                  ? Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Alterar data fim',
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: p.fim,
                              firstDate: p.inicio,
                              lastDate: DateTime(p.fim.year + 2),
                            );
                            if (d != null && context.mounted) {
                              _avisar(
                                context,
                                n.prolongada(
                                      p.servidorId,
                                      p.sigla,
                                      p.inicio,
                                      d,
                                      id: p.id,
                                      observacao: p.observacao,
                                    ) ??
                                    'Ausência alterada',
                              );
                            }
                          },
                          icon: const Icon(Icons.edit_calendar_outlined),
                        ),
                        IconButton(
                          tooltip: 'Excluir',
                          onPressed: () => _avisar(
                            context,
                            n.excluirProlongada(p.id) ?? 'Excluída',
                          ),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    )
                  : null,
            ),
      ],
    );
  }

  void _contrato(BuildContext context, Servidor s) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.nome),
      content: Text(
        'Matrícula ${s.matricula} · registro ${s.registro}\nInício do contrato: ${fmtData(s.inicioContrato)}\nCargo: ${s.cargo}\nFunção: ${s.funcao}\n'
        'Vínculo: ${s.vinculo.rotulo}\nSituação funcional: ${s.situacao}\nCarga horária: ${s.cargaSemanal} h/semana (${s.cargaMensal} h/mês)',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Fechar'),
        ),
      ],
    ),
  );

  Future<void> _lancar(
    BuildContext context,
    Servidor s,
    DateTime inicio,
  ) async {
    final e = ref.read(frequenciaProvider);
    var sigla = e.tipos.first.sigla;
    var ini = inicio, fim = inicio;
    final obs = TextEditingController();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Falta — ${s.nome}'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sigla,
                  decoration: const InputDecoration(labelText: 'Tipo de falta'),
                  items: [
                    for (final t in e.tipos)
                      if (t.vinculos.contains(s.vinculo))
                        DropdownMenuItem(
                          value: t.sigla,
                          child: Text(
                            '${t.sigla} — ${t.nome}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ],
                  onChanged: (v) => set(() => sigla = v ?? sigla),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: ini,
                            firstDate: DateTime(ini.year - 1),
                            lastDate: DateTime(ini.year + 1, 12, 31),
                          );
                          if (d != null) set(() => ini = d);
                        },
                        child: Text('De ${fmtData(ini)}'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: fim.isBefore(ini) ? ini : fim,
                            firstDate: ini,
                            lastDate: DateTime(ini.year + 1, 12, 31),
                          );
                          if (d != null) set(() => fim = d);
                        },
                        child: Text('Até ${fmtData(fim)}'),
                      ),
                    ),
                  ],
                ),
                TextField(
                  controller: obs,
                  decoration: const InputDecoration(labelText: 'Observação'),
                ),
                if (erro != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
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
                final r = ref
                    .read(frequenciaProvider.notifier)
                    .lancar(
                      s.id,
                      sigla,
                      ini,
                      fim.isBefore(ini) ? ini : fim,
                      observacao: obs.text.trim(),
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Lançar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _coletivo(BuildContext context, Set<String> cargos) async {
    final e = ref.read(frequenciaProvider);
    final sel = <String>{};
    var sigla = 'RE';
    var ini = DateTime(widget.ano, widget.mes, 1),
        fim = DateTime(widget.ano, widget.mes, 1);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Lançamento coletivo por cargo'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in cargos)
                      FilterChip(
                        label: Text(c),
                        selected: sel.contains(c),
                        onSelected: (v) =>
                            set(() => v ? sel.add(c) : sel.remove(c)),
                      ),
                  ],
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sigla,
                  decoration: const InputDecoration(labelText: 'Tipo de falta'),
                  items: [
                    for (final t in e.tipos)
                      DropdownMenuItem(
                        value: t.sigla,
                        child: Text('${t.sigla} — ${t.nome}'),
                      ),
                  ],
                  onChanged: (v) => set(() => sigla = v ?? sigla),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: ini,
                            firstDate: DateTime(widget.ano),
                            lastDate: DateTime(widget.ano, 12, 31),
                          );
                          if (d != null) set(() => ini = d);
                        },
                        child: Text('De ${fmtData(ini)}'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: ini,
                            firstDate: ini,
                            lastDate: DateTime(widget.ano, 12, 31),
                          );
                          if (d != null) set(() => fim = d);
                        },
                        child: Text('Até ${fmtData(fim)}'),
                      ),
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
              onPressed: sel.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Lançar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final n = ref
        .read(frequenciaProvider.notifier)
        .lancarColetivo(
          widget.escolaId,
          sel,
          sigla,
          ini,
          fim.isBefore(ini) ? ini : fim,
        );
    _avisar(context, '$n servidor(es) com $sigla lançado');
  }

  Future<void> _prolongada(
    BuildContext context,
    List<Servidor> servidores,
  ) async {
    final e = ref.read(frequenciaProvider);
    var sid = servidores.first.id;
    var sigla = 'LS';
    var ini = DateTime(widget.ano, widget.mes, 1);
    var fim = ini.add(const Duration(days: 29));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Ausência prolongada'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sid,
                  decoration: const InputDecoration(labelText: 'Servidor'),
                  items: [
                    for (final s in servidores)
                      DropdownMenuItem(
                        value: s.id,
                        child: Text(s.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => sid = v ?? sid),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sigla,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final t in e.tipos)
                      DropdownMenuItem(
                        value: t.sigla,
                        child: Text('${t.sigla} — ${t.nome}'),
                      ),
                  ],
                  onChanged: (v) => set(() => sigla = v ?? sigla),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: ini,
                            firstDate: DateTime(widget.ano - 1),
                            lastDate: DateTime(widget.ano + 2),
                          );
                          if (d != null) set(() => ini = d);
                        },
                        child: Text('De ${fmtData(ini)}'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: fim,
                            firstDate: ini,
                            lastDate: DateTime(widget.ano + 2),
                          );
                          if (d != null) set(() => fim = d);
                        },
                        child: Text('Até ${fmtData(fim)}'),
                      ),
                    ),
                  ],
                ),
                const Text(
                  'Aparece no boletim mês a mês até o fim e bloqueia outros lançamentos.',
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lançar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      _avisar(
        context,
        ref
                .read(frequenciaProvider.notifier)
                .prolongada(sid, sigla, ini, fim) ??
            'Ausência prolongada lançada',
      );
    }
  }

  Future<void> _carga(BuildContext context, Servidor s) async {
    final c = TextEditingController(text: '${s.cargaSemanal}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Carga horária semanal'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'h/semana'),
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
    );
    if (ok == true && context.mounted) {
      _avisar(
        context,
        ref
                .read(frequenciaProvider.notifier)
                .alterarCarga(s.id, int.tryParse(c.text) ?? 0) ??
            'Carga alterada',
      );
    }
  }
}

/// Escolha de servidor da unidade.
Future<Servidor?> _escolherServidor(
  BuildContext context,
  List<Servidor> lista,
) => showDialog<Servidor>(
  context: context,
  builder: (ctx) => SimpleDialog(
    title: const Text('Servidor'),
    children: [
      for (final s in lista)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, s),
          child: Text('${s.nome} · ${s.cargo}'),
        ),
    ],
  ),
);

// ── falta aula (743 a 748) ───────────────────────────────────────────────

class _FaltaAula extends ConsumerWidget {
  const _FaltaAula({
    required this.escolaId,
    required this.ano,
    required this.mes,
  });
  final String escolaId;
  final int ano, mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final profs = [
      for (final s in e.servidores)
        if (s.escolaId == escolaId && s.professorId != null) s,
    ];
    final doMes = [
      for (final f in e.faltasAula)
        if (profs.any((s) => s.id == f.servidorId) &&
            f.data.year == ano &&
            f.data.month == mes)
          f,
    ]..sort((a, b) => b.data.compareTo(a.data));
    final linhas = [
      for (final s in profs)
        if (e.faltasAula.any((f) => f.servidorId == s.id))
          [
            s.nome,
            fmtDec(
              e.faltasAula
                  .where((f) => f.servidorId == s.id)
                  .fold(0.0, (a, f) => a + f.horas),
            ),
            fmtDec(n.saldoFaltaAula(s.id)),
          ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: profs.isEmpty
                  ? null
                  : () => _nova(context, ref, profs),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Lançar falta aula'),
            ),
            _botoesExportar(
              'Falta aula por funcionário',
              '${_nomesMes[mes - 1]}/$ano',
              const ['Profissional', 'Horas lançadas', 'Saldo a agrupar'],
              linhas,
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Teto: 49% da carga do dia por professor. Horas agrupadas viram Falta Dia no boletim.',
          style: TextStyle(fontSize: 12.5, color: CorGestao.textSecondary),
        ),
        TituloSecao('Saldos'),
        for (final s in profs)
          if (n.saldoFaltaAula(s.id) > 0)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.nome),
              subtitle: Text(
                'Saldo ${fmtDec(n.saldoFaltaAula(s.id))} h · dia de ${fmtDec(s.cargaSemanal / 5)} h',
              ),
              trailing: TextButton(
                onPressed: () => _agrupar(context, ref, s),
                child: const Text('Agrupar em Falta Dia'),
              ),
            ),
        TituloSecao('Lançamentos do mês (${doMes.length})'),
        for (final f in doMes)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${e.servidor(f.servidorId)?.nome} · ${fmtDec(f.horas)} h',
            ),
            subtitle: Text(
              '${fmtData(f.data)} · ${tiposFaltaAula.where((t) => t.id == f.tipoId).firstOrNull?.nome ?? f.tipoId}${f.agrupada ? ' · agrupada' : ''}',
            ),
            trailing: f.agrupada
                ? null
                : IconButton(
                    tooltip: 'Excluir',
                    onPressed: () => _avisar(
                      context,
                      n.excluirFaltaAula(f.id) ?? 'Excluída',
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
          ),
      ],
    );
  }

  Future<void> _nova(
    BuildContext context,
    WidgetRef ref,
    List<Servidor> profs,
  ) async {
    final s = await _escolherServidor(context, profs);
    if (s == null || !context.mounted) return;
    var tipo = tiposFaltaAula.first.id;
    var data = DateTime(
      ano,
      mes,
      ref.read(hojeGestaoProvider).month == mes
          ? ref.read(hojeGestaoProvider).day
          : 1,
    );
    final horas = TextEditingController(text: '1');
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Falta aula — ${s.nome}'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final t in tiposFaltaAula)
                      DropdownMenuItem(value: t.id, child: Text(t.nome)),
                  ],
                  onChanged: (v) => set(() => tipo = v ?? tipo),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: data,
                      firstDate: DateTime(ano, mes),
                      lastDate: DateTime(ano, mes, diasNoMes(ano, mes)),
                    );
                    if (d != null) set(() => data = d);
                  },
                  child: Text('Data ${fmtData(data)}'),
                ),
                TextField(
                  controller: horas,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Horas'),
                ),
                if (erro != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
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
                final r = ref
                    .read(frequenciaProvider.notifier)
                    .faltaAula(
                      s.id,
                      data,
                      tipo,
                      double.tryParse(horas.text.replaceAll(',', '.')) ?? 0,
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Lançar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _agrupar(BuildContext context, WidgetRef ref, Servidor s) async {
    final n = ref.read(frequenciaProvider.notifier);
    final horas = TextEditingController(
      text: fmtDec(s.cargaSemanal / 5).replaceAll(',', '.'),
    );
    var sigla = 'FJ';
    var dia = DateTime(ano, mes, 1);
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final h = double.tryParse(horas.text.replaceAll(',', '.')) ?? 0;
          return AlertDialog(
            title: const Text('Agrupar em Falta Dia'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: horas,
                    onChanged: (_) => set(() {}),
                    decoration: InputDecoration(
                      labelText: 'Horas a agrupar',
                      helperText:
                          'Saldo restante: ${fmtDec(n.saldoFaltaAula(s.id) - h)} h',
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: sigla,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de falta dia',
                    ),
                    items: [
                      for (final t in ref.read(frequenciaProvider).tipos)
                        DropdownMenuItem(
                          value: t.sigla,
                          child: Text('${t.sigla} — ${t.nome}'),
                        ),
                    ],
                    onChanged: (v) => set(() => sigla = v ?? sigla),
                  ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: dia,
                        firstDate: DateTime(ano, mes),
                        lastDate: DateTime(ano, mes, diasNoMes(ano, mes)),
                      );
                      if (d != null) set(() => dia = d);
                    },
                    child: Text('Dia ${fmtData(dia)}'),
                  ),
                  if (erro != null)
                    Text(
                      erro!,
                      style: const TextStyle(color: CorGestao.danger),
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
                  final r = n.agrupar(s.id, h, sigla, dia);
                  r == null ? Navigator.pop(ctx) : set(() => erro = r);
                },
                child: const Text('Agrupar'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── banco de horas (756 a 760) ───────────────────────────────────────────

class _Banco extends ConsumerStatefulWidget {
  const _Banco({required this.escolaId});
  final String escolaId;

  @override
  ConsumerState<_Banco> createState() => _BancoState();
}

class _BancoState extends ConsumerState<_Banco> {
  String? _servidor;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final u = ref.watch(usuarioGestaoProvider);
    final todos = [
      for (final s in e.servidores)
        if (s.escolaId == widget.escolaId) s,
    ];
    final lanc = [
      for (final b in e.banco)
        if (todos.any((s) => s.id == b.servidorId) &&
            (_servidor == null || b.servidorId == _servidor))
          b,
    ]..sort((a, b) => a.data.compareTo(b.data));
    var acum = 0;
    final linhas = [
      for (final b in lanc)
        [
          e.servidor(b.servidorId)?.nome ?? '',
          fmtData(b.data),
          _hm(b.inicio),
          _hm(b.fim),
          b.credito ? 'Crédito' : 'Débito',
          _saldo(acum += b.minutos),
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _servidor,
                decoration: const InputDecoration(labelText: 'Servidor'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos')),
                  for (final s in todos)
                    DropdownMenuItem(
                      value: s.id,
                      child: Text(s.nome, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _servidor = v),
              ),
            ),
            if (_servidor != null)
              EtiquetaGestao(
                'Saldo ${_saldo(e.saldoBanco(_servidor!))}',
                cor: e.saldoBanco(_servidor!) < 0
                    ? CorGestao.danger
                    : CorGestao.success,
              ),
            FilledButton.icon(
              onPressed: () => _novo(context, todos),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Lançamento'),
            ),
            _botoesExportar(
              'Banco de horas',
              escolaPorId(
                    ref.read(escolasRedeProvider),
                    widget.escolaId,
                  )?.nome ??
                  '',
              const ['Profissional', 'Data', 'Início', 'Fim', 'Tipo', 'Saldo'],
              linhas,
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final b in lanc.reversed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              b.credito
                  ? Icons.add_circle_outline
                  : Icons.remove_circle_outline,
              color: b.credito ? CorGestao.success : CorGestao.danger,
            ),
            title: Text(
              '${e.servidor(b.servidorId)?.nome} · ${b.credito ? '+' : '-'}${_hm(b.fim - b.inicio)}',
            ),
            subtitle: Text(
              '${fmtData(b.data)} ${_hm(b.inicio)}–${_hm(b.fim)} · ${b.origem} · saldo ${_saldo(e.saldoBanco(b.servidorId))}',
            ),
            trailing: u.secretarioEducacao
                ? IconButton(
                    tooltip: 'Excluir',
                    onPressed: () =>
                        _avisar(context, n.excluirBanco(b.id) ?? 'Excluído'),
                    icon: const Icon(Icons.delete_outline_rounded),
                  )
                : null,
          ),
      ],
    );
  }

  Future<void> _novo(BuildContext context, List<Servidor> todos) async {
    var sid = _servidor ?? todos.first.id;
    var origem = origensBancoHoras.first;
    var credito = true;
    var data = ref.read(hojeGestaoProvider);
    var ini = const TimeOfDay(hour: 17, minute: 30),
        fim = const TimeOfDay(hour: 19, minute: 0);
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Banco de horas'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sid,
                  decoration: const InputDecoration(labelText: 'Servidor'),
                  items: [
                    for (final s in todos)
                      DropdownMenuItem(
                        value: s.id,
                        child: Text(s.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => sid = v ?? sid),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: origem,
                  decoration: const InputDecoration(labelText: 'Origem'),
                  items: [
                    for (final o in origensBancoHoras)
                      DropdownMenuItem(value: o, child: Text(o)),
                  ],
                  onChanged: (v) => set(() => origem = v ?? origem),
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Crédito')),
                    ButtonSegment(value: false, label: Text('Débito')),
                  ],
                  selected: {credito},
                  onSelectionChanged: (v) => set(() => credito = v.first),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: data,
                      firstDate: DateTime(data.year - 1),
                      lastDate: DateTime(data.year + 1),
                    );
                    if (d != null) set(() => data = d);
                  },
                  child: Text('Data ${fmtData(data)}'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: ini,
                          );
                          if (t != null) set(() => ini = t);
                        },
                        child: Text('Início ${ini.format(ctx)}'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: fim,
                          );
                          if (t != null) set(() => fim = t);
                        },
                        child: Text('Fim ${fim.format(ctx)}'),
                      ),
                    ),
                  ],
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
                    .read(frequenciaProvider.notifier)
                    .bancoHoras(
                      sid,
                      origem,
                      credito,
                      data,
                      ini.hour * 60 + ini.minute,
                      fim.hour * 60 + fim.minute,
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Lançar'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── HTPC (749 a 755) ─────────────────────────────────────────────────────

class _Htpc extends ConsumerWidget {
  const _Htpc({this.escolaId});
  final String? escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    final eventos = [
      for (final ev in e.eventos)
        if (escolaId == null || ev.escolas.contains(escolaId)) ev,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (u.daRede)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => _novo(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo evento de HTPC'),
            ),
          ),
        for (final ev in eventos)
          () {
            final part = [
              for (final s in n.participantes(ev))
                if (escolaId == null || s.escolaId == escolaId) s,
            ];
            final codigo = TextEditingController();
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: CardGestao(
                titulo: ev.nome,
                subtitulo:
                    '${fmtData(ev.data)} · ${ev.periodo} · prazo ${fmtData(ev.prazo)}${ev.paraFaltaAula ? ' · ausência vira falta aula (${fmtDec(ev.horas)} h)' : ''}',
                icone: Icons.groups_rounded,
                acao: IconButton(
                  tooltip: 'Lista de presença (PDF com código de barras)',
                  onPressed: () async => baixarArquivo(
                    await gerarPdfListaHtpc(
                      orgao: orgaoEducacao,
                      e: ev,
                      participantes: [
                        for (final s in part)
                          (s, escolaPorId(escolas, s.escolaId)?.nome ?? ''),
                      ],
                    ),
                    'lista-${ev.id}.pdf',
                    'application/pdf',
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          child: TextField(
                            controller: codigo,
                            decoration: const InputDecoration(
                              labelText: 'Leitor de código de barras',
                              prefixIcon: Icon(Icons.barcode_reader),
                            ),
                            onSubmitted: (v) => _avisar(
                              context,
                              n.lerCodigo(ev.id, v) ?? 'Presença registrada',
                            ),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => _avisar(
                            context,
                            n.presenca(ev.id, {
                                  for (final s in part) s.id: true,
                                }) ??
                                'Todos presentes',
                          ),
                          child: const Text('Todos presentes'),
                        ),
                        _botoesExportar(
                          'Frequência do HTPC — ${ev.nome}',
                          '${fmtData(ev.data)} · ${ev.periodo}',
                          const [
                            'Profissional',
                            'Unidade escolar',
                            'Frequência',
                          ],
                          [
                            for (final s in part)
                              [
                                s.nome,
                                escolaPorId(escolas, s.escolaId)?.nome ?? '',
                                switch (ev.presenca[s.id]) {
                                  true => 'Presente',
                                  false => 'Ausente',
                                  null => 'Não lançada',
                                },
                              ],
                          ],
                        ),
                      ],
                    ),
                    for (final s in part)
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.nome),
                        subtitle: Text(
                          '${escolaPorId(escolas, s.escolaId)?.nome ?? ''} · ${switch (ev.presenca[s.id]) {
                            true => 'presente',
                            false => 'ausente',
                            null => 'não lançada',
                          }}',
                        ),
                        value: ev.presenca[s.id] ?? false,
                        onChanged: (v) {
                          final r = n.presenca(ev.id, {s.id: v});
                          if (r != null) _avisar(context, r);
                        },
                      ),
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    final nome = TextEditingController(),
        periodo = TextEditingController(text: '17:30–19:30');
    final escolas = ref.read(escolasRedeProvider);
    final sel = <String>{};
    var data = ref.read(hojeGestaoProvider);
    var faltaAula = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Evento de HTPC'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nome,
                    decoration: const InputDecoration(
                      labelText: 'Nome do evento *',
                    ),
                  ),
                  TextField(
                    controller: periodo,
                    decoration: const InputDecoration(labelText: 'Período'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: data,
                        firstDate: DateTime(data.year - 1),
                        lastDate: DateTime(data.year + 1),
                      );
                      if (d != null) set(() => data = d);
                    },
                    child: Text('Data ${fmtData(data)}'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ausência entra na Falta Aula'),
                    value: faltaAula,
                    onChanged: (v) => set(() => faltaAula = v),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final x in escolas)
                        FilterChip(
                          label: Text(x.nome, overflow: TextOverflow.ellipsis),
                          selected: sel.contains(x.id),
                          onSelected: (v) =>
                              set(() => v ? sel.add(x.id) : sel.remove(x.id)),
                        ),
                    ],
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
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      _avisar(
        context,
        ref
                .read(frequenciaProvider.notifier)
                .criarEvento(
                  nome.text,
                  data,
                  periodo.text,
                  sel,
                  data.add(const Duration(days: 7)),
                  paraFaltaAula: faltaAula,
                ) ??
            'Evento criado',
      );
    }
  }
}

// ── substituições (721 a 728) ────────────────────────────────────────────

class _Substituicoes extends ConsumerWidget {
  const _Substituicoes({
    required this.escolaId,
    required this.ano,
    required this.mes,
  });
  final String escolaId;
  final int ano, mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final lista = [
      for (final s in e.substituicoes)
        if (s.escolaId == escolaId &&
            s.inicio.year == ano &&
            s.inicio.month == mes)
          s,
    ];
    final linhas = [
      for (final s in lista)
        [
          s.substituto,
          s.cpfSubstituto,
          s.registroSubstituto,
          s.funcao,
          fmtDec(s.horas),
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _nova(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Registrar substituição'),
            ),
            _botoesExportar(
              'Controle de frequência — substitutos',
              '${_nomesMes[mes - 1]}/$ano',
              const [
                'Substituto',
                'CPF',
                'Registro',
                'Função',
                'Carga horária',
              ],
              linhas,
            ),
          ],
        ),
        if (lista.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: VazioGestao(
              titulo: 'Nenhuma substituição no mês',
              icone: Icons.swap_horiz_rounded,
            ),
          ),
        for (final s in lista)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              s.validada ? Icons.verified_rounded : Icons.pending_outlined,
              color: s.validada ? CorGestao.success : CorGestao.warning,
            ),
            title: Text(
              '${s.turma} · ausente: ${e.servidor(s.ausenteId)?.nome ?? ''}',
            ),
            subtitle: Text(
              'Substituto ${s.substituto} (${s.registroSubstituto}) · ${fmtData(s.inicio)} a ${fmtData(s.fim)}${s.horario.isEmpty ? '' : ' · ${s.horario}'} · ${fmtDec(s.horas)} h${s.anexo == null ? '' : ' · anexo ${s.anexo}'}',
            ),
            trailing: s.validada
                ? null
                : TextButton(
                    onPressed: () =>
                        n.validarSubstituicao(s.id, anexo: 'comprovante.pdf'),
                    child: const Text('Validar'),
                  ),
          ),
      ],
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    final e = ref.read(frequenciaProvider);
    final profs = [
      for (final s in e.servidores)
        if (s.escolaId == escolaId && s.professorId != null) s,
    ];
    if (profs.isEmpty) return;
    final c = {
      for (final k in ['nome', 'registro', 'turma', 'horario', 'horas'])
        k: TextEditingController(),
    };
    var aus = profs.first.id;
    var ini = DateTime(ano, mes, 1);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Substituição'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: aus,
                  decoration: const InputDecoration(
                    labelText: 'Docente ausente',
                  ),
                  items: [
                    for (final s in profs)
                      DropdownMenuItem(
                        value: s.id,
                        child: Text(s.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => aus = v ?? aus),
                ),
                // eventuais contratados pelo cadastro reserva (item 808)
                if (e.servidores.any((s) => s.vinculo == Vinculo.eventual))
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Eventual do cadastro reserva',
                    ),
                    items: [
                      for (final s in e.servidores)
                        if (s.vinculo == Vinculo.eventual)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              s.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                    ],
                    onChanged: (v) {
                      final s = e.servidor(v!)!;
                      c['nome']!.text = s.nome;
                      c['registro']!.text = s.registro;
                    },
                  ),
                TextField(
                  controller: c['nome'],
                  decoration: const InputDecoration(labelText: 'Substituto *'),
                ),
                TextField(
                  controller: c['registro'],
                  decoration: const InputDecoration(labelText: 'Registro'),
                ),
                TextField(
                  controller: c['turma'],
                  decoration: const InputDecoration(labelText: 'Turma'),
                ),
                TextField(
                  controller: c['horario'],
                  decoration: const InputDecoration(
                    labelText: 'Horário (ex.: 07:00–11:20)',
                  ),
                ),
                TextField(
                  controller: c['horas'],
                  decoration: const InputDecoration(
                    labelText: 'Carga horária (h)',
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: ini,
                      firstDate: DateTime(ano, mes),
                      lastDate: DateTime(ano, mes, diasNoMes(ano, mes)),
                    );
                    if (d != null) set(() => ini = d);
                  },
                  child: Text('Dia ${fmtData(ini)}'),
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
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final r = ref
        .read(frequenciaProvider.notifier)
        .substituir(
          Substituicao(
            id: 'sb-${DateTime.now().microsecondsSinceEpoch}',
            escolaId: escolaId,
            ausenteId: aus,
            substituto: c['nome']!.text.trim(),
            cpfSubstituto: '***.***.***-**',
            registroSubstituto: c['registro']!.text.trim(),
            turma: c['turma']!.text.trim(),
            horario: c['horario']!.text.trim(),
            inicio: ini,
            fim: ini,
            horas: double.tryParse(c['horas']!.text.replaceAll(',', '.')) ?? 0,
          ),
        );
    _avisar(context, r ?? 'Substituição registrada');
  }
}

// ── Ficha 100 (767 a 782) ────────────────────────────────────────────────

class _Ficha100 extends ConsumerStatefulWidget {
  const _Ficha100({required this.escolaId, required this.ano});
  final String escolaId;
  final int ano;

  @override
  ConsumerState<_Ficha100> createState() => _Ficha100State();
}

class _Ficha100State extends ConsumerState<_Ficha100> {
  String? _sid;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final todos = [
      for (final s in e.servidores)
        if (s.escolaId == widget.escolaId) s,
    ]..sort((a, b) => a.nome.compareTo(b.nome));
    if (todos.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhum servidor lotado',
        icone: Icons.badge_outlined,
      );
    }
    final s = todos.firstWhere((x) => x.id == _sid, orElse: () => todos.first);
    final meses = ficha100(e, s, widget.ano);
    final dados =
        e.fichas[s.id] ??
        const DadosFicha100(
          tempoAnterior: {
            'Eventuais': 0,
            'CLT': 0,
            'REJAE': 0,
            'Cargo anterior': 0,
          },
        );
    final colunas = [
      for (final t in e.tipos)
        if (t.ficha100) t.sigla,
    ];
    final escola =
        escolaPorId(ref.read(escolasRedeProvider), s.escolaId)?.nome ?? '';
    int tot(int Function(MesFicha100) f) => meses.fold(0, (a, m) => a + f(m));
    final ant = acumuladoAnterior(e, s, widget.ano);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 300,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: s.id,
                decoration: const InputDecoration(labelText: 'Servidor'),
                items: [
                  for (final x in todos)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(x.nome, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _sid = v),
              ),
            ),
            FilledButton.icon(
              onPressed: () async => baixarArquivo(
                await gerarPdfFicha100(
                  orgao: orgaoEducacao,
                  escola: escola,
                  s: s,
                  ano: widget.ano,
                  meses: meses,
                  tipos: e.tipos,
                  dados: dados,
                ),
                'ficha100-${s.matricula}-${widget.ano}.pdf',
                'application/pdf',
              ),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Gerar Ficha 100'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${s.cargo} · ${s.vinculo.rotulo} · exercício desde ${fmtData(s.inicioContrato)} · UE desde ${s.inicioUe == null ? '-' : fmtData(s.inicioUe!)}',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Acumula cargo'),
          value: s.acumulaCargo,
          onChanged: (v) => n.acumulaCargo(s.id, v),
        ),
        CardGestao(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 34,
              dataRowMinHeight: 28,
              dataRowMaxHeight: 32,
              columnSpacing: 14,
              columns: [
                const DataColumn(label: Text('Mês')),
                const DataColumn(label: Text('Dias (siglas)')),
                const DataColumn(label: Text('Ef.'), numeric: true),
                for (final c in colunas)
                  DataColumn(label: Text(c), numeric: true),
                const DataColumn(label: Text('Bruto'), numeric: true),
                const DataColumn(label: Text('Líquido'), numeric: true),
                const DataColumn(label: Text('UE'), numeric: true),
              ],
              rows: [
                for (final m in meses)
                  DataRow(
                    color: m.mes == 7
                        ? WidgetStatePropertyAll(
                            CorGestao.primarySoft.withValues(alpha: .5),
                          )
                        : null,
                    cells: [
                      DataCell(Text(_nomesMes[m.mes - 1].substring(0, 3))),
                      DataCell(
                        Text(
                          m.siglas.map((x) => x.isEmpty ? '.' : x).join(' '),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                          ),
                        ),
                      ),
                      DataCell(Text('${m.efetivo}')),
                      for (final c in colunas)
                        DataCell(Text(m.afastamentos[c]?.toString() ?? '')),
                      DataCell(Text('${m.bruto}')),
                      DataCell(Text('${m.liquido}')),
                      DataCell(Text('${m.ue}')),
                    ],
                  ),
                DataRow(
                  cells: [
                    const DataCell(
                      Text(
                        'Total',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const DataCell(Text('')),
                    DataCell(Text('${tot((m) => m.efetivo)}')),
                    for (final c in colunas)
                      DataCell(Text('${tot((m) => m.afastamentos[c] ?? 0)}')),
                    DataCell(Text('${tot((m) => m.bruto)}')),
                    DataCell(Text('${tot((m) => m.liquido)}')),
                    DataCell(Text('${tot((m) => m.ue)}')),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Text(
          'A linha de julho marca o início do 2º semestre.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 6),
        CardGestao(
          icone: Icons.history_rounded,
          titulo: 'Carregado de 31/12/${widget.ano - 1}',
          subtitulo:
              'Bruto ${ant.bruto} · líquido ${ant.liquido} · UE ${ant.ue} dias · somando ${widget.ano}: bruto ${ant.bruto + tot((m) => m.bruto)}, líquido ${ant.liquido + tot((m) => m.liquido)}, UE ${ant.ue + tot((m) => m.ue)}',
          child: const SizedBox.shrink(),
        ),
        TituloSecao('Tempo anterior (dias)'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: k, value: v)
                in dados.tempoAnterior.entries)
              SizedBox(
                width: 150,
                child: TextFormField(
                  key: ValueKey('${s.id}-$k'),
                  initialValue: '$v',
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: k),
                  onChanged: (x) => n.dadosFicha(
                    s.id,
                    dados.copiar(
                      tempoAnterior: {
                        ...dados.tempoAnterior,
                        k: int.tryParse(x) ?? 0,
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
        TituloSecao(
          'Unidades de atuação',
          acao: TextButton.icon(
            onPressed: () => n.dadosFicha(
              s.id,
              dados.copiar(
                unidadesAtuacao: [
                  ...dados.unidadesAtuacao,
                  (widget.ano, escola, 'Lotação na sede'),
                ],
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Unidade atual'),
          ),
        ),
        for (final (i, (a, un, cr)) in dados.unidadesAtuacao.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('$a · $un'),
            subtitle: Text(cr),
            trailing: IconButton(
              onPressed: () => n.dadosFicha(
                s.id,
                dados.copiar(
                  unidadesAtuacao: [...dados.unidadesAtuacao]..removeAt(i),
                ),
              ),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
        TituloSecao('Observação'),
        TextFormField(
          key: ValueKey('obs-${s.id}'),
          initialValue: dados.observacao,
          maxLines: 3,
          minLines: 1,
          onChanged: (x) => n.dadosFicha(s.id, dados.copiar(observacao: x)),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                helpText: 'Início na unidade atual',
                initialDate: DateTime(widget.ano),
                firstDate: DateTime(2000),
                lastDate: DateTime(widget.ano + 1),
              );
              if (d != null) n.novaUe(s.id, d);
            },
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('Transferência: nova contagem de UE'),
          ),
        ),
      ],
    );
  }
}

// ── SME: fechamento, relatórios e tipos (715, 761 a 766) ─────────────────

class _Fechamento extends ConsumerWidget {
  const _Fechamento({required this.ano});
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    return CardGestao(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 10,
          columns: [
            const DataColumn(label: Text('Unidade')),
            for (var m = 1; m <= 12; m++)
              DataColumn(label: Text(_nomesMes[m - 1].substring(0, 3))),
          ],
          rows: [
            for (final x in escolas)
              DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 220,
                      child: Text(x.nome, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  for (var m = 1; m <= 12; m++)
                    DataCell(
                      IconButton(
                        tooltip: e.fechado(x.id, ano, m)
                            ? 'Fechado — toque para reabrir'
                            : 'Aberto — toque para fechar',
                        onPressed: () => e.fechado(x.id, ano, m)
                            ? n.reabrir(x.id, ano, m)
                            : n.fechar(x.id, ano, m),
                        icon: Icon(
                          e.fechado(x.id, ano, m)
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                          size: 18,
                          color: e.fechado(x.id, ano, m)
                              ? CorGestao.success
                              : CorGestao.warning,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Relatorios extends ConsumerWidget {
  const _Relatorios({required this.ano, required this.mes});
  final int ano, mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(frequenciaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final de = DateTime(ano, mes),
        ate = DateTime(ano, mes, diasNoMes(ano, mes));
    final siglas = [for (final t in e.tipos) t.sigla];
    String nomeEsc(String id) => escolaPorId(escolas, id)?.nome ?? id;
    // rede: escola × tipo, em dias (766)
    final rede = <List<String>>[];
    final totCol = {for (final s in siglas) s: 0};
    for (final x in escolas) {
      final c = <String, int>{};
      for (final s in e.servidores.where((s) => s.escolaId == x.id)) {
        e.contagem(s.id, de, ate).forEach((k, v) => c[k] = (c[k] ?? 0) + v);
      }
      if (c.isEmpty) continue;
      c.forEach((k, v) => totCol[k] = (totCol[k] ?? 0) + v);
      rede.add([
        x.nome,
        for (final s in siglas) c[s]?.toString() ?? '',
        '${c.values.fold(0, (a, b) => a + b)}',
      ]);
    }
    rede.add([
      'Total',
      for (final s in siglas) '${totCol[s]}',
      '${totCol.values.fold(0, (a, b) => a + b)}',
    ]);
    // por servidor na escola 01 como exemplo de unidade (765)
    final porServidor = <List<String>?>[
      for (final s in e.servidores)
        () {
          final c = e.contagem(s.id, de, ate);
          return c.isEmpty
              ? null
              : [
                  nomeEsc(s.escolaId),
                  s.nome,
                  for (final x in siglas) c[x]?.toString() ?? '',
                ];
        }(),
    ].whereType<List<String>>().toList();
    final grat = gratificacao(e, ano, mes);
    final gratLinhas = [
      for (final g in grat)
        [
          g.servidor.registro,
          g.servidor.matricula,
          g.servidor.matricula,
          g.servidor.nome,
          g.servidor.cpf,
          g.servidor.cargo,
          g.servidor.funcao,
          g.servidor.vinculo.sigla,
          nomeEsc(g.servidor.escolaId),
          g.convencao,
          '${g.diasParciais}',
          fmtReais(g.valor),
        ],
    ];
    List<List<String>> abonadas(bool efetivos) => [
      for (final l in e.lancamentos)
        if (l.inicio.year == ano &&
            l.inicio.month == mes &&
            (l.sigla == 'FA' || l.sigla == 'FI') &&
            (e.servidor(l.servidorId)?.vinculo.efetivo ?? false) == efetivos)
          () {
            final s = e.servidor(l.servidorId)!;
            return [
              s.registro,
              s.matricula,
              s.matricula,
              nomeEsc(s.escolaId),
              s.nome,
              l.sigla,
              fmtData(l.inicio),
              fmtData(l.fim),
              '${l.fim.difference(l.inicio).inDays + 1}',
            ];
          }(),
    ];
    final sub = '${_nomesMes[mes - 1]}/$ano';
    Widget rel(
      String titulo,
      List<String> cols,
      List<List<String>> linhas, {
      String descricao = '',
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardGestao(
        titulo: titulo,
        subtitulo:
            '${linhas.length} linha(s)${descricao.isEmpty ? '' : ' · $descricao'}',
        acao: _botoesExportar(
          titulo,
          sub,
          cols,
          linhas,
          legenda: legendaSiglas(e.tipos),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final l in linhas.take(4))
              Text(
                l.where((x) => x.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rel(
          'Registro de Lançamento dos Tipos de Faltas do Sistema Municipal de Ensino',
          ['Unidade escolar', ...siglas, 'Total'],
          rede,
          descricao: 'Tribunal de Contas · rede, em dias',
        ),
        rel(
          'Registro de Lançamento dos Tipos de Faltas',
          ['Unidade', 'Servidor', ...siglas],
          porServidor,
          descricao: 'Tribunal de Contas · por servidor',
        ),
        rel(
          'Gratificação de assiduidade',
          const [
            'Registro',
            'Matrícula',
            'Contrato',
            'Servidor',
            'CPF',
            'Cargo',
            'Função',
            'Vínculo',
            'Unidade',
            'Convenção',
            'Dias parciais',
            'Valor',
          ],
          gratLinhas,
          descricao:
              'só efetivos QM e QAE · integral ${grat.where((g) => g.integral).length} · parcial ${grat.where((g) => !g.integral).length}',
        ),
        rel('Faltas abonadas e injustificadas — efetivos', const [
          'Registro',
          'Matrícula',
          'Contrato',
          'Unidade',
          'Servidor',
          'Sigla',
          'Início',
          'Término',
          'Dias',
        ], abonadas(true)),
        rel('Faltas abonadas e injustificadas — contratados', const [
          'Registro',
          'Matrícula',
          'Contrato',
          'Unidade',
          'Servidor',
          'Sigla',
          'Início',
          'Término',
          'Dias',
        ], abonadas(false)),
      ],
    );
  }
}

class _Tipos extends ConsumerWidget {
  const _Tipos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(frequenciaProvider);
    final n = ref.read(frequenciaProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Gratificação de assiduidade',
          icone: Icons.payments_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Valor integral ${fmtReais(e.parametros.valorGratificacao)} · parcial até ${e.parametros.limiteParcial} dias de férias, licença-prêmio ou recesso (30 dias por mês, desconta os dias).',
              ),
              Row(
                children: [
                  const Expanded(child: Text('Limite para a parcial (dias)')),
                  IconButton(
                    onPressed: () => n.parametros(
                      ParametrosFrequencia(
                        valorGratificacao: e.parametros.valorGratificacao,
                        limiteParcial: (e.parametros.limiteParcial - 1).clamp(
                          0,
                          30,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Text('${e.parametros.limiteParcial}'),
                  IconButton(
                    onPressed: () => n.parametros(
                      ParametrosFrequencia(
                        valorGratificacao: e.parametros.valorGratificacao,
                        limiteParcial: (e.parametros.limiteParcial + 1).clamp(
                          0,
                          30,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
        TituloSecao('Tipos de falta'),
        CardGestao(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Sigla')),
                DataColumn(label: Text('Tipo')),
                DataColumn(label: Text('Limite mês/ano')),
                DataColumn(label: Text('Vínculos')),
                DataColumn(label: Text('Gratificação')),
                DataColumn(label: Text('Efetivo exercício')),
                DataColumn(label: Text('Desconta UE')),
                DataColumn(label: Text('Ficha 100')),
              ],
              rows: [
                for (final t in e.tipos)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(
                          t.sigla,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      DataCell(Text(t.nome)),
                      DataCell(
                        Text('${t.limiteMes ?? '—'} / ${t.limiteAno ?? '—'}'),
                      ),
                      DataCell(Text(t.vinculos.map((v) => v.sigla).join(', '))),
                      DataCell(
                        Text(switch (t.gratificacao) {
                          EfeitoGratificacao.mantem => 'mantém integral',
                          EfeitoGratificacao.parcial => 'parcial',
                          EfeitoGratificacao.perde => 'perde',
                        }),
                      ),
                      DataCell(Text(t.efetivoExercicio ? 'sim' : 'não')),
                      DataCell(Text(t.descontaUe ? 'sim' : 'não')),
                      DataCell(Text(t.ficha100 ? 'coluna' : '—')),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Referência: Lei 10.261/1968 (SP) — até 6 abonadas por ano e 1 por mês (LC 294/1982); gala e nojo de 8 dias. O município ajusta conforme o seu estatuto.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}
