import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/familia_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/tarefas_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

/// Tarefas escolares e comunicados à família (1195 a 1207).
class TarefasScreen extends ConsumerWidget {
  const TarefasScreen({super.key, this.aba});
  final String? aba;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final abas = [
      ('tarefas', 'Tarefas', Icons.assignment_outlined),
      if (!u.ehProfessor)
        ('relatorios', 'Relatórios', Icons.summarize_outlined),
      if (!u.ehProfessor)
        ('comunicados', 'Comunicados à família', Icons.campaign_outlined),
    ];
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Tarefas escolares',
      subtitulo: 'Professor publica e corrige; o aluno responde pelo portal EducaIN Família',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => context.go('/familia'),
          icon: const Icon(Icons.family_restroom_rounded, size: 18),
          label: const Text('Portal da família'),
        ),
      ],
      children: [
        if (abas.length > 1)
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
                          context.replace('/tarefas?aba=${x.$1}'),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        switch (abas[atual].$1) {
          'relatorios' => const _Relatorios(),
          'comunicados' => const _Comunicados(),
          _ => const _Lista(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

List<Tarefa> _visiveis(UsuarioGestao u, List<Tarefa> l) => [
  for (final t in l)
    if (u.daRede ||
        (u.escolaId == t.escolaId && (!u.ehProfessor || t.autor == u.nome)))
      t,
];

class _Lista extends ConsumerWidget {
  const _Lista();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(tarefasProvider);
    final n = ref.read(tarefasProvider.notifier);
    final turmas = {for (final t in ref.watch(turmasRedeProvider)) t.id: t};
    final lista = _visiveis(u, e.tarefas)
      ..sort((a, b) => b.criadaEm.compareTo(a.criadaEm));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!u.daRede || u.ehProfessor)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => editarTarefa(context, ref, null),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova tarefa'),
            ),
          ),
        const SizedBox(height: 8),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma tarefa',
            icone: Icons.assignment_outlined,
          ),
        for (final t in lista)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: t.titulo,
              subtitulo:
                  '${t.autor} · prazo ${fmtData(t.prazo)} · ${[for (final id in t.turmas) turmas[id]?.nome ?? id, if (t.alunos.isNotEmpty) '${t.alunos.length} aluno(s)'].join(', ')}',
              icone: Icons.assignment_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      EtiquetaGestao(
                        t.publicada ? 'Publicada' : 'Rascunho',
                        cor: t.publicada
                            ? CorGestao.success
                            : CorGestao.warning,
                      ),
                      if (t.centralizada)
                        const EtiquetaGestao(
                          'Enviada à série',
                          cor: CorGestao.roxo,
                        ),
                      EtiquetaGestao(
                        '${e.entregas.where((x) => x.tarefaId == t.id).length} resposta(s)',
                        cor: CorGestao.primary,
                      ),
                      EtiquetaGestao(
                        '${t.questoes.length} questão(ões)',
                        cor: CorGestao.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (!t.publicada)
                        FilledButton.tonal(
                          onPressed: () => _avisar(
                            context,
                            n.publicar(t.id) ?? 'Publicada para os alunos',
                          ),
                          child: const Text('Publicar'),
                        ),
                      OutlinedButton(
                        onPressed: () => editarTarefa(context, ref, t),
                        child: const Text('Editar'),
                      ),
                      OutlinedButton(
                        onPressed: () => _respostas(context, t),
                        child: const Text('Respostas e correção'),
                      ),
                      if (u.ehCoordenacao ||
                          u.perfil == PerfilAcesso.secretariaEscolar)
                        TextButton(
                          onPressed: () async {
                            final serie =
                                (turmas[t.turmas.firstOrNull]?.nome ?? '')
                                    .split(' ')
                                    .take(2)
                                    .join(' ');
                            if (serie.isEmpty) return;
                            _avisar(
                              context,
                              n.centralizar(t, u.escolaId!, serie) ??
                                  'Enviada para todas as turmas do $serie',
                            );
                          },
                          child: const Text('Enviar para toda a série'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _respostas(BuildContext context, Tarefa t) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => _Correcao(tarefaId: t.id)));
}

