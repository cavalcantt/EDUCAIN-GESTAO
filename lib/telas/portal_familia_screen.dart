import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart';
import '../dados/diario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/familia_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/tarefas_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

/// Portal da família e do aluno (1185 a 1194, 1200, 1201, 1203).
class PortalFamiliaScreen extends ConsumerStatefulWidget {
  const PortalFamiliaScreen({super.key});

  @override
  ConsumerState<PortalFamiliaScreen> createState() => _PortalFamiliaState();
}

class _PortalFamiliaState extends ConsumerState<PortalFamiliaScreen> {
  String? _cpf;
  String? _alunoLogado;

  @override
  Widget build(BuildContext context) {
    final Widget corpo;
    if (_alunoLogado != null) {
      corpo = _AreaAluno(
        alunoId: _alunoLogado!,
        sair: () => setState(() => _alunoLogado = null),
      );
    } else if (_cpf != null) {
      corpo = _AreaResponsavel(
        cpf: _cpf!,
        sair: () => setState(() => _cpf = null),
      );
    } else {
      corpo = _Entrada(
        aoResponsavel: (c) => setState(() => _cpf = c),
        aoAluno: (a) => setState(() => _alunoLogado = a),
      );
    }
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: corpo,
          ),
        ),
      ),
    );
  }
}

class _Entrada extends ConsumerStatefulWidget {
  const _Entrada({required this.aoResponsavel, required this.aoAluno});
  final ValueChanged<String> aoResponsavel;
  final ValueChanged<String> aoAluno;

  @override
  ConsumerState<_Entrada> createState() => _EntradaState();
}

