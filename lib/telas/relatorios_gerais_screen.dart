import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/atribuicao_gestao.dart';
import '../dados/diario_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_frequencia.dart' show gerarPdfTabelaFrequencia;
import '../exportar/xlsx.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

// Gerenciamento das unidades e coleta de dados gerais (TR do PE 056/2026,
// itens 810 a 842): busca de escola, números da rede, totais de alunos por
// região, modalidade, situação e série, relatórios de funcionários e o
// relatório interativo com escolha de colunas (CSV/XLSX/PDF).

/// Região de cada unidade (definida pela SME; padrão de exemplo).
class RegioesNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => {
    for (final (i, e) in ref.read(escolasRedeProvider).indexed) e.id: i % 3 + 1,
  };

  void definir(String escolaId, int regiao) =>
      state = {...state, escolaId: regiao};
}

final regioesProvider = NotifierProvider<RegioesNotifier, Map<String, int>>(
  RegioesNotifier.new,
);

String _reg(int r) => 'Região ${r.toString().padLeft(2, '0')}';

class _Rel {
  const _Rel(
    this.id,
    this.titulo,
    this.colunas,
    this.linhas, {
    this.escolhaColunas = false,
  });
  final String id;
  final String titulo;
  final List<String> colunas;
  final List<List<String>> linhas;

  /// Relatório interativo: o usuário escolhe as colunas (837, 840).
  final bool escolhaColunas;
}

class RelatoriosGeraisScreen extends ConsumerStatefulWidget {
  const RelatoriosGeraisScreen({super.key});

  @override
  ConsumerState<RelatoriosGeraisScreen> createState() =>
      _RelatoriosGeraisState();
}

class _RelatoriosGeraisState extends ConsumerState<RelatoriosGeraisScreen> {
  String _busca = '';
  String _rel = 'numeros';
  int? _regiao;
  Etapa? _etapa;
  SituacaoMatricula? _situacao;
  String? _escola;
  late final int _ano = ref.read(hojeGestaoProvider).year;
  final _colunas = <String, Set<String>>{};

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final todasEscolas = ref.watch(escolasRedeProvider);
    final escolas = [
      for (final e in todasEscolas)
        if (u.daRede || e.id == u.escolaId) e,
    ];
    final regioes = ref.watch(regioesProvider);
    final turmas = ref.watch(turmasRedeProvider);
    final alunos = ref.watch(alunosProvider);
    final mats = ref.watch(matriculasRedeProvider);
    final serv = [
      for (final s in ref.watch(frequenciaProvider).servidores)
        if (u.daRede || s.escolaId == u.escolaId) s,
    ];
    final fichas = ref.watch(atribuicaoProvider).fichas;
    final diario = ref.watch(diarioProvider);
    final subs = ref.watch(frequenciaProvider).substituicoes;
    String nomeEsc(String id) => escolaPorId(todasEscolas, id)?.nome ?? id;
    TurmaEscolar? turma(String id) =>
        turmas.where((t) => t.id == id).firstOrNull;
    String serie(AlunoEscolar a) =>
        (turma(a.turmaId)?.nome ?? '').replaceAll(RegExp(r'\s+[A-Z]$'), '');

