import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/biblioteca_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_biblioteca.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

Future<List<String>?> _form(
  BuildContext context,
  String titulo,
  List<String> rotulos, {
  List<String> iniciais = const [],
}) async {
  final cs = [
    for (final (k, _) in rotulos.indexed)
      TextEditingController(text: k < iniciais.length ? iniciais[k] : ''),
  ];
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (k, r) in rotulos.indexed)
                TextField(
                  controller: cs[k],
                  decoration: InputDecoration(labelText: r),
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
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  return ok == true ? [for (final c in cs) c.text.trim()] : null;
}

List<String> _lista(String s) => [
  for (final x in s.split(RegExp('[;,]')))
    if (x.trim().isNotEmpty) x.trim(),
];

/// Bibliotecas escolares: acervo unificado, leitores, circulação e
/// relatórios.
class BibliotecaScreen extends ConsumerStatefulWidget {
  const BibliotecaScreen({super.key});

  @override
  ConsumerState<BibliotecaScreen> createState() => _BibliotecaScreenState();
}

class _BibliotecaScreenState extends ConsumerState<BibliotecaScreen> {
  var _aba = 0;

  @override
  Widget build(BuildContext context) {
    const abas = ['Acervo', 'Circulação', 'Leitores', 'Relatórios'];
    return PaginaGestao(
      titulo: 'Bibliotecas',
      subtitulo: 'Acervo unificado da rede, tombos, leitores e empréstimos',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, a) in abas.indexed)
              ChoiceChip(
                label: Text(a),
                selected: _aba == k,
                onSelected: (_) => setState(() => _aba = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        switch (_aba) {
          0 => const _Acervo(),
          1 => const _Circulacao(),
          2 => const _Leitores(),
          _ => const _Relatorios(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Acervo extends ConsumerStatefulWidget {
  const _Acervo();

  @override
  ConsumerState<_Acervo> createState() => _AcervoState();
}

class _AcervoState extends ConsumerState<_Acervo> {
  var _q = '';

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(bibliotecaProvider);
    final n = ref.read(bibliotecaProvider.notifier);
    final escolas = ref.watch(escolasRedeProvider);
    String bib(String id) => escolaPorId(escolas, id)?.nome ?? id;
    final obras = [
      for (final o in e.obras)
        if ('${o.titulo} ${o.autores.join(' ')} ${o.isbn} ${o.cdd} ${o.palavrasChave.join(' ')}'
            .toLowerCase()
            .contains(_q))
          o,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 300,
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Título, autor, ISBN, CDD ou palavra-chave',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _obra(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova obra'),
            ),
            OutlinedButton.icon(
              onPressed: () async => abrirArquivo(
                await gerarPdfEtiquetas([
                  for (final x in e.exemplares)
                    if (u.daRede || x.bibliotecaId == u.escolaId)
                      (
                        x.tombo,
                        e.obra(x.obraId)?.titulo ?? '',
                        e.obra(x.obraId)?.cdd ?? '',
                        bib(x.bibliotecaId),
                      ),
                ]),
                'application/pdf',
              ),
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: const Text('Etiquetas (código de barras)'),
            ),
          ],
        ),
        for (final o in obras)
          CardGestao(
            titulo: o.titulo,
            subtitulo: [
              o.autores.join('; '),
              if (o.tradutor.isNotEmpty) 'trad. ${o.tradutor}',
              if (o.editora.isNotEmpty) o.editora,
              if (o.ano != null) '${o.ano}',
              o.tipo,
              o.idioma,
              if (o.colecao.isNotEmpty) 'Coleção ${o.colecao}',
            ].join(' · '),
            icone: Icons.menu_book_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (o.isbn.isNotEmpty) 'ISBN ${o.isbn}',
                    if (o.issn.isNotEmpty) 'ISSN ${o.issn}',
                    if (o.cdd.isNotEmpty) 'CDD ${o.cdd}',
                    if (o.cdu.isNotEmpty) 'CDU ${o.cdu}',
                    if (o.palavrasChave.isNotEmpty)
                      'Palavras-chave: ${o.palavrasChave.join(', ')}',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 13),
                ),
                if (o.resenha.isNotEmpty)
                  Text(
                    o.resenha,
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                const SizedBox(height: 6),
                for (final x in e.exemplares)
                  if (x.obraId == o.id)
                    Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 10,
                          color: e.disponivel(x)
                              ? CorGestao.success
                              : CorGestao.warning,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Tombo ${x.tombo} · ${bib(x.bibliotecaId)} · ${x.localizacao} · ${x.status.rotulo}${e.aberto(x.tombo) != null ? ' · emprestado' : ''}${x.aquisicao == null ? '' : ' · ${x.modoAquisicao} em ${fmtData(x.aquisicao!)}'}${x.valor > 0 ? ' · ${fmtReais(x.valor, centavos: true)}' : ''}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        PopupMenuButton<StatusExemplar>(
                          tooltip: 'Status',
                          onSelected: (s) => n.statusExemplar(x.tombo, s),
                          itemBuilder: (_) => [
                            for (final s in StatusExemplar.values)
                              PopupMenuItem(value: s, child: Text(s.rotulo)),
                          ],
                        ),
                      ],
                    ),
                TextButton.icon(
                  onPressed: () async {
                    final r = await _form(
                      context,
                      'Tombar exemplar',
                      const [
                        'Tombo *',
                        'Biblioteca (código da escola) *',
                        'Localização física',
                        'Modo de aquisição',
                        'Fornecedor',
                        'Valor (R\$)',
                      ],
                      iniciais: [
                        n.proximoTombo(),
                        u.escolaId ?? 'esc-01',
                        '',
                        'Compra',
                      ],
                    );
                    if (r == null || !context.mounted) return;
                    final erro = n.tombar(
                      Exemplar(
                        tombo: r[0],
                        obraId: o.id,
                        bibliotecaId: r[1],
                        localizacao: r[2],
                        aquisicao: DateTime.now(),
                        modoAquisicao: r[3],
                        fornecedor: r[4],
                        valor: double.tryParse(r[5].replaceAll(',', '.')) ?? 0,
                      ),
                    );
                    if (erro != null) _avisar(context, erro);
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tombar exemplar'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _obra() async {
    final r = await _form(
      context,
      'Nova obra',
      const [
        'Título *',
        'Autores * (separados por ;)',
        'Tipo (livro, periódico, tese...)',
        'Idioma',
        'Editora',
        'Coleção',
        'Tradutor',
        'ISBN',
        'ISSN',
        'CDD',
        'CDU',
        'Palavras-chave (separadas por ;)',
        'Resenha',
        'Ano',
      ],
      iniciais: const ['', '', 'Livro', 'Português'],
    );
    if (r == null || !mounted) return;
    final erro = ref
        .read(bibliotecaProvider.notifier)
        .salvarObra(
          Obra(
            id: 'ob-${ref.read(bibliotecaProvider).obras.length + 1}',
            titulo: r[0],
            autores: _lista(r[1]),
            tipo: r[2],
            idioma: r[3],
            editora: r[4],
            colecao: r[5],
            tradutor: r[6],
            isbn: r[7],
            issn: r[8],
            cdd: r[9],
            cdu: r[10],
            palavrasChave: _lista(r[11]),
            resenha: r[12],
            ano: int.tryParse(r[13]),
          ),
        );
    if (erro != null && mounted) _avisar(context, erro);
  }
}

class _Circulacao extends ConsumerStatefulWidget {
  const _Circulacao();

