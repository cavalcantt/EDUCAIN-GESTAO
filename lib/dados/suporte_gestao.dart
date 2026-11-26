import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'frequencia_gestao.dart';

// Substituição de suporte pedagógico (TR do PE 056/2026, itens 1439 a
// 1445): docentes se inscrevem para substituir Diretor, Coordenador ou
// Supervisor; anexam comprovantes; a comissão valida cada documento e o
// sistema pontua; o docente concorda ou recorre; a comissão atribui as
// vagas pela classificação, com relatórios de classificação e ata. Os
// pesos são de exemplo — a comissão aplica os do edital da rede.

const cargosSuporte = [
  'Diretor Escolar',
  'Coordenador Pedagógico',
  'Supervisor de Ensino',
];

/// Pontos por tipo de documento validado (exemplo).
const pontosDocumento = {
  'Diploma de licenciatura': 1.0,
  'Pós-graduação lato sensu em gestão': 2.0,
  'Mestrado': 3.0,
  'Doutorado': 5.0,
  'Certificado de curso (mín. 30 h)': .5,
};

/// Pontos por dia de efetivo exercício no magistério (exemplo).
const pontosPorDia = .001;

class DocSuporte {
  const DocSuporte(this.tipo, this.nome, {this.valido});
  final String tipo;
  final String nome;
  final bool? valido;
}

class InscricaoSuporte {
  const InscricaoSuporte({
    required this.id,
    required this.servidorId,
    required this.cargos,
    required this.documentos,
    required this.diasMagisterio,
    this.validada = false,
    this.concordou,
    this.recurso = '',
    this.respostaRecurso = '',
  });
  final String id;
  final String servidorId;
  final Set<String> cargos;
  final List<DocSuporte> documentos;
  final int diasMagisterio;
  final bool validada;

  /// true concordou; false recorreu; nulo ainda não respondeu.
  final bool? concordou;
  final String recurso;
  final String respostaRecurso;

  double get pontos =>
      diasMagisterio * pontosPorDia +
      documentos
          .where((d) => d.valido == true)
          .fold(0.0, (s, d) => s + (pontosDocumento[d.tipo] ?? 0));

  InscricaoSuporte copiar({
    List<DocSuporte>? documentos,
    bool? validada,
    bool? concordou,
    String? recurso,
    String? respostaRecurso,
  }) => InscricaoSuporte(
    id: id,
    servidorId: servidorId,
    cargos: cargos,
    documentos: documentos ?? this.documentos,
    diasMagisterio: diasMagisterio,
    validada: validada ?? this.validada,
    concordou: concordou ?? this.concordou,
    recurso: recurso ?? this.recurso,
    respostaRecurso: respostaRecurso ?? this.respostaRecurso,
  );
}

class VagaSuporte {
  const VagaSuporte({
    required this.id,
    required this.cargo,
    required this.escolaId,
    required this.inicio,
    required this.fim,
    this.atribuidaA,
  });
  final String id;
  final String cargo;
  final String escolaId;
  final DateTime inicio;
  final DateTime fim;
  final String? atribuidaA;
}

class EstadoSuporte {
  const EstadoSuporte({this.inscricoes = const [], this.vagas = const []});
  final List<InscricaoSuporte> inscricoes;
  final List<VagaSuporte> vagas;

  EstadoSuporte copiar({
    List<InscricaoSuporte>? inscricoes,
    List<VagaSuporte>? vagas,
  }) => EstadoSuporte(
    inscricoes: inscricoes ?? this.inscricoes,
    vagas: vagas ?? this.vagas,
  );
}

class SuporteNotifier extends Notifier<EstadoSuporte> {
  @override
  EstadoSuporte build() {
    final h = ref.read(hojeGestaoProvider);
    return EstadoSuporte(
      vagas: [
        VagaSuporte(
          id: 'vs-1',
          cargo: 'Coordenador Pedagógico',
          escolaId: 'esc-01',
          inicio: h.add(const Duration(days: 10)),
          fim: h.add(const Duration(days: 130)),
        ),
      ],
    );
  }

  void _trocar(InscricaoSuporte i) => state = state.copiar(
    inscricoes: [for (final x in state.inscricoes) x.id == i.id ? i : x],
  );

