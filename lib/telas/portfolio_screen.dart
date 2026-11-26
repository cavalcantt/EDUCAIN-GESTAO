import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/diario_gestao.dart' show HipoteseEscrita;
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/portfolio_gestao.dart';
import '../dados/turmas_gestao.dart' show listaDaTurmaProvider;
import '../exportar/baixar.dart';
import '../exportar/pdf_portfolio.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import '../widgets_kanban.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _h(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Color corStatusPortfolio(StatusPortfolio s) => switch (s) {
  StatusPortfolio.rascunho => CorGestao.textSecondary,
  StatusPortfolio.enviado => CorGestao.ciano,
  StatusPortfolio.devolvido => CorGestao.warning,
  StatusPortfolio.validado => CorGestao.primary,
  StatusPortfolio.liberado => CorGestao.roxo,
  StatusPortfolio.assinado => CorGestao.success,
};

AlunoEscolar? _aluno(WidgetRef ref, String id) =>
    ref.read(alunosRedeProvider).where((a) => a.id == id).firstOrNull;
TurmaEscolar? _turma(WidgetRef ref, String id) =>
    ref.read(turmasRedeProvider).where((t) => t.id == id).firstOrNull;

bool _direcao(UsuarioGestao u) => u.perfil == PerfilAcesso.secretariaEscolar;

/// Para onde o perfil pode mover o portfólio (343, 434).
Set<StatusPortfolio> destinosPortfolio(UsuarioGestao u, Portfolio p) =>
    switch (p.status) {
      StatusPortfolio.rascunho || StatusPortfolio.devolvido =>
        u.ehProfessor ? {StatusPortfolio.enviado} : {},
      StatusPortfolio.enviado =>
        u.ehCoordenacao
            ? {StatusPortfolio.validado, StatusPortfolio.devolvido}
            : {},
      StatusPortfolio.validado =>
        u.ehCoordenacao
            ? {StatusPortfolio.devolvido}
            : _direcao(u)
            ? {StatusPortfolio.liberado}
            : {},
      _ => {},
    };

/// Mudança de status pelo kanban ou pelos botões.
Future<void> moverPortfolio(
  BuildContext context,
  WidgetRef ref,
  Portfolio p,
  StatusPortfolio para,
) async {
  final n = ref.read(portfolioProvider.notifier);
  String? r;
  switch (para) {
    case StatusPortfolio.enviado:
      r = n.enviar(p.id);
    case StatusPortfolio.validado:
      r = n.validar(p.id);
    case StatusPortfolio.devolvido:
      final m = await _texto(
        context,
        'Devolver ao docente',
        'Motivo da devolução *',
      );
      if (m == null || !context.mounted) return;
      r = n.devolver(p.id, m);
    case StatusPortfolio.liberado:
      r = n.liberar(p.id);
    default:
      return;
  }
  if (context.mounted) {
    _avisar(context, r ?? 'Portfólio: ${para.rotulo.toLowerCase()}');
  }
}

Future<String?> _texto(
  BuildContext context,
  String titulo,
  String rotulo, {
  String inicial = '',
}) async {
  final c = TextEditingController(text: inicial);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: c,
          autofocus: true,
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
  return ok == true ? c.text.trim() : null;
}

DadosPdfPortfolio dadosPdf(WidgetRef ref, Portfolio p) {
  final a = _aluno(ref, p.alunoId);
  final t = _turma(ref, p.turmaId);
  final e = escolaPorId(ref.read(escolasRedeProvider), p.escolaId);
  return DadosPdfPortfolio(
    orgao: orgaoEducacao,
    aluno: a?.nome ?? p.alunoId,
    nascimento: a?.dataNascimento ?? '',
    turma: t?.nome ?? p.turmaId,
    professor: t?.professorRegente ?? '',
    escola: e?.nome ?? p.escolaId,
    endereco: e == null ? '' : '${e.endereco} — ${e.bairro}, Guararapes/SP',
    inep: e?.codigoInep ?? '',
    diretor: e?.diretor ?? '',
    campos: {for (final c in ref.read(portfolioProvider).campos) c.id: c.nome},
  );
}

Future<void> pdfPortfolio(
  WidgetRef ref,
  Portfolio p, {
  bool imprimir = false,
}) async {
  final b = await gerarPdfPortfolio(p, dadosPdf(ref, p));
  imprimir
      ? abrirArquivo(b, 'application/pdf')
      : baixarArquivo(b, 'portfolio-${p.codigo}.pdf', 'application/pdf');
}

// ── tela principal ───────────────────────────────────────────────────────

class PortfolioScreen extends ConsumerWidget {
  const PortfolioScreen({super.key, this.aba});
  final String? aba;

  static const abasSme = [
    ('painel', 'Painel', Icons.space_dashboard_outlined),
    ('consulta', 'Consulta', Icons.search_rounded),
    ('campos', 'Campos de experiência', Icons.category_outlined),
    ('parametros', 'Parâmetros', Icons.tune_rounded),
    ('auditoria', 'Auditoria', Icons.policy_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    if (u.ehProfessor) {
      return const PaginaGestao(
        titulo: 'Portfólio infantil',
        subtitulo: 'Portfólio anual de cada criança da educação infantil',
        children: [_Docente(), SizedBox(height: 32)],
      );
    }
    if (!u.daRede) {
      return PaginaGestao(
        titulo: 'Portfólio infantil',
        subtitulo: u.ehCoordenacao
            ? 'Revisão pedagógica dos portfólios enviados'
            : 'Liberação aos responsáveis e acompanhamento das assinaturas',
        children: const [_Fila(), SizedBox(height: 32)],
      );
    }
    final atual = abasSme
        .indexWhere((x) => x.$1 == aba)
        .clamp(0, abasSme.length - 1);
    return PaginaGestao(
      titulo: 'Portfólio infantil',
      subtitulo: 'Governança, parâmetros e auditoria do módulo',
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, x) in abasSme.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(x.$3, size: 18),
                    label: Text(x.$2),
                    selected: i == atual,
                    onSelected: (_) =>
                        context.replace('/portfolio?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (abasSme[atual].$1) {
          'consulta' => const _Fila(),
          'campos' => const _Campos(),
          'parametros' => const _Parametros(),
          'auditoria' => const _Auditoria(),
          _ => const _Painel(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── docente (344 a 348, 373) ─────────────────────────────────────────────

class _Docente extends ConsumerStatefulWidget {
  const _Docente();

  @override
  ConsumerState<_Docente> createState() => _DocenteState();
}

class _DocenteState extends ConsumerState<_Docente> {
  String? _turma;

  @override
  Widget build(BuildContext context) {
    final turmas = ref.watch(turmasPortfolioProvider);
    final e = ref.watch(portfolioProvider);
    final ano = ref.watch(hojeGestaoProvider).year;
    if (turmas.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhuma turma de educação infantil',
        texto: 'O portfólio é das turmas de creche e pré-escola em que você é regente.',
        icone: Icons.child_care_rounded,
      );
    }
    final tid = _turma ?? turmas.first.id;
    final t = turmas.firstWhere((x) => x.id == tid, orElse: () => turmas.first);
    final escola = escolaPorId(ref.watch(escolasRedeProvider), t.escolaId);
    final alunos = ref.watch(listaDaTurmaProvider(t.id));
    final series = {for (final a in alunos) serieReal(a, ano, e.mapaSeries)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                initialValue: t.id,
                decoration: const InputDecoration(labelText: 'Turma'),
                items: [
                  for (final x in turmas)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(
                        '${x.nome} · ${x.etapa.curto} · $ano',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _turma = v),
              ),
            ),
            Text(
              escola?.nome ?? '',
              style: const TextStyle(color: CorGestao.textSecondary),
            ),
          ],
        ),
        if (series.whereType<SeriePortfolio>().length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CardGestao(
              icone: Icons.diversity_3_rounded,
              corIcone: CorGestao.roxo,
              titulo: 'Turma multisseriada',
              subtitulo:
                  'Cada portfólio segue a série efetiva da criança, pela data de nascimento: ${[for (final s in series.whereType<SeriePortfolio>()) s.sigla].join(', ')}.',
              child: const SizedBox.shrink(),
            ),
          ),
        const SizedBox(height: 8),
        for (final a in alunos)
          () {
            final s = serieReal(a, ano, e.mapaSeries);
            final p = e.doAluno(a.id, t.id, ano);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AvatarIniciais(a.nome),
              title: Text(a.nome),
              subtitle: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  EtiquetaGestao(
                    s == null
                        ? 'Sem portfólio para a série'
                        : '${s.sigla} · ${s.serieRede}',
                    cor: s == null
                        ? CorGestao.textSecondary
                        : CorGestao.primary,
                  ),
                  if (p != null)
                    EtiquetaGestao(
                      p.status.rotulo,
                      cor: corStatusPortfolio(p.status),
                    ),
                ],
              ),
              trailing: s == null
                  ? null
                  : const Icon(Icons.chevron_right_rounded),
              onTap: s == null
                  ? null
                  : () {
                      if (p == null) {
                        final r = ref
                            .read(portfolioProvider.notifier)
                            .abrir(a.id, t.id);
                        if (r != null) {
                          _avisar(context, r);
                          return;
                        }
                      }
                      context.go(
                        '/portfolio/${ref.read(portfolioProvider).doAluno(a.id, t.id, ano)!.id}',
                      );
                    },
            );
          }(),
      ],
    );
  }
}

