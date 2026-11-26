import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/atribuicao_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../exportar/baixar.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _d3(double v) => v.toStringAsFixed(3).replaceAll('.', ',');
String _d2(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

Widget _exportar(String titulo, List<String> cols, List<List<String>> linhas) =>
    Wrap(
      children: [
        TextButton(
          onPressed: () => exportarTabela(
            titulo,
            cols,
            linhas,
            excel: false,
            unidade: 'Atribuição e pessoal',
          ),
          child: const Text('PDF'),
        ),
        TextButton(
          onPressed: () => exportarTabela(
            titulo,
            cols,
            linhas,
            excel: true,
            unidade: 'Atribuição e pessoal',
          ),
          child: const Text('Excel'),
        ),
      ],
    );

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

class AtribuicaoScreen extends ConsumerStatefulWidget {
  const AtribuicaoScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<AtribuicaoScreen> createState() => _AtribuicaoScreenState();
}

class _AtribuicaoScreenState extends ConsumerState<AtribuicaoScreen> {
  late final _hoje = ref.read(hojeGestaoProvider);
  late int _ano = _hoje.year;
  String? _escola;

  static const abasProf = [
    ('inscricao', 'Minha inscrição', Icons.how_to_vote_outlined),
    ('certificados', 'Meus certificados', Icons.workspace_premium_outlined),
  ];
  static const abasGestao = [
    ('inscricoes', 'Inscrições e recursos', Icons.how_to_vote_outlined),
    ('classificacao', 'Classificação', Icons.format_list_numbered_rounded),
    ('classes', 'Classes e atribuição', Icons.class_outlined),
    ('certificados', 'Cursos e certificados', Icons.workspace_premium_outlined),
    ('funcionarios', 'Funcionários', Icons.badge_outlined),
    ('ficha', 'Ficha da escola', Icons.apartment_outlined),
    ('afastados', 'Afastados', Icons.event_busy_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final abas = u.ehProfessor ? abasProf : abasGestao;
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    final aba = abas[atual].$1;
    final esc = u.escolaId ?? _escola ?? 'esc-01';
    return PaginaGestao(
      titulo: 'Atribuição e pessoal',
      subtitulo: u.ehProfessor
          ? 'Inscrição para atribuição de classes e certificados'
          : 'Atribuição de classes, prontuário funcional e certificados',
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
                        context.replace('/atribuicao?aba=${x.$1}'),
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
            SizedBox(
              width: 140,
              child: DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _ano,
                decoration: const InputDecoration(labelText: 'Ano letivo'),
                items: [
                  for (var a = _hoje.year - 1; a <= _hoje.year + 1; a++)
                    DropdownMenuItem(value: a, child: Text('$a')),
                ],
                onChanged: (v) => setState(() => _ano = v ?? _ano),
              ),
            ),
            if (u.daRede && aba != 'certificados' && aba != 'inscricoes')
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
          ],
        ),
        const SizedBox(height: 12),
        switch (aba) {
          'inscricao' => _MinhaInscricao(ano: _ano),
          'classificacao' => _Classificacao(escolaId: esc, ano: _ano),
          'classes' => _Classes(escolaId: esc, ano: _ano),
          'certificados' => _Certificados(meus: u.ehProfessor),
          'funcionarios' => _Funcionarios(escolaId: u.daRede ? null : esc),
          'ficha' => _FichaEscola(escolaId: esc),
          'afastados' => _Afastados(escolaId: u.daRede ? null : esc, ano: _ano),
          _ => _Inscricoes(ano: _ano),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Tela de contagem de pontos (669).
class _Pontuacao extends StatelessWidget {
  const _Pontuacao({required this.p, this.ajuste = 0});
  final Pontuacao p;
  final double ajuste;

  @override
  Widget build(BuildContext context) {
    final w = p.pesos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (rot, dias, peso, v) in [
          ('Tempo na função', p.diasFuncao, w.funcaoDia, p.funcao),
          ('Tempo no cargo atual', p.diasCargo, w.cargoAtualDia, p.cargo),
          (
            'Tempo no cargo anterior',
            p.diasAnterior,
            w.cargoAnteriorDia,
            p.anterior,
          ),
          ('Tempo na unidade escolar (UE)', p.diasUe, w.ueDia, p.ue),
        ])
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: '$rot  ',
                    children: [
                      TextSpan(
                        text: '$dias dias × ${_d3(peso)}',
                        style: const TextStyle(
                          color: CorGestao.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 70,
                child: Text(
                  _d3(v),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        Row(
          children: [
            const Expanded(child: Text('Títulos (certificados homologados)')),
            SizedBox(
              width: 70,
              child: Text(
                _d3(p.titulos),
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        if (ajuste != 0)
          Row(
            children: [
              const Expanded(child: Text('Ajuste do recurso')),
              SizedBox(
                width: 70,
                child: Text(_d3(ajuste), textAlign: TextAlign.right),
              ),
            ],
          ),
        const Divider(),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Total',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            Text(
              _d2(p.total + ajuste),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ],
        ),
        const Text(
          'Tempo da Ficha 100 até 31/12 do ano anterior; pesos definidos pela SME.',
          style: TextStyle(fontSize: 11.5, color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

// ── professor (667, 669, 672) ────────────────────────────────────────────

class _MinhaInscricao extends ConsumerWidget {
  const _MinhaInscricao({required this.ano});
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(atribuicaoProvider);
    final n = ref.read(atribuicaoProvider.notifier);
    final s = ref
        .watch(frequenciaProvider)
        .servidores
        .where((x) => x.professorId == u.professorId)
        .firstOrNull;
    final i = e.inscricoes
        .where((x) => x.servidorId == s?.id && x.ano == ano)
        .firstOrNull;
    if (s == null) {
      return const VazioGestao(
        titulo: 'Cadastro funcional não encontrado',
        icone: Icons.badge_outlined,
      );
    }
    if (i == null) {
      return CardGestao(
        titulo: 'Atribuição de classes $ano',
        subtitulo: s.vinculo.efetivo
            ? (e.inscricoesAbertas
                  ? 'Inscrições abertas'
                  : 'Inscrições encerradas')
            : 'Só profissionais efetivos podem se inscrever',
        icone: Icons.how_to_vote_rounded,
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: s.vinculo.efetivo && e.inscricoesAbertas
                ? () => _avisar(context, n.inscrever(ano) ?? 'Inscrição feita')
                : null,
            child: const Text('Inscrever-me'),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Inscrição $ano — ${i.cargo}',
          subtitulo: 'Feita em ${fmtData(i.em)}',
          icone: Icons.how_to_vote_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EtiquetaGestao(
                i.status.rotulo,
                cor: i.status == StatusInscricao.indeferido
                    ? CorGestao.danger
                    : CorGestao.primary,
              ),
              const SizedBox(height: 8),
              if (i.status == StatusInscricao.inscrito)
                const Text('Aguardando a análise da unidade escolar.')
              else
                _Pontuacao(p: n.pontuacao(i), ajuste: i.ajusteUe),
            ],
          ),
        ),
        if (i.recurso.isNotEmpty) ...[
          const SizedBox(height: 8),
          CardGestao(
            titulo: 'Recurso',
            icone: Icons.gavel_rounded,
            child: Text(
              '${i.recurso}${i.respostaRecurso.isEmpty ? '\n\nAguardando a SME.' : '\n\nResposta da SME: ${i.respostaRecurso}'}',
            ),
          ),
        ],
        if (i.status == StatusInscricao.analisada)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: () => _avisar(
                    context,
                    n.validarPontuacao(i.id) ?? 'Pontuação validada',
                  ),
                  child: const Text('Concordo com a pontuação'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final t = await _texto(
                      context,
                      'Recurso',
                      'O que está errado na contagem? *',
                    );
                    if (t != null && context.mounted) {
                      _avisar(
                        context,
                        n.recorrer(i.id, t) ?? 'Recurso enviado à SME',
                      );
                    }
                  },
                  child: const Text('Entrar com recurso'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ── gestão das inscrições e recursos (668, 671) ──────────────────────────

class _Inscricoes extends ConsumerWidget {
  const _Inscricoes({required this.ano});
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(atribuicaoProvider);
    final n = ref.read(atribuicaoProvider.notifier);
    final f = ref.watch(frequenciaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final lista = [
      for (final i in e.inscricoes)
        if (i.ano == ano && (u.daRede || i.escolaId == u.escolaId)) i,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (u.secretarioEducacao)
          Wrap(
            spacing: 12,
            children: [
              FilterChip(
                label: const Text('Inscrições abertas'),
                selected: e.inscricoesAbertas,
                onSelected: (v) => n.periodos(inscricoes: v),
              ),
              FilterChip(
                label: const Text('Recursos abertos'),
                selected: e.recursosAbertos,
                onSelected: (v) => n.periodos(recursos: v),
              ),
            ],
          ),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma inscrição',
            icone: Icons.how_to_vote_outlined,
          ),
        for (final i in lista)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: CardGestao(
              titulo: f.servidor(i.servidorId)?.nome ?? i.servidorId,
              subtitulo:
                  '${escolaPorId(escolas, i.escolaId)?.nome ?? ''} · ${i.cargo} · ${_d2(n.total(i))} pontos',
              icone: Icons.person_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: EtiquetaGestao(
                      i.status.rotulo,
                      cor: i.status == StatusInscricao.recurso
                          ? CorGestao.warning
                          : CorGestao.primary,
                    ),
                  ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Contagem de pontos'),
                    children: [
                      _Pontuacao(p: n.pontuacao(i), ajuste: i.ajusteUe),
                    ],
                  ),
                  if (i.recurso.isNotEmpty)
                    Text(
                      'Recurso: ${i.recurso}${i.respostaRecurso.isEmpty ? '' : '\nResposta: ${i.respostaRecurso}'}',
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (!u.daRede && i.status == StatusInscricao.inscrito)
                        FilledButton(
                          onPressed: () => _avisar(
                            context,
                            n.analisar(i.id) ?? 'Pontuação analisada',
                          ),
                          child: const Text('Confirmar análise'),
                        ),
                      if (u.secretarioEducacao &&
                          i.status == StatusInscricao.recurso) ...[
                        FilledButton.tonal(
                          onPressed: () async {
                            final t = await _texto(
                              context,
                              'Deferir recurso',
                              'Observação *',
                            );
                            if (t != null && context.mounted) {
                              _avisar(
                                context,
                                n.julgar(i.id, true, t) ?? 'Recurso deferido',
                              );
                            }
                          },
                          child: const Text('Deferir'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final t = await _texto(
                              context,
                              'Indeferir recurso',
                              'Observação *',
                            );
                            if (t != null && context.mounted) {
                              _avisar(
                                context,
                                n.julgar(i.id, false, t) ??
                                    'Recurso indeferido',
                              );
                            }
                          },
                          child: const Text('Indeferir'),
                        ),
                      ],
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

// ── classificação (670) ──────────────────────────────────────────────────

class _Classificacao extends ConsumerWidget {
  const _Classificacao({required this.escolaId, required this.ano});
  final String escolaId;
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(atribuicaoProvider);
    final n = ref.read(atribuicaoProvider.notifier);
    final f = ref.watch(frequenciaProvider);
    final escola =
        escolaPorId(ref.watch(escolasRedeProvider), escolaId)?.nome ?? '';
    final cl = n.classificacao(escolaId, ano);
    final linhas = [
      for (final (k, i) in cl.indexed)
        () {
          final p = n.pontuacao(i);
          final s = f.servidor(i.servidorId)!;
          return [
            '${k + 1}º',
            s.nome,
            fmtData(s.inicioContrato),
            '${p.diasFuncao}',
            '${p.diasCargo + p.diasAnterior}',
            '${p.diasUe}',
            _d3(p.titulos),
            _d2(n.total(i)),
          ];
        }(),
    ];
    const cols = [
      'Ordem',
      'Profissional',
      'Início do contrato',
      'Função (dias)',
      'Cargo atual + anterior',
      'UE (dias)',
      'Títulos',
      'Total',
    ];
    return CardGestao(
      titulo: 'Classificação — $escola · $ano',
      subtitulo: 'Por cargo, em ordem de pontos (empate: mais tempo no cargo)',
      acao: _exportar(
        'Classificação da unidade escolar — $escola',
        cols,
        linhas,
      ),
      padding: const EdgeInsets.all(12),
      child: linhas.isEmpty
          ? const Text('Nenhuma inscrição analisada nesta unidade.')
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [for (final c in cols) DataColumn(label: Text(c))],
                rows: [
                  for (final l in linhas)
                    DataRow(cells: [for (final v in l) DataCell(Text(v))]),
                ],
              ),
            ),
    );
  }
}

// ── classes disponíveis e atribuição (673, 675 a 679) ────────────────────

class _Classes extends ConsumerWidget {
  const _Classes({required this.escolaId, required this.ano});
  final String escolaId;
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(atribuicaoProvider);
    final n = ref.read(atribuicaoProvider.notifier);
    final f = ref.watch(frequenciaProvider);
    final turmas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == escolaId) t,
    ];
    final vagas = [
      for (final v in e.vagas)
        if (v.escolaId == escolaId && v.ano == ano) v,
    ];
    String nomeTurma(String id) =>
        turmas.where((t) => t.id == id).firstOrNull?.nome ?? id;
    final livres = [
      for (final v in vagas)
        if (v.atribuidaA == null) [nomeTurma(v.turmaId), v.tipo.rotulo],
    ];
    final atribuidas = [
      for (final v in vagas)
        if (v.atribuidaA != null)
          [
            nomeTurma(v.turmaId),
            v.tipo.rotulo,
            f.servidor(v.atribuidaA!)?.nome ?? '',
            fmtData(v.atribuidaEm!),
          ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: turmas.isEmpty
                  ? null
                  : () => _nova(context, ref, turmas),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Cadastrar classe disponível'),
            ),
            _exportar('Classes disponíveis', const ['Turma', 'Tipo'], livres),
            _exportar('Classes atribuídas', const [
              'Turma',
              'Tipo',
              'Profissional',
              'Data',
            ], atribuidas),
          ],
        ),
        const SizedBox(height: 8),
        if (vagas.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma classe cadastrada como vaga',
            icone: Icons.class_outlined,
          ),
        for (final v in vagas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              v.atribuidaA == null
                  ? Icons.event_seat_outlined
                  : Icons.how_to_reg_rounded,
              color: v.atribuidaA == null
                  ? CorGestao.warning
                  : CorGestao.success,
            ),
            title: Text('${nomeTurma(v.turmaId)} · ${v.tipo.rotulo}'),
            subtitle: Text(
              v.atribuidaA == null
                  ? 'Disponível'
                  : 'Atribuída a ${f.servidor(v.atribuidaA!)?.nome} em ${fmtData(v.atribuidaEm!)} — lotação gerada',
            ),
            trailing: v.atribuidaA != null
                ? null
                : TextButton(
                    onPressed: () async {
                      final candidatos = switch (v.tipo) {
                        TipoVaga.efetivos => [
                          for (final i in n.classificacao(escolaId, ano))
                            if (!e.vagas.any(
                              (x) =>
                                  x.atribuidaA == i.servidorId && x.ano == ano,
                            ))
                              f.servidor(i.servidorId)!,
                        ],
                        TipoVaga.contratados => [
                          for (final s in f.servidores)
                            if (s.vinculo == Vinculo.contratado &&
                                s.professorId != null)
                              s,
                        ],
                        TipoVaga.ingressantes => [
                          for (final s in f.servidores)
                            if (s.professorId != null &&
                                s.inicioContrato.year >= ano - 1)
                              s,
                        ],
                      };
                      if (candidatos.isEmpty) {
                        _avisar(context, 'Não há candidatos para esta vaga');
                        return;
                      }
                      final s = await showDialog<Servidor>(
                        context: context,
                        builder: (ctx) => SimpleDialog(
                          title: Text(
                            v.tipo == TipoVaga.efetivos
                                ? 'Atribuir pela classificação'
                                : 'Atribuir',
                          ),
                          children: [
                            for (final (k, s) in candidatos.indexed)
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(ctx, s),
                                child: Text(
                                  '${v.tipo == TipoVaga.efetivos ? '${k + 1}º · ' : ''}${s.nome}',
                                ),
                              ),
                          ],
                        ),
                      );
                      if (s != null && context.mounted) {
                        _avisar(
                          context,
                          n.atribuir(v.id, s.id) ??
                              'Atribuída — ${s.nome} lotado(a) na turma',
                        );
                      }
                    },
                    child: const Text('Atribuir'),
                  ),
          ),
      ],
    );
  }

  Future<void> _nova(
    BuildContext context,
    WidgetRef ref,
    List<TurmaEscolar> turmas,
  ) async {
    var turma = turmas.first.id;
    var tipo = TipoVaga.efetivos;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Classe disponível para atribuição'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: turma,
                  decoration: const InputDecoration(labelText: 'Turma'),
                  items: [
                    for (final t in turmas)
                      DropdownMenuItem(value: t.id, child: Text(t.nome)),
                  ],
                  onChanged: (v) => set(() => turma = v ?? turma),
                ),
                DropdownButtonFormField<TipoVaga>(
                  isExpanded: true,
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Para'),
                  items: [
                    for (final t in TipoVaga.values)
                      DropdownMenuItem(value: t, child: Text(t.rotulo)),
                  ],
                  onChanged: (v) => set(() => tipo = v ?? tipo),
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
              child: const Text('Cadastrar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      _avisar(
        context,
        ref
                .read(atribuicaoProvider.notifier)
                .abrirVaga(escolaId, turma, tipo, ano) ??
            'Classe cadastrada como vaga',
      );
    }
  }
}

// ── cursos e certificados (681 a 687) ────────────────────────────────────

class _Certificados extends ConsumerStatefulWidget {
  const _Certificados({required this.meus});
  final bool meus;

  @override
  ConsumerState<_Certificados> createState() => _CertificadosState();
}

class _CertificadosState extends ConsumerState<_Certificados> {
  String _busca = '';
  StatusCertificado? _status;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(atribuicaoProvider);
    final f = ref.watch(frequenciaProvider);
    final n = ref.read(atribuicaoProvider.notifier);
    final eu = f.servidores
        .where((s) => s.professorId == u.professorId)
        .firstOrNull;
    final lista = [
      for (final c in e.certificados)
        if ((!widget.meus || c.servidorId == eu?.id) &&
            (u.daRede ||
                widget.meus ||
                f.servidor(c.servidorId)?.escolaId == u.escolaId) &&
            (_status == null ||
                (u.daRede ? c.statusSme : c.statusUe) == _status) &&
            ('${c.curso} ${f.servidor(c.servidorId)?.nome ?? ''} ${c.ies}'
                .toLowerCase()
                .contains(_busca.toLowerCase())))
          c,
    ];
    final linhas = [
      for (final c in lista)
        () {
          final s = f.servidor(c.servidorId);
          return [
            s?.nome ?? '',
            s?.cargo ?? '',
            escolaPorId(
                  ref.read(escolasRedeProvider),
                  s?.escolaId ?? '',
                )?.nome ??
                '',
            c.curso,
            '${c.cargaHoraria}',
            fmtData(c.fim),
          ];
        }(),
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
              width: 240,
              child: TextField(
                onChanged: (v) => setState(() => _busca = v),
                decoration: const InputDecoration(
                  hintText: 'Curso, servidor ou IES',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<StatusCertificado?>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos')),
                  for (final s in StatusCertificado.values)
                    DropdownMenuItem(value: s, child: Text(s.rotulo)),
                ],
                onChanged: (v) => setState(() => _status = v),
              ),
            ),
            if (widget.meus && eu != null)
              FilledButton.icon(
                onPressed: () => _novo(context, eu.id),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Enviar certificado'),
              ),
            _exportar('Certificados cadastrados', const [
              'Profissional',
              'Cargo',
              'Sede do cargo',
              'Curso',
              'Carga horária',
              'Data fim',
            ], linhas),
          ],
        ),
        const SizedBox(height: 8),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum certificado',
            icone: Icons.workspace_premium_outlined,
          ),
        for (final c in lista)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.workspace_premium_rounded),
            title: Text('${c.curso} · ${c.tipo.rotulo}'),
            subtitle: Text(
              '${widget.meus ? '' : '${f.servidor(c.servidorId)?.nome} · '}${c.ies} · ${c.cargaHoraria} h · ${fmtData(c.inicio)}–${fmtData(c.fim)}${c.areaEducacao ? ' · educação' : ''}\n'
              'Escola: ${c.statusUe.rotulo} · SME: ${c.statusSme.rotulo}${c.homologadoPor == null ? '' : ' por ${c.homologadoPor} em ${fmtData(c.homologadoEm!)}'}${c.progressao == null ? '' : ' · progressão: ${c.progressao}'}${c.observacao.isEmpty ? '' : ' · ${c.observacao}'}',
            ),
            isThreeLine: true,
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Ver anexo',
                  onPressed: () => c.anexo == null
                      ? _avisar(context, 'Anexo de exemplo: ${c.anexoNome}')
                      : abrirArquivo(
                          c.anexo!,
                          c.anexoNome.endsWith('.pdf')
                              ? 'application/pdf'
                              : 'image/*',
                        ),
                  icon: const Icon(Icons.attach_file_rounded),
                ),
                if (!widget.meus &&
                    (u.daRede ? c.statusSme : c.statusUe) ==
                        StatusCertificado.enviado) ...[
                  IconButton(
                    tooltip: 'Homologar',
                    onPressed: () async {
                      String? prog;
                      if (u.daRede) {
                        prog = await _texto(
                          context,
                          'Progressão funcional',
                          'Tipo de progressão (deixe em branco se não usado)',
                        );
                      }
                      if (context.mounted) {
                        _avisar(
                          context,
                          n.decidirCertificado(
                                c.id,
                                true,
                                progressao: (prog ?? '').isEmpty ? null : prog,
                              ) ??
                              'Homologado',
                        );
                      }
                    },
                    icon: const Icon(
                      Icons.check_circle_outline,
                      color: CorGestao.success,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Recusar',
                    onPressed: () async {
                      final t = await _texto(
                        context,
                        'Recusar certificado',
                        'Motivo *',
                      );
                      if (t != null && context.mounted) {
                        _avisar(
                          context,
                          n.decidirCertificado(c.id, false, observacao: t) ??
                              'Recusado',
                        );
                      }
                    },
                    icon: const Icon(
                      Icons.cancel_outlined,
                      color: CorGestao.danger,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _novo(BuildContext context, String servidorId) async {
    final curso = TextEditingController(),
        ies = TextEditingController(),
        ch = TextEditingController();
    var tipo = TipoFormacao.extensao;
    var area = true;
    var ini = DateTime.now().subtract(const Duration(days: 60)),
        fim = DateTime.now();
    String? nomeArq;
    List<int>? bytes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Certificado'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: curso,
                    decoration: const InputDecoration(
                      labelText: 'Nome do curso *',
                    ),
                  ),
                  TextField(
                    controller: ies,
                    decoration: const InputDecoration(
                      labelText: 'Instituição (IES) *',
                    ),
                  ),
                  TextField(
                    controller: ch,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Carga horária *',
                    ),
                  ),
                  DropdownButtonFormField<TipoFormacao>(
                    isExpanded: true,
                    initialValue: tipo,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de formação',
                    ),
                    items: [
                      for (final t in TipoFormacao.values)
                        DropdownMenuItem(value: t, child: Text(t.rotulo)),
                    ],
                    onChanged: (v) => set(() => tipo = v ?? tipo),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: ini,
                              firstDate: DateTime(1990),
                              lastDate: DateTime.now(),
                            );
                            if (d != null) set(() => ini = d);
                          },
                          child: Text('Início ${fmtData(ini)}'),
                        ),
                      ),
                      Expanded(
                        child: TextButton(
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: fim,
                              firstDate: DateTime(1990),
                              lastDate: DateTime.now(),
                            );
                            if (d != null) set(() => fim = d);
                          },
                          child: Text('Fim ${fmtData(fim)}'),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Na área da Educação'),
                    value: area,
                    onChanged: (v) => set(() => area = v),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final fs = await FilePicker.pickFiles(
                        dialogTitle: 'Certificado',
                      );
                      if (fs.isNotEmpty) {
                        final b = await fs.first.readAsBytes();
                        set(() {
                          nomeArq = fs.first.name;
                          bytes = b;
                        });
                      }
                    },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(nomeArq ?? 'Anexar documento'),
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
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final r = ref
        .read(atribuicaoProvider.notifier)
        .enviarCertificado(
          Certificado(
            id: 'cert-${DateTime.now().microsecondsSinceEpoch}',
            servidorId: servidorId,
            curso: curso.text.trim(),
            ies: ies.text.trim(),
            cargaHoraria: int.tryParse(ch.text) ?? 0,
            tipo: tipo,
            inicio: ini,
            fim: fim,
            areaEducacao: area,
            anexoNome: nomeArq ?? '',
            anexo: bytes == null ? null : Uint8List.fromList(bytes!),
          ),
        );
    _avisar(context, r ?? 'Certificado enviado para validação da escola');
  }
}