  @override
  ConsumerState<_Circulacao> createState() => _CirculacaoState();
}

class _CirculacaoState extends ConsumerState<_Circulacao> {
  final _tombo = TextEditingController();
  String? _leitor;

  @override
  void dispose() {
    _tombo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(bibliotecaProvider);
    final n = ref.read(bibliotecaProvider.notifier);
    final hoje = ref.watch(hojeGestaoProvider);
    final leitor = _leitor ?? e.leitores.firstOrNull?.id;
    final abertos = [
      for (final x in e.emprestimos)
        if (x.aberto) x,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CardGestao(
          titulo: 'Empréstimo',
          icone: Icons.swap_horiz_rounded,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 180,
                child: TextField(
                  controller: _tombo,
                  decoration: const InputDecoration(
                    labelText: 'Tombo (leitor de código)',
                  ),
                ),
              ),
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: leitor,
                  decoration: const InputDecoration(labelText: 'Leitor'),
                  items: [
                    for (final l in e.leitores)
                      DropdownMenuItem(
                        value: l.id,
                        child: Text('${l.nome} (${l.grupo.rotulo})'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _leitor = v),
                ),
              ),
              FilledButton(
                onPressed: leitor == null
                    ? null
                    : () => _avisar(
                        context,
                        n.emprestar(_tombo.text.trim(), leitor) ??
                            'Empréstimo registrado',
                      ),
                child: const Text('Emprestar'),
              ),
              OutlinedButton(
                onPressed: () => _avisar(
                  context,
                  n.devolver(_tombo.text.trim()) ?? 'Devolução registrada',
                ),
                child: const Text('Devolver'),
              ),
              OutlinedButton(
                onPressed: () => _avisar(
                  context,
                  n.renovar(_tombo.text.trim()) ?? 'Renovado',
                ),
                child: const Text('Renovar'),
              ),
              OutlinedButton(
                onPressed: leitor == null
                    ? null
                    : () {
                        final x = e.exemplar(_tombo.text.trim());
                        _avisar(
                          context,
                          x == null
                              ? 'Tombo não encontrado'
                              : n.reservar(x.obraId, leitor) ??
                                    'Reserva registrada',
                        );
                      },
                child: const Text('Reservar'),
              ),
            ],
          ),
        ),
        Text(
          'Prazos e limites por grupo: ${GrupoLeitor.values.map((g) => '${g.rotulo} ${g.prazoDias} dias, ${g.limite} obras, ${g.renovacoes} renovações').join(' · ')}',
          style: const TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        TituloSecao('Empréstimos em aberto (${abertos.length})'),
        if (abertos.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum empréstimo em aberto',
            icone: Icons.menu_book_outlined,
          ),
        for (final x in abertos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.bookmark_rounded,
              color: x.atrasado(hoje) ? CorGestao.danger : CorGestao.primary,
            ),
            title: Text(
              '${e.obra(e.exemplar(x.tombo)?.obraId ?? '')?.titulo ?? ''} · tombo ${x.tombo}',
            ),
            subtitle: Text(
              '${e.leitor(x.leitorId)?.nome ?? ''} · saída ${fmtData(x.saida)} · devolver até ${fmtData(x.prevista)}${x.atrasado(hoje) ? ' · ATRASADO' : ''} · ${x.renovacoes} renovação(ões)',
            ),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Renovar',
                  onPressed: () =>
                      _avisar(context, n.renovar(x.tombo) ?? 'Renovado'),
                  icon: const Icon(Icons.autorenew_rounded),
                ),
                IconButton(
                  tooltip: 'Devolver',
                  onPressed: () =>
                      _avisar(context, n.devolver(x.tombo) ?? 'Devolvido'),
                  icon: const Icon(Icons.assignment_return_outlined),
                ),
              ],
            ),
          ),
        if (e.reservas.isNotEmpty) ...[
          TituloSecao('Reservas'),
          for (final (o, l) in e.reservas)
            Text('${e.obra(o)?.titulo ?? o} — ${e.leitor(l)?.nome ?? l}'),
        ],
      ],
    );
  }
}

