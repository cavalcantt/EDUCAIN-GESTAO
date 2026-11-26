import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';
import 'turmas_gestao.dart';

// Projeção do quadro escolar (TR do PE 056/2026, itens 439 a 450 e 502):
// a unidade projeta as turmas do próximo ano; o Departamento defere ou
// indefere; depois de deferida, as turmas nascem na coleta, autorizadas.

enum StatusProjecao {
  rascunho('Em elaboração'),
  finalizada('Enviada para validação'),
  deferida('Deferida'),
  indeferida('Indeferida — corrigir e reenviar');

  const StatusProjecao(this.rotulo);
  final String rotulo;
  bool get editavel => this == rascunho || this == indeferida;
}

class LinhaProjecao {
  const LinhaProjecao({
    required this.id,
    required this.serie,
    required this.etapa,
    required this.letra,
    required this.turno,
    required this.alunosPrevistos,
    required this.dependenciaId,
  });
  final String id;
  final String serie;
  final Etapa etapa;
  final String letra;
  final String turno;
  final int alunosPrevistos;
  final String dependenciaId;
}

class ProjecaoQuadro {
  const ProjecaoQuadro({
    required this.escolaId,
    required this.ano,
    this.linhas = const [],
    this.status = StatusProjecao.rascunho,
    this.observacao = '',
    this.analisadoPor,
    this.turmasCriadas = false,
  });
  final String escolaId;
  final int ano;
  final List<LinhaProjecao> linhas;
  final StatusProjecao status;
  final String observacao;
  final String? analisadoPor;
  final bool turmasCriadas;

  ProjecaoQuadro copiar({
    List<LinhaProjecao>? linhas,
    StatusProjecao? status,
    String? observacao,
    String? analisadoPor,
    bool? turmasCriadas,
  }) => ProjecaoQuadro(
    escolaId: escolaId,
    ano: ano,
    linhas: linhas ?? this.linhas,
    status: status ?? this.status,
    observacao: observacao ?? this.observacao,
    analisadoPor: analisadoPor ?? this.analisadoPor,
    turmasCriadas: turmasCriadas ?? this.turmasCriadas,
  );
}

/// Exemplo: a esc-01 já mandou a projeção de 2027 a partir das turmas
/// atuais (cada série sobe um ano; o 1º ano recebe a turma do Pré II).
List<ProjecaoQuadro> projecoesDemo() => const [
  ProjecaoQuadro(
    escolaId: 'esc-01',
    ano: 2027,
    status: StatusProjecao.finalizada,
    linhas: [
      LinhaProjecao(
        id: 'lp-1',
        serie: '1º ano',
        etapa: Etapa.anosIniciais,
        letra: 'A',
        turno: 'Manhã',
        alunosPrevistos: 25,
        dependenciaId: 'dep-esc-01-1',
      ),
      LinhaProjecao(
        id: 'lp-2',
        serie: '2º ano',
        etapa: Etapa.anosIniciais,
        letra: 'A',
        turno: 'Manhã',
        alunosPrevistos: 24,
        dependenciaId: 'dep-esc-01-2',
      ),
      LinhaProjecao(
        id: 'lp-3',
        serie: '4º ano',
        etapa: Etapa.anosIniciais,
        letra: 'B',
        turno: 'Tarde',
        alunosPrevistos: 23,
        dependenciaId: 'dep-esc-01-1',
      ),
    ],
  ),
];

class QuadroNotifier extends Notifier<List<ProjecaoQuadro>> {
  @override
  List<ProjecaoQuadro> build() => projecoesDemo();

  ProjecaoQuadro de(String escolaId, int ano) =>
      state.where((p) => p.escolaId == escolaId && p.ano == ano).firstOrNull ??
      ProjecaoQuadro(escolaId: escolaId, ano: ano);

  void _salvar(ProjecaoQuadro p) => state = [
    for (final x in state)
      if (!(x.escolaId == p.escolaId && x.ano == p.ano)) x,
    p,
  ];

  /// Só edita em elaboração ou indeferida (item 446).
  String? linha(String escolaId, int ano, LinhaProjecao l) {
    final p = de(escolaId, ano);
    if (!p.status.editavel) return 'Projeção enviada: aguarde a análise';
    _salvar(
      p.copiar(
        linhas: [
          for (final x in p.linhas)
            if (x.id != l.id) x,
          l,
        ],
      ),
    );
    return null;
  }

  void remover(String escolaId, int ano, String linhaId) {
    final p = de(escolaId, ano);
    if (!p.status.editavel) return;
    _salvar(
      p.copiar(
        linhas: [
          for (final x in p.linhas)
            if (x.id != linhaId) x,
        ],
      ),
    );
  }

  /// Finaliza e envia (itens 445 e 449).
  String? finalizar(String escolaId, int ano) {
    final p = de(escolaId, ano);
    if (p.linhas.isEmpty) return 'Inclua ao menos uma turma';
    if (!p.status.editavel) return 'Já enviada';
    _salvar(p.copiar(status: StatusProjecao.finalizada));
    return null;
  }

  /// Deferir ou indeferir com observação (item 448).
  String? analisar(
    String escolaId,
    int ano, {
    required bool deferir,
    String observacao = '',
  }) {
    final p = de(escolaId, ano);
    if (p.status != StatusProjecao.finalizada) {
      return 'A unidade ainda não enviou';
    }
    if (!deferir && observacao.trim().isEmpty) {
      return 'Informe o motivo do indeferimento';
    }
    _salvar(
      p.copiar(
        status: deferir ? StatusProjecao.deferida : StatusProjecao.indeferida,
        observacao: observacao.trim(),
        analisadoPor: ref.read(usuarioGestaoProvider).nome,
      ),
    );
    return null;
  }

  /// Depois de deferida: cria as turmas na coleta, autorizadas (item 450).
  int criarTurmas(String escolaId, int ano) {
    final p = de(escolaId, ano);
    if (p.status != StatusProjecao.deferida || p.turmasCriadas) return 0;
    final turmas = ref.read(turmasRedeProvider.notifier);
    var n = 0;
    for (final l in p.linhas) {
      final (e, s) = horarioDoTurno(l.turno);
      final erro = turmas.coletar(
        TurmaEscolar(
          id: 't-$escolaId-$ano-${l.id}',
          escolaId: escolaId,
          nome: '${l.serie} ${l.letra}',
          etapa: l.etapa,
          turno: l.turno,
          professorRegente: '',
          qtdAlunos: 0,
          capacidade: l.alunosPrevistos,
          frequenciaMedia: 0,
          anoLetivo: ano,
          dependenciaId: l.dependenciaId,
          horaEntrada: e,
          horaSaida: s,
          inicio: DateTime(ano, 2, 2),
          fim: DateTime(ano, 12, 18),
          autorizada: true,
          definitiva: false,
          codigoCadastro: 'PROJ-$ano',
        ),
      );
      if (erro == null) n++;
    }
    _salvar(p.copiar(turmasCriadas: true));
    return n;
  }
}

final quadroProvider = NotifierProvider<QuadroNotifier, List<ProjecaoQuadro>>(
  QuadroNotifier.new,
);