// ── fila (coordenação, direção, consulta da SME) ─────────────────────────

class _Fila extends ConsumerStatefulWidget {
  const _Fila();

  @override
  ConsumerState<_Fila> createState() => _FilaState();
}

class _FilaState extends ConsumerState<_Fila> {
  String? _turma, _escola;
  SeriePortfolio? _serie;
  StatusPortfolio? _status;
  bool _filtrou = false;
  String _busca = '';
  bool? _kanban;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final todos = ref.watch(portfoliosVisiveisProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final alunos = {for (final a in ref.watch(alunosRedeProvider)) a.id: a};
    // a coordenação abre na fila de enviados; a direção, nos validados
    final statusPadrao = u.ehCoordenacao
        ? StatusPortfolio.enviado
        : _direcao(u)
        ? StatusPortfolio.validado
        : null;
    final kanban =
        _kanban ?? (MediaQuery.sizeOf(context).width >= 900 && !u.daRede);
    final status = _filtrou ? _status : statusPadrao;
    final lista =
        [
          for (final p in todos)
            if ((_escola == null || p.escolaId == _escola) &&
                (_turma == null || p.turmaId == _turma) &&
                (_serie == null || p.serie == _serie) &&
                (kanban || status == null || p.status == status) &&
                (alunos[p.alunoId]?.nome.toLowerCase().contains(
                      _busca.toLowerCase(),
                    ) ??
                    true))
              p,
        ]..sort(
          (a, b) => (alunos[a.alunoId]?.nome ?? '').compareTo(
            alunos[b.alunoId]?.nome ?? '',
          ),
        );
    final turmasVis = {for (final p in todos) p.turmaId};
    final assinados = todos
        .where((p) => p.status == StatusPortfolio.assinado)
        .length;
    final aguardando = todos
        .where((p) => p.status == StatusPortfolio.liberado)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_direcao(u) || u.daRede) ...[
          GradeGestao(
            larguraCard: 165,
            maxColunas: 4,
            children: [
              IndicadorGestao(
                rotulo: 'Validados para liberar',
                valor: todos
                    .where((p) => p.status == StatusPortfolio.validado)
                    .length
                    .toDouble(),
                icone: Icons.verified_outlined,
              ),
              IndicadorGestao(
                rotulo: 'Assinaturas pendentes',
                valor: aguardando.toDouble(),
                icone: Icons.draw_outlined,
                cor: CorGestao.warning,
              ),
              IndicadorGestao(
                rotulo: 'Assinados',
                valor: assinados.toDouble(),
                icone: Icons.task_alt_rounded,
                cor: CorGestao.success,
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 200,
              child: TextField(
                onChanged: (v) => setState(() => _busca = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Aluno',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            if (u.daRede)
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _escola,
                  decoration: const InputDecoration(labelText: 'Escola'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todas')),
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
              width: 200,
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _turma,
                decoration: const InputDecoration(labelText: 'Turma'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final t in turmas)
                    if (turmasVis.contains(t.id))
                      DropdownMenuItem(
                        value: t.id,
                        child: Text(t.nome, overflow: TextOverflow.ellipsis),
                      ),
                ],
                onChanged: (v) => setState(() => _turma = v),
              ),
            ),
            SizedBox(
              width: 130,
              child: DropdownButtonFormField<SeriePortfolio?>(
                isExpanded: true,
                initialValue: _serie,
                decoration: const InputDecoration(labelText: 'Série'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final s in SeriePortfolio.values)
                    DropdownMenuItem(value: s, child: Text(s.sigla)),
                ],
                onChanged: (v) => setState(() => _serie = v),
              ),
            ),
            if (!kanban)
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<StatusPortfolio?>(
                  isExpanded: true,
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos')),
                    for (final s in StatusPortfolio.values)
                      DropdownMenuItem(value: s, child: Text(s.rotulo)),
                  ],
                  // "Todos" limpa também o filtro padrão do perfil
                  onChanged: (v) => setState(() {
                    _filtrou = true;
                    _status = v;
                  }),
                ),
              ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.view_list_rounded),
                  label: Text('Lista'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.view_kanban_outlined),
                  label: Text('Kanban'),
                ),
              ],
              selected: {kanban},
              onSelectionChanged: (v) => setState(() => _kanban = v.first),
            ),
            if (_direcao(u) && _turma != null)
              FilledButton.icon(
                onPressed: () => _avisar(
                  context,
                  '${ref.read(portfolioProvider.notifier).liberarTurma(_turma!)} portfólio(s) liberado(s)',
                ),
                icon: const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Liberar validados da turma'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (kanban)
          QuadroKanban<Portfolio>(
            colunas: [
              for (final s in StatusPortfolio.values)
                ColunaKanban(s.name, s.rotulo, corStatusPortfolio(s)),
            ],
            itens: lista,
            colunaDe: (p) => p.status.name,
            destinos: (p) => {for (final d in destinosPortfolio(u, p)) d.name},
            aoMover: (p, d) => moverPortfolio(
              context,
              ref,
              p,
              StatusPortfolio.values.byName(d),
            ),
            aoTocar: (p) => context.go('/portfolio/${p.id}'),
            cartao: (p) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alunos[p.alunoId]?.nome ?? p.alunoId,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${p.serie.sigla} · ${turmas.where((t) => t.id == p.turmaId).firstOrNull?.nome ?? ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: CorGestao.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum portfólio aqui',
            icone: Icons.folder_open_rounded,
          )
        else
          for (final p in lista)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AvatarIniciais(alunos[p.alunoId]?.nome ?? '?'),
              title: Text(alunos[p.alunoId]?.nome ?? p.alunoId),
              subtitle: Text(
                '${p.serie.sigla} · ${turmas.where((t) => t.id == p.turmaId).firstOrNull?.nome ?? ''}${u.daRede ? ' · ${escolaPorId(escolas, p.escolaId)?.nome ?? ''}' : ''}',
              ),
              trailing: EtiquetaGestao(
                p.status.rotulo,
                cor: corStatusPortfolio(p.status),
              ),
              onTap: () => context.go('/portfolio/${p.id}'),
            ),
      ],
    );
  }
}

