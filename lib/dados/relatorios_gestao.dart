// Catálogo de relatórios do EducaIN: os que a Secretaria de Educação e a
// secretaria escolar mais usam (Educacenso/Inep, Sistema Presença/MDS,
// SIOPE e SiGPC/FNDE, documentos de vida escolar). Cada um sabe se gerar a
// partir dos dados da rede.

import 'package:flutter/material.dart';

import '../formato.dart';
import 'estado_gestao.dart';
import 'modelos_gestao.dart';

enum GrupoRelatorio {
  rede(
    'Secretaria de Educação',
    'Indicadores da rede para planejamento, Câmara e conselhos',
  ),
  escolar(
    'Secretaria escolar',
    'Documentos de vida escolar emitidos pela unidade',
  ),
  prestacao(
    'Programas e prestação de contas',
    'Frequência do Bolsa Família, alimentação, transporte e FUNDEB',
  );

  const GrupoRelatorio(this.titulo, this.descricao);
  final String titulo;
  final String descricao;
}

/// O que o relatório pede pra ser gerado.
enum EscopoRelatorio { rede, escola, aluno }

class DadosRelatorio {
  const DadosRelatorio({
    required this.escolas,
    required this.turmas,
    required this.alunos,
    required this.solicitacoes,
    required this.despesas,
    required this.censo,
    this.contas = const [],
    this.professores = const [],
    this.hoje,
  });

  final List<ContaFinanceira> contas;
  final List<Professor> professores;
  final DateTime? hoje;

  final List<EscolaMunicipal> escolas;
  final List<TurmaEscolar> turmas;
  final List<AlunoEscolar> alunos;
  final List<Solicitacao> solicitacoes;
  final List<DespesaEscolar> despesas;
  final List<ItemCensoEscolar> censo;

  String nomeEscola(String id) =>
      escolaPorId(escolas, id)?.nome ?? 'Unidade não encontrada';
}

class ResultadoRelatorio {
  const ResultadoRelatorio({
    this.colunas = const [],
    this.linhas = const [],
    this.total,
    this.documento,
    this.observacao,
    this.destaques = const [],
  });

  /// Frases de resumo (vão no topo do PDF).
  final List<String> destaques;

  final List<String> colunas;
  final List<List<String>> linhas;
  final List<String>? total;

  /// Documento de texto (declaração, histórico) em vez de tabela.
  final String? documento;
  final String? observacao;

  bool get ehDocumento => documento != null;

  /// CSV com ponto e vírgula (abre direto no Excel em português).
  String get csv {
    String celula(String s) =>
        s.contains(';') || s.contains('"') || s.contains('\n')
        ? '"${s.replaceAll('"', '""')}"'
        : s;
    return [
      colunas.map(celula).join(';'),
      for (final l in linhas) l.map(celula).join(';'),
      if (total != null) total!.map(celula).join(';'),
    ].join('\n');
  }
}

class Relatorio {
  const Relatorio({
    required this.id,
    required this.titulo,
    required this.descricao,
    required this.grupo,
    required this.escopo,
    required this.periodicidade,
    required this.fonte,
    required this.icone,
    required this.gerar,
  });

  final String id;
  final String titulo;
  final String descricao;
  final GrupoRelatorio grupo;
  final EscopoRelatorio escopo;
  final String periodicidade;

  /// Órgão/sistema de referência (Inep, MDS, FNDE…).
  final String fonte;
  final IconData icone;
  final ResultadoRelatorio Function(DadosRelatorio d, String? alvo) gerar;
}

/// Relatórios da gestão financeira da rede: a secretaria escolar não vê.
const relatoriosSoDaRede = {'fundeb', 'contas'};

/// O que o usuário pode abrir: a escola não vê os financeiros da rede.
List<Relatorio> relatoriosPara({required bool daRede}) => [
  for (final r in relatoriosGestao)
    if (daRede || !relatoriosSoDaRede.contains(r.id)) r,
];

Relatorio? relatorioPorId(String id) =>
    relatoriosGestao.where((r) => r.id == id).firstOrNull;

/// Resumo em tópicos: os destaques do próprio relatório, o tamanho e a
/// linha de total explicada coluna a coluna.
List<String> resumoDoRelatorio(Relatorio r, ResultadoRelatorio res) {
  if (res.ehDocumento) return res.destaques;
  final total = res.total;
  return [
    ...res.destaques,
    if (res.linhas.isEmpty)
      'Nenhum registro no período.'
    else
      '${res.linhas.length} '
          '${res.linhas.length == 1 ? 'linha' : 'linhas'} na tabela.',
    if (total != null)
      'Totais: ${[for (var i = 1; i < total.length && i < res.colunas.length; i++)
        if (total[i].isNotEmpty) '${res.colunas[i].toLowerCase()} ${total[i]}'].join('; ')}.',
  ];
}

