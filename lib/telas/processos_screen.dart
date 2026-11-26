import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/processos_gestao.dart';
import '../dados/rendimento_gestao.dart';
import '../dados/unidade_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_processos.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

Color _cor(StatusProcesso s) => switch (s) {
  StatusProcesso.enviado => CorGestao.primary,
  StatusProcesso.analise => CorGestao.warning,
  StatusProcesso.deferido => CorGestao.success,
  StatusProcesso.indeferido => CorGestao.danger,
};

/// Processos e documentos: tramitação, acúmulo de cargo, certificados,
/// histórico escolar, carteirinhas, permissões por usuário e registro das
/// alterações. [modulos] são as rotas do menu (rota, rótulo) que podem ser
/// bloqueadas por usuário.
class ProcessosScreen extends ConsumerStatefulWidget {
  const ProcessosScreen({super.key, this.modulos = const []});
  final List<(String, String)> modulos;

  @override
  ConsumerState<ProcessosScreen> createState() => _ProcessosScreenState();
}

class _ProcessosScreenState extends ConsumerState<ProcessosScreen> {
  var _aba = 0;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final abas = [
      'Tramitação',
      'Acúmulo de cargo',
      'Certificados',
      'Histórico escolar',
      'Carteirinhas',
      if (u.daRede) ...['Permissões', 'Registro de alterações'],
    ];
    final aba = _aba.clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Processos e documentos',
      subtitulo: 'Tramitação entre setores, comissões e documentos da rede',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, a) in abas.indexed)
              ChoiceChip(
                label: Text(a),
                selected: aba == k,
                onSelected: (_) => setState(() => _aba = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        switch (aba) {
          0 => const _Tramitacao(),
          1 => const _Acumulos(),
          2 => const _Certificados(),
          3 => const _Historico(),
          4 => const _Carteirinhas(),
          5 => _Permissoes(widget.modulos),
          _ => const _Log(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Tramitacao extends ConsumerStatefulWidget {
  const _Tramitacao();

  @override
  ConsumerState<_Tramitacao> createState() => _TramitacaoState();
}

class _TramitacaoState extends ConsumerState<_Tramitacao> {
  StatusProcesso? _filtro;

  List<String> get _destinos => [
    ...setoresSme,
    for (final e in ref.read(escolasRedeProvider)) e.nome,
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final minha = u.daRede
        ? null
        : escolaPorId(escolas, u.escolaId ?? '')?.nome;
    final l = [
      for (final p in ref.watch(processosProvider).processos.reversed)
        if ((_filtro == null || p.status == _filtro) &&
            (minha == null ||
                p.origem == minha ||
                p.tramites.any((t) => t.para == minha)))
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilledButton.icon(
              onPressed: () => _novo(minha ?? setoresSme.first),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo processo'),
            ),
            FilterChip(
              label: const Text('Todos'),
              selected: _filtro == null,
              onSelected: (_) => setState(() => _filtro = null),
            ),
            for (final s in StatusProcesso.values)
              FilterChip(
                label: Text(rotuloStatus(s)),
                selected: _filtro == s,
                onSelected: (_) => setState(() => _filtro = s),
              ),
          ],
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum processo',
            icone: Icons.folder_open_outlined,
          ),
        for (final p in l)
          CardGestao(
            titulo: '${p.id} · ${p.nome}',
            subtitulo:
                'Aberto por ${p.solicitante} (${p.origem}) em ${fmtData(p.criadoEm)} · está em ${p.localAtual}',
            icone: Icons.folder_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EtiquetaGestao(rotuloStatus(p.status), cor: _cor(p.status)),
                const SizedBox(height: 6),
                for (final t in p.tramites)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${fmtData(t.em)} · ${t.de} → ${t.para} · ${rotuloStatus(t.status)}${t.parecer.isEmpty ? '' : '\n   Parecer: ${t.parecer}'}${t.anexo == null ? '' : '\n   Anexo: ${t.anexo}'}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                if (p.status != StatusProcesso.deferido &&
                    p.status != StatusProcesso.indeferido)
                  OutlinedButton(
                    onPressed: () => _tramitar(p),
                    child: const Text('Tramitar / decidir'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _novo(String origem) async {
    final nome = TextEditingController();
    final parecer = TextEditingController();
    var para = setoresSme.first;
    String? anexo, erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Novo processo'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(
                    labelText: 'Nome do processo *',
                  ),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: para,
                  decoration: const InputDecoration(labelText: 'Enviar para'),
                  items: [
                    for (final d in _destinos)
                      DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: (v) => set(() => para = v ?? para),
                ),
                TextField(
                  controller: parecer,
                  maxLines: 3,
                  minLines: 1,
                  decoration: const InputDecoration(labelText: 'Observação'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final fs = await FilePicker.pickFiles(dialogTitle: 'Anexo');
                    if (fs.isNotEmpty) set(() => anexo = fs.first.name);
                  },
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(anexo ?? 'Anexar documento'),
                ),
                if (erro != null)
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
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
                final r = ref
                    .read(processosProvider.notifier)
                    .abrir(
                      nome.text,
                      origem,
                      para,
                      parecer: parecer.text,
                      anexo: anexo,
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tramitar(Processo p) async {
    final parecer = TextEditingController();
    var para = p.localAtual;
    var status = StatusProcesso.analise;
    String? anexo, erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Tramitar ${p.id}'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _destinos.contains(para) ? para : null,
                  decoration: const InputDecoration(labelText: 'Destino'),
                  items: [
                    for (final d in _destinos)
                      DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: (v) => set(() => para = v ?? para),
                ),
                DropdownButtonFormField<StatusProcesso>(
                  isExpanded: true,
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final s in StatusProcesso.values)
                      DropdownMenuItem(value: s, child: Text(rotuloStatus(s))),
                  ],
                  onChanged: (v) => set(() => status = v ?? status),
                ),
                TextField(
                  controller: parecer,
                  maxLines: 4,
                  minLines: 1,
                  decoration: const InputDecoration(labelText: 'Parecer'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final fs = await FilePicker.pickFiles(dialogTitle: 'Anexo');
                    if (fs.isNotEmpty) set(() => anexo = fs.first.name);
                  },
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(anexo ?? 'Anexar documento'),
                ),
                if (erro != null)
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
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
                final r = ref
                    .read(processosProvider.notifier)
                    .tramitar(
                      p.id,
                      para,
                      status,
                      parecer: parecer.text,
                      anexo: anexo,
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Acumulos extends ConsumerWidget {
  const _Acumulos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(processosProvider);
    final n = ref.read(processosProvider.notifier);
    final f = ref.watch(frequenciaProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _requerer(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Requerer acúmulo'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Acúmulo de cargos',
                const ['Servidor', 'Cargos', 'Carga total', 'Situação'],
                [
                  for (final a in e.acumulos)
                    [
                      f.servidor(a.servidorId)?.nome ?? a.servidorId,
                      a.cargos.map((c) => '${c.$1} (${c.$2})').join(' + '),
                      '${a.cargos.fold(0, (s, c) => s + c.$3)} h',
                      n.validado(a) ? 'Validado' : 'Em análise',
                    ],
                ],
                excel: false,
                unidade: 'Comissão de acúmulo de cargos',
              ),
              child: const Text('Relatório'),
            ),
          ],
        ),
        Text(
          'Carga somada até $cargaMaximaAcumulo h semanais e compatibilidade de horários (CF, art. 37, XVI). Validado quando os ${comissaoAcumulo.length} integrantes assinam.',
          style: const TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        if (e.acumulos.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum requerimento',
            icone: Icons.work_history_outlined,
          ),
        for (final a in e.acumulos)
          CardGestao(
            titulo: f.servidor(a.servidorId)?.nome ?? a.servidorId,
            subtitulo: 'Ato: ${a.ato.isEmpty ? '—' : a.ato}',
            icone: Icons.work_history_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EtiquetaGestao(
                  n.validado(a) ? 'Validado pela comissão' : 'Em análise',
                  cor: n.validado(a) ? CorGestao.success : CorGestao.warning,
                ),
                for (final c in a.cargos)
                  Text('${c.$1} · ${c.$2} · ${c.$3} h · comprovante: ${c.$4}'),
                if (a.observacao.isNotEmpty)
                  Text(
                    'Correção pedida: ${a.observacao}',
                    style: const TextStyle(color: CorGestao.danger),
                  ),
                const SizedBox(height: 6),
                for (final i in comissaoAcumulo)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$i: ${switch (a.pareceres[i] ?? ParecerComissao.semRegistro) {
                            ParecerComissao.semRegistro => 'aguardando',
                            ParecerComissao.devolvido => 'devolvido',
                            ParecerComissao.assinado => 'assinado',
                          }}',
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            n.parecer(a.id, i, ParecerComissao.assinado),
                        child: const Text('Assinar'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final c = TextEditingController();
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Devolver para correção'),
                              content: TextField(
                                controller: c,
                                decoration: const InputDecoration(
                                  labelText: 'O que corrigir *',
                                ),
                              ),
                              actions: [
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Devolver'),
                                ),
                              ],
                            ),
                          );
                          if (ok != true || !context.mounted) return;
                          final r = n.parecer(
                            a.id,
                            i,
                            ParecerComissao.devolvido,
                            observacao: c.text,
                          );
                          if (r != null) _avisar(context, r);
                        },
                        child: const Text('Devolver'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _requerer(BuildContext context, WidgetRef ref) async {
    final servidores = ref.read(frequenciaProvider).servidores;
    if (servidores.isEmpty) return;
    var servidor = servidores.first.id;
    final ato = TextEditingController();
    final cargos = [
      for (var i = 0; i < 2; i++)
        (
          TextEditingController(),
          TextEditingController(),
          TextEditingController(),
        ),
    ];
    final comprovantes = ['', ''];
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Requerimento de acúmulo de cargo'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: servidor,
                    decoration: const InputDecoration(labelText: 'Servidor'),
                    items: [
                      for (final s in servidores)
                        DropdownMenuItem(value: s.id, child: Text(s.nome)),
                    ],
                    onChanged: (v) => set(() => servidor = v ?? servidor),
                  ),
                  TextField(
                    controller: ato,
                    decoration: const InputDecoration(
                      labelText: 'Ato de nomeação/admissão',
                    ),
                  ),
                  for (final (k, (c, l, h)) in cargos.indexed) ...[
                    const SizedBox(height: 10),
                    Text(
                      '${k + 1}º cargo',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextField(
                      controller: c,
                      decoration: const InputDecoration(labelText: 'Cargo *'),
                    ),
                    TextField(
                      controller: l,
                      decoration: const InputDecoration(
                        labelText: 'Órgão / local *',
                      ),
                    ),
                    TextField(
                      controller: h,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Carga semanal (h) *',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final fs = await FilePicker.pickFiles(
                          dialogTitle: 'Comprovante',
                        );
                        if (fs.isNotEmpty) {
                          set(() => comprovantes[k] = fs.first.name);
                        }
                      },
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: Text(
                        comprovantes[k].isEmpty
                            ? 'Anexar comprovante *'
                            : comprovantes[k],
                      ),
                    ),
                  ],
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
                final r = ref.read(processosProvider.notifier).requererAcumulo(
                  servidor,
                  ato.text.trim(),
                  [
                    for (final (k, (c, l, h)) in cargos.indexed)
                      if (c.text.trim().isNotEmpty)
                        (
                          c.text.trim(),
                          l.text.trim(),
                          int.tryParse(h.text.trim()) ?? 0,
                          comprovantes[k],
                        ),
                  ],
                );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Enviar à comissão'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Certificados extends ConsumerStatefulWidget {
  const _Certificados();

  @override
  ConsumerState<_Certificados> createState() => _CertificadosState();
}

class _CertificadosState extends ConsumerState<_Certificados> {
  var _q = '';

  @override
  Widget build(BuildContext context) {
    final l = [
      for (final c in ref.watch(processosProvider).certificados)
        if ('${c.titulo} ${c.nome} ${c.cpf} ${c.id}'.toLowerCase().contains(_q))
          c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          decoration: const InputDecoration(
            labelText: 'Pesquisar por certificado, nome, CPF ou código',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => setState(() => _q = v.toLowerCase()),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _novo(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo certificado'),
            ),
            OutlinedButton(
              onPressed: l.isEmpty
                  ? null
                  : () async => abrirArquivo(
                      await gerarPdfCertificados(orgaoEducacao, l),
                      'application/pdf',
                    ),
              child: const Text('Imprimir todos'),
            ),
          ],
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum certificado emitido',
            icone: Icons.workspace_premium_outlined,
          ),
        for (final c in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.workspace_premium_rounded),
            title: Text('${c.titulo} · ${c.nome}'),
            subtitle: Text(
              '${c.cargaHoraria} h · ${c.mesInicio} a ${c.mesFim}/${c.ano} · ${fmtData(c.data)}${c.verso.isEmpty ? '' : ' · com verso'}',
            ),
            trailing: IconButton(
              tooltip: 'PDF',
              onPressed: () async => abrirArquivo(
                await gerarPdfCertificados(orgaoEducacao, [c]),
                'application/pdf',
              ),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
          ),
      ],
    );
  }

  Future<void> _novo(BuildContext context, WidgetRef ref) async {
    const rotulos = [
      'Certificado (curso/evento) *',
      'Nome *',
      'RG',
      'CPF',
      'Carga horária (h) *',
      'Mês de início',
      'Mês de término',
      'Ano',
      'Conteúdo programático (verso)',
      'Texto personalizado (substitui o padrão)',
    ];
    final cs = [for (final _ in rotulos) TextEditingController()];
    cs[7].text = '${ref.read(hojeGestaoProvider).year}';
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Novo certificado'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (k, r) in rotulos.indexed)
                    TextField(
                      controller: cs[k],
                      maxLines: k >= 8 ? 4 : 1,
                      minLines: 1,
                      decoration: InputDecoration(labelText: r),
                    ),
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
                final n = ref.read(processosProvider.notifier);
                final r = n.certificado(
                  CertificadoRede(
                    id: 'CERT-${ref.read(processosProvider).certificados.length + 1}',
                    titulo: cs[0].text,
                    nome: cs[1].text,
                    rg: cs[2].text.trim(),
                    cpf: cs[3].text.trim(),
                    cargaHoraria: int.tryParse(cs[4].text.trim()) ?? 0,
                    data: DateTime.now(),
                    mesInicio: cs[5].text.trim(),
                    mesFim: cs[6].text.trim(),
                    ano: int.tryParse(cs[7].text.trim()) ?? DateTime.now().year,
                    verso: cs[8].text.trim(),
                    textoLivre: cs[9].text.trim(),
                  ),
                );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Emitir'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Historico extends ConsumerStatefulWidget {
  const _Historico();

  @override
  ConsumerState<_Historico> createState() => _HistoricoState();
}

class _HistoricoState extends ConsumerState<_Historico> {
  String? _aluno;

  @override
  Widget build(BuildContext context) {
    final alunos = ref.watch(alunosProvider);
    if (alunos.isEmpty) {
      return const VazioGestao(titulo: 'Sem alunos', icone: Icons.person);
    }
    final aluno = alunos.firstWhere(
      (a) => a.id == _aluno,
      orElse: () => alunos.first,
    );
    final p = ref.watch(processosProvider);
    final linhas = historicoDoAluno(ref.watch(rendimentoProvider), p, aluno.id);
    final escola =
        escolaPorId(ref.watch(escolasRedeProvider), aluno.escolaId)?.nome ?? '';
    Future<void> pdf(bool transf) async => abrirArquivo(
      await gerarPdfHistorico(
        orgao: orgaoEducacao,
        unidade: escola,
        aluno: aluno.nome,
        ra: aluno.ra,
        transferencia: transf,
        linhas: linhas,
      ),
      'application/pdf',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Autocomplete<String>(
          initialValue: TextEditingValue(text: aluno.nome),
          optionsBuilder: (v) => [
            for (final a in alunos)
              if (a.nome.toLowerCase().contains(v.text.toLowerCase())) a.nome,
          ].take(20),
          onSelected: (nome) => setState(
            () => _aluno = alunos.firstWhere((a) => a.nome == nome).id,
          ),
          fieldViewBuilder: (_, c, f, _) => TextField(
            controller: c,
            focusNode: f,
            decoration: const InputDecoration(labelText: 'Aluno'),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => _externa(aluno.id),
              child: const Text('Incluir ano fora da rede'),
            ),
            FilledButton.tonal(
              onPressed: () => pdf(false),
              child: const Text('Histórico de conclusão'),
            ),
            FilledButton.tonal(
              onPressed: () => pdf(true),
              child: const Text('Histórico de transferência'),
            ),
          ],
        ),
        const Text(
          'Anos cursados na rede vêm do rendimento escolar e não são editáveis aqui.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        if (linhas.isEmpty)
          const VazioGestao(
            titulo: 'Sem anos registrados',
            icone: Icons.history_edu_outlined,
          ),
        for (final l in linhas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              l.foraDaRede ? Icons.public_rounded : Icons.lock_outline_rounded,
            ),
            title: Text('${l.ano} · ${l.serie} · ${l.resultado}'),
            subtitle: Text(
              '${l.escola}${l.foraDaRede ? ' (fora da rede)' : ''}\n${l.notas.entries.map((e) => '${e.key}: ${fmtDec(e.value)}').join(' · ')}',
            ),
          ),
        TituloSecao('Registro de alterações do histórico'),
        for (final (em, quem, acao) in p.log.reversed)
          if (acao.contains('histórico de ${aluno.id}'))
            Text('${fmtData(em)} · $quem · $acao'),
      ],
    );
  }

  Future<void> _externa(String alunoId) async {
    const rotulos = [
      'Ano *',
      'Série *',
      'Escola *',
      'Resultado (aprovado, retido...)',
      'Notas (Disciplina=nota; ...)',
    ];
    final cs = [for (final _ in rotulos) TextEditingController()];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ano cursado fora da rede'),
        content: SizedBox(
          width: 420,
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
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Incluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final notas = <String, double>{
      for (final par in cs[4].text.split(';'))
        if (par.contains('=') &&
            double.tryParse(par.split('=')[1].trim().replaceAll(',', '.')) !=
                null)
          par.split('=')[0].trim(): double.parse(
            par.split('=')[1].trim().replaceAll(',', '.'),
          ),
    };
    final r = ref
        .read(processosProvider.notifier)
        .linhaExterna(
          LinhaHistorico(
            alunoId: alunoId,
            ano: int.tryParse(cs[0].text.trim()) ?? 0,
            serie: cs[1].text,
            escola: cs[2].text,
            notas: notas,
            resultado: cs[3].text.trim(),
            foraDaRede: true,
          ),
        );
    if (r != null) _avisar(context, r);
  }
}

class _Carteirinhas extends ConsumerWidget {
  const _Carteirinhas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final f = ref.watch(frequenciaProvider);
    final escolas = [
      for (final e in ref.watch(escolasRedeProvider))
        if (u.daRede || e.id == u.escolaId) e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Carteirinhas dos funcionários não docentes com o CPF em código de barras.',
        ),
        for (final e in escolas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e.nome),
            subtitle: Text('${naoDocentes(f, e.id).length} não docentes'),
            trailing: OutlinedButton(
              onPressed: naoDocentes(f, e.id).isEmpty
                  ? null
                  : () async => abrirArquivo(
                      await gerarPdfCarteirinhas(
                        orgaoEducacao,
                        e.nome,
                        naoDocentes(f, e.id),
                        fotos: {
                          for (final MapEntry(:key, :value)
                              in ref.read(unidadeProvider).fichas.entries)
                            key: ?value.$2,
                        },
                      ),
                      'application/pdf',
                    ),
              child: const Text('Gerar PDF'),
            ),
          ),
      ],
    );
  }
}

