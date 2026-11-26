import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart';
import '../dados/diario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/lotacao_gestao.dart' show disciplinasRede;
import '../dados/modelos_gestao.dart';
import '../dados/processos_gestao.dart';
import '../dados/turmas_gestao.dart';
import '../dados/unidade_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_documento.dart';
import '../exportar/pdf_frequencia.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

/// Formulário simples: devolve os textos na ordem dos rótulos.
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
        width: 420,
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

/// dd/mm/aaaa → data.
DateTime? _data(String s) {
  final p = s.split('/');
  if (p.length != 3) return null;
  final d = int.tryParse(p[0]), m = int.tryParse(p[1]), a = int.tryParse(p[2]);
  return d == null || m == null || a == null ? null : DateTime(a, m, d);
}

const _abas = [
  'Cadastro',
  'APM',
  'Uniformes',
  'Não docentes',
  'Reunião de pais',
  'Frequência diária',
  'Manutenções',
];

/// Unidade escolar: atos legais, telefones, APM, uniformes, não docentes,
/// reunião de pais, frequência diária pelo gestor e fechamento das
/// manutenções prediais.
class UnidadeScreen extends ConsumerStatefulWidget {
  const UnidadeScreen({super.key});

  @override
  ConsumerState<UnidadeScreen> createState() => _UnidadeScreenState();
}

