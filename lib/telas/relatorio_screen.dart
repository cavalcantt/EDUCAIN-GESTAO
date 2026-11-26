import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/sistema_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/relatorios_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_relatorio.dart';
import '../exportar/xlsx.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'relatorios_screen.dart';

/// Um relatório gerado: tabela (com cópia em CSV) ou documento (com cópia
/// do texto). Relatório de escola pede a unidade; de aluno, o aluno.
class RelatorioScreen extends ConsumerStatefulWidget {
  const RelatorioScreen({
    super.key,
    required this.relatorioId,
    this.escolaId,
    this.alunoId,
  });

  final String relatorioId;
  final String? escolaId;
  final String? alunoId;

  @override
  ConsumerState<RelatorioScreen> createState() => _RelatorioScreenState();
}

class _RelatorioScreenState extends ConsumerState<RelatorioScreen> {
  late String? _escola = widget.escolaId;
  late String? _aluno = widget.alunoId;

  var _gerandoPdf = false;

  void _avisar(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _copiar(String texto, String aviso) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (mounted) _avisar(aviso);
  }

  /// relatorio-mapa-de-matriculas-28-10-2026.pdf
  String _arquivo(Relatorio r, String ext) {
    final base = r.titulo
        .toLowerCase()
        .replaceAll(RegExp('[áàâã]'), 'a')
        .replaceAll(RegExp('[éê]'), 'e')
        .replaceAll('í', 'i')
        .replaceAll(RegExp('[óôõ]'), 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final hoje = fmtData(ref.read(hojeGestaoProvider)).replaceAll('/', '-');
    return '$base-$hoje.$ext';
  }

  Future<void> _pdf(Relatorio r, ResultadoRelatorio res, String? alvo) async {
    setState(() => _gerandoPdf = true);
    try {
      final u = ref.read(usuarioGestaoProvider);
      final bytes = await gerarPdfRelatorio(
        relatorio: r,
        resultado: res,
        orgao: '${u.secretaria} · ${u.municipio}',
        emitidoEm: ref.read(hojeGestaoProvider),
        alvo: alvo,
        aviso: avisoExemplo,
        codigoValidacao: ref
            .read(sistemaProvider.notifier)
            .emitir(r.titulo, alvo ?? '', u.nome),
        urlValidacao: urlPublica,
      );
      baixarArquivo(bytes, _arquivo(r, 'pdf'), 'application/pdf');
      if (mounted) _avisar('PDF gerado: ${_arquivo(r, 'pdf')}');
    } finally {
      if (mounted) setState(() => _gerandoPdf = false);
    }
  }

  void _excel(Relatorio r, ResultadoRelatorio res, String? alvo) {
    final u = ref.read(usuarioGestaoProvider);
    final bytes = gerarXlsx(
      titulo: r.titulo,
      subtitulo: [
        ?alvo,
        '${u.secretaria} · ${u.municipio}',
        'Emitido em ${fmtData(ref.read(hojeGestaoProvider))}',
      ].join(' · '),
      colunas: res.colunas,
      linhas: res.linhas,
      total: res.total,
      aba: r.titulo,
    );
    baixarArquivo(
      bytes,
      _arquivo(r, 'xlsx'),
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    _avisar('Planilha gerada: ${_arquivo(r, 'xlsx')}');
  }

  @override
  Widget build(BuildContext context) {
    final r = relatorioPorId(widget.relatorioId);
    if (r == null) {
      return PaginaGestao(
        titulo: 'Relatório não encontrado',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Esse relatório não existe',
            acao: FilledButton(
              onPressed: () => context.go('/relatorios'),
              child: const Text('Ver todos os relatórios'),
            ),
          ),
        ],
      );
    }
    final escolas = ref.watch(escolasProvider);
    final alunosTodos = ref.watch(alunosProvider);
    final dados = DadosRelatorio(
      escolas: escolas,
      turmas: ref.watch(turmasProvider),
      alunos: alunosTodos,
      solicitacoes: ref.watch(solicitacoesProvider),
      despesas: ref.watch(despesasProvider),
      censo: ref.watch(itensCensoProvider),
      contas: ref.watch(contasProvider),
      professores: ref.watch(professoresProvider),
      hoje: ref.watch(hojeGestaoProvider),
    );

    // escola padrão: a primeira que tem alunos de exemplo
    final escolasComAlunos = [
      for (final e in escolas)
        if (alunosTodos.any((a) => a.escolaId == e.id)) e,
    ];
    final porAluno = r.escopo == EscopoRelatorio.aluno;
    if (r.escopo == EscopoRelatorio.escola &&
        (_escola == null || escolaPorId(escolas, _escola!) == null)) {
      _escola = (escolasComAlunos.isEmpty ? escolas : escolasComAlunos)
          .firstOrNull
          ?.id;
    }
    if (porAluno && _escola != null && escolaPorId(escolas, _escola!) == null) {
      _escola = null;
    }
    final alunosDaEscola = [
      for (final a in alunosTodos)
        if (_escola == null || a.escolaId == _escola) a,
    ]..sort((x, y) => x.nome.compareTo(y.nome));
    // aberto pelo menu (sem aluno): a secretaria escolhe no filtro
    if (porAluno &&
        _aluno != null &&
        alunosDaEscola.every((a) => a.id != _aluno)) {
      _aluno = null;
    }

    final largo = ehLargo(context);
    final filtros = <Widget>[
      // a secretaria escolar só tem a própria unidade: não precisa escolher
      if (r.escopo != EscopoRelatorio.rede && escolas.length > 1)
        SizedBox(
          width: largo ? 360 : double.infinity,
          child: DropdownButtonFormField<String?>(
            initialValue: _escola,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Unidade'),
            items: [
              if (porAluno)
                const DropdownMenuItem(
                  value: null,
                  child: Text('Todas as unidades'),
                ),
              for (final e
                  in porAluno && escolasComAlunos.isNotEmpty
                      ? escolasComAlunos
                      : escolas)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(e.nome, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() {
              _escola = v;
              _aluno = null;
            }),
          ),
        ),
      if (porAluno)
        SizedBox(
          width: largo ? 360 : double.infinity,
          child: DropdownMenu<String>(
            key: ValueKey('$_escola|$_aluno'),
            initialSelection: _aluno,
            label: const Text('Aluno'),
            hintText: 'Digite o nome ou a matrícula',
            leadingIcon: const Icon(Icons.search_rounded),
            enableFilter: true,
            requestFocusOnTap: true,
            expandedInsets: EdgeInsets.zero,
            menuHeight: 320,
            filterCallback: (itens, texto) {
              final t = texto.toLowerCase();
              return [
                for (final i in itens)
                  if (i.label.toLowerCase().contains(t)) i,
              ];
            },
            dropdownMenuEntries: [
              for (final a in alunosDaEscola)
                DropdownMenuEntry(
                  value: a.id,
                  label: '${a.nome} · ${a.matricula}',
                ),
            ],
            onSelected: (v) => setState(() => _aluno = v),
          ),
        ),
    ];

    if (porAluno && _aluno == null) {
      return PaginaGestao(
        titulo: r.titulo,
        subtitulo: r.descricao,
        voltar: true,
        children: [
          Wrap(spacing: 12, runSpacing: 12, children: filtros),
          const SizedBox(height: 14),
          if (alunosDaEscola.isEmpty)
            const CardGestao(
              child: VazioGestao(
                titulo: 'Nenhum aluno cadastrado aqui',
                texto: 'Matricule um aluno pra emitir os documentos dele.',
                icone: Icons.person_off_rounded,
              ),
            )
          else
            CardGestao(
              titulo: 'Escolha o aluno',
              subtitulo:
                  'Busque no filtro acima ou toque no nome. '
                  '${alunosDaEscola.length} alunos',
              icone: Icons.person_search_rounded,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in alunosDaEscola)
                    ActionChip(
                      avatar: CircleAvatar(
                        backgroundColor: CorGestao.primarySoft,
                        child: Text(
                          a.iniciais,
                          style: const TextStyle(fontSize: 9),
                        ),
                      ),
                      label: Text(a.nome),
                      onPressed: () => setState(() => _aluno = a.id),
                    ),
                ],
              ),
            ),
        ],
      );
    }

    final res = r.gerar(dados, switch (r.escopo) {
      EscopoRelatorio.rede => null,
      EscopoRelatorio.escola => _escola,
      EscopoRelatorio.aluno => _aluno,
    });
    final cor = corDoGrupo(r.grupo);
    final alvo = switch (r.escopo) {
      EscopoRelatorio.rede => null,
      EscopoRelatorio.escola => escolaPorId(escolas, _escola ?? '')?.nome,
      EscopoRelatorio.aluno => alunoPorId(alunosTodos, _aluno ?? '')?.nome,
    };
    final resumo = resumoDoRelatorio(r, res);

    return PaginaGestao(
      titulo: r.titulo,
      subtitulo: r.descricao,
      voltar: true,
      acoes: [
        FilledButton.icon(
          onPressed: _gerandoPdf ? null : () => _pdf(r, res, alvo),
          icon: _gerandoPdf
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.picture_as_pdf_rounded, size: 18),
          label: const Text('PDF'),
        ),
        if (!res.ehDocumento)
          OutlinedButton.icon(
            onPressed: () => _excel(r, res, alvo),
            icon: const Icon(Icons.grid_on_rounded, size: 18),
            label: const Text('Excel'),
          ),
        if (res.ehDocumento)
          OutlinedButton.icon(
            onPressed: () => _copiar(res.documento!, 'Texto copiado'),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar texto'),
          )
        else
          OutlinedButton.icon(
            onPressed: () => _copiar(
              res.csv,
              'Tabela copiada (CSV): cole no Excel ou Planilhas',
            ),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar CSV'),
          ),
      ],
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            EtiquetaGestao(r.grupo.titulo, cor: cor),
            EtiquetaGestao(
              r.periodicidade,
              cor: cor,
              icone: Icons.schedule_rounded,
            ),
            EtiquetaGestao(
              r.fonte,
              cor: CorGestao.textSecondary,
              icone: Icons.account_balance_outlined,
            ),
          ],
        ),
        if (filtros.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 12, children: filtros),
        ],
        if (resumo.isNotEmpty && !res.ehDocumento) ...[
          const SizedBox(height: 14),
          Entrada(
            indice: 0,
            child: CardGestao(
              titulo: 'Resumo',
              subtitulo: 'Vai no topo do PDF, junto com a explicação',
              icone: Icons.summarize_rounded,
              corIcone: cor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final d in resumo)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 8),
                            child: Icon(Icons.circle, size: 6, color: cor),
                          ),
                          Expanded(child: Text(d)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Entrada(
          indice: 1,
          child: res.ehDocumento
              ? _Documento(texto: res.documento!)
              : _Tabela(resultado: res, cor: cor),
        ),
        if (res.observacao != null) AvisoExemplo(res.observacao!),
        const AvisoExemplo(avisoExemplo),
      ],
    );
  }
}

