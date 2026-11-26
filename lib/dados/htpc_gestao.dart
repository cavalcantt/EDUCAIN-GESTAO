import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'frequencia_gestao.dart';
import 'lotacao_gestao.dart';

// HTPC — Hora de Trabalho Pedagógico Coletivo (TR do PE 056/2026, itens
// 1446 a 1462): integrantes gerados por critério (sede, cargo, série,
// função, disciplina), replicação, inclusão e exclusão em lote, edição e
// exclusão auditadas, frequência com presença, falta e presença parcial
// (em lote, na tela ou por código de barras), ata e pauta com anexos,
// assinaturas, relatórios de quem ficou sem HTPC e de HTPC duplicado, e o
// histórico por sede. Falta e presença parcial viram falta aula no
// controle de frequência dos docentes.

enum SituacaoHtpc { presente, falta, parcial }

class FrequenciaHtpc {
  const FrequenciaHtpc(this.situacao, {this.horas = 0});
  final SituacaoHtpc situacao;

  /// Horas cumpridas na presença parcial.
  final double horas;
}

class CriteriosHtpc {
  const CriteriosHtpc({
    this.sede,
    this.cargo,
    this.serie,
    this.funcao,
    this.disciplina,
  });
  final String? sede;
  final String? cargo;
  final String? serie;
  final String? funcao;
  final String? disciplina;

  String get descricao => [
    if (sede != null) 'sede $sede',
    ?cargo,
    ?serie,
    ?funcao,
    ?disciplina,
  ].join(' · ');
}

class Htpc {
  const Htpc({
    required this.id,
    required this.titulo,
    required this.data,
    required this.horas,
    required this.escolaId,
    required this.criterios,
    required this.integrantes,
    this.frequencia = const {},
    this.pauta = '',
    this.ata = '',
    this.anexos = const [],
    this.assinaturas = const {},
    this.oculto = false,
  });
  final String id;
  final String titulo;
  final DateTime data;
  final double horas;
  final String escolaId;
  final CriteriosHtpc criterios;
  final Set<String> integrantes;
  final Map<String, FrequenciaHtpc> frequencia;
  final String pauta;
  final String ata;
  final List<String> anexos;

  /// servidor → 'digital' ou 'física' (1459).
  final Map<String, String> assinaturas;
  final bool oculto;

  Htpc copiar({
    String? titulo,
    DateTime? data,
    double? horas,
    Set<String>? integrantes,
    Map<String, FrequenciaHtpc>? frequencia,
    String? pauta,
    String? ata,
    List<String>? anexos,
    Map<String, String>? assinaturas,
    bool? oculto,
    String? id,
  }) => Htpc(
    id: id ?? this.id,
    titulo: titulo ?? this.titulo,
    data: data ?? this.data,
    horas: horas ?? this.horas,
    escolaId: escolaId,
    criterios: criterios,
    integrantes: integrantes ?? this.integrantes,
    frequencia: frequencia ?? this.frequencia,
    pauta: pauta ?? this.pauta,
    ata: ata ?? this.ata,
    anexos: anexos ?? this.anexos,
    assinaturas: assinaturas ?? this.assinaturas,
    oculto: oculto ?? this.oculto,
  );
}

class AuditoriaHtpc {
  const AuditoriaHtpc(this.em, this.usuario, this.htpcId, this.acao);
  final DateTime em;
  final String usuario;
  final String htpcId;
  final String acao;
}

class EstadoHtpc {
  const EstadoHtpc({this.htpcs = const [], this.auditoria = const []});
  final List<Htpc> htpcs;
  final List<AuditoriaHtpc> auditoria;

  Htpc? htpc(String id) => htpcs.where((h) => h.id == id).firstOrNull;

  EstadoHtpc copiar({List<Htpc>? htpcs, List<AuditoriaHtpc>? auditoria}) =>
      EstadoHtpc(
        htpcs: htpcs ?? this.htpcs,
        auditoria: auditoria ?? this.auditoria,
      );
}

