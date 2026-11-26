import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/supervisao_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _h(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Color _corStatus(String s) => s == 'Concluído'
    ? CorGestao.success
    : s.startsWith('Recusado')
    ? CorGestao.danger
    : s == 'Não preenchido'
    ? CorGestao.textSecondary
    : CorGestao.warning;

Future<String?> _justificativa(BuildContext context) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Recusar'),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: c,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Justificativa *'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Recusar'),
        ),
      ],
    ),
  );
  return ok == true ? c.text : null;
}

/// Linha das etapas em cascata, com aprovar/recusar na etapa da vez.
class _Etapas extends StatelessWidget {
  const _Etapas({required this.etapas, required this.aoDecidir});
  final List<EtapaValidacao> etapas;
  final Future<void> Function(bool aprovar)? aoDecidir;

  @override
  Widget build(BuildContext context) {
    final vez = etapaDaVez(etapas);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, e) in etapas.indexed)
              EtiquetaGestao(
                '${i + 1}. ${e.papel}: ${e.situacao.rotulo}',
                cor: e.situacao == SituacaoEtapa.aprovado
                    ? CorGestao.success
                    : e.situacao == SituacaoEtapa.recusado
                    ? CorGestao.danger
                    : i == vez
                    ? CorGestao.warning
                    : CorGestao.textSecondary,
              ),
          ],
        ),
        for (final e in etapas)
          if (e.registrada)
            Text(
              '${e.papel}: ${e.situacao.rotulo.toLowerCase()} por ${e.por} em ${_h(e.em!)}${e.justificativa.isEmpty ? '' : ' — ${e.justificativa}'}',
              style: const TextStyle(
                fontSize: 12,
                color: CorGestao.textSecondary,
              ),
            ),
        if (aoDecidir != null && vez != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => aoDecidir!(true),
                  child: Text('Aprovar (${etapas[vez].papel.toLowerCase()})'),
                ),
                OutlinedButton(
                  onPressed: () => aoDecidir!(false),
                  child: const Text('Recusar'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class SupervisaoScreen extends ConsumerWidget {
  const SupervisaoScreen({super.key, this.aba});
  final String? aba;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(supervisaoProvider);
    final List<(String, String, IconData)> abas;
    final String subtitulo;
    if (u.ehProfessor) {
      if (!ref.watch(acessoSupervisaoProfessorProvider)) {
        return const PaginaGestao(
          titulo: 'Supervisão escolar',
          children: [
            VazioGestao(
              titulo: 'Sem acesso',
              texto: 'O acesso abre quando um supervisor cria um termo de visita em seu nome.',
              icone: Icons.lock_outline_rounded,
            ),
          ],
        );
      }
      abas = const [
        ('termos', 'Meus termos de visita', Icons.assignment_outlined),
      ];
      subtitulo = 'Termos de visita em seu nome';
    } else if (u.supervisorId != null) {
      if (!e.supervisorTemAcesso(u.supervisorId!)) {
        return const PaginaGestao(
          titulo: 'Supervisão escolar',
          children: [
            VazioGestao(
              titulo: 'Sem escolas vinculadas',
              texto: 'A supervisão geral ainda não vinculou escolas a você.',
              icone: Icons.lock_outline_rounded,
            ),
          ],
        );
      }
      abas = const [
        ('escolas', 'Minhas escolas', Icons.school_outlined),
        ('termos', 'Termos de visita', Icons.assignment_outlined),
      ];
      subtitulo = 'Escolas acompanhadas, checklists e termos de visita';
    } else if (u.daRede) {
      abas = const [
        ('escolas', 'Escolas', Icons.school_outlined),
        ('termos', 'Termos de visita', Icons.assignment_outlined),
        ('supervisores', 'Supervisores', Icons.badge_outlined),
        ('templates', 'Templates', Icons.view_list_outlined),
        ('auditoria', 'Auditoria', Icons.policy_outlined),
      ];
      subtitulo = 'Supervisão geral: configuração e acompanhamento da rede';
    } else {
      abas = const [
        ('checklist', 'Checklist de documentação', Icons.fact_check_outlined),
        ('termos', 'Termos de visita', Icons.assignment_outlined),
      ];
      subtitulo =
          'Você entra como ${u.ehCoordenacao ? 'coordenador(a)' : 'diretor(a)'} da unidade';
    }
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Supervisão escolar',
      subtitulo: subtitulo,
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
                          context.replace('/supervisao?aba=${x.$1}'),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'escolas' => const _Escolas(),
          'supervisores' => const _Supervisores(),
          'templates' => const _Templates(),
          'auditoria' => const _Auditoria(),
          'checklist' => _ChecklistEscola(escolaId: u.escolaId ?? ''),
          _ => const _Termos(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── escolas com status consolidado (1343, 1348) ──────────────────────────

class _Escolas extends ConsumerWidget {
  const _Escolas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(supervisaoProvider);
    final ano = ref.watch(hojeGestaoProvider).year;
    final tpl = e.template(ano);
    final escolas = [
      for (final x in ref.watch(escolasRedeProvider))
        if (u.supervisorId == null ||
            e.escolasDo(u.supervisorId!).contains(x.id))
          x,
    ];
    return Column(
      children: [
        for (final x in escolas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: x.nome,
              subtitulo: [
                for (final s in supervisoresDemo)
                  if (e.escolasDo(s.id).contains(x.id))
                    'Supervisor(a): ${s.nome}',
              ].join(' · '),
              icone: Icons.school_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final t in tpl?.checklists ?? const <TipoChecklist>[])
                    () {
                      final c = e.checklist(x.id, ano, t.id);
                      final st = statusEtapas(
                        c?.etapas ?? const [],
                        preenchido:
                            c != null && c.respostas.length >= t.itens.length,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(t.nome)),
                                EtiquetaGestao(st, cor: _corStatus(st)),
                              ],
                            ),
                            if (c != null &&
                                u.supervisorId != null &&
                                etapaDaVez(c.etapas) == 2)
                              _Etapas(
                                etapas: c.etapas,
                                aoDecidir: (ok) async {
                                  final j = ok
                                      ? ''
                                      : await _justificativa(context);
                                  if (j == null || !context.mounted) return;
                                  _avisar(
                                    context,
                                    ref
                                            .read(supervisaoProvider.notifier)
                                            .validarChecklist(
                                              c.id,
                                              ok,
                                              justificativa: j,
                                            ) ??
                                        'Registrado',
                                  );
                                },
                              ),
                          ],
                        ),
                      );
                    }(),
                  Text(
                    '${e.termos.where((t) => t.escolaId == x.id).length} termo(s) de visita · ${e.termos.where((t) => t.escolaId == x.id && t.concluido).length} concluído(s)',
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── vínculos (1340 a 1342) ───────────────────────────────────────────────

class _Supervisores extends ConsumerWidget {
  const _Supervisores();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(supervisaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    return Column(
      children: [
        for (final s in supervisoresDemo)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CardGestao(
              titulo: s.nome,
              subtitulo:
                  '${emailSupervisorDemo(s.id)} · ${e.supervisorTemAcesso(s.id) ? 'acesso liberado' : 'sem acesso (nenhuma escola)'}',
              icone: Icons.badge_rounded,
              corIcone: e.supervisorTemAcesso(s.id)
                  ? CorGestao.success
                  : CorGestao.textSecondary,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final x in escolas)
                    FilterChip(
                      label: Text(x.nome, overflow: TextOverflow.ellipsis),
                      selected: e.escolasDo(s.id).contains(x.id),
                      onSelected: (v) => ref
                          .read(supervisaoProvider.notifier)
                          .vincular(s.id, x.id, v),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── templates (1335 a 1339) ──────────────────────────────────────────────

class _Templates extends ConsumerStatefulWidget {
  const _Templates();

  @override
  ConsumerState<_Templates> createState() => _TemplatesState();
}

class _TemplatesState extends ConsumerState<_Templates> {
  late int _ano = ref.read(hojeGestaoProvider).year;

  Future<String?> _pedir(String rotulo) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
    return ok == true && c.text.trim().isNotEmpty ? c.text.trim() : null;
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(supervisaoProvider);
    final n = ref.read(supervisaoProvider.notifier);
    final hoje = ref.watch(hojeGestaoProvider).year;
    final t = e.template(_ano);
    void r(String? erro) => _avisar(context, erro ?? 'Template atualizado');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var a = hoje - 1; a <= hoje + 1; a++)
              ChoiceChip(
                label: Text('$a'),
                selected: a == _ano,
                onSelected: (_) => setState(() => _ano = a),
              ),
            if (t == null)
              FilledButton.icon(
                onPressed: () => n.templateDoAno(_ano),
                icon: const Icon(Icons.copy_all_rounded, size: 18),
                label: const Text('Criar (clona o ano anterior)'),
              )
            else ...[
              EtiquetaGestao(
                t.publicado ? 'Publicado — bloqueado para edição' : 'Rascunho',
                cor: t.publicado ? CorGestao.success : CorGestao.warning,
              ),
              if (t.clonadoDe != null)
                Text(
                  'clonado de ${t.clonadoDe}',
                  style: const TextStyle(color: CorGestao.textSecondary),
                ),
              if (!t.publicado)
                FilledButton(
                  onPressed: () => r(n.publicar(_ano)),
                  child: const Text('Publicar'),
                ),
            ],
          ],
        ),
        if (t != null) ...[
          TituloSecao(
            'Tipos de checklist',
            acao: t.publicado
                ? null
                : TextButton.icon(
                    onPressed: () async {
                      final nome = await _pedir('Nome do tipo *');
                      if (nome != null) {
                        r(
                          n.editarTemplate(
                            _ano,
                            (x) => x.copiar(
                              checklists: [
                                ...x.checklists,
                                TipoChecklist(
                                  'tc-${DateTime.now().microsecondsSinceEpoch}',
                                  nome,
                                  const [],
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tipo'),
                  ),
          ),
          for (final c in t.checklists)
            CardGestao(
              titulo: c.nome,
              subtitulo: '${c.itens.length} itens',
              acao: t.publicado
                  ? null
                  : IconButton(
                      tooltip: 'Novo item',
                      onPressed: () async {
                        final it = await _pedir('Item *');
                        if (it != null) {
                          r(
                            n.editarTemplate(
                              _ano,
                              (x) => x.copiar(
                                checklists: [
                                  for (final k in x.checklists)
                                    k.id == c.id
                                        ? TipoChecklist(k.id, k.nome, [
                                            ...k.itens,
                                            it,
                                          ])
                                        : k,
                                ],
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.add_rounded),
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, it) in c.itens.indexed) Text('${i + 1}. $it'),
                ],
              ),
            ),
          TituloSecao(
            'Campos do Termo de Visita',
            acao: t.publicado
                ? null
                : TextButton.icon(
                    onPressed: () => _novoCampo(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Campo'),
                  ),
          ),
          for (final c in t.camposTermo)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${c.rotulo}${c.obrigatorio ? ' *' : ''}'),
              subtitle: Text(
                '${c.tipo.rotulo}${c.opcoes.isEmpty ? '' : ': ${c.opcoes.join(', ')}'}',
              ),
            ),
          TituloSecao(
            'Itens de observação',
            acao: t.publicado
                ? null
                : TextButton.icon(
                    onPressed: () async {
                      final it = await _pedir('Item de observação *');
                      if (it != null) {
                        r(
                          n.editarTemplate(
                            _ano,
                            (x) => x.copiar(
                              itensObservacao: [...x.itensObservacao, it],
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Item'),
                  ),
          ),
          for (final (i, it) in t.itensObservacao.indexed)
            Text('${i + 1}. $it'),
        ],
      ],
    );
  }

  Future<void> _novoCampo(BuildContext context) async {
    final rot = TextEditingController(), op = TextEditingController();
    var tipo = TipoCampo.texto;
    var obrig = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Novo campo do termo'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: rot,
                  decoration: const InputDecoration(labelText: 'Rótulo *'),
                ),
                DropdownButtonFormField<TipoCampo>(
                  isExpanded: true,
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final x in TipoCampo.values)
                      DropdownMenuItem(value: x, child: Text(x.rotulo)),
                  ],
                  onChanged: (v) => set(() => tipo = v ?? tipo),
                ),
                if (tipo == TipoCampo.multipla || tipo == TipoCampo.checkbox)
                  TextField(
                    controller: op,
                    decoration: const InputDecoration(
                      labelText: 'Opções (separe por vírgula)',
                    ),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: obrig,
                  onChanged: (v) => set(() => obrig = v ?? false),
                  title: const Text('Obrigatório'),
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
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || rot.text.trim().isEmpty || !context.mounted) return;
    final campo = CampoDinamico(
      'cd-${DateTime.now().microsecondsSinceEpoch}',
      rot.text.trim(),
      tipo,
      opcoes: [
        for (final o in op.text.split(','))
          if (o.trim().isNotEmpty) o.trim(),
      ],
      obrigatorio: obrig,
    );
    _avisar(
      context,
      ref
              .read(supervisaoProvider.notifier)
              .editarTemplate(
                _ano,
                (x) => x.copiar(camposTermo: [...x.camposTermo, campo]),
              ) ??
          'Campo adicionado',
    );
  }
}

class _Auditoria extends ConsumerWidget {
  const _Auditoria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(supervisaoProvider).log.reversed.toList();
    if (l.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhuma ação registrada nesta sessão',
        icone: Icons.policy_outlined,
      );
    }
    return Column(
      children: [
        for (final x in l)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${x.acao} · ${x.alvo}'),
            subtitle: Text(
              '${_h(x.em)} · ${x.usuario}${x.justificativa.isEmpty ? '' : ' · ${x.justificativa}'}',
            ),
          ),
      ],
    );
  }
}

// ── checklist da escola (1358 a 1364) ────────────────────────────────────

class _ChecklistEscola extends ConsumerWidget {
  const _ChecklistEscola({required this.escolaId});
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(supervisaoProvider);
    final n = ref.read(supervisaoProvider.notifier);
    final ano = ref.watch(hojeGestaoProvider).year;
    final tpl = e.template(ano);
    if (tpl == null || !tpl.publicado) {
      return const VazioGestao(
        titulo: 'Checklist do ano ainda não publicado',
        icone: Icons.hourglass_empty_rounded,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          icone: Icons.badge_outlined,
          titulo: 'Seu papel: ${papelEscola(u)}',
          subtitulo:
              'Identificado pelo cargo (${u.cargo}). Qualquer resposta alterada devolve todas as validações para pendente.',
          child: const SizedBox.shrink(),
        ),
        for (final t in tpl.checklists)
          () {
            final c = e.checklist(escolaId, ano, t.id);
            final st = statusEtapas(
              c?.etapas ?? const [],
              preenchido: c != null && c.respostas.length >= t.itens.length,
            );
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CardGestao(
                titulo: t.nome,
                subtitulo:
                    '${c?.respostas.length ?? 0} de ${t.itens.length} respondidos',
                acao: EtiquetaGestao(st, cor: _corStatus(st)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, it) in t.itens.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(it),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              children: [
                                for (final r in RespostaChecklist.values)
                                  ChoiceChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(r.rotulo),
                                    selected: c?.respostas[i] == r,
                                    onSelected: (_) {
                                      final erro = n.responder(
                                        escolaId,
                                        ano,
                                        t.id,
                                        i,
                                        r,
                                      );
                                      if (erro != null) _avisar(context, erro);
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    if (c != null) ...[
                      const Divider(),
                      _Etapas(
                        etapas: c.etapas,
                        aoDecidir:
                            etapaDaVez(c.etapas) != null &&
                                etapaDaVez(c.etapas)! < 2
                            ? (ok) async {
                                final j = ok
                                    ? ''
                                    : await _justificativa(context);
                                if (j == null || !context.mounted) return;
                                _avisar(
                                  context,
                                  n.validarChecklist(
                                        c.id,
                                        ok,
                                        justificativa: j,
                                      ) ??
                                      'Registrado',
                                );
                              }
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }
}

// ── termos de visita (lista) ─────────────────────────────────────────────

class _Termos extends ConsumerWidget {
  const _Termos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(supervisaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final profs = ref.watch(professoresRedeProvider);
    final lista = [
      for (final t in e.termos)
        if (u.ehProfessor
            ? t.professorId == u.professorId
            : u.supervisorId != null
            ? t.supervisorId == u.supervisorId
            : u.daRede || t.escolaId == u.escolaId)
          t,
    ]..sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (u.supervisorId != null)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => _novo(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo termo de visita'),
            ),
          ),
        const SizedBox(height: 8),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum termo de visita',
            icone: Icons.assignment_outlined,
          ),
        for (final t in lista)
          () {
            final st = t.assinadoEm == null
                ? 'Aguardando assinatura do supervisor'
                : statusEtapas(t.etapas);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.assignment_rounded),
              title: Text(
                '${profs.where((p) => p.id == t.professorId).firstOrNull?.nome ?? t.professorId} · ${escolaPorId(escolas, t.escolaId)?.nome ?? ''}',
              ),
              subtitle: Text(
                'Criado em ${fmtData(t.criadoEm)} · ${supervisoresDemo.where((s) => s.id == t.supervisorId).firstOrNull?.nome ?? ''}',
              ),
              trailing: EtiquetaGestao(st, cor: _corStatus(st)),
              onTap: () => context.go('/supervisao/termo/${t.id}'),
            );
          }(),
      ],
    );
  }

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    final u = ref.read(usuarioGestaoProvider);
    final e = ref.read(supervisaoProvider);
    final minhas = [
      for (final x in ref.read(escolasRedeProvider))
        if (e.escolasDo(u.supervisorId!).contains(x.id)) x,
    ];
    var esc = minhas.first.id;
    String? prof;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final profs = [
            for (final p in ref.read(professoresRedeProvider))
              if (p.escolaId == esc) p,
          ];
          return AlertDialog(
            title: const Text('Novo termo de visita'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: esc,
                    decoration: const InputDecoration(labelText: 'Escola'),
                    items: [
                      for (final x in minhas)
                        DropdownMenuItem(
                          value: x.id,
                          child: Text(x.nome, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => set(() {
                      esc = v ?? esc;
                      prof = null;
                    }),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: prof,
                    decoration: const InputDecoration(
                      labelText: 'Professor(a)',
                    ),
                    items: [
                      for (final p in profs)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(p.nome, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => set(() => prof = v),
                  ),
                  if (profs.isEmpty)
                    const Text(
                      'Nenhum professor cadastrado nesta escola.',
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
                onPressed: prof == null ? null : () => Navigator.pop(ctx, true),
                child: const Text('Criar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || prof == null || !context.mounted) return;
    final r = ref
        .read(supervisaoProvider.notifier)
        .criarTermo(esc, prof!, ref.read(hojeGestaoProvider).year);
    _avisar(context, r ?? 'Termo criado — o professor já tem acesso');
    if (r == null) {
      context.go(
        '/supervisao/termo/${ref.read(supervisaoProvider).termos.last.id}',
      );
    }
  }
}

// ── termo de visita aberto (1349 a 1353, 1365 a 1373, 1382 a 1386) ───────

class TermoVisitaScreen extends ConsumerStatefulWidget {
  const TermoVisitaScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TermoVisitaScreen> createState() => _TermoVisitaState();
}

class _TermoVisitaState extends ConsumerState<TermoVisitaScreen> {
  late final TermoVisita? _ini = ref.read(supervisaoProvider).termo(widget.id);
  late final Map<String, Object?> _campos = {...?_ini?.campos};
  late final Map<int, ObservacaoItem> _obs = {...?_ini?.observacoes};
  late final _fortes = TextEditingController(text: _ini?.pontosFortes);
  late final _atencao = TextEditingController(text: _ini?.pontosAtencao);
  late final _enc = TextEditingController(text: _ini?.encaminhamentos);

  @override
  void dispose() {
    _fortes.dispose();
    _atencao.dispose();
    _enc.dispose();
    super.dispose();
  }

  bool _podeVer(UsuarioGestao u, TermoVisita t) => u.ehProfessor
      ? t.professorId == u.professorId
      : u.supervisorId != null
      ? t.supervisorId == u.supervisorId
      : u.daRede || t.escolaId == u.escolaId;

  TermoVisita _aplicar(TermoVisita t) => t.copiar(
    campos: _campos,
    observacoes: _obs,
    pontosFortes: _fortes.text.trim(),
    pontosAtencao: _atencao.text.trim(),
    encaminhamentos: _enc.text.trim(),
  );

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(supervisaoProvider);
    final n = ref.read(supervisaoProvider.notifier);
    final t = e.termo(widget.id);
    if (t == null || !_podeVer(u, t)) {
      return const PaginaGestao(
        titulo: 'Termo de visita',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Termo não encontrado ou fora do seu acesso',
            icone: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    final tpl = e.template(t.ano)!;
    final editar =
        u.supervisorId == t.supervisorId &&
        !t.algumaEtapa &&
        t.assinadoEm == null;
    final prof = ref
        .watch(professoresRedeProvider)
        .where((p) => p.id == t.professorId)
        .firstOrNull;
    final escola = escolaPorId(ref.watch(escolasRedeProvider), t.escolaId);
    return PaginaGestao(
      titulo: 'Termo de visita',
      subtitulo: '${prof?.nome ?? ''} · ${escola?.nome ?? ''} · ${t.ano}',
      voltar: true,
      children: [
        CardGestao(
          titulo: 'Validação',
          icone: Icons.verified_outlined,
          subtitulo: t.assinadoEm == null
              ? 'Aguardando a assinatura do supervisor'
              : 'Assinado pelo supervisor em ${_h(t.assinadoEm!)}',
          child: _Etapas(
            etapas: t.etapas,
            aoDecidir: t.assinadoEm == null
                ? null
                : (ok) async {
                    final j = ok ? '' : await _justificativa(context);
                    if (j == null || !context.mounted) return;
                    _avisar(
                      context,
                      n.validarTermo(t.id, ok, justificativa: j) ??
                          'Registrado',
                    );
                  },
          ),
        ),
        TituloSecao('Dados da visita'),
        for (final c in tpl.camposTermo) _campo(c, editar),
        TituloSecao('Itens de observação'),
        for (final (i, it) in tpl.itensObservacao.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it, style: const TextStyle(fontWeight: FontWeight.w600)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final a in Atendimento.values)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(a.rotulo),
                        selected: _obs[i]?.atendimento == a,
                        onSelected: editar
                            ? (_) => setState(
                                () => _obs[i] = ObservacaoItem(
                                  atendimento: a,
                                  comentario: _obs[i]?.comentario ?? '',
                                ),
                              )
                            : null,
                      ),
                  ],
                ),
                if (editar)
                  TextFormField(
                    initialValue: _obs[i]?.comentario,
                    decoration: const InputDecoration(hintText: 'Comentário'),
                    onChanged: (v) => _obs[i] = ObservacaoItem(
                      atendimento: _obs[i]?.atendimento,
                      comentario: v,
                    ),
                  )
                else if ((_obs[i]?.comentario ?? '').isNotEmpty)
                  Text(
                    _obs[i]!.comentario,
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
              ],
            ),
          ),
        TituloSecao('Feedback'),
        TextField(
          controller: _fortes,
          enabled: editar,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Pontos fortes'),
        ),
        TextField(
          controller: _atencao,
          enabled: editar,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Pontos de atenção'),
        ),
        TextField(
          controller: _enc,
          enabled: editar,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Encaminhamentos'),
        ),
        TituloSecao(
          'Anexos (${t.anexos.length})',
          acao: editar
              ? TextButton.icon(
                  onPressed: () async {
                    final fs = await FilePicker.pickFiles(
                      dialogTitle: 'Anexo do termo',
                    );
                    if (fs.isEmpty || !context.mounted) return;
                    final b = await fs.first.readAsBytes();
                    if (context.mounted) {
                      _avisar(
                        context,
                        n.anexar(t.id, fs.first.name, b) ?? 'Anexado',
                      );
                    }
                  },
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: const Text('Anexar'),
                )
              : null,
        ),
        for (final a in t.anexos)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: Text(a.nome),
          ),
        if (editar) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _avisar(
                  context,
                  n.salvarTermo(t.id, _aplicar) ?? 'Termo salvo',
                ),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Salvar'),
              ),
              FilledButton.icon(
                onPressed: () {
                  final r = n.salvarTermo(t.id, _aplicar) ?? n.assinar(t.id);
                  _avisar(
                    context,
                    r ?? 'Termo assinado — segue para a validação própria',
                  );
                },
                icon: const Icon(Icons.draw_rounded, size: 18),
                label: const Text('Salvar e assinar'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: CorGestao.danger),
                onPressed: () {
                  final r = n.excluirTermo(t.id);
                  _avisar(context, r ?? 'Termo excluído');
                  if (r == null) context.go('/supervisao?aba=termos');
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Excluir'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _campo(CampoDinamico c, bool editar) {
    final v = _campos[c.id];
    final rotulo = '${c.rotulo}${c.obrigatorio ? ' *' : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: switch (c.tipo) {
        TipoCampo.texto || TipoCampo.numero => TextFormField(
          initialValue: v?.toString(),
          enabled: editar,
          keyboardType: c.tipo == TipoCampo.numero
              ? TextInputType.number
              : null,
          decoration: InputDecoration(labelText: rotulo),
          onChanged: (x) =>
              _campos[c.id] = c.tipo == TipoCampo.numero ? num.tryParse(x) : x,
        ),
        TipoCampo.data => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(rotulo),
          subtitle: Text(v is DateTime ? fmtData(v) : 'Não informada'),
          trailing: editar
              ? TextButton(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: v is DateTime ? v : DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setState(() => _campos[c.id] = d);
                  },
                  child: const Text('Escolher'),
                )
              : null,
        ),
        TipoCampo.simNao => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(rotulo),
          value: v == true,
          onChanged: editar ? (x) => setState(() => _campos[c.id] = x) : null,
        ),
        TipoCampo.multipla => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo),
            Wrap(
              spacing: 6,
              children: [
                for (final o in c.opcoes)
                  ChoiceChip(
                    label: Text(o),
                    selected: v == o,
                    onSelected: editar
                        ? (_) => setState(() => _campos[c.id] = o)
                        : null,
                  ),
              ],
            ),
          ],
        ),
        TipoCampo.checkbox => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo),
            Wrap(
              spacing: 6,
              children: [
                for (final o in c.opcoes)
                  FilterChip(
                    label: Text(o),
                    selected: (v is List ? v : const []).contains(o),
                    onSelected: editar
                        ? (s) => setState(() {
                            final l = [
                              ...(v is List ? v.cast<String>() : <String>[]),
                            ];
                            s ? l.add(o) : l.remove(o);
                            _campos[c.id] = l;
                          })
                        : null,
                  ),
              ],
            ),
          ],
        ),
      },
    );
  }
}
