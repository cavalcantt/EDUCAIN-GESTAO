import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/indicacoes_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/prontuario_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _escolaComCodigo(EscolaMunicipal? e) => e == null
    ? '—'
    : e.codigoInep.isEmpty
    ? e.nome
    : '${e.nome} (${e.codigoInep})';

/// Indicação de alunos, recebidos e inscrição de fora da rede (itens 480 e
/// 504 a 512).
class IndicacoesScreen extends ConsumerWidget {
  const IndicacoesScreen({super.key, this.aba});
  final String? aba;

  static const abas = [
    ('indicar', 'Indicar alunos', Icons.outbox_rounded),
    ('recebidos', 'Recebidos', Icons.move_to_inbox_rounded),
    ('fora', 'Fora da rede', Icons.travel_explore_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, 2);
    return PaginaGestao(
      titulo: 'Indicação e matrícula antecipada',
      subtitulo: 'Pra onde vão os alunos no próximo ano letivo',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, x) in abas.indexed)
              ChoiceChip(
                avatar: Icon(x.$3, size: 18),
                label: Text(x.$2),
                selected: i == atual,
                onSelected: (_) => context.replace('/indicacoes?aba=${x.$1}'),
              ),
          ],
        ),
        const SizedBox(height: 14),
        switch (atual) {
          1 => const _Recebidos(),
          2 => const _ForaDaRede(),
          _ => const _Indicar(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

// ── indicar ──────────────────────────────────────────────────────────────

class _Indicar extends ConsumerStatefulWidget {
  const _Indicar();

  @override
  ConsumerState<_Indicar> createState() => _IndicarState();
}

class _IndicarState extends ConsumerState<_Indicar> {
  String? _escola;
  String? _turma;
  String? _destino;
  var _porDistancia = false;
  final _escolhidos = <String>{};

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final ano = ref.watch(hojeGestaoProvider).year;
    final escolaId = u.escolaId ?? _escola ?? escolas.first.id;
    final turmas = [
      for (final t in ref.watch(turmasRedeProvider))
        if (t.escolaId == escolaId && t.anoLetivo == ano) t,
    ]..sort((a, b) => '${a.turno}${a.nome}'.compareTo('${b.turno}${b.nome}'));
    final indicacoes = ref.watch(indicacoesProvider);
    final salas = ref.watch(dependenciasProvider);
    final turma = turmas.where((t) => t.id == _turma).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (u.daRede)
          DropdownButtonFormField<String>(
            initialValue: escolaId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Unidade de origem'),
            items: [
              for (final e in escolas)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(e.nome, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() {
              _escola = v;
              _turma = null;
              _escolhidos.clear();
            }),
          ),
        const TituloSecao(
          'Turmas',
          subtitulo: 'Por sala e horário de atendimento',
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in turmas)
              SizedBox(
                width: 250,
                child: CardGestao(
                  onTap: () => setState(() {
                    _turma = t.id;
                    _escolhidos.clear();
                  }),
                  titulo: t.nome,
                  subtitulo:
                      '${salas.where((s) => s.id == t.dependenciaId).firstOrNull?.nome ?? '—'} · '
                      '${t.turno} ${t.horaEntrada}–${t.horaSaida}',
                  icone: _turma == t.id
                      ? Icons.check_circle_rounded
                      : Icons.class_outlined,
                  corIcone: _turma == t.id ? CorGestao.success : null,
                  child: Text(
                    '${ref.watch(listaDaTurmaProvider(t.id)).length} alunos · '
                    '${indicacoes.where((i) => i.origemTurmaId == t.id && i.anoLetivo == ano + 1).length} indicados'
                    '${t.codigoCadastro.isEmpty ? '' : ' · nº ${t.codigoCadastro}'}',
                  ),
                ),
              ),
          ],
        ),
        if (turma != null) ..._lista(turma, escolas, indicacoes, ano + 1),
      ],
    );
  }

  List<Widget> _lista(
    TurmaEscolar t,
    List<EscolaMunicipal> escolas,
    List<Indicacao> indicacoes,
    int proximoAno,
  ) {
    final rede = ref.watch(alunosRedeProvider);
    final pront = ref.watch(prontuariosProvider);
    final mats = ref.watch(matriculasRedeProvider);
    final destino =
        _destino ?? escolas.firstWhere((e) => e.id != t.escolaId).id;
    final cDestino = coordenadasEscolas[destino];
    final alunos = [...ref.watch(listaDaTurmaProvider(t.id))];
    double? km(AlunoEscolar a) {
      final c = coordenadaDoAluno(
        a,
        pront[a.id] ?? ProntuarioAluno(alunoId: a.id),
      );
      return c == null || cDestino == null ? null : distanciaKm(c, cDestino);
    }

    if (_porDistancia) {
      alunos.sort((a, b) => (km(a) ?? 1e9).compareTo(km(b) ?? 1e9));
    }
    final escola = escolaPorId(escolas, t.escolaId);
    final sala = ref
        .watch(dependenciasProvider)
        .where((s) => s.id == t.dependenciaId)
        .firstOrNull;

    return [
      TituloSecao('${t.nome} — ${t.anoLetivo}'),
      CardGestao(
        child: Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            Text('Unidade: ${_escolaComCodigo(escola)}'),
            Text('Série/turma: ${t.serie} · ${t.nome}'),
            Text('Período: ${t.turno}'),
            Text(
              'Nº da turma: ${t.codigoCadastro.isEmpty ? '—' : t.codigoCadastro}',
            ),
            Text('Sala: ${sala?.nome ?? '—'}'),
            Text('Matriculados: ${alunos.length}'),
            Text('Ano letivo: ${t.anoLetivo}'),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 380,
            child: DropdownButtonFormField<String>(
              initialValue: destino,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Indicar para a unidade ($proximoAno)',
              ),
              items: [
                for (final e in escolas)
                  if (e.id != t.escolaId)
                    DropdownMenuItem(
                      value: e.id,
                      child: Text(
                        _escolaComCodigo(e),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: (v) => setState(() => _destino = v),
            ),
          ),
          FilterChip(
            avatar: const Icon(Icons.near_me_rounded, size: 18),
            label: const Text('Ordenar pela distância até a unidade'),
            selected: _porDistancia,
            onSelected: (v) => setState(() => _porDistancia = v),
          ),
          if (_porDistancia && cDestino == null)
            const EtiquetaGestao(
              'Unidade de destino sem geolocalização',
              cor: CorGestao.warning,
            ),
          FilledButton.icon(
            onPressed: _escolhidos.isEmpty
                ? null
                : () {
                    final n = ref
                        .read(indicacoesProvider.notifier)
                        .indicar(
                          alunos: _escolhidos.toList(),
                          destinoEscolaId: destino,
                          anoLetivo: proximoAno,
                        );
                    setState(_escolhidos.clear);
                    _avisar(
                      context,
                      '$n aluno(s) indicado(s) para ${escolaPorId(escolas, destino)?.nome}',
                    );
                  },
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text('Indicar ${_escolhidos.length}'),
          ),
          OutlinedButton.icon(
            onPressed: () => _relatorio(
              t,
              escola?.nome ?? '',
              indicacoes,
              rede,
              escolas,
              proximoAno,
            ),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Relatório de indicações'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      CardGestao(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final a in alunos)
              () {
                final ind = indicacoes
                    .where(
                      (i) => i.alunoId == a.id && i.anoLetivo == proximoAno,
                    )
                    .firstOrNull;
                final irmao = ind?.irmaoId == null
                    ? null
                    : alunoPorId(rede, ind!.irmaoId!);
                final d = km(a);
                final m = mats
                    .where(
                      (x) => x.alunoId == a.id && x.anoLetivo == t.anoLetivo,
                    )
                    .firstOrNull;
                return CheckboxListTile(
                  value: _escolhidos.contains(a.id),
                  onChanged: ind?.matriculado == true
                      ? null
                      : (v) => setState(
                          () => v == true
                              ? _escolhidos.add(a.id)
                              : _escolhidos.remove(a.id),
                        ),
                  title: Text(a.nome),
                  subtitle: Text(
                    [
                      a.dataNascimento,
                      if (a.ra.isNotEmpty) 'RA ${a.ra}',
                      m?.situacao.rotulo ?? 'sem matrícula',
                      if (d != null)
                        '${fmtDec(d)} km da unidade'
                      else
                        'sem geolocalização',
                      if (ind != null)
                        '→ ${escolaPorId(escolas, ind.destinoEscolaId)?.nome}${ind.matriculado ? ' (matriculado)' : ''}',
                      if (irmao != null) 'irmão: ${irmao.nome}',
                    ].join(' · '),
                  ),
                  secondary: ind == null || ind.matriculado
                      ? null
                      : IconButton(
                          tooltip: 'Retirar indicação',
                          onPressed: () => ref
                              .read(indicacoesProvider.notifier)
                              .retirar(ind.id),
                          icon: const Icon(Icons.undo_rounded),
                        ),
                );
              }(),
          ],
        ),
      ),
    ];
  }

  Future<void> _relatorio(
    TurmaEscolar t,
    String escola,
    List<Indicacao> indicacoes,
    List<AlunoEscolar> rede,
    List<EscolaMunicipal> escolas,
    int ano,
  ) async {
    final linhas = [
      for (final i in indicacoes)
        if (i.origemTurmaId == t.id && i.anoLetivo == ano)
          (
            alunoPorId(rede, i.alunoId)?.nome ?? i.alunoId,
            '${escolaPorId(escolas, i.destinoEscolaId)?.nome ?? ''} · ${i.serieDestino}'
                '${i.matriculado ? ' · matriculado' : ''}',
          ),
    ];
    final b = await gerarPdfDocumento(
      orgao: orgaoEducacao,
      unidade: escola,
      titulo: 'Indicações — ${t.nome} para $ano',
      texto: linhas.isEmpty ? 'Nenhum aluno indicado nesta turma.' : '',
      campos: linhas,
      emitidoEm: DateTime.now(),
    );
    baixarArquivo(b, 'indicacoes-${t.id}-$ano.pdf', 'application/pdf');
  }
}