/// Cadastro e edição da tarefa (1195, 1197, 1198, 1206).
Future<void> editarTarefa(
  BuildContext context,
  WidgetRef ref,
  Tarefa? base,
) async {
  final u = ref.read(usuarioGestaoProvider);
  final turmas = [
    for (final t in ref.read(turmasRedeProvider))
      if (u.ehProfessor
          ? t.professorRegente == u.nome
          : (u.daRede || t.escolaId == u.escolaId))
        t,
  ];
  if (turmas.isEmpty) {
    _avisar(context, 'Nenhuma turma disponível');
    return;
  }
  final titulo = TextEditingController(text: base?.titulo);
  var prazo = base?.prazo ?? DateTime.now().add(const Duration(days: 7));
  final selTurmas = {...?base?.turmas};
  final selAlunos = {...?base?.alunos};
  final questoes = [...?base?.questoes];
  final anexos = [...?base?.anexos];
  String? erro;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final alunosDasTurmas = [
          for (final a in ref.read(alunosRedeProvider))
            if (turmas.any((t) => t.id == a.turmaId)) a,
        ];
        return AlertDialog(
          title: Text(base == null ? 'Nova tarefa' : 'Editar tarefa'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titulo,
                    decoration: const InputDecoration(labelText: 'Título *'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: prazo,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (d != null) {
                        set(
                          () =>
                              prazo = DateTime(d.year, d.month, d.day, 23, 59),
                        );
                      }
                    },
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text('Prazo máximo: ${fmtData(prazo)}'),
                  ),
                  const Text(
                    'Para as turmas',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in turmas)
                        FilterChip(
                          label: Text(t.nome),
                          selected: selTurmas.contains(t.id),
                          onSelected: (v) => set(
                            () => v
                                ? selTurmas.add(t.id)
                                : selTurmas.remove(t.id),
                          ),
                        ),
                    ],
                  ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Ou alunos específicos (${selAlunos.length})'),
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final a in alunosDasTurmas.take(40))
                            FilterChip(
                              label: Text(a.nome.split(' ').take(2).join(' ')),
                              selected: selAlunos.contains(a.id),
                              onSelected: (v) => set(
                                () => v
                                    ? selAlunos.add(a.id)
                                    : selAlunos.remove(a.id),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(),
                  for (final (i, q) in questoes.indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${i + 1}. ${q.enunciado}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${q.tipo.rotulo}${q.tipo == TipoQuestao.alternativas ? ' · correta: ${q.alternativas[q.correta!]}' : ''}${q.anexos.isEmpty ? '' : ' · ${q.anexos.length} anexo(s)'}',
                      ),
                      trailing: IconButton(
                        onPressed: () => set(() => questoes.removeAt(i)),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ),
                  Wrap(
                    spacing: 6,
                    children: [
                      TextButton.icon(
                        onPressed: () async {
                          final q = await _novaQuestao(ctx, questoes.length);
                          if (q != null) set(() => questoes.add(q));
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Questão'),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final fs = await FilePicker.pickFiles(
                            dialogTitle: 'Anexo da tarefa (imagem ou PDF)',
                          );
                          if (fs.isEmpty) return;
                          final b = await fs.first.readAsBytes();
                          set(
                            () => anexos.add(
                              AnexoTarefa(nome: fs.first.name, bytes: b),
                            ),
                          );
                        },
                        icon: const Icon(Icons.attach_file_rounded, size: 18),
                        label: Text('Anexo (${anexos.length})'),
                      ),
                    ],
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
                final escola =
                    u.escolaId ??
                    turmas
                        .firstWhere(
                          (t) => selTurmas.contains(t.id),
                          orElse: () => turmas.first,
                        )
                        .escolaId;
                final t =
                    (base ??
                            Tarefa(
                              id: 'nova',
                              titulo: '',
                              autor: u.nome,
                              escolaId: escola,
                              prazo: prazo,
                              criadaEm: DateTime.now(),
                            ))
                        .copiar(
                          titulo: titulo.text,
                          prazo: prazo,
                          turmas: selTurmas,
                          alunos: selAlunos,
                          questoes: questoes,
                          anexos: anexos,
                        );
                final r = ref.read(tarefasProvider.notifier).salvar(t);
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<Questao?> _novaQuestao(BuildContext context, int n) async {
  final enun = TextEditingController(),
      alts = TextEditingController(),
      link = TextEditingController();
  var tipo = TipoQuestao.dissertativa;
  int? correta;
  final anexos = <AnexoTarefa>[];
  return showDialog<Questao>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final opcoes = [
          for (final a in alts.text.split('\n'))
            if (a.trim().isNotEmpty) a.trim(),
        ];
        return AlertDialog(
          title: Text('Questão ${n + 1}'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<TipoQuestao>(
                    segments: [
                      for (final t in TipoQuestao.values)
                        ButtonSegment(value: t, label: Text(t.rotulo)),
                    ],
                    selected: {tipo},
                    onSelectionChanged: (v) => set(() => tipo = v.first),
                  ),
                  TextField(
                    controller: enun,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(labelText: 'Enunciado *'),
                  ),
                  if (tipo == TipoQuestao.alternativas) ...[
                    TextField(
                      controller: alts,
                      maxLines: 5,
                      minLines: 2,
                      onChanged: (_) => set(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Alternativas (uma por linha)',
                      ),
                    ),
                    RadioGroup<int>(
                      groupValue: correta,
                      onChanged: (v) => set(() => correta = v),
                      child: Column(
                        children: [
                          for (final (i, o) in opcoes.indexed)
                            RadioListTile<int>(
                              dense: true,
                              value: i,
                              title: Text('Correta: $o'),
                            ),
                        ],
                      ),
                    ),
                  ],
                  TextField(
                    controller: link,
                    decoration: const InputDecoration(
                      labelText: 'Link de apoio (opcional)',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final fs = await FilePicker.pickFiles(
                        dialogTitle: 'Imagem ou PDF da questão',
                      );
                      if (fs.isEmpty) return;
                      final b = await fs.first.readAsBytes();
                      set(
                        () => anexos.add(
                          AnexoTarefa(nome: fs.first.name, bytes: b),
                        ),
                      );
                    },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text('Anexo da questão (${anexos.length})'),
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
              onPressed: () => Navigator.pop(
                ctx,
                Questao(
                  id: 'q-${DateTime.now().microsecondsSinceEpoch}',
                  enunciado: enun.text.trim(),
                  tipo: tipo,
                  alternativas: tipo == TipoQuestao.alternativas
                      ? opcoes
                      : const [],
                  correta: tipo == TipoQuestao.alternativas ? correta : null,
                  anexos: [
                    ...anexos,
                    if (link.text.trim().isNotEmpty)
                      AnexoTarefa(nome: 'Link', link: link.text.trim()),
                  ],
                ),
              ),
              child: const Text('Adicionar'),
            ),
          ],
        );
      },
    ),
  );
}