class _UnidadeScreenState extends ConsumerState<UnidadeScreen> {
  var _aba = 0;
  String? _escola;

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final escolas = ref.watch(escolasProvider);
    final escolaId = u.daRede
        ? (_escola ?? escolas.firstOrNull?.id ?? '')
        : u.escolaId ?? '';
    final nomeEscola = escolaPorId(escolas, escolaId)?.nome ?? escolaId;
    return PaginaGestao(
      titulo: 'Unidade escolar',
      subtitulo: nomeEscola,
      children: [
        if (u.daRede)
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: escolaId,
            decoration: const InputDecoration(labelText: 'Unidade'),
            items: [
              for (final e in escolas)
                DropdownMenuItem(value: e.id, child: Text(e.nome)),
            ],
            onChanged: (v) => setState(() => _escola = v),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, a) in _abas.indexed)
              ChoiceChip(
                label: Text(a),
                selected: _aba == k,
                onSelected: (_) => setState(() => _aba = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        switch (_aba) {
          0 => _Cadastro(escolaId),
          1 => _ApmAba(escolaId),
          2 => _Uniformes(escolaId),
          3 => _NaoDocentes(escolaId, nomeEscola),
          4 => _Reunioes(escolaId, nomeEscola),
          5 => _FrequenciaDiaria(escolaId, nomeEscola),
          _ => _Manutencoes(u.daRede ? null : escolaId),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Cadastro extends ConsumerWidget {
  const _Cadastro(this.escolaId);
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(unidadeProvider);
    final n = ref.read(unidadeProvider.notifier);
    final atos = [
      for (final a in e.atos)
        if (a.escolaId == escolaId) a,
    ];
    final tels = [
      for (final t in e.telefones)
        if (t.escolaId == escolaId) t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloSecao(
          'Atos legais',
          acao: TextButton.icon(
            onPressed: () async {
              final r = await _form(context, 'Ato legal', const [
                'Número do ato *',
                'Ocorrência (criação, denominação...) *',
                'Tipo (decreto, resolução, portaria) *',
                'Data do ato (dd/mm/aaaa) *',
                'Data de publicação (dd/mm/aaaa) *',
              ]);
              if (r == null || !context.mounted) return;
              final d = _data(r[3]), p = _data(r[4]);
              if (r.take(3).any((x) => x.isEmpty) || d == null || p == null) {
                _avisar(context, 'Preencha todos os campos');
                return;
              }
              n.ato(
                AtoLegal(
                  escolaId: escolaId,
                  numero: r[0],
                  ocorrencia: r[1],
                  tipo: r[2],
                  data: d,
                  publicacao: p,
                ),
              );
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Incluir'),
          ),
        ),
        if (atos.isEmpty)
          const VazioGestao(titulo: 'Nenhum ato legal', icone: Icons.gavel),
        for (final a in atos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.gavel_rounded),
            title: Text('${a.numero} · ${a.ocorrencia}'),
            subtitle: Text(
              '${a.tipo} · ato em ${fmtData(a.data)} · publicado em ${fmtData(a.publicacao)}',
            ),
          ),
        TituloSecao(
          'Brasão do município',
          subtitulo: 'Impresso nas listas de presença',
          acao: TextButton.icon(
            onPressed: () async {
              final fs = await FilePicker.pickFiles(
                dialogTitle: 'Brasão (PNG ou JPG)',
                type: FileType.image,
              );
              if (fs.isEmpty) return;
              n.definirLogo(await fs.first.readAsBytes());
            },
            icon: const Icon(Icons.upload_rounded, size: 18),
            label: const Text('Enviar'),
          ),
        ),
        if (e.logo != null)
          Image.memory(e.logo!, height: 64, alignment: Alignment.centerLeft)
        else
          const Text(
            'Nenhum brasão enviado: a lista sai só com o nome do órgão.',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        TituloSecao(
          'Telefones',
          acao: TextButton.icon(
            onPressed: () async {
              final r = await _form(context, 'Telefone', const [
                'DDD *',
                'Número *',
                'Uso (secretaria, direção...)',
              ]);
              if (r == null || !context.mounted) return;
              final erro = n.telefone(
                TelefoneUnidade(
                  escolaId: escolaId,
                  ddd: r[0],
                  numero: r[1],
                  uso: r[2],
                  principal: tels.isEmpty,
                ),
              );
              if (erro != null) _avisar(context, erro);
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Incluir'),
          ),
        ),
        for (final t in tels)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              t.principal ? Icons.star_rounded : Icons.phone_outlined,
              color: t.principal ? CorGestao.warning : null,
            ),
            title: Text('(${t.ddd}) ${t.numero}'),
            subtitle: Text(t.uso.isEmpty ? '—' : t.uso),
            trailing: t.principal
                ? const EtiquetaGestao('Principal')
                : TextButton(
                    onPressed: () => n.telefone(
                      TelefoneUnidade(
                        escolaId: t.escolaId,
                        ddd: t.ddd,
                        numero: t.numero,
                        uso: t.uso,
                        principal: true,
                      ),
                    ),
                    child: const Text('Tornar principal'),
                  ),
          ),
      ],
    );
  }
}

class _ApmAba extends ConsumerWidget {
  const _ApmAba(this.escolaId);
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apms = [
      for (final a in ref.watch(unidadeProvider).apms)
        if (a.escolaId == escolaId) a,
    ];
    final n = ref.read(unidadeProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () async {
              final r = await _form(context, 'Nova APM', const [
                'Nome *',
                'Início do mandato (dd/mm/aaaa) *',
                'Fim do mandato (dd/mm/aaaa)',
                'Decreto/estatuto',
                'Data de nomeação (dd/mm/aaaa)',
              ]);
              if (r == null || !context.mounted) return;
              final ini = _data(r[1]);
              if (r[0].isEmpty || ini == null) {
                _avisar(context, 'Informe nome e início');
                return;
              }
              n.salvarApm(
                Apm(
                  escolaId: escolaId,
                  nome: r[0],
                  inicio: ini,
                  fim: _data(r[2]),
                  decreto: r[3],
                  nomeacao: _data(r[4]),
                ),
              );
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Nova APM'),
          ),
        ),
        if (apms.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma APM cadastrada',
            icone: Icons.groups,
          ),
        for (final a in apms)
          CardGestao(
            titulo: a.nome,
            subtitulo:
                'Mandato ${fmtData(a.inicio)}${a.fim == null ? '' : ' a ${fmtData(a.fim!)}'}${a.decreto.isEmpty ? '' : ' · ${a.decreto}'}${a.nomeacao == null ? '' : ' · nomeação ${fmtData(a.nomeacao!)}'}',
            icone: Icons.groups_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final m in a.membros)
                  Text(
                    '${m.nome} · ${m.entidade} · ${m.cargo} · desde ${fmtData(m.entrada)}${m.saida == null ? '' : ' até ${fmtData(m.saida!)}'}',
                  ),
                for (final d in a.documentos)
                  Text(
                    'Documento: $d',
                    style: const TextStyle(color: CorGestao.textSecondary),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final r = await _form(context, 'Membro da APM', const [
                          'Nome *',
                          'Entidade (pais, professores, funcionários) *',
                          'Cargo *',
                          'Entrada (dd/mm/aaaa) *',
                        ]);
                        if (r == null || !context.mounted) return;
                        final ent = _data(r[3]);
                        if (r.take(3).any((x) => x.isEmpty) || ent == null) {
                          _avisar(context, 'Preencha todos os campos');
                          return;
                        }
                        n.salvarApm(
                          a.copiar(
                            membros: [
                              ...a.membros,
                              MembroApm(
                                nome: r[0],
                                entidade: r[1],
                                cargo: r[2],
                                entrada: ent,
                              ),
                            ],
                          ),
                        );
                      },
                      child: const Text('Incluir membro'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        final fs = await FilePicker.pickFiles(
                          dialogTitle: 'Documento da APM',
                        );
                        if (fs.isNotEmpty) {
                          n.salvarApm(
                            a.copiar(
                              documentos: [...a.documentos, fs.first.name],
                            ),
                          );
                        }
                      },
                      child: const Text('Anexar documento'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Uniformes extends ConsumerWidget {
  const _Uniformes(this.escolaId);
  final String escolaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ano = ref.watch(hojeGestaoProvider).year;
    final alunos = [
      for (final a in ref.watch(alunosProvider))
        if (a.escolaId == escolaId) a,
    ];
    final e = ref.watch(unidadeProvider);
    final n = ref.read(unidadeProvider.notifier);
    UniformeAluno? de(String id) =>
        e.uniformes.where((x) => x.alunoId == id && x.ano == ano).firstOrNull;
    // totais por peça e tamanho (pedido de compra)
    final totais = <String, int>{};
    for (final x in e.uniformes) {
      if (x.ano != ano || !alunos.any((a) => a.id == x.alunoId)) continue;
      for (final MapEntry(:key, :value) in x.tamanhos.entries) {
        totais['$key $value'] = (totais['$key $value'] ?? 0) + 1;
      }
    }
    final recebidos = alunos.where((a) => de(a.id)?.recebido ?? false).length;
    final turmas = [
      for (final t in ref.watch(turmasProvider))
        if (t.escolaId == escolaId) t,
    ];
    String tamanhos(String id) =>
        de(id)?.tamanhos.entries.map((t) => '${t.key} ${t.value}').join(', ') ??
        '';
    final nomeEscola =
        escolaPorId(ref.read(escolasProvider), escolaId)?.nome ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            EtiquetaGestao('$recebidos de ${alunos.length} receberam em $ano'),
            // relatório por turma: nº, nome e o que foi informado (1083)
            PopupMenuButton<TurmaEscolar>(
              tooltip: 'Relatório por turma',
              onSelected: (t) {
                final lista = ref.read(listaDaTurmaProvider(t.id));
                exportarTabela(
                  'Uniformes $ano — ${t.nome}',
                  const ['Nº', 'Aluno', 'Tamanhos', 'Recebido'],
                  [
                    for (final (k, a) in lista.indexed)
                      [
                        '${k + 1}',
                        a.nome,
                        tamanhos(a.id),
                        (de(a.id)?.recebido ?? false) ? 'Sim' : 'Não',
                      ],
                  ],
                  excel: false,
                  unidade: nomeEscola,
                );
              },
              itemBuilder: (_) => [
                for (final t in turmas)
                  PopupMenuItem(value: t, child: Text(t.nome)),
              ],
              child: const Chip(
                avatar: Icon(Icons.class_outlined, size: 18),
                label: Text('Relatório por turma'),
              ),
            ),
            // quantidades requisitadas no município (1084, 1085)
            if (ref.watch(usuarioGestaoProvider).daRede)
              OutlinedButton(
                onPressed: () {
                  final rede = ref.read(alunosRedeProvider);
                  final escolas = ref.read(escolasRedeProvider);
                  final porEscola = <String, Map<String, int>>{};
                  final municipio = <String, int>{};
                  for (final x in e.uniformes) {
                    if (x.ano != ano) continue;
                    final esc = rede
                        .where((a) => a.id == x.alunoId)
                        .firstOrNull
                        ?.escolaId;
                    if (esc == null) continue;
                    for (final MapEntry(:key, :value) in x.tamanhos.entries) {
                      final k = '$key $value';
                      porEscola.putIfAbsent(esc, () => {})[k] =
                          (porEscola[esc]![k] ?? 0) + 1;
                      municipio[k] = (municipio[k] ?? 0) + 1;
                    }
                  }
                  exportarTabela(
                    'Uniformes $ano — quantidades requisitadas no município',
                    const ['Unidade', 'Peça e tamanho', 'Quantidade'],
                    [
                      for (final MapEntry(key: esc, value: m)
                          in porEscola.entries)
                        for (final MapEntry(:key, :value) in m.entries)
                          [
                            escolaPorId(escolas, esc)?.nome ?? esc,
                            key,
                            '$value',
                          ],
                      for (final MapEntry(:key, :value) in municipio.entries)
                        ['TOTAL DO MUNICÍPIO', key, '$value'],
                    ],
                    excel: true,
                    unidade: 'Secretaria Municipal de Educação',
                  );
                },
                child: const Text('Total do município (Excel)'),
              ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Uniformes $ano — totais por tamanho',
                const ['Peça e tamanho', 'Quantidade'],
                [
                  for (final MapEntry(:key, :value) in totais.entries)
                    [key, '$value'],
                ],
                excel: true,
                unidade:
                    escolaPorId(ref.read(escolasProvider), escolaId)?.nome ??
                    '',
              ),
              child: const Text('Totais (Excel)'),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Entrega de uniformes $ano',
                const ['Aluno', 'Tamanhos', 'Recebido'],
                [
                  for (final a in alunos)
                    [
                      a.nome,
                      de(a.id)?.tamanhos.entries
                              .map((t) => '${t.key} ${t.value}')
                              .join(', ') ??
                          '',
                      (de(a.id)?.recebido ?? false) ? 'Sim' : 'Não',
                    ],
                ],
                excel: false,
                unidade:
                    escolaPorId(ref.read(escolasProvider), escolaId)?.nome ??
                    '',
              ),
              child: const Text('Lista de entrega (PDF)'),
            ),
          ],
        ),
        for (final a in alunos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(a.nome),
            subtitle: Text(
              de(a.id)?.tamanhos.entries
                      .map((t) => '${t.key} ${t.value}')
                      .join(' · ') ??
                  'Tamanhos não informados',
            ),
            trailing: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Tamanhos',
                  onPressed: () => _tamanhos(context, ref, a.id, ano, de(a.id)),
                  icon: const Icon(Icons.straighten_rounded),
                ),
                Checkbox(
                  value: de(a.id)?.recebido ?? false,
                  onChanged: de(a.id) == null
                      ? null
                      : (v) => n.entregar(a.id, ano, v ?? false),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _tamanhos(
    BuildContext context,
    WidgetRef ref,
    String alunoId,
    int ano,
    UniformeAluno? atual,
  ) async {
    final t = {...?atual?.tamanhos};
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Tamanhos do uniforme'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final p in pecasUniforme)
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: t[p],
                    decoration: InputDecoration(labelText: p),
                    items: [
                      const DropdownMenuItem(child: Text('Não recebe')),
                      for (final x in tamanhosUniforme)
                        DropdownMenuItem(value: x, child: Text(x)),
                    ],
                    onChanged: (v) =>
                        set(() => v == null ? t.remove(p) : t[p] = v),
                  ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () {
                final erro = ref
                    .read(unidadeProvider.notifier)
                    .uniforme(
                      UniformeAluno(
                        alunoId: alunoId,
                        ano: ano,
                        tamanhos: t,
                        recebido: atual?.recebido ?? false,
                      ),
                    );
                Navigator.pop(ctx);
                if (erro != null) _avisar(context, erro);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NaoDocentes extends ConsumerWidget {
  const _NaoDocentes(this.escolaId, this.nomeEscola);
  final String escolaId;
  final String nomeEscola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = naoDocentes(ref.watch(frequenciaProvider), escolaId);
    final fichas = ref.watch(unidadeProvider).fichas;
    String inicio(Servidor s) =>
        s.inicioUe == null ? '—' : fmtData(s.inicioUe!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton(
          onPressed: () => exportarTabela(
            'Funcionários não docentes',
            const [
              'Nome',
              'Função',
              'Início no local',
              'Cargo',
              'Matrícula',
              'Carga',
              'Situação',
            ],
            [
              for (final s in l)
                [
                  s.nome,
                  s.funcao,
                  inicio(s),
                  s.cargo,
                  s.matricula,
                  '${s.cargaSemanal} h',
                  s.situacao,
                ],
            ],
            excel: false,
            unidade: nomeEscola,
          ),
          child: const Text('Lista (PDF)'),
        ),
        if (l.isEmpty)
          const VazioGestao(titulo: 'Nenhum não docente', icone: Icons.badge),
        for (final s in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: fichas[s.id]?.$2 == null
                ? AvatarIniciais(s.nome)
                : CircleAvatar(backgroundImage: MemoryImage(fichas[s.id]!.$2!)),
            title: Text(s.nome),
            subtitle: Text(
              '${s.funcao} · no local desde ${inicio(s)} · ${s.cargo} · matrícula ${s.matricula} · ${s.cargaSemanal} h/semana · ${s.situacao}',
            ),
            trailing: TextButton(
              onPressed: () => _ficha(context, ref, s),
              child: Text(
                fichas.containsKey(s.id) ? 'Ficha' : 'Preencher ficha',
              ),
            ),
          ),
      ],
    );
  }

  /// Ficha completa do não docente (663), com foto e PDF.
  Future<void> _ficha(BuildContext context, WidgetRef ref, Servidor s) async {
    final atual = ref.read(unidadeProvider).fichas[s.id];
    final padrao = <String, String>{
      'CPF': s.cpf.contains('*') ? '' : s.cpf,
      'Nome': s.nome,
      'Data de nascimento (dd/mm/aaaa)': s.nascimento,
      'Escolaridade (tabela SEDUC)': s.escolaridade,
      'Início do contrato (dd/mm/aaaa)': fmtData(s.inicioContrato),
      'Tipo de vínculo empregatício': s.vinculo.sigla,
      'Cargo': s.cargo,
      ...?atual?.$1,
    };
    final cs = {
      for (final c in camposFichaNaoDocente)
        c: TextEditingController(text: padrao[c] ?? ''),
    };
    Uint8List? foto = atual?.$2;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Ficha — ${s.nome}'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundImage: foto == null
                            ? null
                            : MemoryImage(foto!),
                        child: foto == null
                            ? const Icon(Icons.person_rounded)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final fs = await FilePicker.pickFiles(
                            dialogTitle: 'Foto (até 15 MB)',
                            type: FileType.image,
                          );
                          if (fs.isEmpty) return;
                          final b = await fs.first.readAsBytes();
                          set(() => foto = b);
                        },
                        icon: const Icon(Icons.photo_camera_rounded, size: 18),
                        label: const Text('Anexar foto'),
                      ),
                    ],
                  ),
                  for (final c in camposFichaNaoDocente)
                    TextField(
                      controller: cs[c],
                      decoration: InputDecoration(labelText: c),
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
            OutlinedButton(
              onPressed: () async => abrirArquivo(
                await gerarPdfDocumento(
                  orgao: orgaoEducacao,
                  unidade: nomeEscola,
                  titulo: 'Ficha do funcionário não docente',
                  campos: [
                    for (final c in camposFichaNaoDocente)
                      (c, cs[c]!.text.trim()),
                  ],
                  emitidoEm: DateTime.now(),
                ),
                'application/pdf',
              ),
              child: const Text('PDF'),
            ),
            FilledButton(
              onPressed: () {
                final r = ref.read(unidadeProvider.notifier).salvarFicha(s.id, {
                  for (final c in camposFichaNaoDocente) c: cs[c]!.text.trim(),
                }, foto);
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

class _Reunioes extends ConsumerStatefulWidget {
  const _Reunioes(this.escolaId, this.nomeEscola);
  final String escolaId;
  final String nomeEscola;

  @override
  ConsumerState<_Reunioes> createState() => _ReunioesState();
}

class _ReunioesState extends ConsumerState<_Reunioes> {
  String? _turma;

  @override
  Widget build(BuildContext context) {
    final turmas = [
      for (final t in ref.watch(turmasProvider))
        if (t.escolaId == widget.escolaId) t,
    ];
    if (turmas.isEmpty) {
      return const VazioGestao(titulo: 'Sem turmas', icone: Icons.class_);
    }
    final turma = turmas.firstWhere(
      (t) => t.id == _turma,
      orElse: () => turmas.first,
    );
    final alunos = ref.watch(listaDaTurmaProvider(turma.id));
    final e = ref.watch(unidadeProvider);
    final n = ref.read(unidadeProvider.notifier);
    final reunioes = [
      for (final r in e.reunioes)
        if (r.turmaId == turma.id) r,
    ]..sort((a, b) => b.data.compareTo(a.data));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: turma.id,
                decoration: const InputDecoration(labelText: 'Turma'),
                items: [
                  for (final t in turmas)
                    DropdownMenuItem(value: t.id, child: Text(t.nome)),
                ],
                onChanged: (v) => setState(() => _turma = v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (d != null) n.novaReuniao(turma.id, d);
              },
              child: const Text('Nova reunião'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async => abrirArquivo(
            await gerarPdfTabelaFrequencia(
              orgao: orgaoEducacao,
              titulo: 'Lista de presença — reunião de pais',
              subtitulo:
                  '${widget.nomeEscola} · ${turma.nome} · professor(a) ${turma.professorRegente} · data: ____/____/______',
              colunas: const ['Nº', 'Aluno', 'Responsável', 'Assinatura'],
              linhas: [
                for (final (k, a) in alunos.indexed)
                  ['${k + 1}', a.nome, '', ''],
              ],
              paisagem: false,
              logo: e.logo,
            ),
            'application/pdf',
          ),
          child: const Text('Imprimir lista para assinatura'),
        ),
        if (reunioes.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma reunião registrada',
            icone: Icons.family_restroom,
          ),
        for (final r in reunioes)
          CardGestao(
            titulo: 'Reunião de ${fmtData(r.data)}',
            subtitulo:
                '${r.presentes.length} de ${alunos.length} responsáveis presentes',
            icone: Icons.family_restroom_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final a in alunos)
                      FilterChip(
                        label: Text(a.nome),
                        selected: r.presentes.contains(a.id),
                        onSelected: (v) => n.presenca(r.id, a.id, v),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final (k, (nome, bytes)) in r.listas.indexed)
                  Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkWell(
                          onTap: bytes == null
                              ? null
                              : () => abrirArquivo(bytes, 'application/pdf'),
                          child: Text(nome),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Excluir',
                        onPressed: () => n.excluirLista(r.id, k),
                        icon: const Icon(Icons.delete_outline, size: 18),
                      ),
                    ],
                  ),
                TextButton.icon(
                  onPressed: () async {
                    final fs = await FilePicker.pickFiles(
                      dialogTitle: 'Lista assinada (PDF)',
                    );
                    if (fs.isEmpty) return;
                    final b = await fs.first.readAsBytes();
                    final erro = n.anexarLista(r.id, fs.first.name, b);
                    if (erro != null && context.mounted) _avisar(context, erro);
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Anexar lista assinada (PDF)'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FrequenciaDiaria extends ConsumerStatefulWidget {
  const _FrequenciaDiaria(this.escolaId, this.nomeEscola);
  final String escolaId;
  final String nomeEscola;

  @override
  ConsumerState<_FrequenciaDiaria> createState() => _FrequenciaDiariaState();
}

class _FrequenciaDiariaState extends ConsumerState<_FrequenciaDiaria> {
  String? _turma;
  DateTime? _dia;
  Set<String>? _ausentes;

  /// Disciplina da chamada (859); a polivalente usa a chamada da turma.
  var _disciplina = disciplinasRede.first;

  @override
  Widget build(BuildContext context) {
    final turmas = [
      for (final t in ref.watch(turmasProvider))
        if (t.escolaId == widget.escolaId) t,
    ];
    if (turmas.isEmpty) {
      return const VazioGestao(titulo: 'Sem turmas', icone: Icons.class_);
    }
    final turma = turmas.firstWhere(
      (t) => t.id == _turma,
      orElse: () => turmas.first,
    );
    final DateTime dia = _dia ?? ref.watch(hojeGestaoProvider);
    final diario = ref.watch(diarioProvider);
    final chave = _disciplina == disciplinasRede.first
        ? turma.id
        : '${turma.id}|$_disciplina';
    final alunos = ref.watch(listaDaTurmaProvider(turma.id));
    final lancado = diario.chamadas[chave]?.contains(diaIso(dia)) ?? false;
    final ausentes = _ausentes ?? {...?diario.faltas[chave]?[diaIso(dia)]};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: turma.id,
                decoration: const InputDecoration(labelText: 'Turma'),
                items: [
                  for (final t in turmas)
                    DropdownMenuItem(value: t.id, child: Text(t.nome)),
                ],
                onChanged: (v) => setState(() {
                  _turma = v;
                  _ausentes = null;
                }),
              ),
            ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _disciplina,
                decoration: const InputDecoration(labelText: 'Disciplina'),
                items: [
                  for (final d in disciplinasRede)
                    DropdownMenuItem(value: d, child: Text(d)),
                ],
                onChanged: (v) => setState(() {
                  _disciplina = v ?? _disciplina;
                  _ausentes = null;
                }),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: dia,
                  firstDate: DateTime(dia.year - 1),
                  lastDate: DateTime(dia.year + 1, 12, 31),
                );
                if (d != null) {
                  setState(() {
                    _dia = d;
                    _ausentes = null;
                  });
                }
              },
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text(fmtData(dia)),
            ),
            EtiquetaGestao(
              lancado ? 'Chamada lançada' : 'Sem chamada',
              cor: lancado ? CorGestao.success : CorGestao.warning,
            ),
            TextButton(
              onPressed: () => setState(() => _ausentes = {}),
              child: const Text('Todos presentes'),
            ),
            TextButton(
              onPressed: () =>
                  setState(() => _ausentes = {for (final a in alunos) a.id}),
              child: const Text('Todos ausentes'),
            ),
            FilledButton(
              onPressed: () {
                ref.read(diarioProvider.notifier).chamada(chave, dia, ausentes);
                setState(() => _ausentes = null);
                _avisar(context, 'Frequência de ${fmtData(dia)} salva');
              },
              child: const Text('Salvar frequência'),
            ),
            OutlinedButton(
              onPressed: () => _mensal(turma, chave, dia, alunos, diario),
              child: const Text('Relatório do mês'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final (k, a) in alunos.indexed)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: !ausentes.contains(a.id),
            onChanged: (v) => setState(
              () => _ausentes = v == true
                  ? ({...ausentes}..remove(a.id))
                  : {...ausentes, a.id},
            ),
            title: Text('${k + 1}. ${a.nome}'),
            subtitle: Text('RA ${a.ra.isEmpty ? '—' : a.ra}'),
            secondary: Text(
              ausentes.contains(a.id) ? 'F' : 'P',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: ausentes.contains(a.id)
                    ? CorGestao.danger
                    : CorGestao.success,
              ),
            ),
          ),
      ],
    );
  }

  void _mensal(
    TurmaEscolar turma,
    String chave,
    DateTime dia,
    List<AlunoEscolar> alunos,
    DiarioDados diario,
  ) {
    final prefixo = diaIso(dia).substring(0, 7);
    final dias = [
      for (final d in diario.chamadas[chave] ?? const <String>{})
        if (d.startsWith(prefixo)) d,
    ]..sort();
    exportarTabela(
      'Frequência mensal — ${turma.nome} · $_disciplina — ${prefixo.substring(5)}/${dia.year}',
      ['Nº', 'Aluno', 'RA', for (final d in dias) d.substring(8), 'Faltas'],
      [
        for (final (k, a) in alunos.indexed)
          [
            '${k + 1}',
            a.nome,
            a.ra,
            for (final d in dias)
              (diario.faltas[chave]?[d]?.contains(a.id) ?? false) ? 'F' : '•',
            '${dias.where((d) => diario.faltas[chave]?[d]?.contains(a.id) ?? false).length}',
          ],
      ],
      excel: false,
      unidade: widget.nomeEscola,
    );
  }
}

