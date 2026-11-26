import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/htpc_gestao.dart';
import '../dados/lotacao_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_frequencia.dart' show gerarPdfListaHtpc;
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _sit(FrequenciaHtpc? f) => switch (f?.situacao) {
  SituacaoHtpc.presente => 'presente',
  SituacaoHtpc.falta => 'falta',
  SituacaoHtpc.parcial => 'parcial (${fmtDec(f!.horas)} h)',
  null => 'sem registro',
};

class HtpcScreen extends ConsumerStatefulWidget {
  const HtpcScreen({super.key});

  @override
  ConsumerState<HtpcScreen> createState() => _HtpcScreenState();
}

class _HtpcScreenState extends ConsumerState<HtpcScreen> {
  String? _escola;
  bool _ocultos = false;
  String? _aberto;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(htpcProvider);
    final f = ref.watch(frequenciaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final esc = u.escolaId ?? _escola ?? 'esc-01';
    final eu = f.servidores
        .where((s) => s.professorId != null && s.professorId == u.professorId)
        .firstOrNull;
    // visão do docente: só os seus; coordenação/gestão: os da sede (1461)
    final lista = [
      for (final h in e.htpcs)
        if ((_ocultos || !h.oculto) &&
            (eu != null ? h.integrantes.contains(eu.id) : h.escolaId == esc))
          h,
    ]..sort((a, b) => b.data.compareTo(a.data));
    final docentes = [
      for (final s in f.servidores)
        if (s.professorId != null && s.escolaId == esc) s,
    ];
    final hoje = ref.watch(hojeGestaoProvider);
    final mes = (
      DateTime(hoje.year, hoje.month),
      DateTime(hoje.year, hoje.month + 1, 0),
    );
    return PaginaGestao(
      titulo: 'HTPC',
      subtitulo: 'Hora de trabalho pedagógico coletivo: integrantes, frequência, ata e pauta',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (u.daRede)
              SizedBox(
                width: 300,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: esc,
                  decoration: const InputDecoration(labelText: 'Sede'),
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
            if (eu == null)
              FilledButton.icon(
                onPressed: () => _novo(context, esc),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Novo HTPC'),
              ),
            FilterChip(
              label: const Text('Mostrar ocultos'),
              selected: _ocultos,
              onSelected: (v) => setState(() => _ocultos = v),
            ),
            if (eu == null) ...[
              OutlinedButton(
                onPressed: () => exportarTabela(
                  'Docentes sem HTPC no mês',
                  const ['Docente', 'Cargo'],
                  [
                    for (final s in semHtpc(e, docentes, mes.$1, mes.$2))
                      [s.nome, s.cargo],
                  ],
                  excel: false,
                  unidade: 'HTPC',
                ),
                child: Text(
                  'Sem HTPC no mês (${semHtpc(e, docentes, mes.$1, mes.$2).length})',
                ),
              ),
              OutlinedButton(
                onPressed: () => exportarTabela(
                  'HTPC duplicados',
                  const ['Docente', 'Data', 'HTPCs'],
                  [
                    for (final (s, l) in duplicados(e, docentes))
                      [
                        s.nome,
                        fmtData(l.first.data),
                        l.map((h) => h.titulo).join(' / '),
                      ],
                  ],
                  excel: false,
                  unidade: 'HTPC',
                ),
                child: Text('Duplicados (${duplicados(e, docentes).length})'),
              ),
              OutlinedButton(
                onPressed: () => exportarTabela(
                  'Histórico de frequência em HTPC por sede',
                  const ['Docente', 'HTPC', 'Data', 'Frequência'],
                  [
                    for (final h in e.htpcs)
                      if (h.escolaId == esc)
                        for (final s in h.integrantes)
                          [
                            f.servidor(s)?.nome ?? s,
                            h.titulo,
                            fmtData(h.data),
                            _sit(h.frequencia[s]),
                          ],
                  ],
                  excel: true,
                  unidade: 'HTPC',
                ),
                child: const Text('Histórico da sede (Excel)'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum HTPC',
            icone: Icons.groups_outlined,
          ),
        for (final h in lista)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: '${h.titulo}${h.oculto ? ' (oculto)' : ''}',
              subtitulo:
                  '${fmtData(h.data)} · ${fmtDec(h.horas)} h · ${h.integrantes.length} integrante(s)${h.criterios.descricao.isEmpty ? '' : ' · ${h.criterios.descricao}'}',
              icone: Icons.groups_rounded,
              onTap: () =>
                  setState(() => _aberto = _aberto == h.id ? null : h.id),
              acao: eu != null
                  ? EtiquetaGestao(
                      _sit(h.frequencia[eu.id]),
                      cor: CorGestao.primary,
                    )
                  : PopupMenuButton<String>(
                      onSelected: (v) async {
                        final n = ref.read(htpcProvider.notifier);
                        switch (v) {
                          case 'replicar':
                            final d = await showDatePicker(
                              context: context,
                              initialDate: h.data.add(const Duration(days: 7)),
                              firstDate: DateTime(h.data.year - 1),
                              lastDate: DateTime(h.data.year + 1),
                            );
                            if (d != null && context.mounted) {
                              _avisar(
                                context,
                                n.replicar(h.id, d) ?? 'HTPC replicado',
                              );
                            }
                          case 'editar':
                            final d = await showDatePicker(
                              context: context,
                              initialDate: h.data,
                              firstDate: DateTime(h.data.year - 1),
                              lastDate: DateTime(h.data.year + 1),
                            );
                            if (d != null && context.mounted) {
                              _avisar(
                                context,
                                n.editar(h.id, data: d) ?? 'Data alterada',
                              );
                            }
                          case 'excluir':
                            _avisar(
                              context,
                              n.excluir(h.id) ?? 'HTPC excluído',
                            );
                          case 'ocultar':
                            n.ocultar(h.id, !h.oculto);
                          case 'lista':
                            baixarArquivo(
                              await gerarPdfListaHtpc(
                                orgao: orgaoEducacao,
                                e: EventoHtpc(
                                  id: h.id,
                                  nome: h.titulo,
                                  data: h.data,
                                  periodo: '${fmtDec(h.horas)} h',
                                  escolas: {h.escolaId},
                                  prazo: h.data,
                                ),
                                participantes: [
                                  for (final s in h.integrantes)
                                    if (f.servidor(s) case final x?)
                                      (
                                        x,
                                        escolaPorId(
                                              escolas,
                                              x.escolaId,
                                            )?.nome ??
                                            '',
                                      ),
                                ],
                              ),
                              'assinaturas-${h.id}.pdf',
                              'application/pdf',
                            );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'lista',
                          child: Text('Lista de assinatura (código de barras)'),
                        ),
                        PopupMenuItem(
                          value: 'replicar',
                          child: Text('Replicar para outra data'),
                        ),
                        PopupMenuItem(
                          value: 'editar',
                          child: Text('Alterar data'),
                        ),
                        PopupMenuItem(
                          value: 'ocultar',
                          child: Text('Ocultar/mostrar'),
                        ),
                        PopupMenuItem(value: 'excluir', child: Text('Excluir')),
                      ],
                    ),
              child: _aberto == h.id && eu == null
                  ? _Detalhe(h: h)
                  : Text(
                      '${h.frequencia.length} registro(s) de frequência · ${h.assinaturas.length} assinatura(s)${h.ata.isEmpty ? '' : ' · ata registrada'}',
                      style: const TextStyle(color: CorGestao.textSecondary),
                    ),
            ),
          ),
        if (eu == null) ...[
          const TituloSecao('Auditoria'),
          for (final a in e.auditoria.reversed.take(15))
            Text(
              '${fmtData(a.em)} · ${a.usuario} · ${a.acao}',
              style: const TextStyle(fontSize: 12.5),
            ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _novo(BuildContext context, String esc) async {
    final titulo = TextEditingController(text: 'HTPC semanal'),
        horas = TextEditingController(text: '2');
    var data = ref.read(hojeGestaoProvider);
    String? cargo, serie, funcao, disciplina;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Widget dd(
            String rot,
            String? v,
            List<String> ops,
            ValueChanged<String?> m,
          ) => DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: v,
            decoration: InputDecoration(labelText: rot),
            items: [
              const DropdownMenuItem(value: null, child: Text('Todos')),
              for (final o in ops) DropdownMenuItem(value: o, child: Text(o)),
            ],
            onChanged: (x) => set(() => m(x)),
          );
          final previa = ref
              .read(htpcProvider.notifier)
              .integrantesPor(
                CriteriosHtpc(
                  sede: esc,
                  cargo: cargo,
                  serie: serie,
                  funcao: funcao,
                  disciplina: disciplina,
                ),
              )
              .length;
          return AlertDialog(
            title: const Text('Novo HTPC'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titulo,
                      decoration: const InputDecoration(labelText: 'Título *'),
                    ),
                    TextField(
                      controller: horas,
                      decoration: const InputDecoration(
                        labelText: 'Carga horária (h)',
                      ),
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
                    dd(
                      'Cargo',
                      cargo,
                      {
                        for (final s in ref.read(frequenciaProvider).servidores)
                          if (s.professorId != null) s.cargo,
                      }.toList(),
                      (x) => cargo = x,
                    ),
                    dd('Série', serie, const [
                      '1º ano',
                      '2º ano',
                      '3º ano',
                      '4º ano',
                      '5º ano',
                      '6º ano',
                      '7º ano',
                      '8º ano',
                      '9º ano',
                    ], (x) => serie = x),
                    dd('Função', funcao, funcoesLotacao, (x) => funcao = x),
                    dd(
                      'Disciplina',
                      disciplina,
                      disciplinasRede,
                      (x) => disciplina = x,
                    ),
                    Text(
                      'Integrantes gerados: $previa',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
                  final r = ref
                      .read(htpcProvider.notifier)
                      .criar(
                        titulo: titulo.text,
                        data: data,
                        horas:
                            double.tryParse(horas.text.replaceAll(',', '.')) ??
                            0,
                        escolaId: esc,
                        criterios: CriteriosHtpc(
                          sede: esc,
                          cargo: cargo,
                          serie: serie,
                          funcao: funcao,
                          disciplina: disciplina,
                        ),
                      );
                  r == null ? Navigator.pop(ctx) : set(() => erro = r);
                },
                child: const Text('Criar'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Detalhe extends ConsumerStatefulWidget {
  const _Detalhe({required this.h});
  final Htpc h;

  @override
  ConsumerState<_Detalhe> createState() => _DetalheState();
}

class _DetalheState extends ConsumerState<_Detalhe> {
  final _sel = <String>{};
  late final _ata = TextEditingController(text: widget.h.ata),
      _pauta = TextEditingController(text: widget.h.pauta);

  @override
  void dispose() {
    _ata.dispose();
    _pauta.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = ref.watch(htpcProvider).htpc(widget.h.id) ?? widget.h;
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(htpcProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 200,
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Leitor (crachá)',
                  isDense: true,
                ),
                onSubmitted: (v) => _avisar(
                  context,
                  n.lerCodigo(h.id, v) ?? 'Presença registrada',
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _sel.addAll(h.integrantes)),
              child: const Text('Selecionar todos'),
            ),
            if (_sel.isNotEmpty) ...[
              FilledButton.tonal(
                onPressed: () => _avisar(
                  context,
                  n.frequencia(h.id, {..._sel}, SituacaoHtpc.presente) ??
                      'Presença em lote',
                ),
                child: Text('Presente (${_sel.length})'),
              ),
              OutlinedButton(
                onPressed: () => _avisar(
                  context,
                  n.frequencia(h.id, {..._sel}, SituacaoHtpc.falta) ??
                      'Falta em lote — enviada à falta aula',
                ),
                child: const Text('Falta'),
              ),
              OutlinedButton(
                onPressed: () async {
                  final c = TextEditingController(text: fmtDec(h.horas / 2));
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Presença parcial'),
                      content: TextField(
                        controller: c,
                        decoration: InputDecoration(
                          labelText: 'Horas cumpridas (de ${fmtDec(h.horas)})',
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
                  if (ok == true && context.mounted) {
                    _avisar(
                      context,
                      n.frequencia(
                            h.id,
                            {..._sel},
                            SituacaoHtpc.parcial,
                            horasCumpridas:
                                double.tryParse(c.text.replaceAll(',', '.')) ??
                                0,
                          ) ??
                          'Presença parcial registrada',
                    );
                  }
                },
                child: const Text('Parcial'),
              ),
              TextButton(
                onPressed: () {
                  n.excluirIntegrantes(h.id, {..._sel});
                  setState(_sel.clear);
                },
                child: const Text('Excluir da lista'),
              ),
            ],
            TextButton.icon(
              onPressed: () async {
                final s = await showDialog<Servidor>(
                  context: context,
                  builder: (ctx) => SimpleDialog(
                    title: const Text('Incluir docente'),
                    children: [
                      for (final x in f.servidores)
                        if (x.professorId != null &&
                            !h.integrantes.contains(x.id))
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, x),
                            child: Text(x.nome),
                          ),
                    ],
                  ),
                );
                if (s != null) n.incluir(h.id, s.id);
              },
              icon: const Icon(Icons.person_add_alt_rounded, size: 18),
              label: const Text('Incluir'),
            ),
          ],
        ),
        for (final s in h.integrantes)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _sel.contains(s),
            onChanged: (v) => setState(() => v! ? _sel.add(s) : _sel.remove(s)),
            title: Text(f.servidor(s)?.nome ?? s),
            subtitle: Text(
              '${_sit(h.frequencia[s])} · assinatura: ${h.assinaturas[s] ?? 'pendente'}',
            ),
            secondary: h.assinaturas[s] == null
                ? PopupMenuButton<String>(
                    tooltip: 'Registrar assinatura',
                    icon: const Icon(Icons.draw_outlined),
                    onSelected: (m) => n.assinar(h.id, s, m),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'digital',
                        child: Text('Assinou digitalmente'),
                      ),
                      PopupMenuItem(
                        value: 'física',
                        child: Text('Assinou a lista física'),
                      ),
                    ],
                  )
                : const Icon(Icons.verified_rounded, color: CorGestao.success),
          ),
        Text(
          'Pendências de assinatura: ${h.integrantes.where((s) => h.assinaturas[s] == null).length}',
          style: const TextStyle(color: CorGestao.warning),
        ),
        TextField(
          controller: _pauta,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Pauta'),
        ),
        TextField(
          controller: _ata,
          maxLines: 4,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Ata'),
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton(
              onPressed: () =>
                  n.ataPauta(h.id, ata: _ata.text, pauta: _pauta.text),
              child: const Text('Salvar ata e pauta'),
            ),
            TextButton.icon(
              onPressed: () async {
                final fs = await FilePicker.pickFiles(
                  dialogTitle: 'Anexo da ata',
                );
                if (fs.isNotEmpty) n.ataPauta(h.id, anexo: fs.first.name);
              },
              icon: const Icon(Icons.attach_file_rounded, size: 18),
              label: Text('Anexos (${h.anexos.length})'),
            ),
          ],
        ),
      ],
    );
  }
}