// ── recebidos ────────────────────────────────────────────────────────────

class _Recebidos extends ConsumerStatefulWidget {
  const _Recebidos();

  @override
  ConsumerState<_Recebidos> createState() => _RecebidosState();
}

class _RecebidosState extends ConsumerState<_Recebidos> {
  String? _escola;
  final _escolhidos = <String>{};

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final escolaId = u.escolaId ?? _escola ?? 'esc-03';
    final ano = ref.watch(hojeGestaoProvider).year + 1;
    final rede = ref.watch(alunosRedeProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final pront = ref.watch(prontuariosProvider);
    final recebidos = [
      for (final i in ref.watch(indicacoesProvider))
        if (i.destinoEscolaId == escolaId && i.anoLetivo == ano) i,
    ];
    final fora = [
      for (final f in ref.watch(inscricoesForaRedeProvider))
        if (f.destinoEscolaId == escolaId) f,
    ];
    final porOrigem = <String, List<Indicacao>>{};
    for (final i in recebidos) {
      porOrigem.putIfAbsent(i.origemEscolaId, () => []).add(i);
    }
    final porSerie = <String, int>{};
    for (final i in recebidos) {
      porSerie.update(i.serieDestino, (n) => n + 1, ifAbsent: () => 1);
    }
    final destinos = [
      for (final t in turmas)
        if (t.escolaId == escolaId && t.anoLetivo == ano && t.autorizada) t,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (u.daRede)
          DropdownButtonFormField<String>(
            initialValue: escolaId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Unidade que recebe'),
            items: [
              for (final e in escolas)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(e.nome, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() {
              _escola = v;
              _escolhidos.clear();
            }),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final MapEntry(key: origem, value: l) in porOrigem.entries)
              _Total(
                'De ${escolaPorId(escolas, origem)?.nome ?? origem}',
                l.length,
              ),
            for (final MapEntry(key: serie, value: n) in porSerie.entries)
              _Total('Para o $serie', n),
            _Total('De fora da rede', fora.length),
          ],
        ),
        if (recebidos.isEmpty && fora.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum aluno indicado para esta unidade',
            icone: Icons.inbox_outlined,
          ),
        for (final MapEntry(key: origem, value: l) in porOrigem.entries) ...[
          TituloSecao(
            'Vindos de ${escolaPorId(escolas, origem)?.nome ?? origem}',
          ),
          CardGestao(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final i in l)
                  () {
                    final a = alunoPorId(rede, i.alunoId);
                    final p = pront[i.alunoId];
                    final turmaAnt = turmaPorId(turmas, i.origemTurmaId);
                    return CheckboxListTile(
                      value: _escolhidos.contains(i.id),
                      onChanged: i.matriculado
                          ? null
                          : (v) => setState(
                              () => v == true
                                  ? _escolhidos.add(i.id)
                                  : _escolhidos.remove(i.id),
                            ),
                      title: Text(a?.nome ?? i.alunoId),
                      subtitle: Text(
                        [
                          a?.dataNascimento ?? '',
                          if ((a?.ra ?? '').isNotEmpty) 'RA ${a!.ra}',
                          'antes: ${turmaAnt?.nome ?? '—'}',
                          a?.responsavelContato ?? '',
                          if ((p?.celular ?? '').isNotEmpty) p!.celular,
                          if (i.matriculado) 'matriculado',
                        ].where((x) => x.isNotEmpty).join(' · '),
                      ),
                    );
                  }(),
              ],
            ),
          ),
        ],
        if (fora.isNotEmpty) ...[
          const TituloSecao('Inscritos de fora da rede'),
          CardGestao(
            child: Column(
              children: [
                for (final f in fora)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(f.nome),
                    subtitle: Text(
                      '${f.nascimento} · ${f.serie} · ${f.telefone}',
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (recebidos.any((i) => !i.matriculado)) ...[
          const SizedBox(height: 12),
          if (destinos.isEmpty)
            const EtiquetaGestao(
              'Colete e autorize as turmas do próximo ano pra matricular',
              cor: CorGestao.warning,
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _escolhidos.isEmpty
                    ? null
                    : () => _matricular(destinos),
                icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                label: Text(
                  'Matricular ${_escolhidos.length} (matrícula antecipada)',
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _matricular(List<TurmaEscolar> destinos) async {
    final turma = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Matricular na turma'),
        children: [
          for (final t in destinos)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, t.id),
              child: Text('${t.nome} · ${t.turno} · ${t.anoLetivo}'),
            ),
        ],
      ),
    );
    if (turma == null || !mounted) return;
    final n = ref
        .read(indicacoesProvider.notifier)
        .matricular(_escolhidos.toList(), turma);
    setState(_escolhidos.clear);
    _avisar(context, '$n aluno(s) matriculado(s)');
  }
}

class _Total extends StatelessWidget {
  const _Total(this.rotulo, this.n);
  final String rotulo;
  final int n;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    child: CardGestao(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$n',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          Text(
            rotulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: CorGestao.textSecondary),
          ),
        ],
      ),
    ),
  );
}