/// Respostas e correção questão a questão (1202).
class _Correcao extends ConsumerWidget {
  const _Correcao({required this.tarefaId});
  final String tarefaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(tarefasProvider);
    final t = e.tarefa(tarefaId)!;
    final alunos = {for (final a in ref.watch(alunosRedeProvider)) a.id: a};
    final destinatarios = [
      for (final a in alunos.values)
        if (t.paraAluno(a)) a,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t.titulo)),
      backgroundColor: CorGestao.background,
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(
            '${e.entregas.where((x) => x.tarefaId == t.id).length} de ${destinatarios.length} entregaram',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final a in destinatarios)
            () {
              final ent = e.entrega(t.id, a.id);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: AvatarIniciais(a.nome),
                title: Text(a.nome),
                subtitle: Text(
                  ent == null
                      ? 'Sem resposta'
                      : ent.corrigidaEm != null
                      ? 'Corrigida — ${fmtPct(ent.aproveitamento!, 0)}'
                      : 'Entregue em ${fmtData(ent.enviadaEm)}',
                ),
                trailing: ent == null
                    ? null
                    : TextButton(
                        onPressed: () => _corrigir(context, ref, t, a, ent),
                        child: Text(
                          ent.corrigidaEm == null ? 'Corrigir' : 'Rever',
                        ),
                      ),
              );
            }(),
        ],
      ),
    );
  }

  Future<void> _corrigir(
    BuildContext context,
    WidgetRef ref,
    Tarefa t,
    AlunoEscolar a,
    EntregaTarefa ent,
  ) async {
    final c = <String, Correcao>{
      for (final q in t.questoes)
        q.id: ?(ent.correcoes[q.id] ?? sugestao(q, ent.respostas[q.id])),
    };
    final dev = TextEditingController(text: ent.devolutiva);
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Correção — ${a.nome}'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, q) in t.questoes.indexed) ...[
                    Text(
                      '${i + 1}. ${q.enunciado}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      q.tipo == TipoQuestao.alternativas
                          ? 'Resposta: ${ent.respostas[q.id]?.alternativa == null ? '—' : q.alternativas[ent.respostas[q.id]!.alternativa!]} (gabarito: ${q.alternativas[q.correta!]})'
                          : 'Resposta: ${ent.respostas[q.id]?.texto ?? '—'}${ent.respostas[q.id]?.imagemNome == null ? '' : ' · imagem ${ent.respostas[q.id]!.imagemNome}'}',
                    ),
                    if (ent.respostas[q.id]?.imagem != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Image.memory(
                          ent.respostas[q.id]!.imagem!,
                          height: 140,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final x in Correcao.values)
                          ChoiceChip(
                            label: Text(x.rotulo),
                            selected: c[q.id] == x,
                            onSelected: (_) => set(() => c[q.id] = x),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: dev,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Devolutiva para o aluno',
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
                    .read(tarefasProvider.notifier)
                    .corrigir(t.id, a.id, c, dev.text);
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar correção'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Relatorios extends ConsumerWidget {
  const _Relatorios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(tarefasProvider);
    final l = _visiveis(u, e.tarefas);
    final escolas = ref.watch(escolasRedeProvider);
    final linhas = [
      for (final t in l)
        [
          t.titulo,
          escolaPorId(escolas, t.escolaId)?.nome ?? '',
          t.autor,
          t.publicada ? fmtData(t.publicadaEm ?? t.criadaEm) : 'não publicada',
          '${e.acessos.where((x) => x.$1 == t.id).length}',
          '${e.entregas.where((x) => x.tarefaId == t.id).length}',
          '${e.entregas.where((x) => x.tarefaId == t.id && x.corrigidaEm != null).length}',
        ],
    ];
    const cols = [
      'Tarefa',
      'Unidade',
      'Autor',
      'Publicação',
      'Acessos',
      'Respostas',
      'Corrigidas',
    ];
    return CardGestao(
      titulo: 'Acessos, respostas e publicações',
      acao: Wrap(
        children: [
          TextButton(
            onPressed: () => exportarTabela(
              'Relatório de tarefas',
              cols,
              linhas,
              excel: false,
              unidade: 'Tarefas escolares',
            ),
            child: const Text('PDF'),
          ),
          TextButton(
            onPressed: () => exportarTabela(
              'Relatório de tarefas',
              cols,
              linhas,
              excel: true,
              unidade: 'Tarefas escolares',
            ),
            child: const Text('Excel'),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [for (final c in cols) DataColumn(label: Text(c))],
          rows: [
            for (final x in linhas)
              DataRow(cells: [for (final v in x) DataCell(Text(v))]),
          ],
        ),
      ),
    );
  }
}

class _Comunicados extends ConsumerStatefulWidget {
  const _Comunicados();

  @override
  ConsumerState<_Comunicados> createState() => _ComunicadosState();
}

class _ComunicadosState extends ConsumerState<_Comunicados> {
  final _titulo = TextEditingController(), _texto = TextEditingController();
  String? _turma;
  String? _escola;

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final esc = u.escolaId ?? _escola ?? escolas.first.id;
    final turmas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == esc) t,
    ];
    final lista = [
      for (final c in ref.watch(familiaProvider).comunicados)
        if (c.escolaId == esc) c,
    ].reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Novo comunicado',
          subtitulo: 'Aparece nas mensagens do portal da família',
          icone: Icons.campaign_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (u.daRede)
                DropdownButtonFormField<String>(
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
              DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _turma,
                decoration: const InputDecoration(labelText: 'Para'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Toda a escola'),
                  ),
                  for (final t in turmas)
                    DropdownMenuItem(value: t.id, child: Text(t.nome)),
                ],
                onChanged: (v) => setState(() => _turma = v),
              ),
              TextField(
                controller: _titulo,
                decoration: const InputDecoration(labelText: 'Título *'),
              ),
              TextField(
                controller: _texto,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(labelText: 'Texto *'),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () {
                    final r = ref
                        .read(familiaProvider.notifier)
                        .comunicar(
                          esc,
                          _titulo.text,
                          _texto.text,
                          turmaId: _turma,
                        );
                    _avisar(context, r ?? 'Comunicado publicado');
                    if (r == null) {
                      _titulo.clear();
                      _texto.clear();
                    }
                  },
                  child: const Text('Publicar'),
                ),
              ),
            ],
          ),
        ),
        for (final c in lista)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.campaign_outlined),
            title: Text(c.titulo),
            subtitle: Text('${fmtData(c.em)} · ${c.texto}'),
          ),
      ],
    );
  }
}