class _Tabela extends StatelessWidget {
  const _Tabela({required this.resultado, required this.cor});
  final ResultadoRelatorio resultado;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final r = resultado;
    if (r.linhas.isEmpty) {
      return const CardGestao(
        child: VazioGestao(
          titulo: 'Nada pra mostrar aqui',
          texto: 'Não há registros pra este filtro.',
          icone: Icons.inbox_rounded,
        ),
      );
    }
    TextStyle? negrito(bool b) =>
        b ? const TextStyle(fontWeight: FontWeight.w800) : null;
    return CardGestao(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              '${r.linhas.length} '
              '${r.linhas.length == 1 ? 'linha' : 'linhas'}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: CorGestao.textSecondary,
              ),
            ),
          ),
          // a tabela ocupa o cartão todo (e rola de lado se não couber)
          LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: c.maxWidth),
                child: DataTable(
                  headingRowColor: WidgetStatePropertyAll(
                    cor.withValues(alpha: .07),
                  ),
                  headingTextStyle: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: cor,
                    fontSize: 12.5,
                  ),
                  dataTextStyle: const TextStyle(
                    fontSize: 13,
                    color: CorGestao.textPrimary,
                  ),
                  columnSpacing: 22,
                  columns: [
                    for (final c in r.colunas) DataColumn(label: Text(c)),
                  ],
                  rows: [
                    for (final l in r.linhas)
                      DataRow(cells: [for (final c in l) DataCell(Text(c))]),
                    if (r.total != null)
                      DataRow(
                        color: const WidgetStatePropertyAll(
                          CorGestao.background,
                        ),
                        cells: [
                          for (final c in r.total!)
                            DataCell(Text(c, style: negrito(true))),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Documento extends StatelessWidget {
  const _Documento({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Container(
        padding: const EdgeInsets.fromLTRB(32, 36, 32, 40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: CorGestao.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: SelectableText(
          texto,
          style: const TextStyle(fontSize: 14, height: 1.6),
        ),
      ),
    ),
  );
}