// ── fora da rede ─────────────────────────────────────────────────────────

class _ForaDaRede extends ConsumerStatefulWidget {
  const _ForaDaRede();

  @override
  ConsumerState<_ForaDaRede> createState() => _ForaState();
}

class _ForaState extends ConsumerState<_ForaDaRede> {
  var _busca = '';

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasRedeProvider);
    final b = _busca.toLowerCase();
    final lista = [
      for (final f in ref.watch(inscricoesForaRedeProvider))
        if ('${f.nome} ${f.ra} ${f.mae}'.toLowerCase().contains(b)) f,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _busca = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Pesquisar por nome, RA ou mãe',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: () => _nova(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova inscrição'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final f in lista)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: f.nome,
              subtitulo:
                  '${f.serie} · solicitada em ${fmtData(f.solicitadaEm)}',
              icone: Icons.person_add_alt_rounded,
              child: Text(
                [
                  'Nasc. ${f.nascimento}',
                  if (f.mae.isNotEmpty) 'Mãe: ${f.mae}',
                  '${f.logradouro}, ${f.numero}${f.complemento.isEmpty ? '' : ' ${f.complemento}'} — ${f.bairro}, ${f.cidade}/${f.uf}',
                  f.telefone,
                  if (f.destinoEscolaId != null)
                    'Indicado para ${escolaPorId(escolas, f.destinoEscolaId!)?.nome}',
                  if (f.observacao.isNotEmpty) f.observacao,
                ].join('\n'),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _nova(BuildContext context) async {
    final c = {
      for (final k in [
        'ra',
        'nome',
        'nascimento',
        'mae',
        'pai',
        'cidade',
        'uf',
        'logradouro',
        'numero',
        'complemento',
        'bairro',
        'telefone',
        'observacao',
      ])
        k: TextEditingController(
          text: switch (k) {
            'cidade' => 'Guararapes',
            'uf' => 'SP',
            _ => '',
          },
        ),
    };
    var sexo = 'Feminino';
    var serie = '1º ano';
    String? destino;
    final escolas = ref.read(escolasRedeProvider);
    String? erro;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Widget campo(String k, String rotulo, {double w = 200}) => SizedBox(
            width: w,
            child: TextField(
              controller: c[k],
              decoration: InputDecoration(labelText: rotulo),
            ),
          );
          return AlertDialog(
            title: const Text('Inscrição de aluno de fora da rede'),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    campo('nome', 'Nome *', w: 360),
                    campo('ra', 'RA (se tiver)', w: 170),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<String>(
                        initialValue: sexo,
                        decoration: const InputDecoration(labelText: 'Sexo'),
                        items: const [
                          DropdownMenuItem(
                            value: 'Feminino',
                            child: Text('Feminino'),
                          ),
                          DropdownMenuItem(
                            value: 'Masculino',
                            child: Text('Masculino'),
                          ),
                        ],
                        onChanged: (v) => set(() => sexo = v ?? sexo),
                      ),
                    ),
                    campo('nascimento', 'Nascimento * (dd/mm/aaaa)'),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<String>(
                        initialValue: serie,
                        decoration: const InputDecoration(labelText: 'Série'),
                        items: [
                          for (final s in seriesPorEtapa.values.expand(
                            (x) => x,
                          ))
                            DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (v) => set(() => serie = v ?? serie),
                      ),
                    ),
                    campo('mae', 'Mãe', w: 270),
                    campo('pai', 'Pai', w: 270),
                    campo('logradouro', 'Logradouro', w: 270),
                    campo('numero', 'Número', w: 110),
                    campo('complemento', 'Complemento', w: 150),
                    campo('bairro', 'Bairro'),
                    campo('cidade', 'Cidade'),
                    campo('uf', 'UF', w: 80),
                    campo('telefone', 'Telefone *'),
                    SizedBox(
                      width: 360,
                      child: DropdownButtonFormField<String>(
                        initialValue: destino,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Indicar para a unidade',
                        ),
                        items: [
                          for (final e in escolas)
                            DropdownMenuItem(
                              value: e.id,
                              child: Text(
                                e.nome,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => set(() => destino = v),
                      ),
                    ),
                    campo('observacao', 'Observação', w: 540),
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
                  if (c['nome']!.text.trim().isEmpty ||
                      !RegExp(r'^\d{2}/\d{2}/\d{4}$')
                          .hasMatch(c['nascimento']!.text.trim()) ||
                      c['telefone']!.text.trim().isEmpty) {
                    set(
                      () => erro =
                          'Preencha nome, nascimento (dd/mm/aaaa) e telefone',
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Inscrever'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    String v(String k) => c[k]!.text.trim();
    ref
        .read(inscricoesForaRedeProvider.notifier)
        .salvar(
          InscricaoForaRede(
            id: 'fr-${DateTime.now().microsecondsSinceEpoch}',
            ra: v('ra'),
            nome: v('nome'),
            sexo: sexo,
            nascimento: v('nascimento'),
            mae: v('mae'),
            pai: v('pai'),
            serie: serie,
            cidade: v('cidade'),
            uf: v('uf'),
            logradouro: v('logradouro'),
            numero: v('numero'),
            complemento: v('complemento'),
            bairro: v('bairro'),
            observacao: v('observacao'),
            telefone: v('telefone'),
            solicitadaEm: DateTime.now(),
            destinoEscolaId: destino,
          ),
        );
    if (context.mounted) _avisar(context, 'Inscrição registrada');
  }
}
