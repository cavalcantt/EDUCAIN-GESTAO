import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/atribuicao_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/lotacao_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _status(StatusSubstituicao s) => switch (s) {
  StatusSubstituicao.aguardandoAceite => 'Aguardando aceite',
  StatusSubstituicao.aceita => 'Aceita — aguarda SME',
  StatusSubstituicao.recusada => 'Recusada',
  StatusSubstituicao.validada => 'Validada pela SME',
};

class LotacaoScreen extends ConsumerStatefulWidget {
  const LotacaoScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<LotacaoScreen> createState() => _LotacaoState();
}

class _LotacaoState extends ConsumerState<LotacaoScreen> {
  String? _escola;
  late final int _ano = ref.read(hojeGestaoProvider).year;

  static const abas = [
    ('turmas', 'Turmas e lotados', Icons.groups_outlined),
    ('baixas', 'Baixas', Icons.person_remove_outlined),
    ('horario', 'Quadro de horário', Icons.calendar_view_week_outlined),
    ('substituicoes', 'Substituições', Icons.swap_horiz_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final esc = u.escolaId ?? _escola ?? 'esc-01';
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Lotação docente',
      subtitulo: 'Profissionais por turma, horário, faltas e substituições',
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
                    onSelected: (_) => context.replace('/lotacao?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (u.daRede)
              SizedBox(
                width: 300,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: esc,
                  decoration: const InputDecoration(labelText: 'Unidade'),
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
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _ano,
                decoration: const InputDecoration(labelText: 'Ano letivo'),
                items: [DropdownMenuItem(value: _ano, child: Text('$_ano'))],
                onChanged: (_) {},
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'baixas' => _Baixas(escolaId: esc),
          'horario' => _Horario(escolaId: esc),
          'substituicoes' => _Substituicoes(escolaId: esc),
          _ => _Turmas(escolaId: esc),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Turmas extends ConsumerWidget {
  const _Turmas({required this.escolaId});
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(lotacaoProvider);
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(lotacaoProvider.notifier);
    final turmas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == escolaId) t,
    ];
    return Column(
      children: [
        for (final t in turmas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: '${t.nome} · ${t.turno}',
              subtitulo: t.etapa.nome,
              icone: Icons.class_rounded,
              acao: IconButton(
                tooltip: 'Incluir profissional',
                onPressed: () => _incluir(context, ref, t),
                icon: const Icon(Icons.person_add_alt_rounded),
              ),
              child: Column(
                children: [
                  for (final l in e.lotacoes)
                    if (l.turmaId == t.id && l.ativa)
                      () {
                        final s = f.servidor(l.servidorId);
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(s?.nome ?? l.servidorId),
                          subtitle: Text(
                            '${l.disciplina} · ${l.funcao} · ${l.periodo} · desde ${fmtData(l.inicio)} · ${s?.vinculo.sigla ?? ''} · ${l.origem}',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              switch (v) {
                                case 'ficha':
                                  if (s != null) _ficha(context, ref, s);
                                case 'falta':
                                  if (s != null) await _falta(context, ref, s);
                                case 'baixa':
                                  final m = await _texto(
                                    context,
                                    'Baixa da turma',
                                    'Motivo *',
                                  );
                                  if (m != null && context.mounted) {
                                    _avisar(
                                      context,
                                      n.baixar(l.id, m) ?? 'Baixa registrada',
                                    );
                                  }
                                case 'disciplina':
                                  final d = await _escolher(
                                    context,
                                    'Disciplina',
                                    disciplinasRede,
                                  );
                                  if (d != null && context.mounted) {
                                    _avisar(
                                      context,
                                      n.corrigir(l.id, disciplina: d) ??
                                          'Disciplina corrigida',
                                    );
                                  }
                                case 'periodo':
                                  final p = await _escolher(
                                    context,
                                    'Período',
                                    const [
                                      'Manhã',
                                      'Tarde',
                                      'Integral',
                                      'Noite',
                                    ],
                                  );
                                  if (p != null && context.mounted) {
                                    _avisar(
                                      context,
                                      n.corrigir(l.id, periodo: p) ??
                                          'Período corrigido',
                                    );
                                  }
                                case 'excluir':
                                  _avisar(
                                    context,
                                    n.excluir(l.id) ?? 'Lotação excluída',
                                  );
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'ficha',
                                child: Text('Ficha do profissional'),
                              ),
                              const PopupMenuItem(
                                value: 'falta',
                                child: Text('Lançar falta'),
                              ),
                              const PopupMenuItem(
                                value: 'disciplina',
                                child: Text('Corrigir disciplina'),
                              ),
                              const PopupMenuItem(
                                value: 'baixa',
                                child: Text('Baixa da turma'),
                              ),
                              if (u.daRede)
                                const PopupMenuItem(
                                  value: 'periodo',
                                  child: Text('Corrigir período (SME)'),
                                ),
                              if (u.daRede)
                                const PopupMenuItem(
                                  value: 'excluir',
                                  child: Text('Excluir (SME)'),
                                ),
                            ],
                          ),
                        );
                      }(),
                  if (!e.lotacoes.any((l) => l.turmaId == t.id && l.ativa))
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Turma livre — sem profissional lotado',
                        style: TextStyle(color: CorGestao.warning),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _incluir(
    BuildContext context,
    WidgetRef ref,
    TurmaEscolar t,
  ) async {
    final todos = ref.read(frequenciaProvider).servidores;
    var busca = '';
    Servidor? s;
    var disc = t.etapa == Etapa.anosFinais
        ? disciplinasRede[1]
        : disciplinasRede.first;
    var func = funcoesLotacao.first;
    var inicio = DateTime.now();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final achados = busca.length < 2
              ? <Servidor>[]
              : [
                  for (final x in todos)
                    if (x.professorId != null &&
                        (x.nome.toLowerCase().contains(busca.toLowerCase()) ||
                            x.cpf.contains(busca)))
                      x,
                ];
          return AlertDialog(
            title: Text('Incluir em ${t.nome}'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Buscar por nome ou CPF',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) => set(() => busca = v.trim()),
                    ),
                    RadioGroup<String>(
                      groupValue: s?.id,
                      onChanged: (v) =>
                          set(() => s = achados.firstWhere((x) => x.id == v)),
                      child: Column(
                        children: [
                          for (final x in achados.take(6))
                            RadioListTile<String>(
                              value: x.id,
                              title: Text(x.nome),
                              subtitle: Text(x.cargo),
                            ),
                        ],
                      ),
                    ),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: disc,
                      decoration: const InputDecoration(
                        labelText: 'Disciplina',
                      ),
                      items: [
                        for (final d in disciplinasRede)
                          DropdownMenuItem(value: d, child: Text(d)),
                      ],
                      onChanged: (v) => set(() => disc = v ?? disc),
                    ),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: func,
                      decoration: const InputDecoration(labelText: 'Função'),
                      items: [
                        for (final d in funcoesLotacao)
                          DropdownMenuItem(value: d, child: Text(d)),
                      ],
                      onChanged: (v) => set(() => func = v ?? func),
                    ),
                    TextButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: inicio,
                          firstDate: DateTime(inicio.year - 1),
                          lastDate: DateTime(inicio.year + 1),
                        );
                        if (d != null) set(() => inicio = d);
                      },
                      child: Text('Início na turma: ${fmtData(inicio)}'),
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
                onPressed: s == null
                    ? null
                    : () {
                        final r = ref
                            .read(lotacaoProvider.notifier)
                            .incluir(
                              t.id,
                              s!.id,
                              disciplina: disc,
                              funcao: func,
                              periodo: t.turno,
                              inicio: inicio,
                            );
                        r == null ? Navigator.pop(ctx) : set(() => erro = r);
                      },
                child: const Text('Incluir'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Ficha do profissional lotado (647, 660, 661).
  void _ficha(BuildContext context, WidgetRef ref, Servidor s) {
    final a = ref.read(atribuicaoProvider);
    final fi = a.fichas[s.id] ?? const FichaFuncional();
    final ins = a.inscricoes.where((i) => i.servidorId == s.id).lastOrNull;
    final pts = ins == null
        ? null
        : ref.read(atribuicaoProvider.notifier).total(ins);
    final certs = [
      for (final c in a.certificados)
        if (c.servidorId == s.id) c,
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.nome),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Text(
              'CPF ${s.cpf}${pts == null ? '' : ' · pontuação ${pts.toStringAsFixed(2)}'}\n'
              'Nascimento ${s.nascimento.isEmpty ? '—' : s.nascimento} · estado civil ${fi.estadoCivil.isEmpty ? '—' : fi.estadoCivil} · deficiência ${fi.deficiencia}\n'
              'Cargo ${s.cargo} · função ${s.funcao} · vínculo ${s.vinculo.rotulo} · matrícula ${s.matricula}\n'
              'Escolaridade ${fi.escolaridade.isEmpty ? s.escolaridade : fi.escolaridade} · disciplinas habilitadas ${fi.disciplinas.isEmpty ? '—' : fi.disciplinas}\n\n'
              'Cursos e documentação:\n${certs.isEmpty ? '—' : certs.map((c) => '• ${c.curso} — ${c.ies}, ${c.cargaHoraria} h, ${fmtData(c.inicio)} a ${fmtData(c.fim)} (${c.tipo.rotulo})').join('\n')}',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => exportarTabela(
              'Cursos e documentação — ${s.nome}',
              const [
                'Docente',
                'CPF',
                'Curso',
                'IES',
                'Carga horária',
                'Tipo',
                'Fim',
              ],
              [
                for (final c in certs)
                  [
                    s.nome,
                    s.cpf,
                    c.curso,
                    c.ies,
                    '${c.cargaHoraria}',
                    c.tipo.rotulo,
                    fmtData(c.fim),
                  ],
              ],
              excel: false,
              unidade: 'Lotação docente',
            ),
            child: const Text('Relatório de cursos (PDF)'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _falta(BuildContext context, WidgetRef ref, Servidor s) async {
    final tipos = ref.read(frequenciaProvider).tipos;
    var sigla = tipos.first.sigla;
    var ini = DateTime.now(), fim = DateTime.now();
    final obs = TextEditingController();
    String? anexo;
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
                    for (final t in tipos)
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
                            firstDate: DateTime(ini.year - 1),
                            lastDate: DateTime(ini.year + 1),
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
                            lastDate: DateTime(ini.year + 1),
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
                TextButton.icon(
                  onPressed: () async {
                    final fs = await FilePicker.pickFiles(
                      dialogTitle: 'Comprovante',
                    );
                    if (fs.isNotEmpty) set(() => anexo = fs.first.name);
                  },
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(anexo ?? 'Comprovante (pode anexar depois)'),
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
                    .read(lotacaoProvider.notifier)
                    .falta(
                      s.id,
                      sigla,
                      ini,
                      fim.isBefore(ini) ? ini : fim,
                      observacao: obs.text.trim(),
                      anexo: anexo,
                    );
                if (r == null) {
                  Navigator.pop(ctx);
                  _avisar(context, 'Falta lançada no Boletim de Frequência');
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Lançar'),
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
          autofocus: true,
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

Future<String?> _escolher(
  BuildContext context,
  String titulo,
  List<String> ops,
) => showDialog<String>(
  context: context,
  builder: (ctx) => SimpleDialog(
    title: Text(titulo),
    children: [
      for (final o in ops)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, o),
          child: Text(o),
        ),
    ],
  ),
);

class _Baixas extends ConsumerWidget {
  const _Baixas({required this.escolaId});
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(lotacaoProvider);
    final f = ref.watch(frequenciaProvider);
    final turmas = {for (final t in ref.watch(turmasRedeProvider)) t.id: t};
    final l = [
      for (final x in e.lotacoes)
        if (!x.ativa && turmas[x.turmaId]?.escolaId == escolaId) x,
    ];
    if (l.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhuma baixa',
        icone: Icons.person_remove_outlined,
      );
    }
    return Column(
      children: [
        for (final x in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.person_remove_rounded,
              color: CorGestao.warning,
            ),
            title: Text(
              '${f.servidor(x.servidorId)?.nome ?? ''} · ${turmas[x.turmaId]?.nome ?? ''}',
            ),
            subtitle: Text(
              '${x.disciplina} · ${fmtData(x.inicio)} a ${fmtData(x.fim!)} · motivo: ${x.motivoBaixa}',
            ),
          ),
      ],
    );
  }
}

class _Horario extends ConsumerStatefulWidget {
  const _Horario({required this.escolaId});
  final String escolaId;

  @override
  ConsumerState<_Horario> createState() => _HorarioState();
}

class _HorarioState extends ConsumerState<_Horario> {
  String? _turma;

  @override
  Widget build(BuildContext context) {
    final turmas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == widget.escolaId &&
            (t.etapa == Etapa.anosIniciais || t.etapa == Etapa.anosFinais))
          t,
    ];
    if (turmas.isEmpty) {
      return const VazioGestao(
        titulo: 'Sem turmas do fundamental',
        icone: Icons.calendar_view_week_outlined,
      );
    }
    final t = turmas.firstWhere(
      (x) => x.id == _turma,
      orElse: () => turmas.first,
    );
    final e = ref.watch(lotacaoProvider);
    final f = ref.watch(frequenciaProvider);
    final lotados = [
      for (final l in e.lotacoes)
        if (l.turmaId == t.id && l.ativa) l,
    ];
    const dias = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 260,
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: t.id,
            decoration: const InputDecoration(labelText: 'Turma'),
            items: [
              for (final x in turmas)
                DropdownMenuItem(value: x.id, child: Text(x.nome)),
            ],
            onChanged: (v) => setState(() => _turma = v),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Só professores lotados na turma; o sistema barra o mesmo professor em duas turmas na mesma aula, em qualquer escola da rede.',
          style: TextStyle(fontSize: 12.5, color: CorGestao.textSecondary),
        ),
        CardGestao(
          padding: const EdgeInsets.all(8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 10,
              columns: [
                const DataColumn(label: Text('Aula')),
                for (final d in dias) DataColumn(label: Text(d)),
              ],
              rows: [
                for (var o = 1; o <= 5; o++)
                  DataRow(
                    cells: [
                      DataCell(Text('$oª')),
                      for (var d = 1; d <= 5; d++)
                        () {
                          final a = e.horario
                              .where(
                                (x) =>
                                    x.turmaId == t.id &&
                                    x.dia == d &&
                                    x.ordem == o,
                              )
                              .firstOrNull;
                          return DataCell(
                            Text(
                              a == null
                                  ? '—'
                                  : '${a.disciplina.split(' ').first}\n${f.servidor(a.servidorId)?.nome.split(' ').take(2).join(' ') ?? ''}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            onTap: lotados.isEmpty
                                ? null
                                : () async {
                                    final l = await showDialog<Lotacao>(
                                      context: context,
                                      builder: (ctx) => SimpleDialog(
                                        title: Text(
                                          '${dias[d - 1]} · $oª aula',
                                        ),
                                        children: [
                                          for (final x in lotados)
                                            SimpleDialogOption(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, x),
                                              child: Text(
                                                '${f.servidor(x.servidorId)?.nome} · ${x.disciplina}',
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                    if (l != null && context.mounted) {
                                      final r = ref
                                          .read(lotacaoProvider.notifier)
                                          .aula(
                                            t.id,
                                            d,
                                            o,
                                            l.servidorId,
                                            l.disciplina,
                                          );
                                      if (r != null) _avisar(context, r);
                                    }
                                  },
                          );
                        }(),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Substituicoes extends ConsumerWidget {
  const _Substituicoes({required this.escolaId});
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(lotacaoProvider);
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(lotacaoProvider.notifier);
    final turmas = {for (final t in ref.watch(turmasRedeProvider)) t.id: t};
    final l = [
      for (final x in e.substituicoes)
        if (turmas[x.turmaId]?.escolaId == escolaId) x,
    ];
    final eventuais = [
      for (final s in f.servidores)
        if (s.vinculo == Vinculo.eventual) s,
    ];
    final linhas = [
      for (final x in l)
        [
          f.servidor(x.eventualId)?.nome ?? '',
          f.servidor(x.eventualId)?.cpf ?? '',
          turmas[x.turmaId]?.nome ?? '',
          x.titularId == null
              ? 'Turma livre'
              : f.servidor(x.titularId!)?.nome ?? '',
          f.servidor(x.titularId ?? '')?.vinculo.sigla ?? '',
          '${fmtData(x.inicio)} a ${fmtData(x.fim)}',
          fmtDec(x.horas),
          x.justificativa,
          _status(x.status),
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: eventuais.isEmpty
                  ? () => _avisar(
                      context,
                      'Nenhum eventual com cadastro deferido',
                    )
                  : () => _nova(
                      context,
                      ref,
                      eventuais,
                      turmas.values
                          .where((t) => t.escolaId == escolaId)
                          .toList(),
                    ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Informar substituto'),
            ),
            TextButton(
              onPressed: () => exportarTabela(
                'Substituições realizadas',
                const [
                  'Eventual',
                  'CPF',
                  'Turma',
                  'Titular',
                  'Vínculo',
                  'Período',
                  'Horas',
                  'Justificativa',
                  'Situação',
                ],
                linhas,
                excel: true,
                unidade: 'Lotação docente',
              ),
              child: const Text('Relatório (Excel)'),
            ),
          ],
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma substituição',
            icone: Icons.swap_horiz_rounded,
          ),
        for (final x in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${f.servidor(x.eventualId)?.nome ?? ''} → ${turmas[x.turmaId]?.nome ?? ''} (${x.titularId == null ? 'turma livre' : 'titular ${f.servidor(x.titularId!)?.nome ?? ''}'})',
            ),
            subtitle: Text(
              '${fmtData(x.inicio)} a ${fmtData(x.fim)} · ${fmtDec(x.horas)} h · ${x.justificativa} · ${_status(x.status)}',
            ),
            trailing: Wrap(
              children: [
                if (x.status == StatusSubstituicao.aguardandoAceite) ...[
                  TextButton(
                    onPressed: () => n.responder(x.id, true),
                    child: const Text('Aceite'),
                  ),
                  TextButton(
                    onPressed: () => n.responder(x.id, false),
                    child: const Text('Recusa'),
                  ),
                ],
                if (x.status == StatusSubstituicao.aceita && u.daRede)
                  TextButton(
                    onPressed: () =>
                        _avisar(context, n.validar(x.id) ?? 'Validada'),
                    child: const Text('Validar (SME)'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _nova(
    BuildContext context,
    WidgetRef ref,
    List<Servidor> eventuais,
    List<TurmaEscolar> turmas,
  ) async {
    var ev = eventuais.first.id;
    var turma = turmas.first.id;
    String? titular;
    final horas = TextEditingController(text: '5'),
        just = TextEditingController();
    var ini = DateTime.now(), fim = DateTime.now();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final lot = [
            for (final l in ref.read(lotacaoProvider).lotacoes)
              if (l.turmaId == turma && l.ativa) l,
          ];
          return AlertDialog(
            title: const Text('Substituto'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: ev,
                      decoration: const InputDecoration(
                        labelText: 'Eventual (cadastro reserva)',
                      ),
                      items: [
                        for (final s in eventuais)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              s.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => set(() => ev = v ?? ev),
                    ),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: turma,
                      decoration: const InputDecoration(labelText: 'Turma'),
                      items: [
                        for (final t in turmas)
                          DropdownMenuItem(value: t.id, child: Text(t.nome)),
                      ],
                      onChanged: (v) => set(() {
                        turma = v ?? turma;
                        titular = null;
                      }),
                    ),
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: titular,
                      decoration: const InputDecoration(labelText: 'Titular'),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Turma livre'),
                        ),
                        for (final l in lot)
                          DropdownMenuItem(
                            value: l.servidorId,
                            child: Text(
                              ref
                                      .read(frequenciaProvider)
                                      .servidor(l.servidorId)
                                      ?.nome ??
                                  '',
                            ),
                          ),
                      ],
                      onChanged: (v) => set(() => titular = v),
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
                                lastDate: DateTime(ini.year + 1),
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
                                lastDate: DateTime(ini.year + 1),
                              );
                              if (d != null) set(() => fim = d);
                            },
                            child: Text('Até ${fmtData(fim)}'),
                          ),
                        ),
                      ],
                    ),
                    TextField(
                      controller: horas,
                      decoration: const InputDecoration(labelText: 'Horas'),
                    ),
                    TextField(
                      controller: just,
                      decoration: const InputDecoration(
                        labelText: 'Justificativa *',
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
                  final r = ref
                      .read(lotacaoProvider.notifier)
                      .substituir(
                        turmaId: turma,
                        titularId: titular,
                        eventualId: ev,
                        inicio: ini,
                        fim: fim.isBefore(ini) ? ini : fim,
                        horas:
                            double.tryParse(horas.text.replaceAll(',', '.')) ??
                            0,
                        justificativa: just.text,
                      );
                  r == null ? Navigator.pop(ctx) : set(() => erro = r);
                },
                child: const Text('Registrar'),
              ),
            ],
          );
        },
      ),
    );
  }
}