// ── SME (420 a 428) ──────────────────────────────────────────────────────

class _Painel extends ConsumerWidget {
  const _Painel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(portfolioProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final porEscola = <String, List<Portfolio>>{};
    for (final p in e.portfolios) {
      porEscola.putIfAbsent(p.escolaId, () => []).add(p);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradeGestao(
          larguraCard: 150,
          maxColunas: 6,
          children: [
            for (final s in StatusPortfolio.values)
              IndicadorGestao(
                rotulo: s.rotulo,
                valor: e.portfolios
                    .where((p) => p.status == s)
                    .length
                    .toDouble(),
                icone: Icons.folder_rounded,
                cor: corStatusPortfolio(s),
              ),
          ],
        ),
        TituloSecao('Por escola'),
        for (final MapEntry(key: id, value: l) in porEscola.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(escolaPorId(escolas, id)?.nome ?? id),
            subtitle: Text(
              [
                for (final s in StatusPortfolio.values)
                  if (l.any((p) => p.status == s))
                    '${l.where((p) => p.status == s).length} ${s.rotulo.toLowerCase()}',
              ].join(' · '),
            ),
            trailing: Text(
              '${(l.where((p) => p.status == StatusPortfolio.assinado).length / l.length * 100).round()}% assinados',
            ),
          ),
      ],
    );
  }
}