// ── funcionários e prontuário funcional (680, 688 a 691) ─────────────────

class _Funcionarios extends ConsumerStatefulWidget {
  const _Funcionarios({this.escolaId});
  final String? escolaId;

  @override
  ConsumerState<_Funcionarios> createState() => _FuncionariosState();
}

class _FuncionariosState extends ConsumerState<_Funcionarios> {
  String? _cargo, _vinculo, _unidade, _situacao, _baixa, _sede;
  int? _anoContrato;

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(frequenciaProvider);
    final e = ref.watch(atribuicaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final base = [
      for (final s in f.servidores)
        if (widget.escolaId == null || s.escolaId == widget.escolaId) s,
    ];
    final lista = [
      for (final s in base)
        if ((_cargo == null || s.cargo == _cargo) &&
            (_vinculo == null || s.vinculo.name == _vinculo) &&
            (_unidade == null || s.escolaId == _unidade) &&
            (_situacao == null || s.situacao == _situacao) &&
            (_anoContrato == null || s.inicioContrato.year == _anoContrato) &&
            (_baixa == null || e.fichas[s.id]?.motivoBaixa == _baixa) &&
            (_sede == null || e.fichas[s.id]?.sede == _sede))
          s,
    ]..sort((a, b) => a.nome.compareTo(b.nome));
    Widget filtro<T>(
      String rot,
      T? v,
      List<(T, String)> ops,
      ValueChanged<T?> m, {
      double w = 200,
    }) => SizedBox(
      width: w,
      child: DropdownButtonFormField<T?>(
        isExpanded: true,
        initialValue: v,
        decoration: InputDecoration(labelText: rot),
        items: [
          DropdownMenuItem<T?>(value: null, child: const Text('Todos')),
          for (final (x, r) in ops)
            DropdownMenuItem<T?>(
              value: x,
              child: Text(r, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (x) => setState(() => m(x)),
      ),
    );
    final linhas = [
      for (final s in lista)
        [
          s.matricula,
          s.nome,
          s.cargo,
          s.funcao,
          s.vinculo.sigla,
          escolaPorId(escolas, s.escolaId)?.nome ?? '',
          s.situacao,
          fmtData(s.inicioContrato),
          e.fichas[s.id]?.sede ?? '',
          e.fichas[s.id]?.motivoBaixa ?? '',
        ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            filtro('Cargo', _cargo, [
              for (final c in {for (final s in base) s.cargo}) (c, c),
            ], (x) => _cargo = x),
            filtro(
              'Vínculo',
              _vinculo,
              [for (final v in Vinculo.values) (v.name, v.sigla)],
              (x) => _vinculo = x,
              w: 150,
            ),
            if (widget.escolaId == null)
              filtro(
                'Unidade de trabalho',
                _unidade,
                [for (final x in escolas) (x.id, x.nome)],
                (x) => _unidade = x,
                w: 260,
              ),
            filtro(
              'Situação funcional',
              _situacao,
              [
                for (final c in {for (final s in base) s.situacao}) (c, c),
              ],
              (x) => _situacao = x,
              w: 170,
            ),
            filtro(
              'Ano de contrato',
              _anoContrato,
              [
                for (final a in ({
                  for (final s in base) s.inicioContrato.year,
                }.toList()..sort()))
                  (a, '$a'),
              ],
              (x) => _anoContrato = x,
              w: 150,
            ),
            filtro(
              'Motivo de baixa',
              _baixa,
              [
                for (final m in {
                  for (final s in base)
                    if ((e.fichas[s.id]?.motivoBaixa ?? '').isNotEmpty)
                      e.fichas[s.id]!.motivoBaixa,
                })
                  (m, m),
              ],
              (x) => _baixa = x,
              w: 190,
            ),
            filtro(
              'Sede do cargo',
              _sede,
              [
                for (final m in {
                  for (final s in base)
                    if ((e.fichas[s.id]?.sede ?? '').isNotEmpty)
                      e.fichas[s.id]!.sede,
                })
                  (m, m),
              ],
              (x) => _sede = x,
              w: 220,
            ),
            _exportar('Funcionários', const [
              'Matrícula',
              'Nome',
              'Cargo',
              'Função',
              'Vínculo',
              'Unidade',
              'Situação',
              'Início',
              'Sede do cargo',
              'Motivo de baixa',
            ], linhas),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${lista.length} funcionário(s)',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        for (final s in lista)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AvatarIniciais(s.nome),
            title: Text(s.nome),
            subtitle: Text(
              '${s.matricula} · ${s.cargo} · ${s.vinculo.sigla} · ${escolaPorId(escolas, s.escolaId)?.nome ?? ''}${(e.fichas[s.id]?.documentos.length ?? 0) > 0 ? ' · ${e.fichas[s.id]!.documentos.length} documento(s)' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _prontuario(context, s),
          ),
      ],
    );
  }

  Future<void> _prontuario(BuildContext context, Servidor s) async {
    final ficha =
        ref.read(atribuicaoProvider).fichas[s.id] ?? const FichaFuncional();
    final c = {
      for (final MapEntry(key: k, value: v) in ficha.campos.entries)
        k: TextEditingController(text: v),
    };
    var docs = [...ficha.documentos];
    final antes =
        ref.read(frequenciaProvider).fichas[s.id]?.tempoAnterior ?? const {};
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Prontuário — ${s.nome}'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Código funcional ${s.registro} · matrícula ${s.matricula} · CPF ${s.cpf} · nascimento ${s.nascimento.isEmpty ? '—' : s.nascimento}\n'
                    'Cargo ${s.cargo} · lotação ${escolaPorId(ref.read(escolasRedeProvider), s.escolaId)?.nome ?? ''} · tempo anterior (Ficha 100): ${antes.isEmpty ? '—' : antes.entries.map((x) => '${x.key} ${x.value} dias').join(', ')}',
                  ),
                  const SizedBox(height: 8),
                  for (final MapEntry(key: k, value: t) in c.entries)
                    TextField(
                      controller: t,
                      decoration: InputDecoration(labelText: k, isDense: true),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Prontuário digital (${docs.length} documento(s))',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final fs = await FilePicker.pickFiles(
                            dialogTitle: 'Documento do prontuário',
                          );
                          if (fs.isEmpty) return;
                          final b = await fs.first.readAsBytes();
                          set(
                            () => docs = [
                              ...docs,
                              (fs.first.name, DateTime.now(), b),
                            ],
                          );
                        },
                        icon: const Icon(Icons.attach_file_rounded, size: 18),
                        label: const Text('Anexar'),
                      ),
                    ],
                  ),
                  for (final (nome, data, _) in docs)
                    Text('• $nome — ${fmtData(data)}'),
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
                ref
                    .read(atribuicaoProvider.notifier)
                    .salvarFicha(
                      s.id,
                      ficha.comCampos({
                        for (final MapEntry(key: k, value: t) in c.entries)
                          k: t.text.trim(),
                      }, documentos: docs),
                    );
                Navigator.pop(ctx);
                _avisar(context, 'Prontuário salvo');
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── ficha da escola e afastados (709, 711, 713) ──────────────────────────