    // filtros dos alunos (817)
    final alunosFiltrados = [
      for (final a in alunos)
        if ((_escola == null || a.escolaId == _escola) &&
            (_regiao == null || regioes[a.escolaId] == _regiao) &&
            (_etapa == null || turma(a.turmaId)?.etapa == _etapa) &&
            (_situacao == null ||
                mats.any((m) => m.alunoId == a.id && m.situacao == _situacao)))
          a,
    ];
    final docentes = [
      for (final s in serv)
        if (s.professorId != null) s,
    ];
    final rels = <_Rel>[
      _Rel(
        'numeros',
        'Números da rede (acessos, escolas, turmas, funcionários, alunos)',
        const ['Indicador', 'Total'],
        [
          ['Escolas', '${escolas.length}'],
          [
            'Turmas',
            '${turmas.where((t) => escolas.any((e) => e.id == t.escolaId)).length}',
          ],
          ['Funcionários', '${serv.length}'],
          ['Alunos', '${alunos.length}'],
        ],
      ),
      _Rel(
        'totais',
        'Total de alunos por unidade (região, modalidade, situação, série)',
        const ['Região', 'Unidade', 'Modalidade', 'Série', 'Alunos'],
        [
          for (final e in escolas)
            for (final MapEntry(key: s, value: q)
                in {
                      for (final a in alunosFiltrados.where(
                        (a) => a.escolaId == e.id,
                      ))
                        '${turma(a.turmaId)?.etapa.curto ?? '—'}|${serie(a)}':
                            0,
                    }
                    .map(
                      (k, _) => MapEntry(
                        k,
                        alunosFiltrados
                            .where(
                              (a) =>
                                  a.escolaId == e.id &&
                                  '${turma(a.turmaId)?.etapa.curto ?? '—'}|${serie(a)}' ==
                                      k,
                            )
                            .length,
                      ),
                    )
                    .entries)
              [
                _reg(regioes[e.id] ?? 1),
                e.nome,
                s.split('|')[0],
                s.split('|')[1],
                '$q',
              ],
        ],
      ),
      _Rel(
        'escolas',
        'Relação das escolas com alunos e turmas',
        const ['Código Inep', 'Unidade', 'Região', 'Alunos', 'Turmas'],
        [
          for (final e in escolas)
            [
              e.codigoInep,
              e.nome,
              _reg(regioes[e.id] ?? 1),
              '${alunos.where((a) => a.escolaId == e.id).length}',
              '${turmas.where((t) => t.escolaId == e.id).length}',
            ],
        ],
      ),
      _Rel(
        'alunosEscola',
        'Alunos por escola',
        const ['Unidade', 'Aluno', 'RA', 'Turma'],
        [
          for (final a in alunosFiltrados)
            [
              nomeEsc(a.escolaId),
              a.nome,
              a.ra.isEmpty ? a.matricula : a.ra,
              turma(a.turmaId)?.nome ?? '',
            ],
        ],
      ),
      _Rel(
        'alunosClasse',
        'Alunos por classe',
        const ['Turma', 'Unidade', 'Alunos'],
        [
          for (final t in turmas)
            if (escolas.any((e) => e.id == t.escolaId))
              [
                t.nome,
                nomeEsc(t.escolaId),
                '${alunos.where((a) => a.turmaId == t.id).length}',
              ],
        ],
      ),
      _Rel(
        'sexo',
        'Total de alunos por sexo (por série e escola)',
        const ['Unidade', 'Série', 'Feminino', 'Masculino'],
        [
          for (final e in escolas)
            for (final s in ({
              for (final a in alunosFiltrados.where((a) => a.escolaId == e.id))
                serie(a),
            }.toList()..sort()))
              [
                e.nome,
                s,
                '${alunosFiltrados.where((a) => a.escolaId == e.id && serie(a) == s && a.sexo == 'Feminino').length}',
                '${alunosFiltrados.where((a) => a.escolaId == e.id && serie(a) == s && a.sexo == 'Masculino').length}',
              ],
        ],
      ),
      _Rel(
        'turmasPeriodo',
        'Quantidade de turmas por período',
        const ['Unidade', 'Manhã', 'Tarde', 'Integral', 'Noite'],
        [
          for (final e in escolas)
            [
              e.nome,
              for (final p in ['Manhã', 'Tarde', 'Integral', 'Noite'])
                '${turmas.where((t) => t.escolaId == e.id && t.turno == p).length}',
            ],
        ],
      ),
      _Rel(
        'outrasRedes',
        'Alunos recebidos de outras redes',
        const ['Aluno', 'Série/ano', 'Unidade'],
        [
          for (final m in mats)
            if (m.tipo == TipoMatricula.transferenciaExterna)
              if (alunos.where((a) => a.id == m.alunoId).firstOrNull
                  case final a?)
                [a.nome, serie(a), nomeEsc(a.escolaId)],
        ],
      ),
      _Rel(
        'especial',
        'Alunos com deficiência (nominal)',
        const ['Aluno', 'Unidade', 'Ano/etapa', 'Período', 'Deficiência'],
        [
          for (final a in alunosFiltrados)
            if (a.deficiencias.isNotEmpty)
              [
                a.nome,
                nomeEsc(a.escolaId),
                serie(a),
                turma(a.turmaId)?.turno ?? '',
                a.deficiencias.map((d) => d.rotulo).join(', '),
              ],
        ],
      ),
      _Rel(
        'nominal',
        'Relatório nominal dos alunos (escolha as colunas)',
        const [
          'Nome',
          'RA',
          'Nascimento',
          'Mãe',
          'Pai',
          'Ano/etapa',
          'Turma',
          'Período',
          'Escola',
          'Endereço',
          'CEP',
          'Documentos',
        ],
        [
          for (final a in alunosFiltrados)
            [
              a.nome,
              a.ra.isEmpty ? a.matricula : a.ra,
              a.dataNascimento,
              a.nomeMae,
              a.nomePai,
              serie(a),
              turma(a.turmaId)?.nome ?? '',
              turma(a.turmaId)?.turno ?? '',
              nomeEsc(a.escolaId),
              a.enderecoCompleto,
              a.cep,
              [
                if (a.certidaoNascimento.isNotEmpty) 'certidão',
                if (a.cpf.isNotEmpty) 'CPF',
                if (a.cartaoSus.isNotEmpty) 'CNS',
              ].join(', '),
            ],
        ],
        escolhaColunas: true,
      ),
      _Rel(
        'funcRg',
        'Funcionários: nome, RG, CPF, cargo e matrícula',
        const ['Nome', 'RG', 'CPF', 'Cargo', 'Matrícula'],
        [
          for (final s in serv)
            [s.nome, fichas[s.id]?.rg ?? '', s.cpf, s.cargo, s.matricula],
        ],
      ),
      _Rel(
        'funcCargo',
        'Funcionários: nome, cargo e função',
        const ['Nome', 'Cargo', 'Função'],
        [
          for (final s in serv) [s.nome, s.cargo, s.funcao],
        ],
      ),
      _Rel(
        'docLotacao',
        'Docentes: nome, cargo e lotação',
        const ['Nome', 'Cargo', 'Lotação'],
        [
          for (final s in docentes) [s.nome, s.cargo, nomeEsc(s.escolaId)],
        ],
      ),
      _Rel(
        'reunioes',
        'Reuniões de pais no ano letivo',
        const ['Turma', 'Reuniões'],
        [
          for (final t in {for (final r in diario.reunioes) r.turmaId})
            [
              turma(t)?.nome ?? t,
              '${diario.reunioes.where((r) => r.turmaId == t).length}',
            ],
        ],
      ),
      _Rel(
        'admDoc',
        'Total de funcionários administrativos e docentes',
        const ['Unidade', 'Docentes', 'Administrativos'],
        [
          for (final e in escolas)
            [
              e.nome,
              '${serv.where((s) => s.escolaId == e.id && s.professorId != null).length}',
              '${serv.where((s) => s.escolaId == e.id && s.professorId == null).length}',
            ],
        ],
      ),
      _Rel(
        'funcTurmas',
        'Funcionários com unidade, CPF, RG, cargo, matrícula e turmas',
        const ['Unidade', 'Nome', 'CPF', 'RG', 'Cargo', 'Matrícula', 'Turmas'],
        [
          for (final s in serv)
            [
              nomeEsc(s.escolaId),
              s.nome,
              s.cpf,
              fichas[s.id]?.rg ?? '',
              s.cargo,
              s.matricula,
              [
                for (final t in turmas)
                  if (t.professorRegente == s.nome) t.nome,
              ].join(', '),
            ],
        ],
      ),
      _Rel(
        'contatos',
        'Funcionários com contatos',
        const ['Nome', 'Cargo', 'Contato'],
        [
          for (final s in serv) [s.nome, s.cargo, fichas[s.id]?.contato ?? ''],
        ],
      ),
      _Rel(
        'qtdDocentes',
        'Quantidade de docentes por unidade',
        const ['Unidade', 'Docentes'],
        [
          for (final e in escolas)
            [e.nome, '${docentes.where((s) => s.escolaId == e.id).length}'],
        ],
      ),
      _Rel(
        'academicas',
        'Funcionários: informações acadêmicas',
        const ['Nome', 'Escolaridade', 'Especialização', 'Graduações'],
        [
          for (final s in serv)
            [
              s.nome,
              fichas[s.id]?.escolaridade.ifVazio(s.escolaridade) ??
                  s.escolaridade,
              fichas[s.id]?.especializacao ?? '',
              '${fichas[s.id]?.graduacoes ?? ''}',
            ],
        ],
      ),
      _Rel(
        'categorias',
        'Funcionários por categoria, contrato, cargo e função',
        const ['Vínculo', 'Cargo', 'Função', 'Quantidade'],
        [
          for (final k in {
            for (final s in serv) '${s.vinculo.sigla}|${s.cargo}|${s.funcao}',
          })
            [
              ...k.split('|'),
              '${serv.where((s) => '${s.vinculo.sigla}|${s.cargo}|${s.funcao}' == k).length}',
            ],
        ],
      ),
      _Rel(
        'quadro',
        'Quadro de funcionários da unidade (substitutos e turmas)',
        const [
          'Matrícula',
          'Nome',
          'Sede',
          'Vaga ativa',
          'Cargo',
          'Função',
          'Vínculo',
          'Série/ano',
          'Turma',
          'Turno',
          'Substituto',
        ],
        [
          for (final s in serv)
            for (final t in [
              ...[
                for (final t in turmas)
                  if (t.professorRegente == s.nome) t,
              ],
              if (!turmas.any((t) => t.professorRegente == s.nome)) null,
            ])
              [
                s.matricula,
                s.nome,
                (fichas[s.id]?.sede.isEmpty ?? true)
                    ? 'Sim'
                    : (fichas[s.id]!.sede == nomeEsc(s.escolaId)
                          ? 'Sim'
                          : 'Não'),
                s.situacao == 'Ativo' ? 'Sim' : 'Não',
                s.cargo,
                s.funcao,
                s.vinculo.efetivo
                    ? 'Efetivo'
                    : s.vinculo == Vinculo.contratado
                    ? 'Contratado'
                    : 'Eventual',
                t == null ? '' : t.nome.replaceAll(RegExp(r'\s+[A-Z]$'), ''),
                t?.nome ?? '',
                t?.turno ?? '',
                [
                  for (final x in subs)
                    if (x.ausenteId == s.id) x.substituto,
                ].join(', '),
              ],
        ],
      ),
      _Rel(
        'interativo',
        'Relatório interativo de funcionários (escolha as colunas)',
        const [
          'Matrícula',
          'Nome',
          'Sede',
          'Local de trabalho',
          'Vaga ativa',
          'Cargo',
          'Função',
          'CPF',
          'RG',
          'Nascimento',
          'Estado civil',
          'Vínculo',
          'Turmas',
          'Turno de trabalho',
        ],
        [
          for (final s in serv)
            [
              s.matricula,
              s.nome,
              fichas[s.id]?.sede ?? '',
              nomeEsc(s.escolaId),
              s.situacao == 'Ativo' ? 'Sim' : 'Não',
              s.cargo,
              s.funcao,
              s.cpf,
              fichas[s.id]?.rg ?? '',
              s.nascimento,
              fichas[s.id]?.estadoCivil ?? '',
              s.vinculo.sigla,
              [
                for (final t in turmas)
                  if (t.professorRegente == s.nome) t.nome,
              ].join(', '),
              {
                for (final t in turmas)
                  if (t.professorRegente == s.nome) t.turno,
              }.join(', '),
            ],
        ],
        escolhaColunas: true,
      ),
    ];
    final r = rels.firstWhere((x) => x.id == _rel, orElse: () => rels.first);
    final cols = r.escolhaColunas
        ? (_colunas[r.id] ?? r.colunas.take(6).toSet())
        : r.colunas.toSet();
    final idx = [
      for (final (i, c) in r.colunas.indexed)
        if (cols.contains(c)) i,
    ];
    final colsSel = [for (final i in idx) r.colunas[i]];
    final linhasSel = [
      for (final l in r.linhas) [for (final i in idx) l[i]],
    ];
    final achadas = _busca.isEmpty
        ? <EscolaMunicipal>[]
        : [
            for (final e in escolas)
              if (e.nome.toLowerCase().contains(_busca.toLowerCase()) ||
                  e.codigoInep.contains(_busca))
                e,
          ];
    final porEtapa = {
      for (final et in Etapa.values)
        et: alunos.where((a) => turma(a.turmaId)?.etapa == et).length,
    };
    return PaginaGestao(
      titulo: 'Relatórios gerais',
      subtitulo: 'Unidades, alunos e funcionários · ano letivo $_ano',
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Buscar escola por código Inep ou nome',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => setState(() => _busca = v.trim()),
        ),
        for (final e in achadas.take(6))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.school_rounded),
            title: Text(e.nome),
            subtitle: Text(
              'Inep ${e.codigoInep} · ${e.endereco} — ${e.bairro} · ${_reg(regioes[e.id] ?? 1)}',
            ),
            trailing: u.secretarioEducacao
                ? DropdownButton<int>(
                    value: regioes[e.id] ?? 1,
                    items: [
                      for (var i = 1; i <= 10; i++)
                        DropdownMenuItem(value: i, child: Text(_reg(i))),
                    ],
                    onChanged: (v) => ref
                        .read(regioesProvider.notifier)
                        .definir(e.id, v ?? 1),
                  )
                : null,
          ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Alunos por etapa de ensino',
          icone: Icons.bar_chart_rounded,
          child: BarrasHorizontais(
            itens: [
              for (final MapEntry(key: et, value: q) in porEtapa.entries)
                if (q > 0) ItemBarra(et.curto, q.toDouble(), texto: '$q'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: r.id,
          decoration: const InputDecoration(labelText: 'Relatório'),
          items: [
            for (final x in rels)
              DropdownMenuItem(
                value: x.id,
                child: Text(x.titulo, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _rel = v ?? _rel),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (u.daRede)
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _escola,
                  decoration: const InputDecoration(labelText: 'Unidade'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Rede')),
                    for (final e in escolas)
                      DropdownMenuItem(
                        value: e.id,
                        child: Text(e.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _escola = v),
                ),
              ),
            if (u.daRede)
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<int?>(
                  isExpanded: true,
                  initialValue: _regiao,
                  decoration: const InputDecoration(labelText: 'Região'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todas')),
                    for (var i = 1; i <= 10; i++)
                      DropdownMenuItem(value: i, child: Text(_reg(i))),
                  ],
                  onChanged: (v) => setState(() => _regiao = v),
                ),
              ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<Etapa?>(
                isExpanded: true,
                initialValue: _etapa,
                decoration: const InputDecoration(labelText: 'Modalidade'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final et in Etapa.values)
                    DropdownMenuItem(value: et, child: Text(et.curto)),
                ],
                onChanged: (v) => setState(() => _etapa = v),
              ),
            ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<SituacaoMatricula?>(
                isExpanded: true,
                initialValue: _situacao,
                decoration: const InputDecoration(
                  labelText: 'Situação da matrícula',
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final s in SituacaoMatricula.values)
                    DropdownMenuItem(value: s, child: Text(s.rotulo)),
                ],
                onChanged: (v) => setState(() => _situacao = v),
              ),
            ),
          ],
        ),
        if (r.escolhaColunas) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in r.colunas)
                FilterChip(
                  label: Text(c),
                  selected: cols.contains(c),
                  onSelected: (v) => setState(
                    () => _colunas[r.id] = v
                        ? {...cols, c}
                        : {
                            for (final x in cols)
                              if (x != c) x,
                          },
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        CardGestao(
          titulo: r.titulo,
          subtitulo: '${linhasSel.length} linha(s)',
          acao: Wrap(
            children: [
              TextButton(
                onPressed: () {
                  final csv = StringBuffer('${colsSel.join(';')}\n');
                  for (final l in linhasSel) {
                    csv.writeln(
                      l.map((v) => v.contains(';') ? '"$v"' : v).join(';'),
                    );
                  }
                  baixarArquivo(utf8.encode('$csv'), '${r.id}.csv', 'text/csv');
                },
                child: const Text('CSV'),
              ),
              TextButton(
                onPressed: () => baixarArquivo(
                  gerarXlsx(
                    titulo: r.titulo,
                    subtitulo: orgaoEducacao,
                    colunas: colsSel,
                    linhas: linhasSel,
                  ),
                  '${r.id}.xlsx',
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                ),
                child: const Text('XLSX'),
              ),
              TextButton(
                onPressed: () async => baixarArquivo(
                  await gerarPdfTabelaFrequencia(
                    orgao: orgaoEducacao,
                    titulo: r.titulo,
                    subtitulo: 'Ano letivo $_ano',
                    colunas: colsSel,
                    linhas: linhasSel,
                  ),
                  '${r.id}.pdf',
                  'application/pdf',
                ),
                child: const Text('PDF'),
              ),
            ],
          ),
          padding: const EdgeInsets.all(10),
          child: linhasSel.isEmpty
              ? const Text('Sem linhas para os filtros escolhidos.')
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 34,
                    dataRowMinHeight: 28,
                    dataRowMaxHeight: 36,
                    columns: [
                      for (final c in colsSel) DataColumn(label: Text(c)),
                    ],
                    rows: [
                      for (final l in linhasSel.take(60))
                        DataRow(cells: [for (final v in l) DataCell(Text(v))]),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Para órgãos governamentais (Diretoria de Ensino, Tribunal de Contas, Câmara, Ministério Público): escolha o relatório e exporte.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

extension on String {
  String ifVazio(String alt) => isEmpty ? alt : this;
}