class _Campos extends ConsumerWidget {
  const _Campos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(portfolioProvider);
    final n = ref.read(portfolioProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () async {
              final t = await _texto(
                context,
                'Novo campo de experiência',
                'Nome *',
              );
              if (t != null && context.mounted) {
                _avisar(context, n.novoCampo(t) ?? 'Campo criado');
              }
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo campo'),
          ),
        ),
        const SizedBox(height: 8),
        for (final c in e.campos)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(c.nome),
            subtitle: Text(
              c.computacao
                  ? 'Complementar (Resolução CNE/CEB nº 1/2022)'
                  : 'BNCC — campo de experiência',
            ),
            value: c.ativo,
            onChanged: (_) => n.alternarCampo(c.id),
          ),
        const Text(
          'Campo inativo não pode ser escolhido em registros novos; os já gravados continuam.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

class _Parametros extends ConsumerStatefulWidget {
  const _Parametros();

  @override
  ConsumerState<_Parametros> createState() => _ParametrosState();
}

class _ParametrosState extends ConsumerState<_Parametros> {
  String _escola = 'esc-13';

  @override
  Widget build(BuildContext context) {
    final ano = ref.watch(hojeGestaoProvider).year;
    final e = ref.watch(portfolioProvider);
    final p = e.parametro(_escola, ano);
    final n = ref.read(portfolioProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    Future<void> data(
      String rotulo,
      DateTime? atual,
      ParametroPortfolio Function(DateTime) novo,
    ) async {
      final d = await showDatePicker(
        context: context,
        helpText: rotulo,
        initialDate: atual ?? DateTime(ano, 12, 1),
        firstDate: DateTime(ano),
        lastDate: DateTime(ano + 1, 3, 31),
      );
      if (d != null) n.parametrizar(_escola, ano, novo(d));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 320,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _escola,
                decoration: const InputDecoration(labelText: 'Escola'),
                items: [
                  for (final x in escolas)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(x.nome, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _escola = v ?? _escola),
              ),
            ),
            Chip(label: Text('Ano letivo $ano')),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Expanded(
              child: Text('Máximo de campos de experiência por semestre'),
            ),
            IconButton(
              onPressed: p.maxCampos > 1
                  ? () => n.parametrizar(
                      _escola,
                      ano,
                      p.copiar(maxCampos: p.maxCampos - 1),
                    )
                  : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            Text('${p.maxCampos}'),
            IconButton(
              onPressed: p.maxCampos < 5
                  ? () => n.parametrizar(
                      _escola,
                      ano,
                      p.copiar(maxCampos: p.maxCampos + 1),
                    )
                  : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        for (final (rotulo, atual, novo)
            in <(String, DateTime?, ParametroPortfolio Function(DateTime))>[
              (
                'Publicação prevista do 1º semestre',
                p.publicacao1,
                (d) => p.copiar(publicacao1: d),
              ),
              (
                'Publicação prevista do 2º semestre',
                p.publicacao2,
                (d) => p.copiar(publicacao2: d),
              ),
              (
                'Prazo de assinatura dos responsáveis',
                p.prazoAssinatura,
                (d) => p.copiar(prazoAssinatura: d),
              ),
            ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(rotulo),
            subtitle: Text(atual == null ? 'Não definida' : fmtData(atual)),
            trailing: TextButton(
              onPressed: () => data(rotulo, atual, novo),
              child: const Text('Definir'),
            ),
          ),
        TituloSecao('Séries do portfólio'),
        for (final s in SeriePortfolio.values)
          Text('${s.sigla} = ${s.serieRede}'),
        const Text(
          'O edital não define as siglas; esta é a leitura adotada.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

class _Auditoria extends ConsumerWidget {
  const _Auditoria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(portfolioProvider);
    final alunos = {
      for (final a in ref.watch(alunosRedeProvider)) a.id: a.nome,
    };
    final l = [...e.auditoria]..sort((a, b) => b.em.compareTo(a.em));
    final linhas = [
      for (final x in l)
        [
          _h(x.em),
          x.usuario,
          x.perfil,
          x.acao,
          alunos[e.porId(x.portfolioId)?.alunoId] ?? '',
          x.antes,
          x.depois,
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => exportarTabela(
              'Auditoria do portfólio infantil',
              const [
                'Quando',
                'Usuário',
                'Perfil',
                'Ação',
                'Criança',
                'Antes',
                'Depois',
              ],
              linhas,
              excel: true,
              unidade: 'Portfólio infantil',
            ),
            icon: const Icon(Icons.table_view_rounded, size: 18),
            label: const Text('Excel'),
          ),
        ),
        for (final x in l.take(150))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${x.acao}${x.portfolioId.isEmpty ? '' : ' · ${alunos[e.porId(x.portfolioId)?.alunoId] ?? ''}'}',
            ),
            subtitle: Text(
              '${_h(x.em)} · ${x.usuario} (${x.perfil})${x.antes.isEmpty && x.depois.isEmpty ? '' : ' · ${x.antes} → ${x.depois}'}',
            ),
          ),
      ],
    );
  }
}

// ── portfólio aberto (349 a 370, 396 a 408) ──────────────────────────────

class PortfolioDetalheScreen extends ConsumerWidget {
  const PortfolioDetalheScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(portfolioProvider);
    final visiveis = ref.watch(portfoliosVisiveisProvider);
    final p = visiveis.where((x) => x.id == id).firstOrNull;
    if (p == null) {
      return const PaginaGestao(
        titulo: 'Portfólio',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Portfólio não encontrado ou fora do seu acesso',
            icone: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    final a = _aluno(ref, p.alunoId);
    final t = _turma(ref, p.turmaId);
    final docente = u.ehProfessor && t?.professorRegente == u.nome;
    final editar = docente && p.status.editavel;
    final pend = pendencias(p, e);
    return PaginaGestao(
      titulo: a?.nome ?? 'Portfólio',
      subtitulo:
          '${t?.nome ?? ''} · ${p.serie.sigla} (${p.serie.serieRede}) · ${p.ano} · código ${p.codigo}',
      voltar: true,
      acoes: [
        OutlinedButton.icon(
          onPressed: () => _previa(context, ref, p),
          icon: const Icon(Icons.visibility_outlined, size: 18),
          label: const Text('Prévia'),
        ),
        OutlinedButton.icon(
          onPressed: () => pdfPortfolio(ref, p),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('PDF'),
        ),
        OutlinedButton.icon(
          onPressed: () => pdfPortfolio(ref, p, imprimir: true),
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Imprimir'),
        ),
      ],
      children: [
        CardGestao(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              EtiquetaGestao(
                p.status.rotulo,
                cor: corStatusPortfolio(p.status),
              ),
              if (p.status == StatusPortfolio.devolvido)
                Text(
                  'Motivo: ${p.motivoDevolucao}',
                  style: const TextStyle(
                    color: CorGestao.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (p.assinatura != null)
                Text(
                  'Assinado por ${p.assinatura!.nome} em ${_h(p.assinatura!.em)}',
                ),
              for (final d in destinosPortfolio(u, p))
                FilledButton.tonal(
                  onPressed: () => moverPortfolio(context, ref, p, d),
                  child: Text(switch (d) {
                    StatusPortfolio.enviado => 'Enviar ao coordenador',
                    StatusPortfolio.validado => 'Aprovar (validar)',
                    StatusPortfolio.devolvido => 'Devolver ao docente',
                    StatusPortfolio.liberado => 'Liberar ao responsável',
                    _ => d.rotulo,
                  }),
                ),
            ],
          ),
        ),
        if (editar && pend.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CardGestao(
              icone: Icons.checklist_rounded,
              corIcone: CorGestao.warning,
              titulo: 'Para enviar ao coordenador falta',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final x in pend) Text('• $x')],
              ),
            ),
          ),
        for (final s in [1, 2])
          editar
              ? _EditorSemestre(key: ValueKey('${p.id}-$s'), p: p, s: s)
              : _VisaoSemestre(p: p, s: s),
        TituloSecao('Histórico'),
        for (final h in p.historico.reversed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(h.acao),
            subtitle: Text(
              '${_h(h.em)} · ${h.usuario} (${h.perfil})${h.antes.isEmpty && h.depois.isEmpty ? '' : ' · ${h.antes} → ${h.depois}'}',
            ),
          ),
        const SizedBox(height: 32),
      ],
    );
  }

  /// Prévia completa na ordem do PDF (366, 387).
  void _previa(BuildContext context, WidgetRef ref, Portfolio p) =>
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
            child: Column(
              children: [
                ListTile(
                  title: const Text(
                    'Prévia do portfólio',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  trailing: IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: VisaoPortfolio(p: p, dados: dadosPdf(ref, p)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Visão final só leitura: capa, contracapa, semestres e assinaturas na
/// mesma ordem do PDF (366, 387 a 393, 410, 411).
class VisaoPortfolio extends StatelessWidget {
  const VisaoPortfolio({super.key, required this.p, required this.dados});
  final Portfolio p;
  final DadosPdfPortfolio dados;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          child: Column(
            children: [
              const Text(
                'PORTFÓLIO PEDAGÓGICO',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              Text(
                'Educação infantil · ${p.ano}',
                style: const TextStyle(color: CorGestao.textSecondary),
              ),
              const SizedBox(height: 10),
              Text(
                dados.aluno,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${dados.turma} · ${p.serie.sigla} (${p.serie.serieRede}) · nascimento ${dados.nascimento}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          titulo: dados.escola,
          subtitulo: '${dados.endereco} · Inep ${dados.inep}',
          icone: Icons.school_rounded,
          child: Text(
            'Direção: ${dados.diretor} · Docente: ${dados.professor}',
          ),
        ),
        for (final s in [1, 2])
          _VisaoSemestre(p: p, s: s, nomesCampos: dados.campos),
        TituloSecao('Assinaturas'),
        Text(
          p.assinatura == null
              ? 'Ciência do responsável pendente.'
              : 'Ciência assinada por ${p.assinatura!.nome} em ${_h(p.assinatura!.em)} · comprovante ${p.assinatura!.comprovante}',
        ),
      ],
    );
  }
}

class _VisaoSemestre extends ConsumerWidget {
  const _VisaoSemestre({required this.p, required this.s, this.nomesCampos});
  final Portfolio p;
  final int s;
  final Map<String, String>? nomesCampos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final x = p.semestre(s);
    final nomes =
        nomesCampos ??
        {for (final c in ref.watch(portfolioProvider).campos) c.id: c.nome};
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: CardGestao(
        titulo: '$sº semestre',
        subtitulo: 'Dias letivos ${x.diasLetivos} · faltas ${x.faltas}',
        icone: Icons.event_note_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Relatório do desenvolvimento',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(x.relatorio.isEmpty ? '—' : x.relatorio),
            const SizedBox(height: 8),
            const Text(
              'Campos de experiência',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in x.campos) Chip(label: Text(nomes[c] ?? c)),
              ],
            ),
            for (final tipo in ordemImagens)
              if (x.doTipo(tipo).isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _tituloTipo(tipo),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final i in x.doTipo(tipo)) _Miniatura(i: i)],
                ),
              ],
          ],
        ),
      ),
    );
  }
}

