import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../cores_gestao.dart';
import '../dados/curriculo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/formacao_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/simulados_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_relatorio.dart' show latin1;
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

Future<String?> _texto(
  BuildContext context,
  String titulo,
  String rotulo, {
  int linhas = 3,
}) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 440,
        child: TextField(
          controller: c,
          maxLines: linhas,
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

// ── formação continuada (1476 a 1487) ────────────────────────────────────

class FormacaoScreen extends ConsumerWidget {
  const FormacaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(formacaoProvider);
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(formacaoProvider.notifier);
    final eu = u.professorId == null ? null : 'sv-${u.professorId}';
    final coordena = u.daRede || u.ehCoordenacao;
    final turmas = [
      for (final t in e.turmas)
        if (coordena || t.alunos.contains(eu) || t.gestorId == eu) t,
    ];
    return PaginaGestao(
      titulo: 'Formação continuada',
      subtitulo:
          'Cursos, turmas, aulas, fórum e frequência pelo tempo assistido',
      children: [
        if (coordena)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () async {
                final c = await _texto(
                  context,
                  'Novo curso',
                  'Nome do curso *',
                  linhas: 1,
                );
                if (c == null || !context.mounted) return;
                _avisar(
                  context,
                  n.criarTurma(c, 'Turma A') ?? 'Curso e turma criados',
                );
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo curso e turma'),
            ),
          ),
        if (turmas.isEmpty)
          const VazioGestao(
            titulo: 'Você não está em nenhuma turma de formação',
            icone: Icons.school_outlined,
          ),
        for (final t in turmas)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CardGestao(
              titulo: '${t.curso} · ${t.nome}',
              subtitulo:
                  'Gestor: ${f.servidor(t.gestorId ?? '')?.nome ?? '—'} · ${t.alunos.length} aluno(s)',
              icone: Icons.cast_for_education_rounded,
              acao: coordena || t.gestorId == eu
                  ? PopupMenuButton<String>(
                      onSelected: (v) async {
                        final s = await showDialog<Servidor>(
                          context: context,
                          builder: (ctx) => SimpleDialog(
                            title: Text(
                              v == 'gestor'
                                  ? 'Gestor da turma'
                                  : 'Incluir aluno',
                            ),
                            children: [
                              for (final x in f.servidores)
                                if (x.professorId != null)
                                  SimpleDialogOption(
                                    onPressed: () => Navigator.pop(ctx, x),
                                    child: Text(x.nome),
                                  ),
                            ],
                          ),
                        );
                        if (s == null || !context.mounted) return;
                        _avisar(
                          context,
                          (v == 'gestor'
                                  ? n.designarGestor(t.id, s.id)
                                  : n.incluirAluno(t.id, s.id)) ??
                              'Feito',
                        );
                      },
                      itemBuilder: (_) => [
                        if (coordena)
                          const PopupMenuItem(
                            value: 'gestor',
                            child: Text('Designar gestor'),
                          ),
                        const PopupMenuItem(
                          value: 'aluno',
                          child: Text('Incluir aluno (docente)'),
                        ),
                      ],
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final a in e.aulas)
                    if (a.turmaId == t.id)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('${a.titulo} · ${a.duracaoMin} min'),
                        subtitle: Text(
                          eu != null && t.alunos.contains(eu)
                              ? (e.presente(a, eu)
                                    ? 'Presença registrada'
                                    : 'Assistido: ${((e.assistido['${a.id}|$eu'] ?? 0) / 60).toStringAsFixed(1)} min')
                              : 'Presentes: ${t.alunos.where((x) => e.presente(a, x)).length}/${t.alunos.length}',
                        ),
                        children: [
                          if (eu != null && t.alunos.contains(eu))
                            _Player(aula: a, aluno: eu),
                          if (coordena || t.gestorId == eu)
                            for (final x in t.alunos)
                              Text(
                                '${f.servidor(x)?.nome ?? x}: ${e.presente(a, x) ? 'presente' : 'ausente'} (${((e.assistido['${a.id}|$x'] ?? 0) / 60).toStringAsFixed(1)} min)${e.notas['${a.id}|$x'] == null ? '' : ' · avaliação ${e.notas['${a.id}|$x']}/${a.avaliacao.length}'}',
                              ),
                          if (a.avaliacao.isNotEmpty &&
                              eu != null &&
                              t.alunos.contains(eu))
                            TextButton(
                              onPressed: () async {
                                final resp = <int>[];
                                for (final q in a.avaliacao) {
                                  final r = await showDialog<int>(
                                    context: context,
                                    builder: (ctx) => SimpleDialog(
                                      title: Text(q.enunciado),
                                      children: [
                                        for (final (i, alt)
                                            in q.alternativas.indexed)
                                          SimpleDialogOption(
                                            onPressed: () =>
                                                Navigator.pop(ctx, i),
                                            child: Text(alt),
                                          ),
                                      ],
                                    ),
                                  );
                                  if (r == null) return;
                                  resp.add(r);
                                }
                                if (context.mounted) {
                                  _avisar(
                                    context,
                                    'Avaliação: ${n.avaliar(a.id, eu, resp)}/${a.avaliacao.length} acertos',
                                  );
                                }
                              },
                              child: const Text('Fazer avaliação da aula'),
                            ),
                          const Divider(),
                          for (final p in e.forum)
                            if (p.aulaId == a.id) ...[
                              Text(
                                '${p.autor}: ${p.texto}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              for (final (au, r) in p.respostas)
                                Padding(
                                  padding: const EdgeInsets.only(left: 14),
                                  child: Text('↳ $au: $r'),
                                ),
                              TextButton(
                                onPressed: () async {
                                  final r = await _texto(
                                    context,
                                    'Responder',
                                    'Resposta *',
                                  );
                                  if (r != null && context.mounted) {
                                    _avisar(
                                      context,
                                      n.responder(p.id, r) ?? 'Respondido',
                                    );
                                  }
                                },
                                child: const Text('Responder'),
                              ),
                            ],
                          TextButton.icon(
                            onPressed: () async {
                              final r = await _texto(
                                context,
                                'Pergunta no fórum',
                                'Sua dúvida *',
                              );
                              if (r != null && context.mounted) {
                                _avisar(
                                  context,
                                  n.perguntar(a.id, r) ?? 'Pergunta publicada',
                                );
                              }
                            },
                            icon: const Icon(Icons.forum_outlined, size: 18),
                            label: const Text('Perguntar no fórum'),
                          ),
                        ],
                      ),
                  if (coordena)
                    TextButton.icon(
                      onPressed: () async {
                        final tit = await _texto(
                          context,
                          'Nova aula',
                          'Título *',
                          linhas: 1,
                        );
                        if (tit == null || !context.mounted) return;
                        _avisar(
                          context,
                          n.criarAula(
                                AulaFormacao(
                                  id: 'af-${DateTime.now().microsecondsSinceEpoch}',
                                  turmaId: t.id,
                                  titulo: tit,
                                  duracaoMin: 30,
                                  avaliacao: const [
                                    QuestaoFormacao(
                                      'A aula atingiu o objetivo proposto?',
                                      ['Sim', 'Parcialmente', 'Não'],
                                      0,
                                    ),
                                  ],
                                ),
                              ) ??
                              'Aula criada (30 min, com avaliação)',
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Nova aula'),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Frequência registrada automaticamente quando o aluno assiste a ${(fracaoPresenca * 100).round()}% da aula.',
          style: const TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Player que soma o tempo assistido enquanto toca (1486).
class _Player extends ConsumerStatefulWidget {
  const _Player({required this.aula, required this.aluno});
  final AulaFormacao aula;
  final String aluno;

  @override
  ConsumerState<_Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<_Player> {
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seg =
        ref
            .watch(formacaoProvider)
            .assistido['${widget.aula.id}|${widget.aluno}'] ??
        0;
    final total = widget.aula.duracaoMin * 60;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(
            _t == null
                ? Icons.play_circle_fill_rounded
                : Icons.pause_circle_filled_rounded,
            color: Colors.white,
            size: 46,
          ),
          LinearProgressIndicator(value: (seg / total).clamp(0, 1)),
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => setState(() {
              if (_t == null) {
                _t = Timer.periodic(
                  const Duration(seconds: 1),
                  (_) => ref
                      .read(formacaoProvider.notifier)
                      .assistir(widget.aula.id, widget.aluno, 1),
                );
              } else {
                _t!.cancel();
                _t = null;
              }
            }),
            child: Text(_t == null ? 'Assistir' : 'Pausar'),
          ),
        ],
      ),
    );
  }
}

// ── currículo adaptado (1463 a 1475) ─────────────────────────────────────

class CurriculoScreen extends ConsumerWidget {
  const CurriculoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(curriculoProvider);
    final n = ref.read(curriculoProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    final alunos = indicadosVisiveis(
      e,
      u,
      ref.watch(alunosRedeProvider),
      ref.watch(turmasRedeProvider),
    );
    return PaginaGestao(
      titulo: 'Currículo adaptado',
      subtitulo: 'Psicopedagogia, anamnese e acompanhamentos dos professores',
      children: [
        if (u.daRede) ...[
          TituloSecao(
            'Psicopedagogos',
            acao: TextButton.icon(
              onPressed: () async {
                final nome = await _texto(
                  context,
                  'Novo psicopedagogo',
                  'Nome *',
                  linhas: 1,
                );
                if (nome != null && context.mounted) {
                  _avisar(
                    context,
                    n.salvarPsicopedagogo(
                          Psicopedagogo(
                            id: 'pp-${DateTime.now().microsecondsSinceEpoch}',
                            nome: nome.trim(),
                            unidades: const {},
                          ),
                        ) ??
                        'Cadastrado',
                  );
                }
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Cadastrar'),
            ),
          ),
          for (final p in e.psicopedagogos)
            CardGestao(
              titulo: p.nome,
              subtitulo:
                  '${p.ativo ? 'Ativo' : 'Inativo'} · ${e.indicados.values.where((x) => x == p.id).length} aluno(s) atendido(s)',
              icone: Icons.psychology_rounded,
              acao: Wrap(
                children: [
                  TextButton(
                    onPressed: () => n.salvarPsicopedagogo(
                      Psicopedagogo(
                        id: p.id,
                        nome: p.nome,
                        unidades: p.unidades,
                        ativo: !p.ativo,
                      ),
                    ),
                    child: Text(p.ativo ? 'Inativar' : 'Ativar'),
                  ),
                  TextButton(
                    onPressed: () => _avisar(
                      context,
                      n.excluirPsicopedagogo(p.id) ?? 'Excluído',
                    ),
                    child: const Text('Excluir'),
                  ),
                ],
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final x in escolas)
                    FilterChip(
                      label: Text(x.nome, overflow: TextOverflow.ellipsis),
                      selected: p.unidades.contains(x.id),
                      onSelected: (v) => n.salvarPsicopedagogo(
                        Psicopedagogo(
                          id: p.id,
                          nome: p.nome,
                          ativo: p.ativo,
                          unidades: v
                              ? {...p.unidades, x.id}
                              : {
                                  for (final y in p.unidades)
                                    if (y != x.id) y,
                                },
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
        if (u.ehCoordenacao || u.perfil == PerfilAcesso.secretariaEscolar)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now().add(const Duration(days: 15)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  helpText: 'Data-limite dos registros',
                );
                if (d != null && context.mounted) {
                  _avisar(
                    context,
                    n.prazo(u.escolaId!, d) ?? 'Data-limite definida',
                  );
                }
              },
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text(
                'Data-limite: ${e.prazos[u.escolaId] == null ? 'não definida' : fmtData(e.prazos[u.escolaId]!)}',
              ),
            ),
          ),
        TituloSecao('Alunos em acompanhamento (${alunos.length})'),
        if (alunos.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum aluno indicado nas suas turmas',
            icone: Icons.accessibility_new_rounded,
          ),
        for (final a in alunos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: a.nome,
              subtitulo:
                  '${escolaPorId(escolas, a.escolaId)?.nome ?? ''} · indicado por ${e.psicopedagogos.where((p) => p.id == e.indicados[a.id]).firstOrNull?.nome ?? ''}',
              icone: Icons.person_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (n.anamnese(a.id) case final an?)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Anamnese'),
                      children: [Text(an)],
                    ),
                  for (final r in e.registros)
                    if (r.alunoId == a.id)
                      Text(
                        '• ${r.tipo.rotulo} (${r.perfil.rotulo}, ${r.autor}, ${fmtData(r.em)}): ${r.texto}',
                      ),
                  if (u.ehProfessor)
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final p in PerfilRegistro.values)
                          TextButton(
                            onPressed: () async {
                              final tipo = await showDialog<TipoRegistro>(
                                context: context,
                                builder: (ctx) => SimpleDialog(
                                  title: Text(p.rotulo),
                                  children: [
                                    for (final t in TipoRegistro.values)
                                      SimpleDialogOption(
                                        onPressed: () => Navigator.pop(ctx, t),
                                        child: Text(t.rotulo),
                                      ),
                                  ],
                                ),
                              );
                              if (tipo == null || !context.mounted) return;
                              final txt = await _texto(
                                context,
                                tipo.rotulo,
                                'Registro *',
                                linhas: 4,
                              );
                              if (txt != null && context.mounted) {
                                _avisar(
                                  context,
                                  n.registrar(a.id, tipo, p, txt) ??
                                      'Registro salvo',
                                );
                              }
                            },
                            child: Text(
                              'Registrar como ${p.rotulo.toLowerCase().replaceFirst('professor de ', '')}',
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── simulados (1148 a 1163) ──────────────────────────────────────────────

class SimuladosScreen extends ConsumerStatefulWidget {
  const SimuladosScreen({super.key});

  @override
  ConsumerState<SimuladosScreen> createState() => _SimuladosState();
}

class _SimuladosState extends ConsumerState<SimuladosScreen> {
  String? _sim;
  String? _turma;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(simuladosProvider);
    final n = ref.read(simuladosProvider.notifier);
    if (e.simulados.isEmpty) {
      return const PaginaGestao(
        titulo: 'Simulados',
        children: [
          VazioGestao(titulo: 'Nenhum simulado', icone: Icons.quiz_outlined),
        ],
      );
    }
    final s = e.simulados.firstWhere(
      (x) => x.id == _sim,
      orElse: () => e.simulados.first,
    );
    final turmasSerie = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.nome.startsWith(s.serie) &&
            (u.daRede || t.escolaId == u.escolaId))
          t,
    ];
    final t =
        turmasSerie.where((x) => x.id == _turma).firstOrNull ??
        turmasSerie.firstOrNull;
    final alunos = t == null
        ? <AlunoEscolar>[]
        : ref.watch(listaDaTurmaProvider(t.id));
    String? resp(String alunoId) => e.respostas['${s.id}|$alunoId'];
    final escolas = ref.watch(escolasRedeProvider);
    return PaginaGestao(
      titulo: 'Simulados',
      subtitulo:
          'Gabarito com descritores, lançamento, apuração e comparativos',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: s.id,
                decoration: const InputDecoration(labelText: 'Prova'),
                items: [
                  for (final x in e.simulados)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(
                        '${x.nome} · ${fmtData(x.data)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _sim = v),
              ),
            ),
            if (t != null)
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: t.id,
                  decoration: const InputDecoration(labelText: 'Turma'),
                  items: [
                    for (final x in turmasSerie)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(
                          '${x.nome} · ${escolaPorId(escolas, x.escolaId)?.nome ?? ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _turma = v),
                ),
              ),
            if (u.daRede)
              FilledButton.icon(
                onPressed: () async {
                  final nome = await _texto(
                    context,
                    'Nova prova',
                    'Nome *',
                    linhas: 1,
                  );
                  if (nome == null || !context.mounted) return;
                  _avisar(
                    context,
                    n.salvar(
                          Simulado(
                            id: 'sm-${DateTime.now().microsecondsSinceEpoch}',
                            nome: nome,
                            data: DateTime.now(),
                            serie: s.serie,
                            questoes: s.questoes,
                          ),
                        ) ??
                        'Prova criada com o gabarito da anterior (editável até haver respostas)',
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nova prova'),
              ),
            if (t != null)
              OutlinedButton(
                onPressed: () => _folhas(s, t.nome, alunos),
                child: const Text('Folhas de resposta'),
              ),
            OutlinedButton.icon(
              onPressed: () async {
                final fs = await FilePicker.pickFiles(
                  dialogTitle: 'Arquivo da leitora (aluno;respostas)',
                );
                if (fs.isEmpty) return;
                final b = await fs.first.readAsBytes();
                if (!context.mounted) return;
                _avisar(
                  context,
                  '${n.importar(s.id, utf8.decode(b, allowMalformed: true))} folha(s) importada(s)',
                );
              },
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Importar apuração'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (t != null)
          CardGestao(
            titulo: 'Lançamento — ${t.nome}',
            subtitulo:
                '${s.questoes.length} questões · toque no aluno para digitar as respostas (correção automática)',
            icone: Icons.edit_note_rounded,
            child: Column(
              children: [
                for (final a in alunos)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(a.nome),
                    subtitle: Text(
                      resp(a.id) == null
                          ? 'sem respostas'
                          : '${fmtPct(resultado(s, resp(a.id)!).pct, 0)} de acerto · ${fmtDec(resultado(s, resp(a.id)!).pontos)} pts',
                    ),
                    onTap: () async {
                      final r = await _texto(
                        context,
                        'Respostas de ${a.nome.split(' ').first}',
                        '${s.questoes.length} letras (A–E)',
                        linhas: 2,
                      );
                      if (r != null && context.mounted) {
                        _avisar(
                          context,
                          n.lancar(s.id, a.id, r) ?? 'Respostas lançadas',
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        if (t != null)
          _Questoes(
            s: s,
            alunos: alunos,
            respostas: {for (final a in alunos) a.id: ?resp(a.id)},
          ),
        const SizedBox(height: 10),
        _Comparativos(s: s),
        const SizedBox(height: 32),
      ],
    );
  }

  /// Folha de resposta personalizada (1149).
  Future<void> _folhas(
    Simulado s,
    String turma,
    List<AlunoEscolar> alunos,
  ) async {
    final doc = pw.Document(title: 'Folhas de resposta', author: 'EducaIN');
    for (final a in alunos) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                latin1(orgaoEducacao),
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(latin1('${s.nome} · ${fmtData(s.data)}')),
              pw.Text(latin1('Aluno: ${a.nome} · Turma: $turma')),
              pw.SizedBox(height: 10),
              pw.Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  for (final q in s.questoes)
                    pw.SizedBox(
                      width: 160,
                      child: pw.Row(
                        children: [
                          pw.SizedBox(
                            width: 22,
                            child: pw.Text(
                              '${q.numero}.',
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                          ),
                          for (final l in ['A', 'B', 'C', 'D', 'E'])
                            pw.Container(
                              width: 16,
                              height: 12,
                              margin: const pw.EdgeInsets.only(right: 3),
                              alignment: pw.Alignment.center,
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(width: .6),
                                borderRadius: pw.BorderRadius.circular(6),
                              ),
                              child: pw.Text(
                                l,
                                style: const pw.TextStyle(fontSize: 6),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    baixarArquivo(await doc.save(), 'folhas-${s.id}.pdf', 'application/pdf');
  }
}

/// Resultado por questão com descritor e alternativas marcadas (1154, 1155).
class _Questoes extends StatelessWidget {
  const _Questoes({
    required this.s,
    required this.alunos,
    required this.respostas,
  });
  final Simulado s;
  final List<AlunoEscolar> alunos;
  final Map<String, String> respostas;

  @override
  Widget build(BuildContext context) {
    if (respostas.isEmpty) return const SizedBox.shrink();
    return CardGestao(
      titulo: 'Resultado por questão',
      icone: Icons.bar_chart_rounded,
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 12,
          columns: const [
            DataColumn(label: Text('Q')),
            DataColumn(label: Text('Descritor')),
            DataColumn(label: Text('Gab.')),
            DataColumn(label: Text('A')),
            DataColumn(label: Text('B')),
            DataColumn(label: Text('C')),
            DataColumn(label: Text('D')),
            DataColumn(label: Text('E')),
            DataColumn(label: Text('Acertos')),
          ],
          rows: [
            for (final q in s.questoes)
              () {
                int marc(String l) => respostas.values
                    .where(
                      (r) => q.numero - 1 < r.length && r[q.numero - 1] == l,
                    )
                    .length;
                final ac = marc(q.gabarito);
                return DataRow(
                  cells: [
                    DataCell(Text('${q.numero}')),
                    DataCell(
                      SizedBox(
                        width: 220,
                        child: Text(
                          q.descritor,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(Text(q.gabarito)),
                    for (final l in ['A', 'B', 'C', 'D', 'E'])
                      DataCell(
                        Text(
                          '${marc(l)}',
                          style: TextStyle(
                            fontWeight: l == q.gabarito
                                ? FontWeight.w900
                                : null,
                            color: l == q.gabarito ? CorGestao.success : null,
                          ),
                        ),
                      ),
                    DataCell(
                      Text('$ac (${fmtPct(ac / respostas.length * 100, 0)})'),
                    ),
                  ],
                );
              }(),
          ],
        ),
      ),
    );
  }
}

/// Comparativos entre turmas e entre unidades (1159, 1160).
class _Comparativos extends ConsumerWidget {
  const _Comparativos({required this.s});
  final Simulado s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(simuladosProvider);
    final alunos = {for (final a in ref.watch(alunosRedeProvider)) a.id: a};
    final turmas = {for (final t in ref.watch(turmasRedeProvider)) t.id: t};
    final escolas = ref.watch(escolasRedeProvider);
    final porTurma = <String, List<double>>{},
        porEscola = <String, List<double>>{};
    for (final MapEntry(key: k, value: r) in e.respostas.entries) {
      if (!k.startsWith('${s.id}|')) continue;
      final a = alunos[k.split('|')[1]];
      if (a == null) continue;
      final pct = resultado(s, r).pct;
      porTurma.putIfAbsent(a.turmaId, () => []).add(pct);
      porEscola.putIfAbsent(a.escolaId, () => []).add(pct);
    }
    double m(List<double> l) => l.reduce((a, b) => a + b) / l.length;
    if (porTurma.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Comparativo entre turmas',
          icone: Icons.compare_rounded,
          child: BarrasHorizontais(
            maximo: 100,
            itens: [
              for (final MapEntry(key: t, value: l) in porTurma.entries)
                ItemBarra(turmas[t]?.nome ?? t, m(l), texto: fmtPct(m(l), 0)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        CardGestao(
          titulo: 'Comparativo entre unidades',
          icone: Icons.apartment_rounded,
          child: BarrasHorizontais(
            maximo: 100,
            itens: [
              for (final MapEntry(key: x, value: l) in porEscola.entries)
                ItemBarra(
                  escolaPorId(escolas, x)?.nome ?? x,
                  m(l),
                  texto: fmtPct(m(l), 0),
                  cor: CorGestao.roxo,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