class _Permissoes extends ConsumerStatefulWidget {
  const _Permissoes(this.modulos);
  final List<(String, String)> modulos;

  @override
  ConsumerState<_Permissoes> createState() => _PermissoesState();
}

class _PermissoesState extends ConsumerState<_Permissoes> {
  String? _email;

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasRedeProvider);
    final usuarios = [
      (emailSupervisaoDemo, 'Supervisão escolar'),
      for (final e in escolas) ...[
        (emailEscolaDemo(e.id), 'Secretaria · ${e.nome}'),
        (emailCoordenacaoDemo(e.id), 'Coordenação · ${e.nome}'),
      ],
      for (final p in ref.watch(professoresRedeProvider))
        (emailProfessorDemo(p.id), 'Professor(a) · ${p.nome}'),
    ];
    final email = _email ?? usuarios.first.$1;
    final bloqueadas =
        ref.watch(processosProvider).bloqueios[email] ?? const {};
    final n = ref.read(processosProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: email,
          decoration: const InputDecoration(labelText: 'Usuário'),
          items: [
            for (final (e, r) in usuarios)
              DropdownMenuItem(value: e, child: Text('$r ($e)')),
          ],
          onChanged: (v) => setState(() => _email = v),
        ),
        const Text(
          'Módulos desligados somem do menu do usuário e não abrem pelo endereço.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        for (final (rota, rotulo) in widget.modulos)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(rotulo),
            subtitle: Text(rota),
            value: !bloqueadas.contains(rota),
            onChanged: (v) => n.bloquear(email, rota, !v),
          ),
      ],
    );
  }
}

class _Log extends ConsumerWidget {
  const _Log();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(processosProvider).log;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton(
          onPressed: () => exportarTabela(
            'Registro de alterações',
            const ['Data e hora', 'Usuário', 'Ação'],
            [
              for (final (em, quem, acao) in log.reversed)
                [
                  '${fmtData(em)} ${em.hour.toString().padLeft(2, '0')}:${em.minute.toString().padLeft(2, '0')}',
                  quem,
                  acao,
                ],
            ],
            excel: true,
            unidade: 'Sistema',
          ),
          child: const Text('Exportar'),
        ),
        if (log.isEmpty)
          const VazioGestao(titulo: 'Nenhuma alteração', icone: Icons.history),
        for (final (em, quem, acao) in log.reversed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(acao),
            subtitle: Text(
              '${fmtData(em)} ${em.hour.toString().padLeft(2, '0')}:${em.minute.toString().padLeft(2, '0')} · $quem',
            ),
          ),
      ],
    );
  }
}
