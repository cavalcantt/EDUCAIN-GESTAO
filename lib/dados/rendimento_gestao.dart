import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'diario_gestao.dart';
import 'estado_gestao.dart';
import 'modelos_gestao.dart';
import 'turmas_gestao.dart';

// Rendimento escolar (TR do PE 056/2026, itens 622 a 637): consolida o
// diário de classe por turma e bimestre (menções, ausências, atas do
// conselho), análise por bimestre, mapa das hipóteses de escrita, quadro
// estatístico do ano, dependências disciplinares e a exportação do
// rendimento final para o histórico escolar.

/// Faixas de menção para a análise (notas de 0 a 10).
const faixasMencao = [
  (0.0, 5.0, 'Abaixo de 5'),
  (5.0, 7.0, '5 a 6,9'),
  (7.0, 9.0, '7 a 8,9'),
  (9.0, 10.01, '9 a 10'),
];

String faixaDe(double nota) =>
    faixasMencao.firstWhere((f) => nota >= f.$1 && nota < f.$2).$3;

class DependenciaDisciplinar {
  const DependenciaDisciplinar({
    required this.alunoId,
    required this.disciplina,
    required this.serieOrigem,
    required this.ano,
    this.cumprida = false,
  });
  final String alunoId;
  final String disciplina;
  final String serieOrigem;
  final int ano;
  final bool cumprida;
}

/// Linha do histórico gerada a partir do rendimento final (635).
class RegistroHistorico {
  const RegistroHistorico({
    required this.alunoId,
    required this.ano,
    required this.serie,
    required this.escola,
    required this.notas,
    required this.frequencia,
    required this.resultado,
  });
  final String alunoId;
  final int ano;
  final String serie;
  final String escola;
  final Map<String, double> notas;
  final double frequencia;
  final String resultado;
}

class EstadoRendimento {
  const EstadoRendimento({
    this.dependencias = const [],
    this.historico = const [],
  });
  final List<DependenciaDisciplinar> dependencias;
  final List<RegistroHistorico> historico;

  EstadoRendimento copiar({
    List<DependenciaDisciplinar>? dependencias,
    List<RegistroHistorico>? historico,
  }) => EstadoRendimento(
    dependencias: dependencias ?? this.dependencias,
    historico: historico ?? this.historico,
  );
}

class RendimentoNotifier extends Notifier<EstadoRendimento> {
  @override
  EstadoRendimento build() => const EstadoRendimento();

  String? dependencia(DependenciaDisciplinar d) {
    if (d.disciplina.trim().isEmpty) return 'Informe a disciplina';
    if (state.dependencias.any(
      (x) =>
          x.alunoId == d.alunoId && x.disciplina == d.disciplina && !x.cumprida,
    )) {
      return 'Dependência já cadastrada';
    }
    state = state.copiar(dependencias: [...state.dependencias, d]);
    return null;
  }

  void cumprir(String alunoId, String disciplina) => state = state.copiar(
    dependencias: [
      for (final x in state.dependencias)
        x.alunoId == alunoId && x.disciplina == disciplina
            ? DependenciaDisciplinar(
                alunoId: x.alunoId,
                disciplina: x.disciplina,
                serieOrigem: x.serieOrigem,
                ano: x.ano,
                cumprida: true,
              )
            : x,
    ],
  );

  /// Exporta o rendimento final da turma para o histórico (635); exige o
  /// rendimento final lançado para todos.
  String? exportarHistorico(TurmaEscolar t, int ano) {
    final d = ref.read(diarioProvider);
    final alunos = ref.read(listaDaTurmaProvider(t.id));
    final semFinal = [
      for (final a in alunos)
        if (d.finais['${t.id}|${a.id}'] == null) a.nome,
    ];
    if (semFinal.isNotEmpty) {
      return 'Falta o rendimento final de: ${semFinal.take(3).join(', ')}${semFinal.length > 3 ? '…' : ''}';
    }
    final disciplinas = {
      for (final av in d.avaliacoes)
        if (av.turmaId == t.id) av.disciplina,
    };
    final escola =
        escolaPorId(ref.read(escolasRedeProvider), t.escolaId)?.nome ?? '';
    final novos = [
      for (final a in alunos)
        RegistroHistorico(
          alunoId: a.id,
          ano: ano,
          serie: t.nome.replaceAll(RegExp(r'\s+[A-Z]$'), ''),
          escola: escola,
          notas: {
            for (final disc in disciplinas)
              disc: () {
                final ms = [
                  for (var b = 1; b <= 4; b++)
                    ?mediaBimestre(d, t.id, disc, b, a.id),
                ];
                return ms.isEmpty
                    ? (a.notasPorDisciplina[disc] ?? 0)
                    : ms.reduce((x, y) => x + y) / ms.length;
              }(),
            if (disciplinas.isEmpty) ...a.notasPorDisciplina,
          },
          frequencia: a.frequenciaPercent,
          resultado: d.finais['${t.id}|${a.id}']!.rotulo,
        ),
    ];
    state = state.copiar(
      historico: [
        for (final h in state.historico)
          if (!(h.ano == ano && novos.any((n) => n.alunoId == h.alunoId))) h,
        ...novos,
      ],
    );
    return null;
  }
}

final rendimentoProvider =
    NotifierProvider<RendimentoNotifier, EstadoRendimento>(
      RendimentoNotifier.new,
    );

/// Quadro estatístico da turma no ano (636).
Map<String, int> quadroEstatistico({
  required TurmaEscolar t,
  required List<Matricula> matriculas,
  required List<Remanejamento> remanejamentos,
  required DiarioDados d,
  required DateTime inicioAno,
}) {
  final daTurma = [
    for (final m in matriculas)
      if (m.turmaId == t.id) m,
  ];
  int finais(RendimentoFinal r) => d.finais.entries
      .where((e) => e.key.startsWith('${t.id}|') && e.value == r)
      .length;
  return {
    'Matrícula inicial': daTurma
        .where((m) => !m.data.isAfter(inicioAno.add(const Duration(days: 45))))
        .length,
    'Transferência recebida': daTurma
        .where(
          (m) =>
              m.tipo == TipoMatricula.transferenciaRede ||
              m.tipo == TipoMatricula.transferenciaExterna,
        )
        .length,
    'Transferência expedida': daTurma
        .where((m) => m.situacao == SituacaoMatricula.transferida)
        .length,
    'Remanejamento recebido': remanejamentos
        .where((r) => r.paraTurma == t.id)
        .length,
    'Remanejamento expedido': remanejamentos
        .where((r) => r.deTurma == t.id)
        .length,
    'Falecimento': daTurma
        .where((m) => m.situacao == SituacaoMatricula.falecimento)
        .length,
    'Evadido': daTurma
        .where((m) => m.situacao == SituacaoMatricula.abandono)
        .length,
    'Retido por frequência': finais(RendimentoFinal.retidoFrequencia),
    'Retido por rendimento': finais(RendimentoFinal.retidoRendimento),
    'Promovido': finais(RendimentoFinal.promovido),
  };
}