  /// Inscrição do docente (1439, 1440); tempo vem da Ficha 100.
  String? inscrever(
    String servidorId,
    Set<String> cargos,
    List<DocSuporte> documentos,
  ) {
    final f = ref.read(frequenciaProvider);
    final s = f.servidor(servidorId);
    if (s == null || s.professorId == null) {
      return 'Só docentes podem se inscrever';
    }
    if (cargos.isEmpty) return 'Escolha ao menos um cargo';
    if (state.inscricoes.any((i) => i.servidorId == servidorId)) {
      return 'Docente já inscrito';
    }
    final ano = ref.read(hojeGestaoProvider).year;
    final dias = acumuladoAnterior(f, s, ano).liquido;
    state = state.copiar(
      inscricoes: [
        ...state.inscricoes,
        InscricaoSuporte(
          id: 'is-${state.inscricoes.length + 1}',
          servidorId: servidorId,
          cargos: cargos,
          documentos: documentos,
          diasMagisterio: dias,
        ),
      ],
    );
    return null;
  }

  /// Comissão valida documento a documento e fecha a pontuação (1441).
  void validarDocumento(String id, int indice, bool valido) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    _trocar(
      i.copiar(
        documentos: [
          for (final (k, d) in i.documentos.indexed)
            k == indice ? DocSuporte(d.tipo, d.nome, valido: valido) : d,
        ],
      ),
    );
  }

  String? concluirValidacao(String id) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.documentos.any((d) => d.valido == null)) {
      return 'Valide todos os documentos';
    }
    _trocar(i.copiar(validada: true));
    return null;
  }

  /// Docente concorda ou recorre (1442, 1443).
  String? responder(String id, bool concorda, {String recurso = ''}) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (!i.validada) return 'Pontuação ainda não publicada';
    if (!concorda && recurso.trim().isEmpty) return 'Descreva o recurso';
    _trocar(i.copiar(concordou: concorda, recurso: recurso.trim()));
    return null;
  }

  String? julgarRecurso(
    String id,
    String resposta, {
    bool revalidarTudo = false,
  }) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.concordou != false) return 'Sem recurso';
    if (resposta.trim().isEmpty) return 'Informe a resposta';
    _trocar(
      i.copiar(
        respostaRecurso: resposta.trim(),
        concordou: true,
        documentos: revalidarTudo
            ? [
                for (final d in i.documentos)
                  DocSuporte(d.tipo, d.nome, valido: true),
              ]
            : null,
      ),
    );
    return null;
  }

  /// Classificação por cargo: pontos, depois mais tempo de magistério.
  List<InscricaoSuporte> classificacao(String cargo) =>
      [
        for (final i in state.inscricoes)
          if (i.cargos.contains(cargo) && i.validada && i.concordou == true) i,
      ]..sort((a, b) {
        final p = b.pontos.compareTo(a.pontos);
        return p != 0 ? p : b.diasMagisterio.compareTo(a.diasMagisterio);
      });

  /// Atribuição pela ordem da classificação (1444).
  String? atribuir(String vagaId) {
    final v = state.vagas.firstWhere((x) => x.id == vagaId);
    if (v.atribuidaA != null) return 'Vaga já atribuída';
    final ja = {for (final x in state.vagas) ?x.atribuidaA};
    final fila = [
      for (final i in classificacao(v.cargo))
        if (!ja.contains(i.servidorId)) i,
    ];
    if (fila.isEmpty) return 'Sem classificados para ${v.cargo}';
    state = state.copiar(
      vagas: [
        for (final x in state.vagas)
          x.id == vagaId
              ? VagaSuporte(
                  id: x.id,
                  cargo: x.cargo,
                  escolaId: x.escolaId,
                  inicio: x.inicio,
                  fim: x.fim,
                  atribuidaA: fila.first.servidorId,
                )
              : x,
      ],
    );
    return null;
  }

  void novaVaga(String cargo, String escolaId, DateTime inicio, DateTime fim) =>
      state = state.copiar(
        vagas: [
          ...state.vagas,
          VagaSuporte(
            id: 'vs-${state.vagas.length + 1}',
            cargo: cargo,
            escolaId: escolaId,
            inicio: inicio,
            fim: fim,
          ),
        ],
      );
}

final suporteProvider = NotifierProvider<SuporteNotifier, EstadoSuporte>(
  SuporteNotifier.new,
);