class _EntradaState extends ConsumerState<_Entrada> {
  var _modo = 0; // 0 entrar, 1 cadastrar, 2 aluno
  final _c = {
    for (final k in ['cpf', 'senha', 'nome', 'ra', 'nasc'])
      k: TextEditingController(),
  };
  String? _erro;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = ref.read(familiaProvider.notifier);
    Widget campo(String k, String rotulo, {bool senha = false}) => TextField(
      controller: _c[k],
      obscureText: senha,
      decoration: InputDecoration(labelText: rotulo),
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),
        const Icon(
          Icons.family_restroom_rounded,
          size: 54,
          color: CorGestao.primary,
        ),
        const Text(
          'EducaIN Família',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        const Text(
          'Frequência, boletim, recados da escola, calendário, cardápio e tarefas — tudo do seu filho em um lugar.',
          textAlign: TextAlign.center,
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 18),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Entrar')),
            ButtonSegment(value: 1, label: Text('Criar acesso')),
            ButtonSegment(value: 2, label: Text('Sou aluno')),
          ],
          selected: {_modo},
          onSelectionChanged: (v) => setState(() {
            _modo = v.first;
            _erro = null;
          }),
        ),
        const SizedBox(height: 12),
        CardGestao(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_modo == 0) ...[
                campo('cpf', 'CPF do responsável'),
                campo('senha', 'Senha', senha: true),
              ],
              if (_modo == 1) ...[
                const Text(
                  'Só para responsáveis de alunos matriculados na rede.',
                  style: TextStyle(color: CorGestao.textSecondary),
                ),
                campo('nome', 'Seu nome completo'),
                campo('cpf', 'Seu CPF'),
                campo('ra', 'RA ou matrícula do aluno'),
                campo('nasc', 'Nascimento do aluno (dd/mm/aaaa)'),
                campo('senha', 'Crie uma senha (6+)', senha: true),
              ],
              if (_modo == 2) ...[
                campo('ra', 'Seu RA ou matrícula'),
                campo('nasc', 'Sua data de nascimento (dd/mm/aaaa)'),
              ],
              if (_erro != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _erro!,
                    style: const TextStyle(color: CorGestao.danger),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  final v = {
                    for (final MapEntry(key: k, value: c) in _c.entries)
                      k: c.text,
                  };
                  switch (_modo) {
                    case 0:
                      final c = n.entrar(v['cpf']!, v['senha']!);
                      c == null
                          ? setState(() => _erro = 'CPF ou senha incorretos')
                          : widget.aoResponsavel(c.cpf);
                    case 1:
                      final r = n.cadastrar(
                        cpf: v['cpf']!,
                        nome: v['nome']!,
                        senha: v['senha']!,
                        ra: v['ra']!,
                        nascimento: v['nasc']!,
                      );
                      r == null
                          ? widget.aoResponsavel(
                              v['cpf']!.replaceAll(RegExp(r'\D'), ''),
                            )
                          : setState(() => _erro = r);
                    default:
                      final a = n.entrarAluno(v['ra']!, v['nasc']!);
                      a == null
                          ? setState(
                              () => _erro =
                                  'RA ou data de nascimento não conferem',
                            )
                          : widget.aoAluno(a.id);
                  }
                },
                child: Text(switch (_modo) {
                  0 => 'Entrar',
                  1 => 'Criar meu acesso',
                  _ => 'Ver minhas tarefas',
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Demonstração: CPF 529.982.247-25 e senha "familia" (aluno Lucas, RA 2026.0142, nascido em 14/05/2015).',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

class _AreaResponsavel extends ConsumerStatefulWidget {
  const _AreaResponsavel({required this.cpf, required this.sair});
  final String cpf;
  final VoidCallback sair;

  @override
  ConsumerState<_AreaResponsavel> createState() => _AreaResponsavelState();
}

class _AreaResponsavelState extends ConsumerState<_AreaResponsavel> {
  var _aba = 0;
  String? _alunoId;

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(familiaProvider);
    final conta = f.conta(widget.cpf)!;
    final alunos = [
      for (final a in ref.watch(alunosRedeProvider))
        if (conta.alunos.contains(a.id)) a,
    ];
    final a = alunos.firstWhere(
      (x) => x.id == _alunoId,
      orElse: () => alunos.first,
    );
    final d = ref.watch(diarioProvider);
    final msgs = mensagensDoAluno(d, f, a);
    final naoLidas = msgs.where((m) => !conta.lidas.contains(m.id)).length;
    final turma = ref
        .watch(turmasRedeProvider)
        .where((t) => t.id == a.turmaId)
        .firstOrNull;
    final escola = escolaPorId(ref.watch(escolasRedeProvider), a.escolaId);
    return Column(
      children: [
        ListTile(
          leading: GestureDetector(
            onTap: () async {
              final fs = await FilePicker.pickFiles(
                type: FileType.image,
                dialogTitle: 'Foto do dependente',
              );
              if (fs.isEmpty) return;
              final bytes = await fs.first.readAsBytes();
              if (!context.mounted) return;
              _avisar(
                context,
                ref
                        .read(familiaProvider.notifier)
                        .foto(conta.cpf, a.id, bytes) ??
                    'Foto atualizada',
              );
            },
            child: CircleAvatar(
              radius: 24,
              backgroundColor: CorGestao.primarySoft,
              backgroundImage: f.fotos[a.id] == null
                  ? null
                  : MemoryImage(f.fotos[a.id]!),
              child: f.fotos[a.id] == null
                  ? const Icon(Icons.add_a_photo_outlined, size: 20)
                  : null,
            ),
          ),
          title: alunos.length > 1
              ? DropdownButton<String>(
                  isExpanded: true,
                  value: a.id,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final x in alunos)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(x.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _alunoId = v),
                )
              : Text(
                  a.nome,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
          subtitle: Text(
            '${turma?.nome ?? ''} · ${escola?.nome ?? ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: IconButton(
            tooltip: 'Sair',
            onPressed: widget.sair,
            icon: const Icon(Icons.logout_rounded),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              switch (_aba) {
                1 => _Frequencia(a: a),
                2 => _Boletim(a: a),
                3 => Column(
                  children: [
                    if (msgs.isEmpty)
                      const VazioGestao(
                        titulo: 'Nenhuma mensagem',
                        icone: Icons.mail_outline_rounded,
                      ),
                    for (final m in msgs)
                      Card(
                        color: conta.lidas.contains(m.id)
                            ? null
                            : CorGestao.primarySoft,
                        child: ListTile(
                          leading: Icon(switch (m.tipo) {
                            TipoMensagem.ausencia => Icons.event_busy_rounded,
                            TipoMensagem.ocorrencia => Icons.report_outlined,
                            TipoMensagem.comunicado => Icons.campaign_outlined,
                          }),
                          title: Text(m.titulo),
                          subtitle: Text('${fmtData(m.em)} · ${m.texto}'),
                          onTap: () => ref
                              .read(familiaProvider.notifier)
                              .lida(conta.cpf, m.id),
                        ),
                      ),
                  ],
                ),
                4 => _Escola(a: a),
                _ => _Inicio(
                  a: a,
                  naoLidas: naoLidas,
                  irPara: (i) => setState(() => _aba = i),
                ),
              },
            ],
          ),
        ),
        NavigationBar(
          selectedIndex: _aba,
          onDestinationSelected: (i) => setState(() => _aba = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Início',
            ),
            const NavigationDestination(
              icon: Icon(Icons.event_available_outlined),
              label: 'Frequência',
            ),
            const NavigationDestination(
              icon: Icon(Icons.grading_outlined),
              label: 'Boletim',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: naoLidas > 0,
                label: Text('$naoLidas'),
                child: const Icon(Icons.mail_outline_rounded),
              ),
              label: 'Mensagens',
            ),
            const NavigationDestination(
              icon: Icon(Icons.school_outlined),
              label: 'Escola',
            ),
          ],
        ),
      ],
    );
  }
}