String _tituloTipo(TipoImagem t) => switch (t) {
  TipoImagem.foto => 'Fotos do semestre',
  TipoImagem.producao => 'Produções da criança',
  _ => t.rotulo,
};

class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.i, this.acoes});
  final ImagemPortfolio i;
  final Widget? acoes;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 100,
              width: 150,
              color: CorGestao.primarySoft,
              child: i.bytes == null
                  ? Icon(
                      i.tipo == TipoImagem.foto
                          ? Icons.photo_outlined
                          : Icons.brush_outlined,
                      color: CorGestao.primary,
                    )
                  : Image.memory(
                      i.bytes!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
            ),
          ),
          Text(
            i.legenda.isEmpty ? '(sem legenda)' : i.legenda,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          if (i.hipotese != null)
            Text(
              i.hipotese!.rotulo,
              style: const TextStyle(
                fontSize: 11,
                color: CorGestao.textSecondary,
              ),
            ),
          ?acoes,
        ],
      ),
    );
  }
}

class _EditorSemestre extends ConsumerStatefulWidget {
  const _EditorSemestre({super.key, required this.p, required this.s});
  final Portfolio p;
  final int s;

  @override
  ConsumerState<_EditorSemestre> createState() => _EditorSemestreState();
}

class _EditorSemestreState extends ConsumerState<_EditorSemestre> {
  // os campos ficam no estado da tela: anexar ou excluir imagem não apaga
  // o que já foi digitado (365)
  late final _dias = TextEditingController(
    text: '${widget.p.semestre(widget.s).diasLetivos}',
  );
  late final _faltas = TextEditingController(
    text: '${widget.p.semestre(widget.s).faltas}',
  );
  late final _rel = TextEditingController(
    text: widget.p.semestre(widget.s).relatorio,
  );
  late final Set<String> _campos = {...widget.p.semestre(widget.s).campos};

