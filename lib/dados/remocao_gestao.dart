import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'atribuicao_gestao.dart';
import 'estado_gestao.dart';
import 'frequencia_gestao.dart';

// Concurso de Remoção (TR do PE 056/2026, itens 783 a 797): inscrição só
// de efetivos pelo perfil do professor, unidades de interesse em ordem de
// prioridade (editáveis até o deferimento, com log), ficha de inscrição,
// análise e recurso pela SME, pontuação da Ficha 100 e títulos (mesma
// contagem da atribuição), classificação e a remoção em cadeia: quem sai
// libera a vaga de origem para o próximo da classificação.

enum SituacaoRemocao { analise, deferida, indeferida }

class InscricaoRemocao {
  const InscricaoRemocao({
    required this.id,
    required this.servidorId,
    required this.cargo,
    required this.disciplina,
    required this.unidades,
    required this.em,
    this.situacao = SituacaoRemocao.analise,
    this.motivo = '',
    this.recurso = '',
    this.respostaRecurso = '',
    this.log = const [],
    this.removidoPara,
  });
  final String id;
  final String servidorId;
  final String cargo;
  final String disciplina;

  /// Unidades em ordem de prioridade (784).
  final List<String> unidades;
  final DateTime em;
  final SituacaoRemocao situacao;
  final String motivo;
  final String recurso;
  final String respostaRecurso;
  final List<String> log;
  final String? removidoPara;

  InscricaoRemocao copiar({
    List<String>? unidades,
    SituacaoRemocao? situacao,
    String? motivo,
    String? recurso,
    String? respostaRecurso,
    String? evento,
    String? removidoPara,
    bool limparRemocao = false,
  }) => InscricaoRemocao(
    id: id,
    servidorId: servidorId,
    cargo: cargo,
    disciplina: disciplina,
    unidades: unidades ?? this.unidades,
    em: em,
    situacao: situacao ?? this.situacao,
    motivo: motivo ?? this.motivo,
    recurso: recurso ?? this.recurso,
    respostaRecurso: respostaRecurso ?? this.respostaRecurso,
    log: evento == null ? log : [...log, evento],
    removidoPara: limparRemocao ? null : removidoPara ?? this.removidoPara,
  );
}

class EstadoRemocao {
  const EstadoRemocao({
    this.inscricoes = const [],
    this.vagas = const {},
    this.inscricoesAbertas = true,
  });
  final List<InscricaoRemocao> inscricoes;

  /// 'escola|cargo' → vagas informadas pela SME.
  final Map<String, int> vagas;
  final bool inscricoesAbertas;

  EstadoRemocao copiar({
    List<InscricaoRemocao>? inscricoes,
    Map<String, int>? vagas,
    bool? inscricoesAbertas,
  }) => EstadoRemocao(
    inscricoes: inscricoes ?? this.inscricoes,
    vagas: vagas ?? this.vagas,
    inscricoesAbertas: inscricoesAbertas ?? this.inscricoesAbertas,
  );
}

class RemocaoNotifier extends Notifier<EstadoRemocao> {
  @override
  EstadoRemocao build() => const EstadoRemocao(
    vagas: {
      'esc-03|PEB — Professor(a) de Educação Básica': 1,
      'esc-02|PEB — Professor(a) de Educação Básica': 1,
    },
  );

  String _agora() {
    final n = DateTime.now();
    return '${n.day.toString().padLeft(2, '0')}/${n.month.toString().padLeft(2, '0')} ${n.hour}:${n.minute.toString().padLeft(2, '0')}';
  }

  void _trocar(InscricaoRemocao i) => state = state.copiar(
    inscricoes: [for (final x in state.inscricoes) x.id == i.id ? i : x],
  );

  Servidor? _eu() {
    final pid = ref.read(usuarioGestaoProvider).professorId;
    return ref
        .read(frequenciaProvider)
        .servidores
        .where((s) => s.professorId != null && s.professorId == pid)
        .firstOrNull;
  }

  /// Inscrição (783 a 785).
  String? inscrever(
    List<String> unidades, {
    required bool ciente,
    String disciplina = '',
  }) {
    final s = _eu();
    if (s == null) return 'Só pelo perfil do professor';
    if (!s.vinculo.efetivo) return 'Só profissionais efetivos';
    if (!state.inscricoesAbertas) return 'Inscrições encerradas';
    if (!ciente) {
      return 'Declare estar ciente do edital e do decreto de remoção';
    }
    if (unidades.isEmpty) return 'Escolha ao menos uma unidade';
    if (unidades.contains(s.escolaId)) {
      return 'A unidade atual não pode ser escolhida';
    }
    if (state.inscricoes.any((i) => i.servidorId == s.id)) {
      return 'Você já está inscrito(a)';
    }
    state = state.copiar(
      inscricoes: [
        ...state.inscricoes,
        InscricaoRemocao(
          id: 'rm-${state.inscricoes.length + 1}',
          servidorId: s.id,
          cargo: s.cargo,
          disciplina: disciplina,
          unidades: unidades,
          em: DateTime.now(),
          log: ['${_agora()} inscrição feita'],
        ),
      ],
    );
    return null;
  }