class _Leitores extends ConsumerWidget {
  const _Leitores();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(bibliotecaProvider);
    final n = ref.read(bibliotecaProvider.notifier);
    final u = ref.watch(usuarioGestaoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () async {
                final r = await _form(context, 'Novo leitor', const [
                  'Nome *',
                  'Data de nascimento (dd/mm/aaaa)',
                  'CPF',
                  'Endereço',
                  'Telefone',
                ]);
                if (r == null || !context.mounted) return;
                final d = r[1].split('/');
                final erro = n.salvarLeitor(
                  Leitor(
                    id: n.novoIdLeitor(),
                    nome: r[0],
                    grupo: GrupoLeitor.comunidade,
                    nascimento: d.length == 3
                        ? DateTime.tryParse(
                            '${d[2]}-${d[1].padLeft(2, '0')}-${d[0].padLeft(2, '0')}',
                          )
                        : null,
                    cpf: r[2],
                    endereco: r[3],
                    telefone: r[4],
                  ),
                );
                if (erro != null) _avisar(context, erro);
              },
              icon: const Icon(Icons.person_add_alt_rounded, size: 18),
              label: const Text('Leitor da comunidade'),
            ),
            OutlinedButton.icon(
              onPressed: () => _importar(context, ref, true),
              icon: const Icon(Icons.school_outlined, size: 18),
              label: const Text('Buscar aluno da rede'),
            ),
            OutlinedButton.icon(
              onPressed: () => _importar(context, ref, false),
              icon: const Icon(Icons.badge_outlined, size: 18),
              label: const Text('Buscar servidor da rede'),
            ),
            OutlinedButton.icon(
              onPressed: () async => abrirArquivo(
                await gerarPdfCarteirinhasLeitor(orgaoEducacao, [
                  for (final l in e.leitores) (l.id, l.nome, l.grupo.rotulo),
                ]),
                'application/pdf',
              ),
              icon: const Icon(Icons.credit_card_rounded, size: 18),
              label: const Text('Carteirinhas'),
            ),
          ],
        ),
        if (!u.daRede) const SizedBox(height: 4),
        for (final l in e.leitores)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AvatarIniciais(l.nome),
            title: Text('${l.nome} · ${l.grupo.rotulo}'),
            subtitle: Text(
              [
                if (l.nascimento != null) fmtData(l.nascimento!),
                if (l.cpf.isNotEmpty) 'CPF ${l.cpf}',
                if (l.endereco.isNotEmpty) l.endereco,
                if (l.telefone.isNotEmpty) l.telefone,
              ].join(' · '),
            ),
          ),
      ],
    );
  }

  /// Traz o cadastro da rede sem redigitar (888).
  Future<void> _importar(
    BuildContext context,
    WidgetRef ref,
    bool aluno,
  ) async {
    final n = ref.read(bibliotecaProvider.notifier);
    final alunos = ref.read(alunosProvider);
    final servidores = ref.read(frequenciaProvider).servidores;
    final opcoes = aluno
        ? [for (final a in alunos) (a.id, a.nome)]
        : [for (final s in servidores) (s.id, s.nome)];
    final id = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(aluno ? 'Aluno da rede' : 'Servidor da rede'),
        children: [
          for (final (id, nome) in opcoes)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, id),
              child: Text(nome),
            ),
        ],
      ),
    );
    if (id == null || !context.mounted) return;
    final erro = n.salvarLeitor(
      aluno
          ? leitorDeAluno(
              n.novoIdLeitor(),
              alunos.firstWhere((a) => a.id == id),
            )
          : leitorDeServidor(
              n.novoIdLeitor(),
              servidores.firstWhere((s) => s.id == id),
            ),
    );
    _avisar(context, erro ?? 'Leitor cadastrado');
  }
}