class HtpcNotifier extends Notifier<EstadoHtpc> {
  @override
  EstadoHtpc build() => const EstadoHtpc();

  var _seq = 0;
  String _id() => 'hc-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  void _log(String id, String acao) => state = state.copiar(
    auditoria: [
      ...state.auditoria,
      AuditoriaHtpc(
        DateTime.now(),
        ref.read(usuarioGestaoProvider).nome,
        id,
        acao,
      ),
    ],
  );

  void _trocar(Htpc h) => state = state.copiar(
    htpcs: [for (final x in state.htpcs) x.id == h.id ? h : x],
  );

  /// Integrantes pelos critérios (1446).
  Set<String> integrantesPor(CriteriosHtpc c) {
    final f = ref.read(frequenciaProvider);
    final lot = ref
        .read(lotacaoProvider)
        .lotacoes
        .where((l) => l.ativa)
        .toList();
    final turmas = {for (final t in ref.read(turmasRedeProvider)) t.id: t};
    return {
      for (final s in f.servidores)
        if (s.professorId != null &&
            (c.sede == null || s.escolaId == c.sede) &&
            (c.cargo == null || s.cargo == c.cargo) &&
            (c.funcao == null ||
                lot.any((l) => l.servidorId == s.id && l.funcao == c.funcao) ||
                s.funcao == c.funcao) &&
            (c.disciplina == null ||
                lot.any(
                  (l) => l.servidorId == s.id && l.disciplina == c.disciplina,
                )) &&
            (c.serie == null ||
                lot.any(
                  (l) =>
                      l.servidorId == s.id &&
                      (turmas[l.turmaId]?.nome.startsWith(c.serie!) ?? false),
                )))
          s.id,
    };
  }

  String? criar({
    required String titulo,
    required DateTime data,
    required double horas,
    required String escolaId,
    required CriteriosHtpc criterios,
  }) {
    if (titulo.trim().isEmpty || horas <= 0) {
      return 'Informe título e carga horária';
    }
    final integ = integrantesPor(criterios);
    if (integ.isEmpty) return 'Nenhum docente atende aos critérios';
    final h = Htpc(
      id: _id(),
      titulo: titulo.trim(),
      data: data,
      horas: horas,
      escolaId: escolaId,
      criterios: criterios,
      integrantes: integ,
    );
    state = state.copiar(htpcs: [...state.htpcs, h]);
    _log(
      h.id,
      'Criou com ${integ.length} integrante(s) (${criterios.descricao.isEmpty ? 'todos' : criterios.descricao})',
    );
    return null;
  }

  /// Replica a configuração para outra data (1447).
  String? replicar(String id, DateTime data) {
    final h = state.htpc(id)!;
    final novo = h.copiar(
      id: _id(),
      data: data,
      frequencia: const {},
      ata: '',
      anexos: const [],
      assinaturas: const {},
    );
    state = state.copiar(htpcs: [...state.htpcs, novo]);
    _log(
      novo.id,
      'Replicou o HTPC ${h.titulo} de ${h.data.day}/${h.data.month}',
    );
    return null;
  }

  void incluir(String id, String servidorId) {
    final h = state.htpc(id)!;
    _trocar(h.copiar(integrantes: {...h.integrantes, servidorId}));
    _log(id, 'Incluiu $servidorId');
  }

  void excluirIntegrantes(String id, Set<String> ids) {
    final h = state.htpc(id)!;
    _trocar(h.copiar(integrantes: h.integrantes.difference(ids)));
    _log(id, 'Excluiu ${ids.length} integrante(s) em lote');
  }

  String? editar(String id, {String? titulo, DateTime? data, double? horas}) {
    final h = state.htpc(id)!;
    _trocar(h.copiar(titulo: titulo, data: data, horas: horas));
    _log(id, 'Editou (título/data/horas)');
    return null;
  }

  String? excluir(String id) {
    final h = state.htpc(id)!;
    if (h.frequencia.isNotEmpty) {
      return 'HTPC com frequência lançada não pode ser excluído';
    }
    state = state.copiar(
      htpcs: [
        for (final x in state.htpcs)
          if (x.id != id) x,
      ],
    );
    _log(id, 'Excluiu o HTPC ${h.titulo}');
    return null;
  }

  void ocultar(String id, bool v) => _trocar(state.htpc(id)!.copiar(oculto: v));

  /// Frequência individual ou em lote (1452, 1454); falta e parcial viram
  /// falta aula (1456).
  String? frequencia(
    String id,
    Set<String> ids,
    SituacaoHtpc sit, {
    double horasCumpridas = 0,
  }) {
    final h = state.htpc(id)!;
    if (sit == SituacaoHtpc.parcial &&
        (horasCumpridas <= 0 || horasCumpridas >= h.horas)) {
      return 'Na presença parcial informe as horas cumpridas (menos que ${h.horas})';
    }
    final fq = {...h.frequencia};
    final fn = ref.read(frequenciaProvider.notifier);
    for (final s in ids) {
      if (!h.integrantes.contains(s)) continue;
      fq[s] = FrequenciaHtpc(
        sit,
        horas: sit == SituacaoHtpc.presente
            ? h.horas
            : sit == SituacaoHtpc.parcial
            ? horasCumpridas
            : 0,
      );
      final ausente = sit == SituacaoHtpc.falta
          ? h.horas
          : sit == SituacaoHtpc.parcial
          ? h.horas - horasCumpridas
          : 0.0;
      if (ausente > 0) fn.faltaAula(s, h.data, 'htpc', ausente, eventoId: id);
    }
    _trocar(h.copiar(frequencia: fq));
    return null;
  }

  /// Leitura do crachá (matrícula) marca presença (1455).
  String? lerCodigo(String id, String codigo) {
    final s = ref
        .read(frequenciaProvider)
        .servidores
        .where((x) => x.matricula.toUpperCase() == codigo.trim().toUpperCase())
        .firstOrNull;
    if (s == null || !state.htpc(id)!.integrantes.contains(s.id)) {
      return 'Código não pertence a integrante deste HTPC';
    }
    return frequencia(id, {s.id}, SituacaoHtpc.presente);
  }

  void ataPauta(String id, {String? ata, String? pauta, String? anexo}) {
    final h = state.htpc(id)!;
    _trocar(
      h.copiar(
        ata: ata,
        pauta: pauta,
        anexos: anexo == null ? null : [...h.anexos, anexo],
      ),
    );
  }

  void assinar(String id, String servidorId, String modo) {
    final h = state.htpc(id)!;
    _trocar(h.copiar(assinaturas: {...h.assinaturas, servidorId: modo}));
  }
}

final htpcProvider = NotifierProvider<HtpcNotifier, EstadoHtpc>(
  HtpcNotifier.new,
);

/// Docentes sem HTPC no período (1460).
List<Servidor> semHtpc(
  EstadoHtpc e,
  List<Servidor> docentes,
  DateTime de,
  DateTime ate,
) => [
  for (final s in docentes)
    if (!e.htpcs.any(
      (h) =>
          !h.data.isBefore(de) &&
          !h.data.isAfter(ate) &&
          h.integrantes.contains(s.id),
    ))
      s,
];

/// Integrantes em dois HTPCs no mesmo dia (1460).
List<(Servidor, List<Htpc>)> duplicados(
  EstadoHtpc e,
  List<Servidor> docentes,
) => [
  for (final s in docentes)
    for (final dia in {
      for (final h in e.htpcs)
        if (h.integrantes.contains(s.id))
          DateTime(h.data.year, h.data.month, h.data.day),
    })
      if ([
            for (final h in e.htpcs)
              if (h.integrantes.contains(s.id) &&
                  DateTime(h.data.year, h.data.month, h.data.day) == dia)
                h,
          ]
          case final l when l.length > 1)
        (s, l),
];