class _FichaEscola extends ConsumerWidget {
  const _FichaEscola({required this.escolaId});
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = escolaPorId(ref.watch(escolasRedeProvider), escolaId);
    final turmas = ref
        .watch(turmasRedeProvider)
        .where((t) => t.escolaId == escolaId)
        .length;
    final s = [
      for (final x in ref.watch(frequenciaProvider).servidores)
        if (x.escolaId == escolaId) x,
    ];
    final porFuncao = <String, int>{};
    for (final x in s) {
      porFuncao.update(
        '${x.cargo} · ${x.situacao}',
        (v) => v + 1,
        ifAbsent: () => 1,
      );
    }
    if (e == null) return const SizedBox.shrink();
    return CardGestao(
      titulo: e.nome,
      subtitulo: '${e.endereco} — ${e.bairro} · Inep ${e.codigoInep}',
      icone: Icons.apartment_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Classes: $turmas · Funcionários: ${s.length}'),
          Text('Direção: ${e.diretor.isEmpty ? '—' : e.diretor}'),
          Text(
            'Coordenação: ${[for (final x in s)
              if (x.funcao.toLowerCase().contains('coordena')) x.nome].join(', ').ifEmpty('Coordenação pedagógica (login coord)')}',
          ),
          const SizedBox(height: 8),
          const Text(
            'Funcionários por função e situação funcional',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final MapEntry(key: k, value: v) in porFuncao.entries)
            Text('• $k: $v'),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String alt) => isEmpty ? alt : this;
}