  @override
  void dispose() {
    _dias.dispose();
    _faltas.dispose();
    _rel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(portfolioProvider);
    final p = e.porId(widget.p.id) ?? widget.p;
    final s = widget.s;
    final x = p.semestre(s);
    final n = ref.read(portfolioProvider.notifier);
    final max = e.parametro(p.escolaId, p.ano).maxCampos;
    final regulares = _campos
        .where(
          (c) =>
              !(e.campos.where((k) => k.id == c).firstOrNull?.computacao ??
                  false),
        )
        .length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: CardGestao(
        titulo: '$sº semestre',
        icone: Icons.edit_note_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dias,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Dias letivos',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _faltas,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Faltas'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _rel,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Relatório do desenvolvimento da criança',
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Campos de experiência ($regulares de no máximo $max)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in e.campos)
                  if (c.ativo || _campos.contains(c.id))
                    FilterChip(
                      label: Text(
                        c.computacao ? '${c.nome} (complementar)' : c.nome,
                      ),
                      selected: _campos.contains(c.id),
                      onSelected: (v) {
                        if (v && !c.computacao && regulares >= max) {
                          _avisar(
                            context,
                            'No máximo $max campos por semestre',
                          );
                          return;
                        }
                        setState(
                          () => v ? _campos.add(c.id) : _campos.remove(c.id),
                        );
                      },
                    ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => _avisar(
                  context,
                  n.salvarSemestre(
                        p.id,
                        s,
                        diasLetivos: int.tryParse(_dias.text) ?? -1,
                        faltas: int.tryParse(_faltas.text) ?? -1,
                        relatorio: _rel.text.trim(),
                        campos: _campos,
                      ) ??
                      '$sº semestre salvo',
                ),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text('Salvar $sº semestre'),
              ),
            ),
            for (final tipo in ordemImagens)
              if (limiteImagem(p.serie, tipo, s) > 0) ...[
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_tituloTipo(tipo)} (${x.doTipo(tipo).length}/${limiteImagem(p.serie, tipo, s)})',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (x.doTipo(tipo).length < limiteImagem(p.serie, tipo, s))
                      TextButton.icon(
                        onPressed: () => _anexar(context, p, tipo),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                        label: const Text('Anexar'),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in x.doTipo(tipo))
                      _Miniatura(
                        i: i,
                        acoes: Row(
                          children: [
                            IconButton(
                              tooltip: 'Editar legenda',
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                final l = await _texto(
                                  context,
                                  'Legenda',
                                  'Legenda',
                                  inicial: i.legenda,
                                );
                                if (l != null && context.mounted) {
                                  _avisar(
                                    context,
                                    n.legenda(p.id, s, i.id, l) ??
                                        'Legenda atualizada',
                                  );
                                }
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                            IconButton(
                              tooltip: 'Excluir',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _avisar(
                                context,
                                n.removerImagem(p.id, s, i.id) ?? 'Excluída',
                              ),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }

  Future<void> _anexar(
    BuildContext context,
    Portfolio p,
    TipoImagem tipo,
  ) async {
    final fs = await FilePicker.pickFiles(
      type: FileType.image,
      dialogTitle: tipo.rotulo,
    );
    if (fs.isEmpty || !context.mounted) return;
    final bytes = await fs.first.readAsBytes();
    if (!context.mounted) return;
    final leg = TextEditingController();
    HipoteseEscrita? hip;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(tipo.rotulo),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: leg,
                  decoration: const InputDecoration(labelText: 'Legenda'),
                ),
                if (tipo == TipoImagem.sondagem)
                  DropdownButtonFormField<HipoteseEscrita>(
                    isExpanded: true,
                    initialValue: hip,
                    decoration: const InputDecoration(
                      labelText: 'Hipótese de escrita',
                    ),
                    items: [
                      for (final h in HipoteseEscrita.values)
                        DropdownMenuItem(value: h, child: Text(h.rotulo)),
                    ],
                    onChanged: (v) => set(() => hip = v),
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
              child: const Text('Anexar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    _avisar(
      context,
      ref
              .read(portfolioProvider.notifier)
              .adicionarImagem(
                p.id,
                widget.s,
                tipo,
                legenda: leg.text.trim(),
                bytes: bytes,
                hipotese: hip,
              ) ??
          'Anexado',
    );
  }
}

// ── portal do responsável (409 a 419) ────────────────────────────────────

class PortfolioFamiliaScreen extends ConsumerStatefulWidget {
  const PortfolioFamiliaScreen({super.key});

  @override
  ConsumerState<PortfolioFamiliaScreen> createState() =>
      _PortfolioFamiliaState();
}

class _PortfolioFamiliaState extends ConsumerState<PortfolioFamiliaScreen> {
  final _codigo = TextEditingController();
  final _nasc = TextEditingController();
  final _nome = TextEditingController();
  final _doc = TextEditingController();
  String? _id;
  String? _erro;

  @override
  void dispose() {
    for (final c in [_codigo, _nasc, _nome, _doc]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _id == null ? null : ref.watch(portfolioProvider).porId(_id!);
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Portfólio da criança',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                Text(
                  orgaoEducacao,
                  style: const TextStyle(color: CorGestao.textSecondary),
                ),
                const SizedBox(height: 16),
                if (p == null)
                  CardGestao(
                    titulo: 'Acesso do responsável',
                    subtitulo: 'Use o código que a escola enviou e a data de nascimento da criança',
                    icone: Icons.family_restroom_rounded,
                    child: Column(
                      children: [
                        TextField(
                          controller: _codigo,
                          decoration: const InputDecoration(
                            labelText: 'Código do portfólio (ex.: PF2026-1037)',
                          ),
                        ),
                        TextField(
                          controller: _nasc,
                          decoration: const InputDecoration(
                            labelText: 'Nascimento (dd/mm/aaaa)',
                          ),
                        ),
                        if (_erro != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _erro!,
                              style: const TextStyle(color: CorGestao.danger),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: () {
                              final x = ref
                                  .read(portfolioProvider.notifier)
                                  .paraFamilia(_codigo.text, _nasc.text);
                              setState(() {
                                _id = x?.id;
                                _erro = x == null
                                    ? 'Portfólio não encontrado ou ainda não liberado pela escola'
                                    : null;
                              });
                            },
                            child: const Text('Abrir'),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  VisaoPortfolio(p: p, dados: dadosPdf(ref, p)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => pdfPortfolio(ref, p),
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 18,
                        ),
                        label: const Text('Baixar PDF'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _id = null),
                        child: const Text('Sair'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (p.assinatura != null)
                    CardGestao(
                      titulo: 'Comprovante de ciência',
                      icone: Icons.verified_rounded,
                      corIcone: CorGestao.success,
                      child: Text(
                        'Assinado por ${p.assinatura!.nome} (documento ${p.assinatura!.documento}) em ${_h(p.assinatura!.em)}.\nComprovante nº ${p.assinatura!.comprovante} · portfólio ${p.codigo}.',
                      ),
                    )
                  else
                    CardGestao(
                      titulo: 'Ciência do responsável',
                      icone: Icons.draw_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Declaro que li o portfólio pedagógico da criança.',
                          ),
                          TextField(
                            controller: _nome,
                            decoration: const InputDecoration(
                              labelText: 'Nome completo do responsável *',
                            ),
                          ),
                          TextField(
                            controller: _doc,
                            decoration: const InputDecoration(
                              labelText: 'Documento (CPF ou RG) *',
                            ),
                          ),
                          if (_erro != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _erro!,
                                style: const TextStyle(color: CorGestao.danger),
                              ),
                            ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(
                              onPressed: () => setState(
                                () => _erro = ref
                                    .read(portfolioProvider.notifier)
                                    .assinar(
                                      p.id,
                                      nome: _nome.text,
                                      documento: _doc.text,
                                    ),
                              ),
                              child: const Text('Assinar ciência'),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