  /// Alterar a ordem ou as unidades até o deferimento, com log (787, 788).
  String? alterarUnidades(String id, List<String> unidades) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.situacao != SituacaoRemocao.analise) return 'Inscrição já analisada';
    if (unidades.isEmpty) return 'Escolha ao menos uma unidade';
    _trocar(
      i.copiar(
        unidades: unidades,
        evento: '${_agora()} unidades alteradas: ${unidades.join(' > ')}',
      ),
    );
    return null;
  }

  String? cancelar(String id) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.situacao != SituacaoRemocao.analise) return 'Inscrição já analisada';
    state = state.copiar(
      inscricoes: [
        for (final x in state.inscricoes)
          if (x.id != id) x,
      ],
    );
    return null;
  }

  // SME (790, 794)
  bool get _sme => ref.read(usuarioGestaoProvider).daRede;

  String? analisar(String id, bool deferir, {String motivo = ''}) {
    if (!_sme) return 'Só a SME analisa';
    if (!deferir && motivo.trim().isEmpty) return 'Informe o motivo';
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    _trocar(
      i.copiar(
        situacao: deferir
            ? SituacaoRemocao.deferida
            : SituacaoRemocao.indeferida,
        motivo: motivo.trim(),
        evento: '${_agora()} ${deferir ? 'deferida' : 'indeferida'}',
      ),
    );
    return null;
  }

  String? recorrer(String id, String texto) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.situacao != SituacaoRemocao.indeferida) {
      return 'Recurso só contra indeferimento';
    }
    if (texto.trim().isEmpty) return 'Escreva o recurso';
    _trocar(i.copiar(recurso: texto.trim(), evento: '${_agora()} recurso'));
    return null;
  }

  String? julgarRecurso(String id, bool deferir, String resposta) {
    if (!_sme) return 'Só a SME julga';
    if (resposta.trim().isEmpty) return 'Informe a observação';
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.recurso.isEmpty) return 'Sem recurso';
    _trocar(
      i.copiar(
        respostaRecurso: resposta.trim(),
        situacao: deferir ? SituacaoRemocao.deferida : null,
        evento: '${_agora()} recurso ${deferir ? 'deferido' : 'indeferido'}',
      ),
    );
    return null;
  }

  void definirVagas(String escolaId, String cargo, int n) =>
      state = state.copiar(vagas: {...state.vagas, '$escolaId|$cargo': n});

  double pontos(InscricaoRemocao i) {
    final f = ref.read(frequenciaProvider);
    final a = ref.read(atribuicaoProvider);
    return calcularPontuacao(
      f,
      f.servidor(i.servidorId)!,
      a.certificados,
      a.pesos,
      ref.read(hojeGestaoProvider).year,
    ).total;
  }

  /// Classificação por cargo e disciplina (792, 793, 795).
  List<InscricaoRemocao> classificacao(
    String cargo, {
    String disciplina = '',
  }) => [
    for (final i in state.inscricoes)
      if (i.situacao == SituacaoRemocao.deferida &&
          i.cargo == cargo &&
          i.disciplina == disciplina)
        i,
  ]..sort((a, b) => pontos(b).compareTo(pontos(a)));

  /// Remoção em cadeia pela classificação (796).
  void remover() {
    final vagas = {...state.vagas};
    var inscr = [
      for (final i in state.inscricoes) i.copiar(limparRemocao: true),
    ];
    final f = ref.read(frequenciaProvider);
    var mudou = true;
    while (mudou) {
      mudou = false;
      for (final cargo in {for (final i in inscr) i.cargo}) {
        for (final i in [
          for (final x in classificacao(cargo))
            inscr.firstWhere((y) => y.id == x.id),
        ]) {
          if (i.removidoPara != null) continue;
          final destino = i.unidades
              .where((u) => (vagas['$u|$cargo'] ?? 0) > 0)
              .firstOrNull;
          if (destino == null) continue;
          vagas['$destino|$cargo'] = vagas['$destino|$cargo']! - 1;
          final origem = f.servidor(i.servidorId)!.escolaId;
          vagas['$origem|$cargo'] = (vagas['$origem|$cargo'] ?? 0) + 1;
          inscr = [
            for (final x in inscr)
              x.id == i.id
                  ? x.copiar(
                      removidoPara: destino,
                      evento: '${_agora()} removido(a) para $destino',
                    )
                  : x,
          ];
          mudou = true;
        }
      }
    }
    state = state.copiar(inscricoes: inscr);
  }

  void periodo(bool aberto) => state = state.copiar(inscricoesAbertas: aberto);
}

final remocaoProvider = NotifierProvider<RemocaoNotifier, EstadoRemocao>(
  RemocaoNotifier.new,
);