String _p(double? v) => v == null ? '—' : fmtPct(v);
String _d(double? v) => v == null ? '—' : fmtDec(v);

final relatoriosGestao = <Relatorio>[
  // ── Secretaria de Educação ────────────────────────────────────────────
  Relatorio(
    id: 'matriculas',
    titulo: 'Mapa de matrículas',
    descricao:
        'Matrículas por unidade e etapa, com capacidade e ocupação. Base do '
        'Censo Escolar (1ª etapa) e do planejamento de vagas.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal',
    fonte: 'Inep · Educacenso',
    icone: Icons.groups_rounded,
    gerar: (d, _) {
      int soma(Etapa e) =>
          d.escolas.fold(0, (s, x) => s + (x.matriculasPorEtapa[e] ?? 0));
      final total = d.escolas.fold(0, (s, x) => s + x.qtdAlunos);
      final cap = d.escolas.fold(0, (s, x) => s + x.capacidade);
      return ResultadoRelatorio(
        colunas: [
          'Unidade',
          for (final e in Etapa.values) e.curto,
          'Total',
          'Capacidade',
          'Ocupação',
        ],
        linhas: [
          for (final x in d.escolas)
            [
              x.nome,
              for (final e in Etapa.values)
                fmtInt(x.matriculasPorEtapa[e] ?? 0),
              fmtInt(x.qtdAlunos),
              fmtInt(x.capacidade),
              fmtPct(x.ocupacao * 100, 0),
            ],
        ],
        total: [
          'Rede municipal',
          for (final e in Etapa.values) fmtInt(soma(e)),
          fmtInt(total),
          fmtInt(cap),
          fmtPct(total / cap * 100, 0),
        ],
        observacao: 'Total por unidade: Censo Escolar 2025. Divisão por etapa estimada.',
      );
    },
  ),
  Relatorio(
    id: 'rendimento',
    titulo: 'Rendimento escolar',
    descricao:
        'Aprovação, reprovação e abandono por unidade. É o que vai na 2ª '
        'etapa do Censo (situação do aluno) e no cálculo do IDEB.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Anual',
    fonte: 'Inep · Educacenso (situação do aluno)',
    icone: Icons.verified_rounded,
    gerar: (d, _) {
      final fund = d.escolas.where((e) => e.aprovacao != null);
      return ResultadoRelatorio(
        colunas: const ['Unidade', 'Aprovação', 'Reprovação', 'Abandono'],
        linhas: [
          for (final e in fund)
            [e.nome, _p(e.aprovacao), _p(e.reprovacao), _p(e.abandono)],
        ],
        observacao:
            'Só ensino fundamental e EJA: na educação infantil não há '
            'retenção.',
      );
    },
  ),
  Relatorio(
    id: 'distorcao',
    titulo: 'Distorção idade-série',
    descricao:
        'Percentual de alunos com 2 anos ou mais de atraso em relação à '
        'série esperada pra idade. Indicador do PNE.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Anual',
    fonte: 'Inep · Indicadores educacionais',
    icone: Icons.trending_up_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Matrículas no fundamental', 'Distorção'],
      linhas: [
        for (final e in d.escolas.where((e) => e.distorcaoIdadeSerie != null))
          [
            e.nome,
            fmtInt(
              e.matriculasPorEtapa.entries
                  .where((x) => !x.key.infantil)
                  .fold(0, (s, x) => s + x.value),
            ),
            _p(e.distorcaoIdadeSerie),
          ],
      ],
    ),
  ),
  Relatorio(
    id: 'frequencia',
    titulo: 'Frequência mensal por unidade',
    descricao:
        'Frequência média de cada unidade mês a mês, pra acompanhar quedas '
        'e acionar a busca ativa cedo.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal',
    fonte: 'Diário de classe',
    icone: Icons.event_available_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: ['Unidade', for (final m in mesesLetivos) m],
      linhas: [
        for (final e in d.escolas)
          [e.nome, for (final f in e.frequenciaMensal) fmtPct(f)],
      ],
    ),
  ),
  Relatorio(
    id: 'busca_ativa',
    titulo: 'Busca ativa escolar',
    descricao:
        'Alunos com frequência abaixo de 75% ou 3+ faltas seguidas, com '
        'responsável e contato pra visita e encaminhamento.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Semanal',
    fonte: 'Secretaria Municipal · rede de proteção',
    icone: Icons.person_search_rounded,
    gerar: (d, _) {
      final alvos =
          d.alunos
              .where(
                (a) => a.frequenciaPercent < 75 || a.faltasConsecutivas >= 3,
              )
              .toList()
            ..sort(
              (a, b) => a.frequenciaPercent.compareTo(b.frequenciaPercent),
            );
      return ResultadoRelatorio(
        colunas: const [
          'Aluno',
          'Unidade',
          'Frequência',
          'Faltas seguidas',
          'Responsável',
          'Contato',
        ],
        linhas: [
          for (final a in alvos)
            [
              a.nome,
              d.nomeEscola(a.escolaId),
              fmtPct(a.frequenciaPercent),
              '${a.faltasConsecutivas}',
              a.responsavelNome,
              a.responsavelContato,
            ],
        ],
      );
    },
  ),
  Relatorio(
    id: 'ideb',
    titulo: 'IDEB: resultado e meta',
    descricao:
        'IDEB dos anos iniciais e finais por escola, comparado com a meta. '
        'Combina o Saeb com a aprovação.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'A cada 2 anos',
    fonte: 'Inep · Saeb',
    icone: Icons.emoji_events_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const [
        'Unidade',
        'Anos iniciais',
        'Meta',
        'Anos finais',
        'Meta',
      ],
      linhas: [
        for (final e in d.escolas.where((e) => e.idebAnosIniciais != null))
          [
            e.nome,
            _d(e.idebAnosIniciais),
            _d(e.metaAnosIniciais),
            _d(e.idebAnosFinais),
            _d(e.metaAnosFinais),
          ],
      ],
    ),
  ),
  Relatorio(
    id: 'lotacao',
    titulo: 'Lotação de professores',
    descricao:
        'Professores lotados em cada unidade contra a necessidade das '
        'turmas. Mostra onde faltam profissionais.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal',
    fonte: 'Recursos humanos da Secretaria',
    icone: Icons.badge_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Turmas', 'Lotados', 'Necessários', 'Falta'],
      linhas: [
        for (final e in d.escolas)
          [
            e.nome,
            '${e.qtdTurmas}',
            '${e.professores}',
            '${e.professoresNecessarios}',
            '${e.professoresNecessarios - e.professores}',
          ],
      ],
    ),
  ),
  Relatorio(
    id: 'aee',
    titulo: 'Educação especial (AEE)',
    descricao:
        'Alunos público-alvo da educação especial por unidade. Precisam '
        'estar marcados no Censo pra entrar no cálculo do FUNDEB.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Semestral',
    fonte: 'Inep · Educacenso',
    icone: Icons.accessibility_new_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Matrículas', 'Alunos AEE', '% da unidade'],
      linhas: [
        for (final e in d.escolas)
          [
            e.nome,
            fmtInt(e.qtdAlunos),
            '${e.alunosAee}',
            fmtPct(e.alunosAee / e.qtdAlunos * 100),
          ],
      ],
    ),
  ),
  Relatorio(
    id: 'deficiencia_nominal',
    titulo: 'Alunos com deficiência (nominal)',
    descricao:
        'Nome, RA, nascimento, escola, turma, turno, deficiências e '
        'endereço de cada aluno com deficiência cadastrada (itens 906 e 908 '
        'do TR).',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Sob demanda',
    fonte: 'Inep · Educacenso',
    icone: Icons.accessible_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const [
        'Aluno',
        'RA',
        'Nascimento',
        'Unidade',
        'Turma',
        'Turno',
        'Deficiência',
        'Endereço',
      ],
      linhas: [
        for (final a in d.alunos)
          if (a.deficiencias.isNotEmpty)
            [
              a.nome,
              a.ra,
              a.dataNascimento,
              d.nomeEscola(a.escolaId),
              turmaPorId(d.turmas, a.turmaId)?.nome ?? '—',
              turmaPorId(d.turmas, a.turmaId)?.turno ?? '—',
              [for (final x in a.deficiencias) x.rotulo].join(', '),
              a.enderecoCompleto,
            ],
      ],
    ),
  ),
  Relatorio(
    id: 'deficiencia_quantitativo',
    titulo: 'Alunos com deficiência (quantitativo)',
    descricao:
        'Quantos alunos por tipo de deficiência, por unidade, por turno e por '
        'bairro (itens 907 e 909 do TR).',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Sob demanda',
    fonte: 'Inep · Educacenso',
    icone: Icons.stacked_bar_chart_rounded,
    gerar: (d, _) {
      final com = [
        for (final a in d.alunos)
          if (a.deficiencias.isNotEmpty) a,
      ];
      List<List<String>> por(String nome, String Function(AlunoEscolar) chave) {
        final cont = <(String, Deficiencia), int>{};
        for (final a in com) {
          for (final x in a.deficiencias) {
            cont.update((chave(a), x), (n) => n + 1, ifAbsent: () => 1);
          }
        }
        final ks = cont.keys.toList()
          ..sort(
            (x, y) =>
                '${x.$1}${x.$2.rotulo}'.compareTo('${y.$1}${y.$2.rotulo}'),
          );
        return [
          for (final k in ks) [nome, k.$1, k.$2.rotulo, '${cont[k]}'],
        ];
      }

      return ResultadoRelatorio(
        destaques: ['${com.length} alunos com deficiência cadastrada na rede.'],
        colunas: const ['Agrupamento', 'Valor', 'Deficiência', 'Alunos'],
        linhas: [
          ...por('Geral', (_) => 'Rede municipal'),
          ...por('Unidade', (a) => d.nomeEscola(a.escolaId)),
          ...por('Turno', (a) => turmaPorId(d.turmas, a.turmaId)?.turno ?? '—'),
          ...por('Bairro', (a) => a.bairro.isEmpty ? 'Sem bairro' : a.bairro),
        ],
        total: ['Total', '', '', '${com.length}'],
      );
    },
  ),
  Relatorio(
    id: 'movimentacao',
    titulo: 'Movimentação escolar',
    descricao:
        'Transferências recebidas e expedidas no ano, por unidade. Ajuda a '
        'conferir a matrícula antes do Censo.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal',
    fonte: 'Secretaria escolar',
    icone: Icons.swap_horiz_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Recebidas', 'Expedidas', 'Saldo'],
      linhas: [
        for (final e in d.escolas.where(
          (e) => e.transferidosEntrada + e.transferidosSaida > 0,
        ))
          [
            e.nome,
            '${e.transferidosEntrada}',
            '${e.transferidosSaida}',
            '${e.transferidosEntrada - e.transferidosSaida}',
          ],
      ],
    ),
  ),
  Relatorio(
    id: 'solicitacoes',
    titulo: 'Solicitações das escolas',
    descricao:
        'Pedidos das unidades à Secretaria: serviço, manutenção e compra, '
        'com a situação e a verba liberada.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal',
    fonte: 'Secretaria de Educação',
    icone: Icons.inbox_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const [
        'Unidade',
        'Solicitação',
        'Tipo',
        'Prioridade',
        'Situação',
        'Estimado',
        'Liberado',
      ],
      linhas: [
        for (final c in d.solicitacoes)
          [
            d.nomeEscola(c.escolaId),
            c.titulo,
            c.categoria.rotulo,
            c.prioridade.rotulo,
            c.status.rotulo,
            fmtReais(c.custoEstimado),
            c.valorLiberado == null ? '—' : fmtReais(c.valorLiberado!),
          ],
      ],
      total: [
        'Total',
        '${d.solicitacoes.length} solicitações',
        '',
        '',
        '',
        fmtReais(d.solicitacoes.fold(0.0, (s, c) => s + c.custoEstimado)),
        fmtReais(
          d.solicitacoes.fold(0.0, (s, c) => s + (c.valorLiberado ?? 0)),
        ),
      ],
    ),
  ),

  Relatorio(
    id: 'infraestrutura',
    titulo: 'Infraestrutura das unidades',
    descricao:
        'O que cada unidade tem dos itens de infraestrutura do Censo Escolar '
        '(acessibilidade, AVCB, internet, cozinha…) e o que falta. Base do '
        'plano de obras e do PAR.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Anual · revisão semestral',
    fonte: 'Inep · Censo Escolar',
    icone: Icons.foundation_rounded,
    gerar: (d, _) {
      final ord = [...d.escolas]
        ..sort((a, b) => a.infraAtendida.compareTo(b.infraAtendida));
      int sem(ItemInfra i) => d.escolas
          .where(
            (e) => e.infraEsperada.contains(i) && e.infraFaltando.contains(i),
          )
          .length;
      final criticos = [
        for (final i in [
          ItemInfra.avcb,
          ItemInfra.acessibilidade,
          ItemInfra.banheiroAcessivel,
          ItemInfra.internet,
        ])
          if (sem(i) > 0) '${i.nome}: falta em ${sem(i)}',
      ];
      return ResultadoRelatorio(
        colunas: const ['Unidade', 'Atendida', 'Itens que faltam'],
        linhas: [
          for (final e in ord)
            [
              e.nome,
              fmtPct(e.infraAtendida * 100, 0),
              e.infraFaltando.isEmpty
                  ? 'Completa'
                  : e.infraFaltando.map((i) => i.nome).join(', '),
            ],
        ],
        destaques: [
          '${d.escolas.where((e) => e.infraFaltando.isEmpty).length} de '
              '${d.escolas.length} unidades com toda a infraestrutura esperada.',
          if (criticos.isNotEmpty)
            'Itens de segurança e acesso — ${criticos.join('; ')}.',
          'A tabela começa pelas unidades que mais precisam de obra.',
        ],
      );
    },
  ),
  Relatorio(
    id: 'professores',
    titulo: 'Quadro docente',
    descricao:
        'Professores por unidade com formação, função, vínculo, frequência '
        'no ano e documentos pendentes. Ajuda na atribuição de aulas, no '
        'Censo (módulo profissional) e no controle do RH.',
    grupo: GrupoRelatorio.rede,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal',
    fonte: 'Secretaria Municipal · RH',
    icone: Icons.badge_rounded,
    gerar: (d, _) {
      final ps = [...d.professores]
        ..sort(
          (a, b) =>
              d.nomeEscola(a.escolaId).compareTo(d.nomeEscola(b.escolaId)),
        );
      final comPos = ps
          .where(
            (p) => p.escolaridade.index >= Escolaridade.especializacao.index,
          )
          .length;
      final baixa = ps.where((p) => p.frequencia < 95).length;
      final pend = ps.where((p) => p.documentosFaltando.isNotEmpty).length;
      return ResultadoRelatorio(
        colunas: const [
          'Professor',
          'Unidade',
          'Função',
          'Vínculo',
          'Formação',
          'Frequência',
          'Documentos pendentes',
        ],
        linhas: [
          for (final p in ps)
            [
              p.nome,
              d.nomeEscola(p.escolaId),
              p.componente.isEmpty
                  ? p.funcao.rotulo
                  : '${p.funcao.rotulo} · ${p.componente}',
              p.vinculo.rotulo,
              '${p.formacao} (${p.escolaridade.rotulo})',
              fmtPct(p.frequencia),
              p.documentosFaltando.isEmpty
                  ? 'Nenhum'
                  : p.documentosFaltando.map((x) => x.rotulo).join(', '),
            ],
        ],
        destaques: [
          if (ps.isNotEmpty)
            '$comPos de ${ps.length} professores com pós-graduação '
                '(${fmtPct(comPos / ps.length * 100, 0)}).',
          '$baixa com frequência abaixo de 95% no ano.',
          '$pend com documentação incompleta na Secretaria.',
        ],
      );
    },
  ),

  // ── Secretaria escolar ────────────────────────────────────────────────
  Relatorio(
    id: 'boletim',
    titulo: 'Mapa de notas da turma',
    descricao:
        'Notas por componente curricular de cada aluno da turma, pro '
        'conselho de classe e o fechamento do bimestre.',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.escola,
    periodicidade: 'Bimestral',
    fonte: 'Diário de classe',
    icone: Icons.grading_rounded,
    gerar: (d, escola) {
      final alunos = d.alunos
          .where((a) => a.escolaId == escola && a.notasPorDisciplina.isNotEmpty)
          .toList();
      final materias = {for (final a in alunos) ...a.notasPorDisciplina.keys};
      return ResultadoRelatorio(
        colunas: ['Aluno', 'Turma', ...materias, 'Média'],
        linhas: [
          for (final a in alunos)
            [
              a.nome,
              turmaPorId(d.turmas, a.turmaId)?.nome ?? '—',
              for (final m in materias) _d(a.notasPorDisciplina[m]),
              _d(a.mediaGeral),
            ],
        ],
        observacao: alunos.isEmpty
            ? 'Esta unidade não tem alunos com notas lançadas (na educação '
                  'infantil a avaliação é descritiva).'
            : null,
      );
    },
  ),
  Relatorio(
    id: 'ata_resultados',
    titulo: 'Ata de resultados finais',
    descricao:
        'Situação final de cada aluno da unidade (aprovado, retido, '
        'transferido), assinada pela direção e pela secretaria escolar.',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.escola,
    periodicidade: 'Anual',
    fonte: 'Regimento escolar',
    icone: Icons.history_edu_rounded,
    gerar: (d, escola) {
      final alunos = d.alunos.where((a) => a.escolaId == escola).toList();
      String situacao(AlunoEscolar a) {
        final m = a.mediaGeral;
        if (m == null) return 'Concluiu a etapa (avaliação descritiva)';
        if (a.frequenciaPercent < 75) return 'Retido por frequência';
        return m >= 6 ? 'Aprovado' : 'Retido';
      }

      return ResultadoRelatorio(
        colunas: const [
          'Aluno',
          'Matrícula',
          'Turma',
          'Frequência',
          'Média',
          'Situação final',
        ],
        linhas: [
          for (final a in alunos)
            [
              a.nome,
              a.matricula,
              turmaPorId(d.turmas, a.turmaId)?.nome ?? '—',
              fmtPct(a.frequenciaPercent),
              _d(a.mediaGeral),
              situacao(a),
            ],
        ],
        observacao:
            'Prévia: a situação final é calculada com a frequência e a média '
            'atuais (mínimo de 75% de frequência, LDB art. 24).',
      );
    },
  ),
  Relatorio(
    id: 'declaracao',
    titulo: 'Declaração de matrícula',
    descricao:
        'Declara que o aluno está matriculado e frequentando, pra benefícios, '
        'trabalho dos responsáveis e transporte.',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.aluno,
    periodicidade: 'Quando pedirem',
    fonte: 'Secretaria escolar',
    icone: Icons.description_rounded,
    gerar: (d, alunoId) {
      final a = alunoPorId(d.alunos, alunoId ?? '');
      if (a == null) {
        return const ResultadoRelatorio(documento: 'Escolha um aluno.');
      }
      final t = turmaPorId(d.turmas, a.turmaId);
      final e = escolaPorId(d.escolas, a.escolaId);
      return ResultadoRelatorio(
        documento:
            '${e?.nome.toUpperCase() ?? ''}\n'
            '${e?.endereco ?? ''} — ${e?.bairro ?? ''} — Guararapes/SP\n\n'
            'DECLARAÇÃO DE MATRÍCULA\n\n'
            'Declaramos, para os devidos fins, que ${a.nome}, nascido(a) em '
            '${a.dataNascimento}, matrícula nº ${a.matricula}, está '
            'regularmente matriculado(a) nesta unidade escolar no ano letivo '
            'de 2026, na turma ${t?.nome ?? '—'} '
            '(${t?.etapa.nome ?? '—'}), turno ${t?.turno.toLowerCase() ?? '—'}, '
            'com frequência de ${fmtPct(a.frequenciaPercent)} até a presente '
            'data.\n\n'
            'Guararapes, ____ de ______________ de 2026.\n\n\n'
            '______________________________\n'
            'Secretário(a) escolar\n\n'
            '______________________________\n'
            'Direção da unidade',
      );
    },
  ),
  Relatorio(
    id: 'historico',
    titulo: 'Histórico escolar (parcial)',
    descricao:
        'Vida escolar do aluno no ano em curso, pra transferência. Sai como '
        'parcial até o fechamento do ano.',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.aluno,
    periodicidade: 'Na transferência',
    fonte: 'Secretaria escolar',
    icone: Icons.school_rounded,
    gerar: (d, alunoId) {
      final a = alunoPorId(d.alunos, alunoId ?? '');
      if (a == null) {
        return const ResultadoRelatorio(documento: 'Escolha um aluno.');
      }
      final t = turmaPorId(d.turmas, a.turmaId);
      final notas = a.notasPorDisciplina.isEmpty
          ? 'Educação infantil: avaliação descritiva, sem notas.'
          : [
              for (final MapEntry(:key, :value) in a.notasPorDisciplina.entries)
                '  $key: ${_d(value)}',
            ].join('\n');
      return ResultadoRelatorio(
        documento:
            '${d.nomeEscola(a.escolaId).toUpperCase()}\n'
            'HISTÓRICO ESCOLAR — PARCIAL (ano letivo em curso)\n\n'
            'Aluno(a): ${a.nome}\n'
            'Nascimento: ${a.dataNascimento}    Matrícula: ${a.matricula}\n'
            'Turma: ${t?.nome ?? '—'} — ${t?.etapa.nome ?? '—'}\n\n'
            'Aproveitamento até o 3º bimestre:\n$notas\n\n'
            'Frequência: ${fmtPct(a.frequenciaPercent)}\n\n'
            'Documento parcial, emitido para transferência. O histórico '
            'definitivo é expedido após o encerramento do ano letivo.\n\n'
            'Guararapes, ____/____/2026.\n\n'
            '______________________________\n'
            'Secretário(a) escolar',
      );
    },
  ),

  Relatorio(
    id: 'certificado',
    titulo: 'Certificado de conclusão',
    descricao:
        'Certifica que o aluno concluiu o ensino fundamental (9º ano) ou a '
        'etapa da EJA. Sai junto com o histórico escolar definitivo. '
        '(Diploma é de curso técnico e superior.)',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.aluno,
    periodicidade: 'Na conclusão',
    fonte: 'Secretaria escolar · LDB art. 24, VII',
    icone: Icons.workspace_premium_rounded,
    gerar: (d, alunoId) {
      final a = alunoPorId(d.alunos, alunoId ?? '');
      if (a == null) {
        return const ResultadoRelatorio(documento: 'Escolha um aluno.');
      }
      final t = turmaPorId(d.turmas, a.turmaId);
      final concluinte =
          t != null && (t.nome.startsWith('9º') || t.etapa == Etapa.eja);
      if (!concluinte) {
        return ResultadoRelatorio(
          documento:
              '${a.nome} está em ${t?.nome ?? 'turma não definida'}: ainda '
              'não é concluinte.\n\n'
              'O certificado de conclusão é emitido ao final do 9º ano do '
              'ensino fundamental ou da etapa da EJA, depois da ata de '
              'resultados finais. Para comprovar a vida escolar até aqui, '
              'use a declaração de matrícula ou o histórico parcial.',
        );
      }
      return ResultadoRelatorio(
        documento:
            '${d.nomeEscola(a.escolaId).toUpperCase()}\n'
            'Rede Municipal de Ensino de Guararapes — SP\n\n'
            'CERTIFICADO DE CONCLUSÃO DO ENSINO FUNDAMENTAL\n\n'
            'Certificamos que ${a.nome}, nascido(a) em ${a.dataNascimento}, '
            'matrícula nº ${a.matricula}, concluiu o Ensino Fundamental no '
            'ano letivo de 2026, nos termos da Lei nº 9.394/1996 (LDB), '
            'conforme ata de resultados finais desta unidade.\n\n'
            'Este certificado só tem validade acompanhado do histórico '
            'escolar.\n\n'
            'Guararapes, ____ de ______________ de 2026.\n\n\n'
            '______________________________\n'
            'Secretário(a) escolar\n\n'
            '______________________________\n'
            'Direção da unidade',
      );
    },
  ),
  Relatorio(
    id: 'transferencia',
    titulo: 'Declaração de transferência',
    descricao:
        'Entregue à família quando o aluno muda de escola, até o histórico '
        'ficar pronto. A escola de destino usa pra fazer a matrícula.',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.aluno,
    periodicidade: 'Na transferência',
    fonte: 'Secretaria escolar',
    icone: Icons.move_down_rounded,
    gerar: (d, alunoId) {
      final a = alunoPorId(d.alunos, alunoId ?? '');
      if (a == null) {
        return const ResultadoRelatorio(documento: 'Escolha um aluno.');
      }
      final t = turmaPorId(d.turmas, a.turmaId);
      return ResultadoRelatorio(
        documento:
            '${d.nomeEscola(a.escolaId).toUpperCase()}\n\n'
            'DECLARAÇÃO DE TRANSFERÊNCIA\n\n'
            'Declaramos que ${a.nome}, nascido(a) em ${a.dataNascimento}, '
            'matrícula nº ${a.matricula}, cursava nesta unidade a turma '
            '${t?.nome ?? '—'} (${t?.etapa.nome ?? '—'}) e solicitou '
            'transferência nesta data, com frequência de '
            '${fmtPct(a.frequenciaPercent)} no ano.\n\n'
            'O histórico escolar será entregue em até 30 dias.\n\n'
            'Guararapes, ____/____/2026.\n\n'
            '______________________________\n'
            'Secretário(a) escolar',
      );
    },
  ),
  Relatorio(
    id: 'boletim_aluno',
    titulo: 'Boletim do aluno',
    descricao:
        'Notas e frequência do aluno no bimestre, pra entregar à '
        'família.',
    grupo: GrupoRelatorio.escolar,
    escopo: EscopoRelatorio.aluno,
    periodicidade: 'Bimestral',
    fonte: 'Diário de classe',
    icone: Icons.receipt_long_rounded,
    gerar: (d, alunoId) {
      final a = alunoPorId(d.alunos, alunoId ?? '');
      if (a == null) {
        return const ResultadoRelatorio(documento: 'Escolha um aluno.');
      }
      return ResultadoRelatorio(
        colunas: const ['Componente', 'Nota do 3º bimestre'],
        linhas: [
          for (final MapEntry(:key, :value) in a.notasPorDisciplina.entries)
            [key, _d(value)],
        ],
        total: a.mediaGeral == null
            ? null
            : [
                'Média geral · frequência ${fmtPct(a.frequenciaPercent)}',
                _d(a.mediaGeral),
              ],
        observacao: a.notasPorDisciplina.isEmpty
            ? 'Educação infantil: a avaliação é por relatório descritivo.'
            : null,
      );
    },
  ),

  // ── Programas e prestação de contas ───────────────────────────────────
  Relatorio(
    id: 'presenca_pbf',
    titulo: 'Frequência do Bolsa Família',
    descricao:
        'Beneficiários por unidade e quanto da frequência já foi informada '
        'no Sistema Presença no bimestre (condicionalidade de educação).',
    grupo: GrupoRelatorio.prestacao,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Bimestral',
    fonte: 'MDS · Sistema Presença',
    icone: Icons.family_restroom_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Beneficiários', 'Frequência informada'],
      linhas: [
        for (final e in d.escolas)
          [e.nome, '${e.alunosBolsaFamilia}', fmtPct(e.presencaInformada, 0)],
      ],
      total: [
        'Rede municipal',
        '${d.escolas.fold(0, (s, e) => s + e.alunosBolsaFamilia)}',
        '',
      ],
    ),
  ),
  Relatorio(
    id: 'pnae',
    titulo: 'Alimentação escolar (PNAE)',
    descricao:
        'Refeições servidas por dia em cada unidade e execução do recurso, '
        'pra prestação de contas no SiGPC e o conselho (CAE).',
    grupo: GrupoRelatorio.prestacao,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal · prestação anual',
    fonte: 'FNDE · SiGPC',
    icone: Icons.restaurant_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Matrículas', 'Refeições por dia'],
      linhas: [
        for (final e in d.escolas)
          [e.nome, fmtInt(e.qtdAlunos), fmtInt(e.refeicoesDia)],
      ],
      total: [
        'Rede municipal',
        fmtInt(d.escolas.fold(0, (s, e) => s + e.qtdAlunos)),
        fmtInt(d.escolas.fold(0, (s, e) => s + e.refeicoesDia)),
      ],
    ),
  ),
  Relatorio(
    id: 'pnate',
    titulo: 'Transporte escolar (PNATE)',
    descricao:
        'Alunos transportados por unidade, pra rotas e prestação de '
        'contas do programa.',
    grupo: GrupoRelatorio.prestacao,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Mensal · prestação anual',
    fonte: 'FNDE · SiGPC',
    icone: Icons.directions_bus_rounded,
    gerar: (d, _) => ResultadoRelatorio(
      colunas: const ['Unidade', 'Alunos transportados'],
      linhas: [
        for (final e in d.escolas.where((e) => e.alunosTransportados > 0))
          [e.nome, '${e.alunosTransportados}'],
      ],
    ),
  ),
  Relatorio(
    id: 'fundeb',
    titulo: 'Execução orçamentária (FUNDEB/MDE)',
    descricao:
        'Orçado e liquidado por categoria e fonte de recurso. Base do '
        'relatório bimestral do SIOPE e do conselho do FUNDEB (CACS).',
    grupo: GrupoRelatorio.prestacao,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Bimestral',
    fonte: 'FNDE · SIOPE',
    icone: Icons.account_balance_rounded,
    gerar: (d, _) {
      final orc = d.despesas.fold(0.0, (s, x) => s + x.valorOrcado);
      final liq = d.despesas.fold(0.0, (s, x) => s + x.valorLiquidado);
      return ResultadoRelatorio(
        colunas: const [
          'Categoria',
          'Fonte',
          'Orçado',
          'Liquidado',
          'Execução',
        ],
        linhas: [
          for (final x in d.despesas)
            [
              x.categoria,
              x.fonte,
              fmtReais(x.valorOrcado),
              fmtReais(x.valorLiquidado),
              fmtPct(x.execucao * 100),
            ],
        ],
        total: [
          'Total',
          '',
          fmtReais(orc),
          fmtReais(liq),
          fmtPct(liq / orc * 100),
        ],
      );
    },
  ),
  Relatorio(
    id: 'contas',
    titulo: 'Contas a pagar e a receber',
    descricao:
        'Despesas e receitas lançadas, com vencimento, fonte do recurso e '
        'situação. Mostra o que está vencido e o saldo previsto pros '
        'próximos 30 dias.',
    grupo: GrupoRelatorio.prestacao,
    escopo: EscopoRelatorio.rede,
    periodicidade: 'Semanal',
    fonte: 'Secretaria Municipal · Finanças',
    icone: Icons.receipt_long_rounded,
    gerar: (d, _) {
      final hoje = d.hoje ?? DateTime.now();
      final ord = [...d.contas]
        ..sort((a, b) => a.vencimento.compareTo(b.vencimento));
      double soma(TipoConta t, bool Function(ContaFinanceira) f) => d.contas
          .where((c) => c.tipo == t && f(c))
          .fold(0.0, (s, c) => s + c.valor);
      final limite = hoje.add(const Duration(days: 30));
      bool aberta30(ContaFinanceira c) =>
          !c.quitada && !c.vencimento.isAfter(limite);
      final sai = soma(TipoConta.pagar, aberta30);
      final entra = soma(TipoConta.receber, aberta30);
      final vencidas = d.contas
          .where((c) => c.situacao(hoje) == SituacaoConta.vencida)
          .toList();
      return ResultadoRelatorio(
        colunas: const [
          'Vencimento',
          'Tipo',
          'Descrição',
          'Favorecido',
          'Fonte',
          'Valor',
          'Situação',
        ],
        linhas: [
          for (final c in ord)
            [
              fmtData(c.vencimento),
              c.tipo.rotulo,
              c.descricao,
              c.favorecido,
              c.fonte,
              fmtReais(c.valor, centavos: true),
              c.situacao(hoje).rotulo,
            ],
        ],
        destaques: [
          'Próximos 30 dias: saem ${fmtReais(sai)} e entram '
              '${fmtReais(entra)} (saldo ${fmtReais(entra - sai)}).',
          if (vencidas.isEmpty)
            'Nenhuma conta vencida.'
          else
            '${vencidas.length} conta${vencidas.length > 1 ? 's' : ''} '
                'vencida${vencidas.length > 1 ? 's' : ''}, somando '
                '${fmtReais(vencidas.fold(0.0, (s, c) => s + c.valor))}.',
        ],
      );
    },
  ),
];