class _Afastados extends ConsumerWidget {
  const _Afastados({this.escolaId, required this.ano});
  final String? escolaId;
  final int ano;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(frequenciaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    List<List<String>> linhas(bool docentes) => [
      for (final (sid, sigla, ini, fim) in [
        for (final p in f.prolongadas) (p.servidorId, p.sigla, p.inicio, p.fim),
        for (final l in f.lancamentos)
          if (l.fim.difference(l.inicio).inDays >= 2)
            (l.servidorId, l.sigla, l.inicio, l.fim),
      ])
        if (f.servidor(sid) case final s?)
          if ((s.professorId != null) == docentes &&
              (escolaId == null || s.escolaId == escolaId) &&
              (ini.year == ano || fim.year == ano))
            [
              s.nome,
              escolaPorId(escolas, s.escolaId)?.nome ?? '',
              fmtData(ini),
              fmtData(fim),
              f.tipo(sigla)?.nome ?? sigla,
            ],
    ];
    const cols = ['Funcionário', 'Unidade', 'Início', 'Fim', 'Motivo'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (titulo, l) in [
          ('Docentes afastados', linhas(true)),
          ('Não docentes afastados', linhas(false)),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CardGestao(
              titulo: titulo,
              subtitulo:
                  '$ano · afastamentos de 3 dias ou mais e ausências prolongadas (frequência)',
              acao: _exportar('$titulo $ano', cols, l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (l.isEmpty) const Text('Nenhum.'),
                  for (final x in l.take(12)) Text(x.join(' · ')),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
