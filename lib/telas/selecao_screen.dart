import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/selecao_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_frequencia.dart' show gerarPdfTabelaFrequencia;
import '../exportar/pdf_relatorio.dart' show latin1;
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _situacao(Candidatura c) => switch (c.situacao) {
  Situacao.analise => 'Em análise',
  Situacao.deferido => 'Deferida',
  Situacao.indeferido => 'Indeferida',
};

String _boleto(Boleto b) => switch (b) {
  Boleto.pendente => 'Boleto pendente',
  Boleto.pago => 'Pago (compensado)',
  Boleto.isencaoSolicitada => 'Isenção solicitada',
  Boleto.isento => 'Isento',
};

pw.Widget _t(String s, {double tam = 10, bool negrito = false}) => pw.Text(
  latin1(s),
  style: pw.TextStyle(
    fontSize: tam,
    fontWeight: negrito ? pw.FontWeight.bold : null,
  ),
);

Future<void> _pdfSimples(
  String arquivo,
  String titulo,
  List<pw.Widget> corpo,
) async {
  final doc = pw.Document(title: latin1(titulo), author: 'EducaIN');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      header: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _t(orgaoEducacao, negrito: true),
          _t(titulo, tam: 14, negrito: true),
          pw.SizedBox(height: 10),
        ],
      ),
      build: (_) => corpo,
    ),
  );
  baixarArquivo(await doc.save(), arquivo, 'application/pdf');
}

/// Comprovante de inscrição (800, 1118).
Future<void> comprovanteSelecao(ProcessoSelecao p, Candidatura c) {
  final f = p.funcoes.firstWhere((x) => x.id == c.funcaoId);
  return _pdfSimples(
    'comprovante-${c.numero}.pdf',
    'Comprovante de inscrição — ${p.titulo}',
    [
      _t('Inscrição nº ${c.numero} · ${fmtData(c.em)}', negrito: true),
      _t('Função: ${f.nome}'),
      _t('Nome: ${c.nome} · RG ${c.rg} · nascimento ${c.nascimento}'),
      _t('E-mail: ${c.email} · telefone ${c.telefone}'),
      _t('Endereço: ${c.endereco}'),
      pw.SizedBox(height: 8),
      _t('Documentos anexados:', negrito: true),
      for (final d in c.documentos) _t('• ${d.tipo}: ${d.nome}'),
      if (c.condicaoEspecial.isNotEmpty)
        _t('Condição especial: ${c.condicaoEspecial}'),
      if (c.deficiencia.isNotEmpty)
        _t('Deficiência declarada: ${c.deficiencia}'),
    ],
  );
}

/// Documento de arrecadação de demonstração (1119).
Future<void> boletoSelecao(ProcessoSelecao p, Candidatura c) {
  final f = p.funcoes.firstWhere((x) => x.id == c.funcaoId);
  final cod = codigoBoleto(c, f);
  return _pdfSimples(
    'boleto-${c.numero}.pdf',
    'Taxa de inscrição — ${p.titulo}',
    [
      _t(
        'DEMONSTRAÇÃO — o boleto oficial depende do convênio bancário da Prefeitura.',
        negrito: true,
      ),
      pw.SizedBox(height: 8),
      _t(
        'Sacado: ${c.nome} · CPF ***.${c.cpf.substring(3, 6)}.${c.cpf.substring(6, 9)}-**',
      ),
      _t('Inscrição ${c.numero} · ${f.nome}'),
      _t(
        'Valor: ${fmtReais(f.taxa)} · vencimento ${fmtData(p.inscricaoAte)}',
        negrito: true,
      ),
      pw.SizedBox(height: 14),
      pw.BarcodeWidget(
        barcode: pw.Barcode.itf(),
        data: cod,
        height: 50,
        width: 420,
        drawText: false,
      ),
      _t(cod, tam: 9),
    ],
  );
}

/// Requerimento de isenção (1117).
Future<void> requerimentoIsencao(
  ProcessoSelecao p,
  Candidatura c,
) => _pdfSimples('isencao-${c.numero}.pdf', 'Requerimento de isenção da taxa', [
  _t(
    'Eu, ${c.nome}, inscrição nº ${c.numero} no ${p.titulo}, requeiro a isenção da taxa de inscrição, nos termos do edital, e anexo os comprovantes.',
  ),
  pw.SizedBox(height: 40),
  _t('Guararapes, ${fmtData(DateTime.now())}.'),
  pw.SizedBox(height: 40),
  _t('Assinatura do(a) candidato(a)'),
]);

// ── área pública (798 a 801, 804, 1109 a 1119, 1127, 1137, 1144) ────────

class SelecaoPublicoScreen extends ConsumerStatefulWidget {
  const SelecaoPublicoScreen({super.key});

  @override
  ConsumerState<SelecaoPublicoScreen> createState() => _SelecaoPublicoState();
}