class _Inicio extends ConsumerWidget {
  const _Inicio({
    required this.a,
    required this.naoLidas,
    required this.irPara,
  });
  final AlunoEscolar a;
  final int naoLidas;
  final ValueChanged<int> irPara;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final freq = frequenciaDoAluno(ref.watch(diarioProvider), a);
    final faltas = freq.values.where((p) => !p).length;
    final pct = freq.isEmpty
        ? a.frequenciaPercent
        : (freq.length - faltas) / freq.length * 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Olá! Aqui está o resumo de ${a.nome.split(' ').first}.',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        GradeGestao(
          larguraCard: 160,
          maxColunas: 3,
          children: [
            IndicadorGestao(
              rotulo: 'Frequência',
              valor: pct,
              formato: (v) => fmtPct(v, 0),
              icone: Icons.event_available_rounded,
              cor: pct < 75 ? CorGestao.danger : CorGestao.success,
              detalhe: '$faltas falta(s) registradas',
              onTap: () => irPara(1),
            ),
            IndicadorGestao(
              rotulo: 'Mensagens novas',
              valor: naoLidas.toDouble(),
              icone: Icons.mail_rounded,
              cor: naoLidas > 0 ? CorGestao.warning : CorGestao.textSecondary,
              onTap: () => irPara(3),
            ),
            IndicadorGestao(
              rotulo: 'Média geral',
              valor: a.mediaGeral ?? 0,
              formato: (v) => a.mediaGeral == null ? '—' : fmtDec(v),
              icone: Icons.grading_rounded,
              onTap: () => irPara(2),
            ),
          ],
        ),
      ],
    );
  }
}

class _Frequencia extends ConsumerWidget {
  const _Frequencia({required this.a});
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = frequenciaDoAluno(ref.watch(diarioProvider), a);
    if (f.isEmpty) {
      return const VazioGestao(
        titulo: 'A escola ainda não lançou chamadas no diário online',
        icone: Icons.event_available_outlined,
      );
    }
    final meses = {for (final d in f.keys) DateTime(d.year, d.month)}.toList()
      ..sort((x, y) => y.compareTo(x));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Wrap(
          spacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 10, color: CorGestao.success),
                Text(' presença'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 10, color: CorGestao.danger),
                Text(' falta'),
              ],
            ),
          ],
        ),
        for (final m in meses) ...[
          TituloSecao(
            '${const ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'][m.month - 1]} de ${m.year}',
          ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (
                var dia = 1;
                dia <= DateTime(m.year, m.month + 1, 0).day;
                dia++
              )
                () {
                  final p = f[DateTime(m.year, m.month, dia)];
                  return Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p == null
                          ? CorGestao.background
                          : p
                          ? CorGestao.successSoft
                          : CorGestao.dangerSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: p == null
                            ? CorGestao.border
                            : p
                            ? CorGestao.success
                            : CorGestao.danger,
                      ),
                    ),
                    child: Text(
                      '$dia',
                      style: TextStyle(
                        fontSize: 12,
                        color: p == null ? CorGestao.textSecondary : null,
                        fontWeight: p == false ? FontWeight.w800 : null,
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ],
      ],
    );
  }
}

