import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../dados/vagas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

Color corSituacao(SituacaoEspera s) => switch (s) {
  SituacaoEspera.aguardando => CorGestao.warning,
  SituacaoEspera.chamado => CorGestao.ciano,
  SituacaoEspera.matriculado => CorGestao.success,
  SituacaoEspera.devolvido => CorGestao.danger,
  SituacaoEspera.desistente => CorGestao.textSecondary,
};

/// Central de vagas e lista de espera (itens 514 a 541).
class CentralVagasScreen extends ConsumerWidget {
  const CentralVagasScreen({super.key, this.aba});
  final String? aba;

  static const abas = [
    ('inscricoes', 'Inscrições', Icons.list_alt_rounded),
    ('fila', 'Classificação', Icons.format_list_numbered_rounded),
    ('compatibilizar', 'Compatibilização', Icons.auto_mode_rounded),
    ('unidade', 'Encaminhados à unidade', Icons.how_to_reg_rounded),
    ('criterios', 'Critérios e data-base', Icons.tune_rounded),
    ('relatorios', 'Relatórios', Icons.summarize_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final lista = ref.watch(listaEsperaProvider);
    final pendentesUnidade = [
      for (final i in lista)
        for (final e in i.escolhas)
          if (e.situacao == SituacaoEspera.chamado &&
              (u.escolaId == null || e.escolaId == u.escolaId))
            e,
    ];
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Central de vagas',
      subtitulo: 'Lista de espera, classificação e compatibilização com as vagas da rede',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => context.push('/central-vagas/mapa'),
          icon: const Icon(Icons.map_outlined, size: 18),
          label: const Text('Mapa da lista de espera'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.push('/inscricao-vagas'),
          icon: const Icon(Icons.public_rounded, size: 18),
          label: const Text('Portal público'),
        ),
      ],
      children: [
        if (pendentesUnidade.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CardGestao(
              onTap: () => context.replace('/central-vagas?aba=unidade'),
              icone: Icons.notifications_active_rounded,
              corIcone: CorGestao.warning,
              titulo:
                  '${pendentesUnidade.length} encaminhamento(s) aguardando a unidade',
              subtitulo: 'Valide ou devolva antes do prazo dado à família',
              child: const SizedBox.shrink(),
            ),
          ),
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
                        context.replace('/central-vagas?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'fila' => const _Fila(),
          'compatibilizar' => const _Compatibilizar(),
          'unidade' => const _Unidade(),
          'criterios' => const _Criterios(),
          'relatorios' => const _Relatorios(),
          _ => const _Inscricoes(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

String _data(DateTime d) => fmtData(d);

// ── inscrições (514, 526 a 532) ──────────────────────────────────────────

class _Inscricoes extends ConsumerStatefulWidget {
  const _Inscricoes();

  @override
  ConsumerState<_Inscricoes> createState() => _InscricoesState();
}

class _InscricoesState extends ConsumerState<_Inscricoes> {
  var _busca = '';
  SituacaoEspera? _situacao;
  String? _serie;

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(listaEsperaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final alunos = ref.watch(alunosRedeProvider);
    final b = _busca.toLowerCase();
    final series = {for (final i in lista) i.serie}.toList()..sort();
    final achados = [
      for (final i in lista)
        if ('${i.nome} ${i.mae} ${i.protocolo}'.toLowerCase().contains(b) &&
            (_situacao == null || i.situacao == _situacao) &&
            (_serie == null || i.serie == _serie))
          i,
    ]..sort((a, x) => a.solicitadaEm.compareTo(x.solicitadaEm));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: TextField(
                onChanged: (v) => setState(() => _busca = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Nome da criança, da mãe ou protocolo',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<SituacaoEspera?>(
                isExpanded: true,
                initialValue: _situacao,
                decoration: const InputDecoration(labelText: 'Situação'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final s in SituacaoEspera.values)
                    DropdownMenuItem(
                      value: s,
                      child: Text(s.rotulo, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _situacao = v),
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: _serie,
                decoration: const InputDecoration(labelText: 'Série'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final s in series)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _serie = v),
              ),
            ),
            FilledButton.icon(
              onPressed: () => context.push('/inscricao-vagas?interno=1'),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova inscrição'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final i in achados)
          () {
            final naRede = alunos.any(
              (a) => a.nome.toLowerCase() == i.nome.toLowerCase(),
            );
            final chamado = i.escolhas
                .where((e) => e.situacao == SituacaoEspera.chamado)
                .firstOrNull;
            final desist = i.escolhas
                .where((e) => e.motivo.isNotEmpty)
                .firstOrNull;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CardGestao(
                titulo: '${i.nome} · ${i.serie}',
                subtitulo: 'Protocolo ${i.protocolo} · mãe: ${i.mae}',
                icone: Icons.child_care_rounded,
                corIcone: corSituacao(i.situacao),
                acao: PopupMenuButton<String>(
                  tooltip: 'Ações',
                  onSelected: (v) async {
                    final n = ref.read(listaEsperaProvider.notifier);
                    switch (v) {
                      case 'validar':
                        n.validar(i.id, true);
                        _avisar(context, 'Inscrição validada');
                      case 'criterios':
                        await _editarCriterios(context, ref, i);
                      case 'anexar':
                        final fs = await FilePicker.pickFiles(
                          dialogTitle: 'Documento da inscrição',
                        );
                        if (fs.isNotEmpty) {
                          n.anexar(
                            i.id,
                            fs.first.name,
                            await fs.first.readAsBytes(),
                          );
                        }
                      case 'pdf':
                        await _pdfInscricao(i, escolas);
                      case 'desistir':
                        n.desistir(i.id, 'Desistência informada pela família');
                    }
                  },
                  itemBuilder: (_) => [
                    if (!i.validada)
                      const PopupMenuItem(
                        value: 'validar',
                        child: Text('Validar inscrição do portal'),
                      ),
                    const PopupMenuItem(
                      value: 'criterios',
                      child: Text('Editar critérios'),
                    ),
                    const PopupMenuItem(
                      value: 'anexar',
                      child: Text('Anexar documento'),
                    ),
                    const PopupMenuItem(
                      value: 'pdf',
                      child: Text('Ficha de inscrição (PDF)'),
                    ),
                    if (i.ativa)
                      const PopupMenuItem(
                        value: 'desistir',
                        child: Text('Registrar desistência'),
                      ),
                  ],
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    EtiquetaGestao(
                      i.situacao.rotulo,
                      cor: corSituacao(i.situacao),
                    ),
                    if (!i.validada)
                      const EtiquetaGestao(
                        'Feita pela família — validar',
                        cor: CorGestao.danger,
                      ),
                    if (i.periodo == 'Integral')
                      const EtiquetaGestao(
                        'Período integral',
                        cor: CorGestao.roxo,
                      ),
                    if (naRede)
                      const EtiquetaGestao(
                        'Já tem matrícula na rede',
                        cor: CorGestao.primary,
                      ),
                    if (i.escolhas.length > 1)
                      EtiquetaGestao(
                        '${i.escolhas.length} unidades indicadas',
                        cor: CorGestao.ciano,
                      ),
                    Text(
                      'Nasc. ${_data(i.nascimento)} · pedida em ${_data(i.solicitadaEm)}',
                      style: const TextStyle(color: CorGestao.textSecondary),
                    ),
                    if (chamado?.prazo != null)
                      Text(
                        'Prazo: ${_data(chamado!.prazo!)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    if (desist != null)
                      Text(
                        'Motivo: ${desist.motivo}',
                        style: const TextStyle(color: CorGestao.textSecondary),
                      ),
                    if (i.documentos.isNotEmpty)
                      Text('${i.documentos.length} documento(s)'),
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }

  Future<void> _pdfInscricao(
    InscricaoEspera i,
    List<EscolaMunicipal> escolas,
  ) async {
    final crit = ref.read(criteriosVagaProvider);
    final b = await gerarPdfDocumento(
      orgao: orgaoEducacao,
      unidade: 'Central de vagas',
      titulo: 'Ficha de inscrição — lista de espera',
      campos: [
        ('Protocolo', i.protocolo),
        ('Criança', i.nome),
        ('Nascimento', _data(i.nascimento)),
        ('Sexo', i.sexo),
        ('Série / período', '${i.serie} · ${i.periodo}'),
        ('Mãe', i.mae),
        ('Pai', i.pai),
        (
          'Endereço',
          '${i.logradouro}, ${i.numero} ${i.complemento} — ${i.bairro}, ${i.cidade}/${i.uf} · CEP ${i.cep}',
        ),
        ('Telefone', i.telefone),
        ('Solicitada em', _data(i.solicitadaEm)),
        (
          'Unidades indicadas',
          [
            for (final e in i.escolhas)
              escolaPorId(escolas, e.escolaId)?.nome ?? e.escolaId,
          ].join('; '),
        ),
        (
          'Critérios',
          [
            for (final c in crit)
              if (i.criterios.contains(c.id)) c.nome,
          ].join('; '),
        ),
        ('Situação', i.situacao.rotulo),
      ],
      assinaturas: const ['Responsável', 'Central de vagas'],
      emitidoEm: DateTime.now(),
    );
    baixarArquivo(b, 'inscricao-${i.protocolo}.pdf', 'application/pdf');
  }
}

Future<void> _editarCriterios(
  BuildContext context,
  WidgetRef ref,
  InscricaoEspera i,
) async {
  final crit = ref.read(criteriosVagaProvider);
  final escolhidos = {...i.criterios};
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Critérios — ${i.nome}'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in crit)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(c.nome),
                  subtitle: Text(
                    c.prioridade != null
                        ? 'Prioridade ${c.prioridade} · ${c.base}'
                        : '${c.peso} pontos · ${c.base}',
                  ),
                  value: escolhidos.contains(c.id),
                  onChanged: (v) => set(
                    () => v == true
                        ? escolhidos.add(c.id)
                        : escolhidos.remove(c.id),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (ok == true) {
    ref.read(listaEsperaProvider.notifier).editarCriterios(i.id, escolhidos);
  }
}

// ── classificação (515 a 518) ────────────────────────────────────────────

class _Fila extends ConsumerStatefulWidget {
  const _Fila();

  @override
  ConsumerState<_Fila> createState() => _FilaState();
}

class _FilaState extends ConsumerState<_Fila> {
  String? _escola;
  String? _serie;

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(listaEsperaProvider);
    final crit = ref.watch(criteriosVagaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final usadas = {
      for (final i in lista)
        for (final e in i.escolhas) e.escolaId,
    };
    final escolaId =
        _escola ??
        (usadas.isEmpty ? escolas.first.id : (usadas.toList()..sort()).first);
    final series = {
      for (final i in lista)
        if (i.escolhas.any((e) => e.escolaId == escolaId)) i.serie,
    }.toList()..sort();
    final serie = series.contains(_serie)
        ? _serie!
        : (series.isEmpty ? '' : series.first);
    final f = fila(lista, escolaId, serie, crit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 360,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: escolaId,
                decoration: const InputDecoration(labelText: 'Unidade'),
                items: [
                  for (final e in escolas)
                    if (usadas.contains(e.id))
                      DropdownMenuItem(
                        value: e.id,
                        child: Text(e.nome, overflow: TextOverflow.ellipsis),
                      ),
                ],
                onChanged: (v) => setState(() {
                  _escola = v;
                  _serie = null;
                }),
              ),
            ),
            for (final s in series)
              ChoiceChip(
                label: Text(s),
                selected: s == serie,
                onSelected: (_) => setState(() => _serie = s),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Ordem: prioridade legal → pontos dos critérios → criança mais velha → inscrição mais antiga.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 8),
        if (f.isEmpty)
          const VazioGestao(
            titulo: 'Ninguém aguardando nesta unidade e série',
            icone: Icons.hourglass_empty_rounded,
          )
        else
          CardGestao(
            child: Column(
              children: [
                for (final (pos, i) in f.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(child: Text('${pos + 1}º')),
                    title: Text(i.nome),
                    subtitle: Text(
                      [
                        'Protocolo ${i.protocolo}',
                        'nasc. ${_data(i.nascimento)}',
                        if (prioridadeDe(i, crit) < 99)
                          'prioridade ${prioridadeDe(i, crit)}',
                        '${pontos(i, escolaId, crit)} pontos',
                        for (final c in crit)
                          if (i.criterios.contains(c.id)) c.nome,
                      ].join(' · '),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// ── compatibilização (536 a 540) ─────────────────────────────────────────

class _Compatibilizar extends ConsumerStatefulWidget {
  const _Compatibilizar();

  @override
  ConsumerState<_Compatibilizar> createState() => _CompatState();
}

class _CompatState extends ConsumerState<_Compatibilizar> {
  List<Chamada>? _ultima;

  @override
  Widget build(BuildContext context) {
    final n = ref.read(listaEsperaProvider.notifier);
    final lista = ref.watch(listaEsperaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final provisorios = [
      for (final i in lista)
        for (final e in i.escolhas)
          if (e.situacao == SituacaoEspera.chamado) (i, e),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Compatibilização automatizada',
          subtitulo:
              'Cruza a fila de cada série com as vagas livres das turmas autorizadas, na ordem de '
              'classificação; põe o chamado na turma de forma provisória e avisa a família.',
          icone: Icons.auto_mode_rounded,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () {
                final r = n.compatibilizar();
                setState(() => _ultima = r);
                _avisar(
                  context,
                  r.isEmpty
                      ? 'Nenhuma vaga compatível agora'
                      : '${r.length} criança(s) chamada(s)',
                );
              },
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Executar compatibilização'),
            ),
          ),
        ),
        if (_ultima != null) ...[
          TituloSecao(
            'Resultado (${_ultima!.length})',
            subtitulo: 'Chamados nesta execução',
          ),
          for (final c in _ultima!)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.campaign_rounded,
                color: CorGestao.success,
              ),
              title: Text(n.de(c.inscricaoId)?.nome ?? ''),
              subtitle: Text(
                '${escolaPorId(escolas, c.escolaId)?.nome} · ${turmaPorId(turmas, c.turmaId)?.nome}',
              ),
            ),
        ],
        TituloSecao(
          'Matrícula provisória (${provisorios.length})',
          subtitulo: 'Aguardando a unidade homologar — com contato da família',
        ),
        if (provisorios.isEmpty)
          const Text(
            'Ninguém em matrícula provisória.',
            style: TextStyle(color: CorGestao.textSecondary),
          )
        else
          CardGestao(
            child: Column(
              children: [
                for (final (i, e) in provisorios)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${i.nome} · ${i.serie}'),
                    subtitle: Text(
                      '${escolaPorId(escolas, e.escolaId)?.nome} · ${turmaPorId(turmas, e.turmaProvisoriaId ?? '')?.nome ?? ''}'
                      ' · ${i.telefone} · prazo ${e.prazo == null ? '—' : _data(e.prazo!)}',
                    ),
                  ),
              ],
            ),
          ),
        TituloSecao(
          'Avisos às famílias (${n.avisos.length})',
          subtitulo: 'SMS e app da família: prazo pra procurar a unidade',
        ),
        for (final a in n.avisos)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.sms_outlined),
            title: Text(a.texto),
            subtitle: Text('${a.telefone} · ${_data(a.em)} · na fila de envio'),
          ),
      ],
    );
  }
}

// ── unidade: homologar ou devolver (525, 534, 535) ───────────────────────

class _Unidade extends ConsumerWidget {
  const _Unidade();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final lista = ref.watch(listaEsperaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final n = ref.read(listaEsperaProvider.notifier);
    final itens = [
      for (final i in lista)
        for (final e in i.escolhas)
          if (e.situacao == SituacaoEspera.chamado &&
              (u.escolaId == null || e.escolaId == u.escolaId))
            (i, e),
    ];
    if (itens.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhum encaminhamento pendente',
        texto: 'Rode a compatibilização pra chamar quem está na fila.',
        icone: Icons.inbox_outlined,
      );
    }
    return Column(
      children: [
        for (final (i, e) in itens)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: '${i.nome} · ${i.serie}',
              subtitulo:
                  '${escolaPorId(escolas, e.escolaId)?.nome} · turma ${turmaPorId(turmas, e.turmaProvisoriaId ?? '')?.nome ?? ''}',
              icone: Icons.how_to_reg_rounded,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Mãe: ${i.mae} · ${i.telefone} · prazo ${e.prazo == null ? '—' : _data(e.prazo!)}',
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      final r = n.homologar(i.id, e.escolaId);
                      _avisar(context, r ?? '${i.nome} matriculada(o)');
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Validar e matricular'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final motivo = TextEditingController();
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Devolver encaminhamento'),
                          content: TextField(
                            controller: motivo,
                            autofocus: true,
                            decoration: const InputDecoration(
                              labelText: 'Motivo *',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () {
                                if (motivo.text.trim().isNotEmpty) {
                                  Navigator.pop(ctx, true);
                                }
                              },
                              child: const Text('Devolver'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) {
                        n.devolver(i.id, e.escolaId, motivo.text.trim());
                        if (context.mounted) {
                          _avisar(context, 'Devolvido à fila');
                        }
                      }
                    },
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Devolver'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── critérios e data-base (516, 517, 524) ────────────────────────────────

class _Criterios extends ConsumerWidget {
  const _Criterios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crit = ref.watch(criteriosVagaProvider);
    final db = ref.watch(dataBaseProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Critérios de classificação',
          subtitulo: 'Prioridade passa na frente; os demais somam pontos',
          acao: TextButton.icon(
            onPressed: () => _criterio(context, ref, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo critério'),
          ),
          child: Column(
            children: [
              for (final c in crit)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: c.prioridade != null
                        ? CorGestao.dangerSoft
                        : CorGestao.primarySoft,
                    child: Text(
                      c.prioridade != null ? 'P${c.prioridade}' : '${c.peso}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  title: Text(c.nome),
                  subtitle: Text(c.base),
                  trailing: IconButton(
                    tooltip: 'Editar',
                    onPressed: () => _criterio(context, ref, c),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ),
            ],
          ),
        ),
        TituloSecao(
          'Data-base por série',
          subtitulo: 'Corte de 31/3 (Resolução CNE/CEB nº 2/2018) — editável',
        ),
        CardGestao(
          child: Column(
            children: [
              for (final d in db)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.serie),
                  subtitle: Text(
                    'Nascidos de ${_data(d.inicio)} a ${_data(d.fim)}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Editar período',
                    onPressed: () async {
                      final r = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2010),
                        lastDate: DateTime(2030),
                        initialDateRange: DateTimeRange(
                          start: d.inicio,
                          end: d.fim,
                        ),
                      );
                      if (r != null) {
                        ref
                            .read(dataBaseProvider.notifier)
                            .salvar(DataBaseSerie(d.serie, r.start, r.end));
                      }
                    },
                    icon: const Icon(Icons.edit_calendar_rounded),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _criterio(
    BuildContext context,
    WidgetRef ref,
    CriterioVaga? c,
  ) async {
    final nome = TextEditingController(text: c?.nome);
    var peso = c?.peso ?? 10;
    int? prioridade = c?.prioridade;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(c == null ? 'Novo critério' : 'Editar critério'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(child: Text('Peso (pontos)')),
                    IconButton(
                      onPressed: peso > 0 ? () => set(() => peso -= 5) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text(
                      '$peso',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: () => set(() => peso += 5),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                DropdownButtonFormField<int?>(
                  isExpanded: true,
                  initialValue: prioridade,
                  decoration: const InputDecoration(
                    labelText: 'Ordem de prioridade',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Sem prioridade (só pontos)'),
                    ),
                    for (final p in [1, 2, 3, 4])
                      DropdownMenuItem(value: p, child: Text('Prioridade $p')),
                  ],
                  onChanged: (v) => set(() => prioridade = v),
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
                if (nome.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    ref
        .read(criteriosVagaProvider.notifier)
        .salvar(
          c == null
              ? CriterioVaga(
                  id: 'cri-${DateTime.now().microsecondsSinceEpoch}',
                  nome: nome.text.trim(),
                  peso: peso,
                  prioridade: prioridade,
                  base: 'Critério municipal',
                )
              : c.copiar(
                  nome: nome.text.trim(),
                  peso: peso,
                  prioridade: prioridade,
                  limparPrioridade: prioridade == null,
                ),
        );
  }
}

// ── relatórios (519 a 523, 538, 539, 541) ───────────────────────────────

class _Relatorios extends ConsumerWidget {
  const _Relatorios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(listaEsperaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final mats = ref.watch(matriculasRedeProvider);
    final salas = ref.watch(dependenciasProvider);
    final ano = ref.watch(hojeGestaoProvider).year;

    // 523: vagas na rede por sala/turma
    final linhasVagas = [
      for (final t in turmas)
        if (t.anoLetivo == ano)
          () {
            final s = salas.where((x) => x.id == t.dependenciaId).firstOrNull;
            final ocupadas = ocupadasNaTurma(t, mats);
            final m2 = t.etapa.infantil ? 1.5 : 1.2;
            final porEspaco = s == null ? t.capacidade : (s.area / m2).floor();
            return (
              escolaPorId(escolas, t.escolaId)?.nome ?? '',
              s?.nome ?? '—',
              t.serie,
              t.nome,
              s == null ? '—' : '${fmtDec(s.area)} m²',
              porEspaco,
              t.capacidade,
              ocupadas,
            );
          }(),
    ];

    // 541: por etapa
    String etapaDa(String serie) =>
        serie.startsWith('Berç') || serie.startsWith('Mat')
        ? 'Creche'
        : serie.startsWith('Pré')
        ? 'Pré-escola'
        : 'Ensino fundamental';
    final porEtapa = <String, (int, int, int)>{};
    for (final i in lista) {
      final k = etapaDa(i.serie);
      final v = porEtapa[k] ?? (0, 0, 0);
      porEtapa[k] = (
        v.$1 + 1,
        v.$2 + (i.ativa ? 1 : 0),
        v.$3 + (i.situacao == SituacaoEspera.matriculado ? 1 : 0),
      );
    }

    Future<void> pdf(String titulo, List<(String, String)> campos) async {
      final b = await gerarPdfDocumento(
        orgao: orgaoEducacao,
        unidade: 'Central de vagas',
        titulo: titulo,
        campos: campos,
        emitidoEm: DateTime.now(),
      );
      baixarArquivo(
        b,
        '${titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-')}.pdf',
        'application/pdf',
      );
    }

    final provisorios = [
      for (final i in lista)
        for (final e in i.escolhas)
          if (e.situacao == SituacaoEspera.chamado) (i, e),
    ];
    final matriculados = [
      for (final i in lista)
        for (final e in i.escolhas)
          if (e.situacao == SituacaoEspera.matriculado) (i, e),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final MapEntry(key: etapa, value: v) in porEtapa.entries)
              SizedBox(
                width: 240,
                child: CardGestao(
                  titulo: etapa,
                  child: Text(
                    '${v.$1} cadastros · ${v.$2} pendentes · ${v.$3} atendidos',
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => pdf('Matrícula provisória — contatos', [
                for (final (i, e) in provisorios)
                  (
                    '${i.nome} (${i.serie})',
                    '${escolaPorId(escolas, e.escolaId)?.nome} · ${i.telefone}',
                  ),
              ]),
              icon: const Icon(Icons.contact_phone_outlined, size: 18),
              label: const Text('Provisórios com contato'),
            ),
            OutlinedButton.icon(
              onPressed: () => pdf('Encaminhados pela compatibilização', [
                for (final (i, e) in [...provisorios, ...matriculados])
                  (
                    '${i.nome} (${i.serie})',
                    '${escolaPorId(escolas, e.escolaId)?.nome} · ${e.situacao.rotulo}',
                  ),
              ]),
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('Encaminhados pela compatibilização'),
            ),
            OutlinedButton.icon(
              onPressed: () => pdf('Indicados por unidade', [
                for (final i in lista)
                  for (final e in i.escolhas)
                    (
                      '${escolaPorId(escolas, e.escolaId)?.nome}',
                      '${i.nome} · ${_data(i.solicitadaEm)} · ${i.serie}',
                    ),
              ]),
              icon: const Icon(Icons.apartment_rounded, size: 18),
              label: const Text('Indicados por unidade'),
            ),
          ],
        ),
        const TituloSecao(
          'Vagas na rede',
          subtitulo: 'Por sala e turma: capacidade pelo espaço (1,5 m² infantil / 1,2 m² fundamental, referência municipal) e pela turma',
        ),
        CardGestao(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Unidade')),
                DataColumn(label: Text('Sala')),
                DataColumn(label: Text('Série')),
                DataColumn(label: Text('Turma')),
                DataColumn(label: Text('Metragem')),
                DataColumn(label: Text('Cap. espaço'), numeric: true),
                DataColumn(label: Text('Cap. professor'), numeric: true),
                DataColumn(label: Text('Matrículas'), numeric: true),
                DataColumn(label: Text('Vagas espaço'), numeric: true),
                DataColumn(label: Text('Vagas professor'), numeric: true),
              ],
              rows: [
                for (final l in linhasVagas)
                  DataRow(
                    cells: [
                      DataCell(Text(l.$1)),
                      DataCell(Text(l.$2)),
                      DataCell(Text(l.$3)),
                      DataCell(Text(l.$4)),
                      DataCell(Text(l.$5)),
                      DataCell(Text('${l.$6}')),
                      DataCell(Text('${l.$7}')),
                      DataCell(Text('${l.$8}')),
                      DataCell(Text('${l.$6 - l.$8}')),
                      DataCell(Text('${l.$7 - l.$8}')),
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