Leitor leitorDeAluno(String id, AlunoEscolar a) => Leitor(
  id: id,
  nome: a.nome,
  grupo: GrupoLeitor.aluno,
  cpf: a.cpf,
  endereco: a.endereco,
  telefone: a.responsavelContato,
  nascimento: _dataBr(a.dataNascimento),
  origemId: a.id,
);

Leitor leitorDeServidor(String id, Servidor s) => Leitor(
  id: id,
  nome: s.nome,
  grupo: s.professorId != null ? GrupoLeitor.professor : GrupoLeitor.servidor,
  cpf: s.cpf,
  origemId: s.id,
);

class _Relatorios extends ConsumerStatefulWidget {
  const _Relatorios();

  @override
  ConsumerState<_Relatorios> createState() => _RelatoriosState();
}

class _RelatoriosState extends ConsumerState<_Relatorios> {
  String? _leitor;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(bibliotecaProvider);
    final hoje = ref.watch(hojeGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    String bib(String id) => escolaPorId(escolas, id)?.nome ?? id;
    String titulo(String tombo) =>
        e.obra(e.exemplar(tombo)?.obraId ?? '')?.titulo ?? '';
    String situacao(Emprestimo x) => x.devolucao != null
        ? 'Devolvido'
        : x.atrasado(hoje)
        ? 'Atrasado'
        : 'Em aberto';
    final leitor = _leitor ?? e.leitores.firstOrNull?.id;
    final historico = [
      for (final x in e.emprestimos)
        if (x.leitorId == leitor) x,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Exemplares por biblioteca',
                const ['Biblioteca', 'Tombo', 'Obra', 'Localização', 'Status'],
                [
                  for (final x in e.exemplares)
                    [
                      bib(x.bibliotecaId),
                      x.tombo,
                      e.obra(x.obraId)?.titulo ?? '',
                      x.localizacao,
                      x.status.rotulo,
                    ],
                ]..sort((a, b) => a[0].compareTo(b[0])),
                excel: true,
                unidade: 'Bibliotecas',
              ),
              child: const Text('Exemplares por biblioteca'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Empréstimos por biblioteca e leitor',
                const [
                  'Biblioteca',
                  'Leitor',
                  'Obra',
                  'Tombo',
                  'Saída',
                  'Prevista',
                  'Situação',
                ],
                [
                  for (final x in e.emprestimos)
                    [
                      bib(e.exemplar(x.tombo)?.bibliotecaId ?? ''),
                      e.leitor(x.leitorId)?.nome ?? '',
                      titulo(x.tombo),
                      x.tombo,
                      fmtData(x.saida),
                      fmtData(x.prevista),
                      situacao(x),
                    ],
                ],
                excel: true,
                unidade: 'Bibliotecas',
              ),
              child: const Text('Empréstimos'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Devoluções por biblioteca',
                const ['Biblioteca', 'Obra', 'Tombo', 'Leitor', 'Devolução'],
                [
                  for (final x in e.emprestimos)
                    if (x.devolucao != null)
                      [
                        bib(e.exemplar(x.tombo)?.bibliotecaId ?? ''),
                        titulo(x.tombo),
                        x.tombo,
                        e.leitor(x.leitorId)?.nome ?? '',
                        fmtData(x.devolucao!),
                      ],
                ],
                excel: true,
                unidade: 'Bibliotecas',
              ),
              child: const Text('Devoluções'),
            ),
          ],
        ),
        TituloSecao('Histórico do leitor'),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: leitor,
          decoration: const InputDecoration(labelText: 'Leitor'),
          items: [
            for (final l in e.leitores)
              DropdownMenuItem(value: l.id, child: Text(l.nome)),
          ],
          onChanged: (v) => setState(() => _leitor = v),
        ),
        if (historico.isEmpty) const Text('Sem empréstimos.'),
        for (final x in historico)
          Text(
            '${fmtData(x.saida)} · ${titulo(x.tombo)} · ${situacao(x)} · ${x.devolucao != null ? 'devolvido em ${fmtData(x.devolucao!)}' : 'prevista ${fmtData(x.prevista)}'}',
          ),
        if (historico.isNotEmpty)
          OutlinedButton(
            onPressed: () => exportarTabela(
              'Extrato do leitor — ${e.leitor(leitor ?? '')?.nome ?? ''}',
              const [
                'Obra',
                'Tombo',
                'Empréstimo',
                'Situação',
                'Devolução / prevista',
              ],
              [
                for (final x in historico)
                  [
                    titulo(x.tombo),
                    x.tombo,
                    fmtData(x.saida),
                    situacao(x),
                    fmtData(x.devolucao ?? x.prevista),
                  ],
              ],
              excel: false,
              unidade: 'Bibliotecas',
            ),
            child: const Text('Extrato (PDF)'),
          ),
      ],
    );
  }
}

/// dd/mm/aaaa → data.
DateTime? _dataBr(String s) {
  final d = s.split('/');
  return d.length == 3
      ? DateTime.tryParse(
          '${d[2]}-${d[1].padLeft(2, '0')}-${d[0].padLeft(2, '0')}',
        )
      : null;
}