class _Boletim extends ConsumerWidget {
  const _Boletim({required this.a});
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(diarioProvider);
    final disciplinas = {
      for (final av in d.avaliacoes)
        if (av.turmaId == a.turmaId) av.disciplina,
    }.toList()..sort();
    if (disciplinas.isEmpty) {
      if (a.notasPorDisciplina.isEmpty) {
        return const VazioGestao(
          titulo: 'Sem notas lançadas',
          icone: Icons.grading_outlined,
        );
      }
      return CardGestao(
        titulo: 'Notas',
        child: Column(
          children: [
            for (final MapEntry(key: k, value: v)
                in a.notasPorDisciplina.entries)
              Row(
                children: [
                  Expanded(child: Text(k)),
                  Text(
                    fmtDec(v),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
          ],
        ),
      );
    }
    return CardGestao(
      titulo: 'Boletim por bimestre',
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 18,
          columns: [
            const DataColumn(label: Text('Disciplina')),
            for (var b = 1; b <= 4; b++)
              DataColumn(label: Text('$bº'), numeric: true),
          ],
          rows: [
            for (final disc in disciplinas)
              DataRow(
                cells: [
                  DataCell(Text(disc)),
                  for (var b = 1; b <= 4; b++)
                    () {
                      final m = mediaBimestre(d, a.turmaId, disc, b, a.id);
                      return DataCell(
                        Text(
                          m == null ? '—' : fmtDec(m),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: m != null && m < 5 ? CorGestao.danger : null,
                          ),
                        ),
                      );
                    }(),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Escola extends ConsumerWidget {
  const _Escola({required this.a});
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turma = ref
        .watch(turmasRedeProvider)
        .where((t) => t.id == a.turmaId)
        .firstOrNull;
    final escola = escolaPorId(ref.watch(escolasRedeProvider), a.escolaId);
    final cals = ref.watch(calendariosRedeProvider);
    final CalendarioEscolar? cal =
        cals.where((c) => c.escolaId == a.escolaId).firstOrNull ??
        cals.firstOrNull;
    final hoje = ref.watch(hojeGestaoProvider);
    final proximos = [
      for (final e in cal?.eventos ?? const <EventoCalendario>[])
        if (!e.data.isBefore(DateTime(hoje.year, hoje.month, hoje.day))) e,
    ]..sort((x, y) => x.data.compareTo(y.data));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Turma',
          icone: Icons.groups_rounded,
          child: Text(
            turma == null
                ? 'Sem turma'
                : '${turma.nome} · ${turma.turno}\nProfessor(a): ${turma.professorRegente}\n${escola?.nome ?? ''} — ${escola?.endereco ?? ''}',
          ),
        ),
        const SizedBox(height: 10),
        CardGestao(
          titulo: 'Calendário escolar',
          subtitulo: cal == null
              ? 'Calendário não publicado'
              : '${cal.nome} · bimestres: ${[for (final b in cal.bimestres) '${fmtData(b.inicio)}–${fmtData(b.fim)}'].join(' · ')}',
          icone: Icons.calendar_month_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (proximos.isEmpty) const Text('Sem eventos próximos.'),
              for (final e in proximos.take(8))
                Text('• ${fmtData(e.data)} — ${e.titulo}'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        CardGestao(
          titulo: 'Cardápio da merenda',
          subtitulo: 'Elaborado pela nutricionista responsável (PNAE)',
          icone: Icons.restaurant_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (dia, prato) in cardapioExemplo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text.rich(
                    TextSpan(
                      text: '$dia: ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      children: [
                        TextSpan(
                          text: prato,
                          style: const TextStyle(fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── área do aluno: tarefas (1200, 1201, 1203) ────────────────────────────

class _AreaAluno extends ConsumerWidget {
  const _AreaAluno({required this.alunoId, required this.sair});
  final String alunoId;
  final VoidCallback sair;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(alunosRedeProvider).firstWhere((x) => x.id == alunoId);
    final e = ref.watch(tarefasProvider);
    final minhas = [
      for (final t in e.tarefas)
        if (t.publicada && t.paraAluno(a)) t,
    ]..sort((x, y) => x.prazo.compareTo(y.prazo));
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Olá, ${a.nome.split(' ').first}!',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          subtitle: const Text('Suas tarefas escolares'),
          trailing: IconButton(
            tooltip: 'Sair',
            onPressed: sair,
            icon: const Icon(Icons.logout_rounded),
          ),
        ),
        if (minhas.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma tarefa publicada',
            icone: Icons.assignment_outlined,
          ),
        for (final t in minhas)
          () {
            final ent = e.entrega(t.id, a.id);
            final st = ent == null
                ? (DateTime.now().isAfter(t.prazo)
                      ? 'Prazo encerrado'
                      : 'A fazer')
                : ent.corrigidaEm != null
                ? 'Corrigida — ${fmtPct(ent.aproveitamento!, 0)}'
                : 'Entregue';
            return Card(
              child: ListTile(
                leading: Icon(
                  ent?.corrigidaEm != null
                      ? Icons.grading_rounded
                      : ent != null
                      ? Icons.task_alt_rounded
                      : Icons.assignment_outlined,
                ),
                title: Text(t.titulo),
                subtitle: Text('Prazo ${fmtData(t.prazo)} · $st'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  ref.read(tarefasProvider.notifier).acessar(t.id, a.id);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ResponderTarefa(tarefaId: t.id, aluno: a),
                    ),
                  );
                },
              ),
            );
          }(),
      ],
    );
  }
}

class ResponderTarefa extends ConsumerStatefulWidget {
  const ResponderTarefa({
    super.key,
    required this.tarefaId,
    required this.aluno,
  });
  final String tarefaId;
  final AlunoEscolar aluno;

  @override
  ConsumerState<ResponderTarefa> createState() => _ResponderTarefaState();
}

class _ResponderTarefaState extends ConsumerState<ResponderTarefa> {
  late final Map<String, RespostaQuestao> _r = {
    ...?ref
        .read(tarefasProvider)
        .entrega(widget.tarefaId, widget.aluno.id)
        ?.respostas,
  };

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(tarefasProvider);
    final t = e.tarefa(widget.tarefaId)!;
    final ent = e.entrega(t.id, widget.aluno.id);
    final corrigida = ent?.corrigidaEm != null;
    final aberta = !corrigida && DateTime.now().isBefore(t.prazo);
    return Scaffold(
      appBar: AppBar(title: Text(t.titulo)),
      backgroundColor: CorGestao.background,
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(
            'Prazo: ${fmtData(t.prazo)} · ${t.autor}',
            style: const TextStyle(color: CorGestao.textSecondary),
          ),
          for (final x in t.anexos)
            Text('📎 ${x.nome}${x.link == null ? '' : ' — ${x.link}'}'),
          if (corrigida)
            CardGestao(
              titulo: 'Correção: ${fmtPct(ent!.aproveitamento!, 0)}',
              icone: Icons.grading_rounded,
              corIcone: CorGestao.success,
              child: Text(
                ent.devolutiva.isEmpty
                    ? 'Sem devolutiva escrita.'
                    : 'Devolutiva: ${ent.devolutiva}',
              ),
            ),
          for (final (i, q) in t.questoes.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CardGestao(
                titulo: 'Questão ${i + 1}',
                subtitulo: corrigida
                    ? ent!.correcoes[q.id]?.rotulo
                    : q.tipo.rotulo,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(q.enunciado),
                    for (final x in q.anexos)
                      Text(
                        '📎 ${x.nome}${x.link == null ? '' : ' — ${x.link}'}',
                        style: const TextStyle(color: CorGestao.primary),
                      ),
                    const SizedBox(height: 6),
                    if (q.tipo == TipoQuestao.alternativas)
                      RadioGroup<int>(
                        groupValue: _r[q.id]?.alternativa,
                        onChanged: (v) => aberta
                            ? setState(
                                () =>
                                    _r[q.id] = RespostaQuestao(alternativa: v),
                              )
                            : null,
                        child: Column(
                          children: [
                            for (final (k, alt) in q.alternativas.indexed)
                              RadioListTile<int>(
                                value: k,
                                title: Text(alt),
                                dense: true,
                                enabled: aberta,
                              ),
                          ],
                        ),
                      )
                    else ...[
                      TextFormField(
                        initialValue: _r[q.id]?.texto,
                        enabled: aberta,
                        maxLines: 4,
                        minLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Sua resposta',
                        ),
                        onChanged: (v) => _r[q.id] = RespostaQuestao(
                          texto: v,
                          imagem: _r[q.id]?.imagem,
                          imagemNome: _r[q.id]?.imagemNome,
                        ),
                      ),
                      if (aberta)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () async {
                              final fs = await FilePicker.pickFiles(
                                type: FileType.image,
                                dialogTitle: 'Foto da resposta',
                              );
                              if (fs.isEmpty) return;
                              final b = await fs.first.readAsBytes();
                              setState(
                                () => _r[q.id] = RespostaQuestao(
                                  texto: _r[q.id]?.texto ?? '',
                                  imagem: b,
                                  imagemNome: fs.first.name,
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.add_a_photo_outlined,
                              size: 18,
                            ),
                            label: Text(
                              _r[q.id]?.imagemNome ?? 'Anexar imagem',
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (aberta)
            FilledButton(
              onPressed: () {
                final r = ref.read(tarefasProvider.notifier).responder(
                  t.id,
                  widget.aluno,
                  {..._r},
                );
                _avisar(context, r ?? 'Tarefa entregue');
                if (r == null) Navigator.of(context).pop();
              },
              child: Text(ent == null ? 'Entregar' : 'Reenviar'),
            ),
        ],
      ),
    );
  }
}