class _SelecaoPublicoState extends ConsumerState<SelecaoPublicoScreen> {
  String? _processo;
  String? _numero;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(selecaoProvider);
    final abertos = [
      for (final p in e.processos)
        if (!p.encerrado) p,
    ];
    final p = _processo == null ? null : e.processo(_processo!);
    final c = _numero == null ? null : e.candidatura(_numero!);
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Processos seletivos da Educação',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                Text(
                  orgaoEducacao,
                  style: const TextStyle(color: CorGestao.textSecondary),
                ),
                const SizedBox(height: 14),
                if (c != null)
                  _Acompanhar(c: c, sair: () => setState(() => _numero = null))
                else if (p != null)
                  _Inscricao(
                    p: p,
                    voltar: () => setState(() => _processo = null),
                    pronto: (n) => setState(() {
                      _processo = null;
                      _numero = n;
                    }),
                  )
                else ...[
                  for (final x in abertos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CardGestao(
                        titulo: x.titulo,
                        subtitulo:
                            '${x.tipo.rotulo} · inscrições até ${fmtData(x.inscricaoAte)}',
                        icone: Icons.campaign_rounded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final f in x.funcoes)
                              Text(
                                '• ${f.nome} (${f.quadro})${f.taxa > 0 ? ' — taxa ${fmtReais(f.taxa)}' : ''}',
                              ),
                            const SizedBox(height: 8),
                            FilledButton(
                              onPressed: DateTime.now().isAfter(x.inscricaoAte)
                                  ? null
                                  : () => setState(() => _processo = x.id),
                              child: const Text('Ver edital e inscrever-se'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  _Entrar(aoEntrar: (n) => setState(() => _numero = n)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Entrar extends ConsumerStatefulWidget {
  const _Entrar({required this.aoEntrar});
  final ValueChanged<String> aoEntrar;

  @override
  ConsumerState<_Entrar> createState() => _EntrarState();
}

class _EntrarState extends ConsumerState<_Entrar> {
  final _n = TextEditingController(), _cpf = TextEditingController();
  String? _erro;

  @override
  Widget build(BuildContext context) {
    return CardGestao(
      titulo: 'Já me inscrevi',
      subtitulo: 'Nova via do comprovante, boleto, recursos e resultado',
      icone: Icons.login_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _n,
            decoration: const InputDecoration(labelText: 'Número de inscrição'),
          ),
          TextField(
            controller: _cpf,
            decoration: const InputDecoration(labelText: 'CPF'),
          ),
          if (_erro != null)
            Text(_erro!, style: const TextStyle(color: CorGestao.danger)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () {
                final c = ref
                    .read(selecaoProvider.notifier)
                    .acessar(_n.text, _cpf.text);
                c == null
                    ? setState(() => _erro = 'Inscrição ou CPF não conferem')
                    : widget.aoEntrar(c.numero);
              },
              child: const Text('Acessar inscrição'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Inscricao extends ConsumerStatefulWidget {
  const _Inscricao({
    required this.p,
    required this.voltar,
    required this.pronto,
  });
  final ProcessoSelecao p;
  final VoidCallback voltar;
  final ValueChanged<String> pronto;

  @override
  ConsumerState<_Inscricao> createState() => _InscricaoState();
}

class _InscricaoState extends ConsumerState<_Inscricao> {
  final _c = {
    for (final k in [
      'nome',
      'cpf',
      'rg',
      'nasc',
      'email',
      'email2',
      'tel',
      'end',
      'cond',
      'def',
    ])
      k: TextEditingController(),
  };
  late String _funcao = widget.p.funcoes.first.id;
  bool _ciente = false, _jurado = false, _processo = false, _isencao = false;
  final _docs = <DocumentoCandidato>[];
  String? _erro;

  Future<void> _anexar(String tipo) async {
    final fs = await FilePicker.pickFiles(dialogTitle: tipo);
    if (fs.isEmpty) return;
    final b = await fs.first.readAsBytes();
    setState(
      () => _docs.add(DocumentoCandidato(tipo, fs.first.name, bytes: b)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final taxa = p.funcoes.firstWhere((f) => f.id == _funcao).taxa;
    Widget campo(String k, String r) => TextField(
      controller: _c[k],
      decoration: InputDecoration(labelText: r),
    );
    return CardGestao(
      titulo: p.titulo,
      icone: Icons.assignment_ind_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Edital'),
            children: [Text(p.edital)],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _ciente,
            onChanged: (v) => setState(() => _ciente = v ?? false),
            title: const Text('Declaro estar ciente das normas do edital'),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _funcao,
            decoration: const InputDecoration(labelText: 'Função'),
            items: [
              for (final f in p.funcoes)
                DropdownMenuItem(
                  value: f.id,
                  child: Text(f.nome, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _funcao = v ?? _funcao),
          ),
          campo('nome', 'Nome completo *'),
          campo('cpf', 'CPF *'),
          campo('rg', 'RG *'),
          campo('nasc', 'Nascimento (dd/mm/aaaa) *'),
          campo('end', 'Endereço completo'),
          campo('tel', 'Telefone com DDD'),
          campo('email', 'E-mail *'),
          campo('email2', 'Confirme o e-mail *'),
          if (p.tipo == TipoProcesso.seletivo) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _jurado,
              onChanged: (v) => setState(() => _jurado = v),
              title: const Text('Exerci a função de jurado'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _processo,
              onChanged: (v) => setState(() => _processo = v),
              title: const Text(
                'Respondo a processo administrativo ou criminal / em órgão de proteção à criança',
              ),
            ),
            campo(
              'cond',
              'Condição especial para a prova (deficiência, gestação, lactação)',
            ),
          ],
          campo('def', 'Deficiência (se houver)'),
          if (taxa > 0)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isencao,
              onChanged: (v) => setState(() => _isencao = v),
              title: Text('Solicito isenção da taxa de ${fmtReais(taxa)}'),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in [
                'Documento com foto (frente)',
                'Documento com foto (verso)',
                'Comprovante de habilitação',
                'Laudo da deficiência',
              ])
                OutlinedButton(onPressed: () => _anexar(t), child: Text(t)),
            ],
          ),
          for (final (i, d) in _docs.indexed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${d.tipo}: ${d.nome}'),
              trailing: IconButton(
                onPressed: () => setState(() => _docs.removeAt(i)),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          if (_erro != null)
            Text(_erro!, style: const TextStyle(color: CorGestao.danger)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: () {
                  final v = {
                    for (final MapEntry(key: k, value: c) in _c.entries)
                      k: c.text,
                  };
                  final r = ref
                      .read(selecaoProvider.notifier)
                      .inscrever(
                        processoId: p.id,
                        funcaoId: _funcao,
                        ciente: _ciente,
                        nome: v['nome']!,
                        cpf: v['cpf']!,
                        rg: v['rg']!,
                        nascimento: v['nasc']!,
                        email: v['email']!,
                        emailConfirmacao: v['email2']!,
                        telefone: v['tel']!,
                        endereco: v['end']!,
                        documentos: [..._docs],
                        jurado: _jurado,
                        condicaoEspecial: v['cond']!,
                        respondeProcesso: _processo,
                        deficiencia: v['def']!,
                        pedeIsencao: _isencao,
                      );
                  if (r.erro != null) {
                    setState(() => _erro = r.erro);
                  } else {
                    widget.pronto(r.candidatura!.numero);
                  }
                },
                child: const Text('Concluir inscrição'),
              ),
              TextButton(onPressed: widget.voltar, child: const Text('Voltar')),
            ],
          ),
        ],
      ),
    );
  }
}

class _Acompanhar extends ConsumerWidget {
  const _Acompanhar({required this.c, required this.sair});
  final Candidatura c;
  final VoidCallback sair;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(selecaoProvider);
    final p = e.processo(c.processoId)!;
    final f = p.funcoes.firstWhere((x) => x.id == c.funcaoId);
    final classif = classificarCandidatos([
      for (final x in e.candidaturas)
        if (x.processoId == p.id && x.funcaoId == c.funcaoId) x,
    ], p);
    final pos = classif.indexWhere((x) => x.numero == c.numero);
    Future<void> recurso(FaseRecurso fase) async {
      final t = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Recurso — ${fase.rotulo}'),
          content: SizedBox(
            width: 420,
            child: TextField(
              controller: t,
              maxLines: 4,
              minLines: 2,
              decoration: const InputDecoration(labelText: 'Fundamentação *'),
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
      );
      if (ok == true && context.mounted) {
        _avisar(
          context,
          ref.read(selecaoProvider.notifier).recorrer(c.numero, fase, t.text) ??
              'Recurso enviado',
        );
      }
    }

    return CardGestao(
      titulo: 'Inscrição ${c.numero}',
      subtitulo: '${p.titulo} · ${f.nome}',
      icone: Icons.badge_rounded,
      acao: IconButton(
        tooltip: 'Sair',
        onPressed: sair,
        icon: const Icon(Icons.logout_rounded),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              EtiquetaGestao(
                _situacao(c),
                cor: c.situacao == Situacao.deferido
                    ? CorGestao.success
                    : c.situacao == Situacao.indeferido
                    ? CorGestao.danger
                    : CorGestao.warning,
              ),
              if (p.tipo == TipoProcesso.seletivo)
                EtiquetaGestao(_boleto(c.boleto), cor: CorGestao.primary),
              if (c.sala != null)
                EtiquetaGestao('Prova: ${c.sala}', cor: CorGestao.roxo),
              if (pos >= 0 && c.respostas.isNotEmpty)
                EtiquetaGestao(
                  '${pos + 1}º lugar · ${fmtDec(totalSelecao(c, p), 2)} pontos',
                  cor: CorGestao.success,
                ),
            ],
          ),
          if (c.motivo.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Motivo: ${c.motivo}'),
            ),
          for (final r in c.recursos)
            Text(
              'Recurso (${r.fase.rotulo.toLowerCase()}): ${r.deferido == null
                  ? 'em análise'
                  : r.deferido!
                  ? 'DEFERIDO'
                  : 'INDEFERIDO'}${r.resposta.isEmpty ? '' : ' — ${r.resposta}'}',
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => comprovanteSelecao(p, c),
                icon: const Icon(Icons.receipt_long_rounded, size: 18),
                label: const Text('Comprovante'),
              ),
              if (c.boleto == Boleto.pendente)
                OutlinedButton.icon(
                  onPressed: () => boletoSelecao(p, c),
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('Boleto'),
                ),
              if (c.boleto == Boleto.isencaoSolicitada)
                OutlinedButton.icon(
                  onPressed: () => requerimentoIsencao(p, c),
                  icon: const Icon(Icons.request_quote_outlined, size: 18),
                  label: const Text('Requerimento de isenção'),
                ),
              if (c.situacao == Situacao.indeferido)
                FilledButton.tonal(
                  onPressed: () => recurso(FaseRecurso.inscricao),
                  child: const Text('Recurso contra indeferimento'),
                ),
              if (c.situacao == Situacao.deferido &&
                  p.tipo == TipoProcesso.seletivo) ...[
                OutlinedButton(
                  onPressed: () => recurso(FaseRecurso.gabarito),
                  child: const Text('Recurso de gabarito'),
                ),
                OutlinedButton(
                  onPressed: () => recurso(FaseRecurso.classificacao),
                  child: const Text('Recurso de classificação'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ── área da SME (802 a 809, 1120 a 1147) ─────────────────────────────────

class SelecaoScreen extends ConsumerStatefulWidget {
  const SelecaoScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<SelecaoScreen> createState() => _SelecaoScreenState();
}

class _SelecaoScreenState extends ConsumerState<SelecaoScreen> {
  String? _processo;

  static const abas = [
    ('inscricoes', 'Inscrições e análise', Icons.fact_check_outlined),
    ('recursos', 'Recursos', Icons.gavel_rounded),
    ('provas', 'Provas e notas', Icons.quiz_outlined),
    ('classificacao', 'Classificação', Icons.format_list_numbered_rounded),
    ('relatorios', 'Listas e relatórios', Icons.summarize_outlined),
    ('processos', 'Processos', Icons.folder_open_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(selecaoProvider);
    if (!u.daRede) {
      return const PaginaGestao(
        titulo: 'Seleção de profissionais',
        children: [
          VazioGestao(
            titulo: 'Acesso restrito à SME',
            icone: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    final p = e.processo(_processo ?? '') ?? e.processos.first;
    final l = [
      for (final c in e.candidaturas)
        if (c.processoId == p.id) c,
    ]..sort((a, b) => a.nome.compareTo(b.nome));
    return PaginaGestao(
      titulo: 'Seleção de profissionais',
      subtitulo: 'Cadastro reserva de eventuais e processo seletivo externo',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => context.go('/selecao-publico'),
          icon: const Icon(Icons.public_rounded, size: 18),
          label: const Text('Página do candidato'),
        ),
      ],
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
                    onSelected: (_) => context.replace('/selecao?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: 460,
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: p.id,
            decoration: const InputDecoration(
              labelText: 'Processo (ano letivo)',
            ),
            items: [
              for (final x in e.processos)
                DropdownMenuItem(
                  value: x.id,
                  child: Text(
                    '${x.ano} · ${x.titulo}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _processo = v),
          ),
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'recursos' => _Recursos(l: l),
          'provas' => _Provas(p: p, l: l),
          'classificacao' => _Classificacao(p: p, l: l),
          'relatorios' => _Listas(p: p, l: l),
          'processos' => const _Processos(),
          _ => _Inscricoes(p: p, l: l),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Inscricoes extends ConsumerWidget {
  const _Inscricoes({required this.p, required this.l});
  final ProcessoSelecao p;
  final List<Candidatura> l;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(selecaoProvider.notifier);
    if (l.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhuma inscrição',
        icone: Icons.fact_check_outlined,
      );
    }
    return Column(
      children: [
        for (final c in l)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardGestao(
              titulo: '${c.numero} · ${c.nome}',
              subtitulo:
                  '${p.funcoes.firstWhere((f) => f.id == c.funcaoId).nome} · RG ${c.rg}${p.tipo == TipoProcesso.seletivo ? ' · ${_boleto(c.boleto)}' : ''}',
              icone: Icons.person_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: EtiquetaGestao(
                      _situacao(c),
                      cor: c.situacao == Situacao.deferido
                          ? CorGestao.success
                          : c.situacao == Situacao.indeferido
                          ? CorGestao.danger
                          : CorGestao.warning,
                    ),
                  ),
                  for (final (i, d) in c.documentos.indexed)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${d.tipo}: ${d.nome}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ver',
                          onPressed: () => _ver(context, d),
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Válido',
                          onPressed: () =>
                              n.validarDocumento(c.numero, i, true),
                          icon: Icon(
                            Icons.check_circle,
                            size: 18,
                            color: d.valido == true
                                ? CorGestao.success
                                : CorGestao.border,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Inválido',
                          onPressed: () =>
                              n.validarDocumento(c.numero, i, false),
                          icon: Icon(
                            Icons.cancel,
                            size: 18,
                            color: d.valido == false
                                ? CorGestao.danger
                                : CorGestao.border,
                          ),
                        ),
                      ],
                    ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (c.boleto == Boleto.pendente)
                        TextButton(
                          onPressed: () => _avisar(
                            context,
                            n.compensar(c.numero) ?? 'Compensação registrada',
                          ),
                          child: const Text(
                            'Registrar compensação (retorno do banco)',
                          ),
                        ),
                      if (c.boleto == Boleto.isencaoSolicitada) ...[
                        TextButton(
                          onPressed: () => _avisar(
                            context,
                            n.decidirIsencao(c.numero, true) ??
                                'Isenção deferida',
                          ),
                          child: const Text('Deferir isenção'),
                        ),
                        TextButton(
                          onPressed: () => _avisar(
                            context,
                            n.decidirIsencao(c.numero, false) ??
                                'Isenção indeferida — boleto liberado',
                          ),
                          child: const Text('Indeferir isenção'),
                        ),
                      ],
                      if (c.situacao == Situacao.analise) ...[
                        FilledButton.tonal(
                          onPressed: () => _avisar(
                            context,
                            n.analisar(c.numero, true) ?? 'Inscrição deferida',
                          ),
                          child: const Text('Deferir'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final m = await _motivo(
                              context,
                              'Motivo do indeferimento',
                            );
                            if (m != null && context.mounted) {
                              _avisar(
                                context,
                                n.analisar(c.numero, false, motivo: m) ??
                                    'Inscrição indeferida',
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

  /// Documento com ampliar, girar e baixar (1123).
  void _ver(BuildContext context, DocumentoCandidato d) {
    var giro = 0;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(d.tipo),
          content: SizedBox(
            width: 520,
            height: 380,
            child: d.bytes == null
                ? Center(child: Text('Arquivo de exemplo: ${d.nome}'))
                : InteractiveViewer(
                    maxScale: 5,
                    child: RotatedBox(
                      quarterTurns: giro,
                      child: Image.memory(
                        d.bytes!,
                        errorBuilder: (_, _, _) => Center(
                          child: Text('Visualização indisponível: ${d.nome}'),
                        ),
                      ),
                    ),
                  ),
          ),
          actions: [
            IconButton(
              tooltip: 'Girar',
              onPressed: () => set(() => giro = (giro + 1) % 4),
              icon: const Icon(Icons.rotate_right_rounded),
            ),
            if (d.bytes != null)
              IconButton(
                tooltip: 'Baixar',
                onPressed: () =>
                    baixarArquivo(d.bytes!, d.nome, 'application/octet-stream'),
                icon: const Icon(Icons.download_rounded),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _motivo(BuildContext context, String titulo) async {
  final t = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: t,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(labelText: 'Motivo *'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Confirmar'),
        ),
      ],
    ),
  );
  return ok == true ? t.text : null;
}

class _Recursos extends ConsumerWidget {
  const _Recursos({required this.l});
  final List<Candidatura> l;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(selecaoProvider.notifier);
    final itens = [
      for (final c in l)
        for (final r in c.recursos) (c, r),
    ];
    if (itens.isEmpty) {
      return const VazioGestao(
        titulo: 'Nenhum recurso',
        icone: Icons.gavel_rounded,
      );
    }
    return Column(
      children: [
        for (final (c, r) in itens)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${c.numero} · ${c.nome} · ${r.fase.rotulo}'),
            subtitle: Text(
              '${c.motivo.isEmpty ? '' : 'Indeferido por: ${c.motivo}\n'}Recurso: ${r.texto}${r.deferido == null ? '' : '\nDecisão: ${r.deferido! ? 'deferido' : 'indeferido'} — ${r.resposta}'}',
            ),
            isThreeLine: true,
            trailing: r.deferido != null
                ? null
                : Wrap(
                    children: [
                      IconButton(
                        tooltip: 'Deferir',
                        onPressed: () async {
                          final m = await _motivo(context, 'Deferir recurso');
                          if (m != null && context.mounted) {
                            _avisar(
                              context,
                              n.julgarRecurso(c.numero, r.fase, true, m) ??
                                  'Recurso deferido',
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.check_circle_outline,
                          color: CorGestao.success,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Indeferir',
                        onPressed: () async {
                          final m = await _motivo(context, 'Indeferir recurso');
                          if (m != null && context.mounted) {
                            _avisar(
                              context,
                              n.julgarRecurso(c.numero, r.fase, false, m) ??
                                  'Recurso indeferido',
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.cancel_outlined,
                          color: CorGestao.danger,
                        ),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }
}

class _Provas extends ConsumerWidget {
  const _Provas({required this.p, required this.l});
  final ProcessoSelecao p;
  final List<Candidatura> l;

  Future<void> _gabaritos(
    List<Candidatura> quem, {
    bool branco = false,
    bool reserva = false,
  }) async {
    final doc = pw.Document(title: 'Gabaritos', author: 'EducaIN');
    final folhas = branco || reserva ? [null] : quem;
    for (final c in folhas) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _t(orgaoEducacao, negrito: true),
              _t(
                '${p.titulo} — ${reserva
                    ? 'GABARITO RESERVA'
                    : branco
                    ? 'GABARITO EM BRANCO'
                    : 'CARTÃO-RESPOSTA'}',
                tam: 13,
                negrito: true,
              ),
              if (c != null) ...[
                _t('${c.numero} · ${c.nome}'),
                _t(c.sala ?? ''),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.code128(),
                  data: c.numero,
                  height: 30,
                  width: 200,
                ),
              ],
              if (c == null)
                _t(
                  'Inscrição: ________________  Nome: __________________________________',
                ),
              pw.SizedBox(height: 16),
              for (var q = 1; q <= p.questoes; q++)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 6),
                  child: pw.Row(
                    children: [
                      pw.SizedBox(width: 30, child: _t('$q.')),
                      for (final a in ['A', 'B', 'C', 'D', 'E'])
                        pw.Container(
                          width: 22,
                          height: 16,
                          margin: const pw.EdgeInsets.only(right: 6),
                          alignment: pw.Alignment.center,
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(),
                            borderRadius: pw.BorderRadius.circular(8),
                          ),
                          child: _t(a, tam: 8),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }
    baixarArquivo(
      await doc.save(),
      reserva
          ? 'gabarito-reserva.pdf'
          : branco
          ? 'gabarito-branco.pdf'
          : 'cartoes-resposta.pdf',
      'application/pdf',
    );
  }

  Future<void> _tabela(
    String titulo,
    List<String> cols,
    List<List<String>> linhas,
  ) async => baixarArquivo(
    await gerarPdfTabelaFrequencia(
      orgao: orgaoEducacao,
      titulo: titulo,
      subtitulo: p.titulo,
      colunas: cols,
      linhas: linhas,
      paisagem: false,
    ),
    '${titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-')}.pdf',
    'application/pdf',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(selecaoProvider.notifier);
    final deferidos = [
      for (final c in l)
        if (c.situacao == Situacao.deferido) c,
    ];
    final salas = {
      for (final c in deferidos)
        if (c.sala != null) c.sala!,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Locais e salas',
          subtitulo: [
            for (final s in p.salas) '${s.local} — ${s.sala} (${s.capacidade})',
          ].join(' · '),
          icone: Icons.meeting_room_outlined,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: () =>
                    _avisar(context, n.ensalar(p.id) ?? 'Ensalamento feito'),
                child: const Text('Ensalar deferidos'),
              ),
              OutlinedButton(
                onPressed: () => _tabela(
                  'Locais de prova',
                  const ['Local', 'Sala', 'Capacidade'],
                  [
                    for (final s in p.salas)
                      [s.local, s.sala, '${s.capacidade}'],
                  ],
                ),
                child: const Text('Lista de locais'),
              ),
              for (final s in salas) ...[
                OutlinedButton(
                  onPressed: () => _tabela(
                    'Lista de sala — $s',
                    const ['Inscrição', 'Nome'],
                    [
                      for (final c in deferidos)
                        if (c.sala == s) [c.numero, c.nome],
                    ],
                  ),
                  child: Text('Sala: ${s.split('— ').last}'),
                ),
                OutlinedButton(
                  onPressed: () => _tabela(
                    'Lista de presença — $s',
                    const ['Inscrição', 'Nome', 'Assinatura'],
                    [
                      for (final c in deferidos)
                        if (c.sala == s) [c.numero, c.nome, ''],
                    ],
                  ),
                  child: Text('Presença: ${s.split('— ').last}'),
                ),
              ],
              OutlinedButton(
                onPressed: () => _tabela(
                  'Candidatos com condição especial',
                  const ['Inscrição', 'Nome', 'Condição', 'Sala'],
                  [
                    for (final c in deferidos)
                      if (c.condicaoEspecial.isNotEmpty ||
                          c.deficiencia.isNotEmpty)
                        [
                          c.numero,
                          c.nome,
                          [
                            c.condicaoEspecial,
                            c.deficiencia,
                          ].where((x) => x.isNotEmpty).join(' / '),
                          c.sala ?? '',
                        ],
                  ],
                ),
                child: const Text('Condições especiais'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        CardGestao(
          titulo: 'Gabaritos',
          icone: Icons.grid_on_rounded,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _gabaritos(deferidos),
                child: const Text('Cartão de cada candidato'),
              ),
              OutlinedButton(
                onPressed: () => _gabaritos(const [], branco: true),
                child: const Text('Em branco'),
              ),
              OutlinedButton(
                onPressed: () => _gabaritos(const [], reserva: true),
                child: const Text('Reserva'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final fs = await FilePicker.pickFiles(
                    dialogTitle:
                        'Leitura dos cartões (CSV: inscrição;respostas)',
                  );
                  if (fs.isEmpty || !context.mounted) return;
                  var ok = 0;
                  for (final linha in const LineSplitter().convert(
                    utf8.decode(
                      await fs.first.readAsBytes(),
                      allowMalformed: true,
                    ),
                  )) {
                    final c = linha.split(RegExp('[;,]'));
                    if (c.length >= 2 &&
                        n.lancarRespostas(c[0].trim().toUpperCase(), c[1]) ==
                            null) {
                      ok++;
                    }
                  }
                  if (context.mounted) {
                    _avisar(context, '$ok cartão(ões) lido(s)');
                  }
                },
                icon: const Icon(Icons.document_scanner_outlined, size: 18),
                label: const Text('Importar leitura dos cartões'),
              ),
            ],
          ),
        ),
        TituloSecao('Notas (${deferidos.length})'),
        for (final c in deferidos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${c.numero} · ${c.nome}'),
            subtitle: Text(
              'Objetiva ${c.respostas.isEmpty ? '—' : '${acertos(c, p)}/${p.questoes} = ${fmtDec(notaObjetiva(c, p), 2)}'} · prática ${c.pratica == null ? '—' : fmtDec(c.pratica!, 2)} · títulos ${fmtDec(c.titulos, 2)} · total ${fmtDec(totalSelecao(c, p), 2)}',
            ),
            trailing: IconButton(
              tooltip: 'Lançar respostas e pontos',
              onPressed: () async {
                final r = TextEditingController(text: c.respostas),
                    pr = TextEditingController(
                      text: c.pratica?.toString() ?? '',
                    ),
                    ti = TextEditingController(text: '${c.titulos}');
                String? erro;
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => StatefulBuilder(
                    builder: (ctx, set) => AlertDialog(
                      title: Text(c.nome),
                      content: SizedBox(
                        width: 400,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: r,
                              decoration: InputDecoration(
                                labelText:
                                    'Respostas (${p.questoes} letras A–E)',
                              ),
                            ),
                            TextField(
                              controller: pr,
                              decoration: const InputDecoration(
                                labelText: 'Prova prática (pontos)',
                              ),
                            ),
                            TextField(
                              controller: ti,
                              decoration: const InputDecoration(
                                labelText: 'Títulos validados (pontos)',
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
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () {
                            final e = r.text.trim().isEmpty
                                ? null
                                : n.lancarRespostas(c.numero, r.text);
                            if (e != null) {
                              set(() => erro = e);
                              return;
                            }
                            n.pontuar(
                              c.numero,
                              pratica: double.tryParse(
                                pr.text.replaceAll(',', '.'),
                              ),
                              titulos: double.tryParse(
                                ti.text.replaceAll(',', '.'),
                              ),
                            );
                            Navigator.pop(ctx);
                          },
                          child: const Text('Salvar'),
                        ),
                      ],
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.edit_note_rounded),
            ),
          ),
      ],
    );
  }
}

class _Classificacao extends StatelessWidget {
  const _Classificacao({required this.p, required this.l});
  final ProcessoSelecao p;
  final List<Candidatura> l;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Desempate: idade mais elevada (Lei 10.741/2003, art. 27, parágrafo único) e, depois, maior nota objetiva.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        for (final f in p.funcoes)
          () {
            final cl = classificarCandidatos([
              for (final c in l)
                if (c.funcaoId == f.id) c,
            ], p);
            final linhas = [
              for (final (i, c) in cl.indexed)
                [
                  '${i + 1}º',
                  c.numero,
                  c.nome,
                  c.rg,
                  f.disciplina,
                  fmtDec(notaObjetiva(c, p), 2),
                  fmtDec(c.pratica ?? 0, 2),
                  fmtDec(c.titulos, 2),
                  fmtDec(totalSelecao(c, p), 2),
                ],
            ];
            const cols = [
              'Ordem',
              'Inscrição',
              'Nome',
              'RG',
              'Disciplina',
              'Objetiva',
              'Prática',
              'Títulos',
              'Total',
            ];
            final pendentes = cl.any(
              (c) => c.recursos.any(
                (r) =>
                    r.fase == FaseRecurso.classificacao && r.deferido == null,
              ),
            );
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: CardGestao(
                titulo: f.nome,
                subtitulo:
                    '${cl.length} classificado(s)${pendentes ? ' · há recursos pendentes' : ''}',
                acao: Wrap(
                  children: [
                    TextButton(
                      onPressed: () async => baixarArquivo(
                        await gerarPdfTabelaFrequencia(
                          orgao: orgaoEducacao,
                          titulo: 'Classificação preliminar — ${f.nome}',
                          subtitulo: p.titulo,
                          colunas: cols,
                          linhas: linhas,
                        ),
                        'classificacao-preliminar-${f.id}.pdf',
                        'application/pdf',
                      ),
                      child: const Text('Preliminar'),
                    ),
                    TextButton(
                      onPressed: pendentes
                          ? null
                          : () async => baixarArquivo(
                              await gerarPdfTabelaFrequencia(
                                orgao: orgaoEducacao,
                                titulo: 'Classificação final — ${f.nome}',
                                subtitulo: p.titulo,
                                colunas: cols,
                                linhas: linhas,
                              ),
                              'classificacao-final-${f.id}.pdf',
                              'application/pdf',
                            ),
                      child: const Text('Final'),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final x in linhas.take(10))
                      Text('${x[0]} ${x[2]} — ${x[8]} pts'),
                  ],
                ),
              ),
            );
          }(),
      ],
    );
  }
}

class _Listas extends StatelessWidget {
  const _Listas({required this.p, required this.l});
  final ProcessoSelecao p;
  final List<Candidatura> l;

  @override
  Widget build(BuildContext context) {
    String funcao(Candidatura c) =>
        p.funcoes.firstWhere((f) => f.id == c.funcaoId).nome;
    String disc(Candidatura c) =>
        p.funcoes.firstWhere((f) => f.id == c.funcaoId).disciplina;
    final def = [
      for (final c in l)
        if (c.situacao == Situacao.deferido) c,
    ];
    final ind = [
      for (final c in l)
        if (c.situacao == Situacao.indeferido) c,
    ];
    final relatorios = <(String, List<String>, List<List<String>>)>[
      (
        'Inscrições deferidas',
        const ['Inscrição', 'Nome', 'RG', 'Função', 'Disciplina'],
        [
          for (final c in def) [c.numero, c.nome, c.rg, funcao(c), disc(c)],
        ],
      ),
      (
        'Inscrições indeferidas',
        const ['Inscrição', 'Nome', 'RG', 'Função', 'Disciplina', 'Motivo'],
        [
          for (final c in ind)
            [c.numero, c.nome, c.rg, funcao(c), disc(c), c.motivo],
        ],
      ),
      (
        'Confirmação do cadastro',
        const ['Nome', 'RG', 'Função', 'Inscrição', 'Resultado', 'Motivo'],
        [
          for (final c in [...def, ...ind])
            [
              c.nome,
              c.rg,
              funcao(c),
              c.numero,
              c.situacao == Situacao.deferido ? 'DEFERIDO' : 'INDEFERIDO',
              c.motivo,
            ],
        ],
      ),
      (
        'Confirmação após recursos',
        const ['Nome', 'RG', 'Função', 'Disciplina', 'Inscrição', 'Recurso'],
        [
          for (final c in l)
            if (c.recursos.any((r) => r.fase == FaseRecurso.inscricao))
              [
                c.nome,
                c.rg,
                funcao(c),
                disc(c),
                c.numero,
                c.recursos
                            .firstWhere((r) => r.fase == FaseRecurso.inscricao)
                            .deferido ==
                        true
                    ? 'DEFERIDO'
                    : c.recursos
                              .firstWhere(
                                (r) => r.fase == FaseRecurso.inscricao,
                              )
                              .deferido ==
                          false
                    ? 'INDEFERIDO'
                    : 'EM ANÁLISE',
              ],
        ],
      ),
      (
        'Profissionais cadastrados — contatos',
        const ['Nome', 'Função', 'Telefone', 'E-mail'],
        [
          for (final c in def) [c.nome, funcao(c), c.telefone, c.email],
        ],
      ),
    ];
    return Column(
      children: [
        for (final (titulo, cols, linhas) in relatorios)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: Text(titulo),
            subtitle: Text('${linhas.length} linha(s) · ordem alfabética'),
            trailing: TextButton(
              onPressed: () async => baixarArquivo(
                await gerarPdfTabelaFrequencia(
                  orgao: orgaoEducacao,
                  titulo: titulo,
                  subtitulo: p.titulo,
                  colunas: cols,
                  linhas: linhas,
                ),
                '${titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-')}.pdf',
                'application/pdf',
              ),
              child: const Text('PDF'),
            ),
          ),
      ],
    );
  }
}

class _Processos extends ConsumerWidget {
  const _Processos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(selecaoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () {
              final ano = DateTime.now().year + 1;
              final r = ref
                  .read(selecaoProvider.notifier)
                  .criarProcesso(
                    ProcessoSelecao(
                      id: 'ps-res-$ano-${DateTime.now().millisecondsSinceEpoch}',
                      tipo: TipoProcesso.reserva,
                      titulo: 'Cadastro reserva de professores eventuais $ano',
                      ano: ano,
                      edital: 'Mesmos trâmites do processo anterior; não pode participar quem se inscreveu no cadastro anterior.',
                      funcoes: const [
                        FuncaoSelecao(
                          'ev-peb1',
                          'Professor eventual — PEB I (anos iniciais)',
                        ),
                      ],
                      inscricaoAte: DateTime.now().add(
                        const Duration(days: 30),
                      ),
                    ),
                  );
              _avisar(context, r ?? 'Novo cadastro reserva criado');
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo cadastro reserva (próximo ano)'),
          ),
        ),
        for (final p in e.processos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p.titulo),
            subtitle: Text(
              '${p.tipo.rotulo} · ${p.funcoes.length} função(ões) · inscrições até ${fmtData(p.inscricaoAte)} · ${e.candidaturas.where((c) => c.processoId == p.id).length} inscrito(s)',
            ),
          ),
      ],
    );
  }
}