class _Manutencoes extends ConsumerStatefulWidget {
  const _Manutencoes(this.escolaId);

  /// null: a rede inteira (filtro por unidade).
  final String? escolaId;

  @override
  ConsumerState<_Manutencoes> createState() => _ManutencoesState();
}

class _ManutencoesState extends ConsumerState<_Manutencoes> {
  String? _escola;
  StatusSolicitacao? _status;
  DateTimeRange? _periodo;
  var _ref = '';

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final aval = ref.watch(unidadeProvider).manutencoes;
    final escola = widget.escolaId ?? _escola;
    final l = [
      for (final s in ref.watch(solicitacoesRedeProvider))
        if (s.categoria == CategoriaSolicitacao.manutencao &&
            (escola == null || s.escolaId == escola) &&
            (_status == null || s.status == _status) &&
            (_periodo == null ||
                (!s.dataAbertura.isBefore(_periodo!.start) &&
                    s.dataAbertura.isBefore(
                      _periodo!.end.add(const Duration(days: 1)),
                    ))) &&
            (_ref.isEmpty ||
                '${s.id} ${s.titulo}'.toLowerCase().contains(_ref)))
          s,
    ];
    String nome(String id) => escolaPorId(escolas, id)?.nome ?? id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.escolaId == null)
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _escola,
                  decoration: const InputDecoration(labelText: 'Unidade'),
                  items: [
                    const DropdownMenuItem(child: Text('Todas')),
                    for (final e in escolas)
                      DropdownMenuItem(value: e.id, child: Text(e.nome)),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<StatusSolicitacao?>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Situação'),
                items: [
                  const DropdownMenuItem(child: Text('Todas')),
                  for (final s in StatusSolicitacao.values)
                    DropdownMenuItem(value: s, child: Text(s.rotulo)),
                ],
                onChanged: (v) => setState(() => _status = v),
              ),
            ),
            SizedBox(
              width: 200,
              child: TextField(
                decoration: const InputDecoration(labelText: 'Referência'),
                onChanged: (v) => setState(() => _ref = v.toLowerCase()),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final p = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                setState(() => _periodo = p);
              },
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: Text(
                _periodo == null
                    ? 'Período'
                    : '${fmtData(_periodo!.start)} a ${fmtData(_periodo!.end)}',
              ),
            ),
            OutlinedButton(
              onPressed: () => exportarTabela(
                'Manutenções prediais',
                const [
                  'Ref.',
                  'Unidade',
                  'Abertura',
                  'Situação',
                  'Realizada',
                  'Qualidade',
                  'Servidor',
                  'Tempo',
                ],
                [
                  for (final s in l)
                    [
                      s.id,
                      nome(s.escolaId),
                      fmtData(s.dataAbertura),
                      s.status.rotulo,
                      aval[s.id] == null
                          ? '—'
                          : aval[s.id]!.realizada
                          ? 'Sim'
                          : 'Não',
                      '${aval[s.id]?.qualidade ?? '—'}',
                      '${aval[s.id]?.servidor ?? '—'}',
                      '${aval[s.id]?.tempo ?? '—'}',
                    ],
                ],
                excel: true,
                unidade: 'Manutenção predial',
              ),
              child: const Text('Exportar'),
            ),
          ],
        ),
        if (l.isEmpty)
          const VazioGestao(titulo: 'Nenhuma manutenção', icone: Icons.build),
        for (final s in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${s.id} · ${s.titulo}'),
            subtitle: Text(
              '${nome(s.escolaId)} · ${fmtData(s.dataAbertura)} · ${s.status.rotulo}${aval[s.id] == null ? '' : '\n${aval[s.id]!.realizada ? 'Realizada' : 'Não realizada'}: ${aval[s.id]!.descricao}${aval[s.id]!.qualidade == null ? '' : ' · notas ${aval[s.id]!.qualidade}/${aval[s.id]!.servidor}/${aval[s.id]!.tempo}'}'}',
            ),
            trailing: TextButton(
              onPressed: () => _avaliar(s.id),
              child: Text(aval[s.id] == null ? 'Encerrar' : 'Reavaliar'),
            ),
          ),
      ],
    );
  }

  Future<void> _avaliar(String id) async {
    var realizada = true;
    final c = TextEditingController();
    int? q, sv, t;
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Widget nota(String r, int? v, void Function(int?) f) =>
              DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: v,
                decoration: InputDecoration(labelText: r),
                items: [
                  const DropdownMenuItem(child: Text('Sem nota')),
                  for (var i = 1; i <= 5; i++)
                    DropdownMenuItem(value: i, child: Text('$i')),
                ],
                onChanged: (x) => set(() => f(x)),
              );
          return AlertDialog(
            title: const Text('Encerrar manutenção'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Manutenção realizada'),
                    value: realizada,
                    onChanged: (v) => set(() => realizada = v),
                  ),
                  TextField(
                    controller: c,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      labelText: realizada
                          ? 'O que foi feito *'
                          : 'Justificativa *',
                    ),
                  ),
                  if (realizada) ...[
                    nota('Qualidade do serviço (1 a 5)', q, (x) => q = x),
                    nota('Atendimento do servidor (1 a 5)', sv, (x) => sv = x),
                    nota('Tempo de execução (1 a 5)', t, (x) => t = x),
                  ],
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
                  final r = ref
                      .read(unidadeProvider.notifier)
                      .avaliarManutencao(
                        id,
                        AvaliacaoManutencao(
                          realizada: realizada,
                          descricao: c.text,
                          qualidade: realizada ? q : null,
                          servidor: realizada ? sv : null,
                          tempo: realizada ? t : null,
                        ),
                      );
                  r == null ? Navigator.pop(ctx) : set(() => erro = r);
                },
                child: const Text('Salvar'),
              ),
            ],
          );
        },
      ),
    );
  }
}
