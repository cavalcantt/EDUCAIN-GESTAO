import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mascaras.dart' show cpfValido;
import 'calendario_gestao.dart' show feriadosGuararapes, soDia;
import 'estado_gestao.dart';

// Agendamento de espaços físicos (TR do PE 056/2026, itens 65 a 169).
// Um só Departamento Municipal de Educação (Guararapes): todas as consultas
// e escritas levam o id dele (itens 159 e 168).

const smeId = 'sme-guararapes';

class EspacoFisico {
  const EspacoFisico({
    required this.id,
    required this.nome,
    required this.descricao,
    required this.localizacao,
    required this.capacidade,
    this.abre = '07:00',
    this.fecha = '22:00',
    this.dias = const {1, 2, 3, 4, 5},
    this.ativo = true,
    this.recursos = const [],
    this.foto,
    this.smeId = 'sme-guararapes',
  });
  final String id;
  final String nome;
  final String descricao;
  final String localizacao;
  final int capacidade;
  final String abre;
  final String fecha;

  /// Dias da semana (1 = segunda … 7 = domingo).
  final Set<int> dias;
  final bool ativo;

  /// Recursos fixos (projetor, som, ar-condicionado…).
  final List<String> recursos;
  final Uint8List? foto;
  final String smeId;

  /// Endereço público da foto (no ar, vem do armazenamento).
  String get urlFoto => foto == null
      ? ''
      : 'https://educain-guararapes.web.app/espacos/$id/foto.jpg';

  EspacoFisico copiar({
    String? nome,
    String? descricao,
    String? localizacao,
    int? capacidade,
    String? abre,
    String? fecha,
    Set<int>? dias,
    bool? ativo,
    List<String>? recursos,
    Uint8List? foto,
  }) => EspacoFisico(
    id: id,
    nome: nome ?? this.nome,
    descricao: descricao ?? this.descricao,
    localizacao: localizacao ?? this.localizacao,
    capacidade: capacidade ?? this.capacidade,
    abre: abre ?? this.abre,
    fecha: fecha ?? this.fecha,
    dias: dias ?? this.dias,
    ativo: ativo ?? this.ativo,
    recursos: recursos ?? this.recursos,
    foto: foto ?? this.foto,
    smeId: smeId,
  );
}

class TipoEquipamento {
  const TipoEquipamento({
    required this.id,
    required this.nome,
    this.descricao = '',
  });
  final String id;
  final String nome;
  final String descricao;
}

/// Item de patrimônio (com plaqueta) de um tipo de equipamento (item 73).
class ItemPatrimonio {
  const ItemPatrimonio({
    required this.id,
    required this.tipoId,
    required this.plaqueta,
    this.reservaId,
  });
  final String id;
  final String tipoId;
  final String plaqueta;

  /// Reserva em que está alocado agora (nulo = disponível).
  final String? reservaId;
}

class MovimentoPatrimonio {
  const MovimentoPatrimonio({
    required this.itemId,
    required this.reservaId,
    required this.alocacao,
    required this.em,
    required this.usuario,
  });
  final String itemId;
  final String reservaId;
  final bool alocacao;
  final DateTime em;
  final String usuario;
}

class Bloqueio {
  const Bloqueio({
    required this.id,
    required this.espacoId,
    required this.inicio,
    required this.fim,
    required this.motivo,
  });
  final String id;
  final String espacoId;
  final DateTime inicio;
  final DateTime fim;
  final String motivo;
}

class Feriado {
  const Feriado({required this.data, required this.nome, this.anual = true});
  final DateTime data;
  final String nome;

  /// Repete todo ano na mesma data (item 77).
  final bool anual;

  bool cai(DateTime d) => anual
      ? d.month == data.month && d.day == data.day
      : soDia(d) == soDia(data);
}

/// Parâmetros da Secretaria (item 78). Agendamento comunitário começa
/// desligado (item 132).
class ConfigAgendamento {
  const ConfigAgendamento({
    this.antecedenciaMinHoras = 24,
    this.antecedenciaMaxDias = 90,
    this.duracaoMinMinutos = 30,
    this.duracaoMaxMinutos = 480,
    this.limiteSimultaneas = 3,
    this.comunitario = false,
    this.consideraFeriados = true,
    this.termo =
        'O solicitante se responsabiliza pela conservação do espaço e dos equipamentos, '
        'respeita o horário reservado e a capacidade máxima, e devolve o espaço limpo e organizado. '
        'O uso é gratuito e não pode ter fins comerciais nem político-partidários.',
  });
  final int antecedenciaMinHoras;
  final int antecedenciaMaxDias;
  final int duracaoMinMinutos;
  final int duracaoMaxMinutos;
  final int limiteSimultaneas;
  final bool comunitario;
  final bool consideraFeriados;
  final String termo;

  ConfigAgendamento copiar({
    int? antecedenciaMinHoras,
    int? antecedenciaMaxDias,
    int? duracaoMinMinutos,
    int? duracaoMaxMinutos,
    int? limiteSimultaneas,
    bool? comunitario,
    bool? consideraFeriados,
    String? termo,
  }) => ConfigAgendamento(
    antecedenciaMinHoras: antecedenciaMinHoras ?? this.antecedenciaMinHoras,
    antecedenciaMaxDias: antecedenciaMaxDias ?? this.antecedenciaMaxDias,
    duracaoMinMinutos: duracaoMinMinutos ?? this.duracaoMinMinutos,
    duracaoMaxMinutos: duracaoMaxMinutos ?? this.duracaoMaxMinutos,
    limiteSimultaneas: limiteSimultaneas ?? this.limiteSimultaneas,
    comunitario: comunitario ?? this.comunitario,
    consideraFeriados: consideraFeriados ?? this.consideraFeriados,
    termo: termo ?? this.termo,
  );
}

enum StatusReserva {
  pendente('Pendente'),
  aprovada('Aprovada'),
  concluida('Concluída'),
  rejeitada('Rejeitada'),
  cancelada('Cancelada');

  const StatusReserva(this.rotulo);
  final String rotulo;
}

enum Recorrencia { nenhuma, semanal, quinzenal, mensal }

enum RespostaConvite { pendente, aceito, recusado }

class Convite {
  const Convite({
    required this.usuario,
    this.resposta = RespostaConvite.pendente,
  });
  final String usuario;
  final RespostaConvite resposta;
}

class EventoReserva {
  const EventoReserva(this.em, this.usuario, this.acao, [this.detalhe = '']);
  final DateTime em;
  final String usuario;
  final String acao;
  final String detalhe;
}

class Reserva {
  const Reserva({
    required this.id,
    required this.espacoId,
    required this.titulo,
    required this.motivo,
    required this.inicio,
    required this.fim,
    required this.participantes,
    required this.solicitante,
    this.observacoes = '',
    this.equipamentos = const {},
    this.status = StatusReserva.pendente,
    this.comunidade = false,
    this.cpf = '',
    this.telefone = '',
    this.email = '',
    this.publica = false,
    this.serieId,
    this.checkin,
    this.noShow = false,
    this.justificativa = '',
    this.documentos = const [],
    this.convites = const [],
    this.seguidores = const {},
    this.historico = const [],
    this.smeId = 'sme-guararapes',
  });
  final String id;
  final String espacoId;
  final String titulo;
  final String motivo;
  final DateTime inicio;
  final DateTime fim;
  final int participantes;
  final String solicitante;
  final String observacoes;

  /// Tipo de equipamento → quantidade pedida.
  final Map<String, int> equipamentos;
  final StatusReserva status;

  /// Origem: sistema (false) ou comunidade (true) — itens 90 e 126.
  final bool comunidade;
  final String cpf;
  final String telefone;
  final String email;

  /// Aparece no calendário público (item 115).
  final bool publica;
  final String? serieId;
  final DateTime? checkin;
  final bool noShow;
  final String justificativa;
  final List<(String, Uint8List?)> documentos;
  final List<Convite> convites;
  final Set<String> seguidores;
  final List<EventoReserva> historico;
  final String smeId;

  Reserva copiar({
    String? titulo,
    String? motivo,
    DateTime? inicio,
    DateTime? fim,
    int? participantes,
    String? observacoes,
    Map<String, int>? equipamentos,
    StatusReserva? status,
    DateTime? checkin,
    bool? noShow,
    String? justificativa,
    List<(String, Uint8List?)>? documentos,
    List<Convite>? convites,
    Set<String>? seguidores,
    List<EventoReserva>? historico,
    bool? publica,
  }) => Reserva(
    id: id,
    espacoId: espacoId,
    titulo: titulo ?? this.titulo,
    motivo: motivo ?? this.motivo,
    inicio: inicio ?? this.inicio,
    fim: fim ?? this.fim,
    participantes: participantes ?? this.participantes,
    solicitante: solicitante,
    observacoes: observacoes ?? this.observacoes,
    equipamentos: equipamentos ?? this.equipamentos,
    status: status ?? this.status,
    comunidade: comunidade,
    cpf: cpf,
    telefone: telefone,
    email: email,
    publica: publica ?? this.publica,
    serieId: serieId,
    checkin: checkin ?? this.checkin,
    noShow: noShow ?? this.noShow,
    justificativa: justificativa ?? this.justificativa,
    documentos: documentos ?? this.documentos,
    convites: convites ?? this.convites,
    seguidores: seguidores ?? this.seguidores,
    historico: historico ?? this.historico,
    smeId: smeId,
  );
}

class NotificacaoEspaco {
  const NotificacaoEspaco({
    required this.id,
    required this.usuario,
    required this.texto,
    required this.em,
    this.lida = false,
  });
  final String id;
  final String usuario;
  final String texto;
  final DateTime em;
  final bool lida;
}

/// Log de auditoria (itens 96, 154 a 156).
class Auditoria {
  const Auditoria({
    required this.em,
    required this.usuario,
    required this.tabela,
    required this.acao,
    this.antes = '',
    this.depois = '',
  });
  final DateTime em;
  final String usuario;
  final String tabela;
  final String acao;
  final String antes;
  final String depois;
}

class EstadoEspacos {
  const EstadoEspacos({
    this.espacos = const [],
    this.tipos = const [],
    this.itens = const [],
    this.movimentos = const [],
    this.bloqueios = const [],
    this.feriados = const [],
    this.config = const ConfigAgendamento(),
    this.reservas = const [],
    this.notificacoes = const [],
    this.auditoria = const [],
  });
  final List<EspacoFisico> espacos;
  final List<TipoEquipamento> tipos;
  final List<ItemPatrimonio> itens;
  final List<MovimentoPatrimonio> movimentos;
  final List<Bloqueio> bloqueios;
  final List<Feriado> feriados;
  final ConfigAgendamento config;
  final List<Reserva> reservas;
  final List<NotificacaoEspaco> notificacoes;
  final List<Auditoria> auditoria;

  EstadoEspacos copiar({
    List<EspacoFisico>? espacos,
    List<TipoEquipamento>? tipos,
    List<ItemPatrimonio>? itens,
    List<MovimentoPatrimonio>? movimentos,
    List<Bloqueio>? bloqueios,
    List<Feriado>? feriados,
    ConfigAgendamento? config,
    List<Reserva>? reservas,
    List<NotificacaoEspaco>? notificacoes,
    List<Auditoria>? auditoria,
  }) => EstadoEspacos(
    espacos: espacos ?? this.espacos,
    tipos: tipos ?? this.tipos,
    itens: itens ?? this.itens,
    movimentos: movimentos ?? this.movimentos,
    bloqueios: bloqueios ?? this.bloqueios,
    feriados: feriados ?? this.feriados,
    config: config ?? this.config,
    reservas: reservas ?? this.reservas,
    notificacoes: notificacoes ?? this.notificacoes,
    auditoria: auditoria ?? this.auditoria,
  );
}

DateTime _hm(DateTime d, String hm) {
  final p = hm.split(':');
  return DateTime(d.year, d.month, d.day, int.parse(p[0]), int.parse(p[1]));
}

/// Todas as validações antes de criar ou aprovar (itens 94, 160 a 167).
/// Vazio = pode.
List<String> validarReserva(
  EstadoEspacos e,
  Reserva r, {
  required DateTime agora,
  String? ignorarId,
}) {
  final erros = <String>[];
  final esp = e.espacos.where((x) => x.id == r.espacoId).firstOrNull;
  if (esp == null || !esp.ativo || esp.smeId != r.smeId) {
    return ['O espaço não existe, está inativo ou é de outra Secretaria'];
  }
  final c = e.config;
  if (!r.fim.isAfter(r.inicio)) {
    erros.add('A hora final precisa ser depois da inicial');
  }
  if (r.participantes <= 0) erros.add('Informe quantos participantes');
  if (r.participantes > esp.capacidade) {
    erros.add('Passa da capacidade do espaço (${esp.capacidade})');
  }
  final dur = r.fim.difference(r.inicio).inMinutes;
  if (dur < c.duracaoMinMinutos) {
    erros.add('Duração mínima: ${c.duracaoMinMinutos} min');
  }
  if (dur > c.duracaoMaxMinutos) {
    erros.add('Duração máxima: ${c.duracaoMaxMinutos} min');
  }
  if (r.inicio.isBefore(agora.add(Duration(hours: c.antecedenciaMinHoras)))) {
    erros.add('Antecedência mínima: ${c.antecedenciaMinHoras} h');
  }
  if (r.inicio.isAfter(agora.add(Duration(days: c.antecedenciaMaxDias)))) {
    erros.add('Antecedência máxima: ${c.antecedenciaMaxDias} dias');
  }
  if (!esp.dias.contains(r.inicio.weekday)) {
    erros.add('O espaço não funciona nesse dia da semana');
  }
  if (r.inicio.isBefore(_hm(r.inicio, esp.abre)) ||
      r.fim.isAfter(_hm(r.inicio, esp.fecha))) {
    erros.add('Fora do horário de funcionamento (${esp.abre}–${esp.fecha})');
  }
  if (c.consideraFeriados) {
    final f = e.feriados.where((x) => x.cai(r.inicio)).firstOrNull;
    if (f != null) erros.add('Feriado: ${f.nome}');
  }
  for (final b in e.bloqueios) {
    if (b.espacoId == r.espacoId &&
        r.inicio.isBefore(b.fim) &&
        r.fim.isAfter(b.inicio)) {
      erros.add('Espaço bloqueado: ${b.motivo}');
    }
  }
  for (final x in e.reservas) {
    if (x.id == r.id ||
        x.id == ignorarId ||
        x.espacoId != r.espacoId ||
        x.status != StatusReserva.aprovada) {
      continue;
    }
    if (r.inicio.isBefore(x.fim) && r.fim.isAfter(x.inicio)) {
      erros.add('Conflita com "${x.titulo}" aprovada nesse horário');
    }
  }
  return erros;
}

/// Datas da série recorrente (item 103).
List<DateTime> ocorrencias(DateTime inicio, Recorrencia rec, int vezes) =>
    switch (rec) {
      Recorrencia.nenhuma => [inicio],
      Recorrencia.semanal => [
        for (var i = 0; i < vezes; i++) inicio.add(Duration(days: 7 * i)),
      ],
      Recorrencia.quinzenal => [
        for (var i = 0; i < vezes; i++) inicio.add(Duration(days: 14 * i)),
      ],
      Recorrencia.mensal => [
        for (var i = 0; i < vezes; i++)
          DateTime(
            inicio.year,
            inicio.month + i,
            inicio.day,
            inicio.hour,
            inicio.minute,
          ),
      ],
    };

// ── exemplos ─────────────────────────────────────────────────────────────

/// Sede real do Departamento Municipal de Educação (Rua João Batistela,
/// 715 — endereço do próprio edital). Espaços, capacidades e reservas são
/// fictícios.
EstadoEspacos espacosDemo(DateTime hoje) {
  final d = soDia(hoje);
  DateTime em(int dias, int h, [int m = 0]) =>
      DateTime(d.year, d.month, d.day + dias, h, m);
  Reserva r(
    String id,
    String esp,
    String titulo,
    int dias,
    int h1,
    int h2,
    int part,
    String quem,
    StatusReserva st, {
    bool publica = false,
    bool comunidade = false,
    Map<String, int> eq = const {},
  }) => Reserva(
    id: id,
    espacoId: esp,
    titulo: titulo,
    motivo: titulo,
    inicio: em(dias, h1),
    fim: em(dias, h2),
    participantes: part,
    solicitante: quem,
    status: st,
    publica: publica,
    comunidade: comunidade,
    equipamentos: eq,
    historico: [EventoReserva(em(dias - 10, 9), quem, 'Solicitou')],
  );
  return EstadoEspacos(
    espacos: const [
      EspacoFisico(
        id: 'esp-aud',
        nome: 'Auditório do Departamento de Educação',
        descricao: 'Auditório para formações, reuniões e eventos da rede.',
        localizacao: 'Rua João Batistela, 715 — Guararapes/SP',
        capacidade: 120,
        recursos: ['Projetor', 'Sistema de som', 'Ar-condicionado', 'Palco'],
      ),
      EspacoFisico(
        id: 'esp-form',
        nome: 'Sala de formação',
        descricao: 'Sala para formação continuada e HTPC coletivo.',
        localizacao: 'Rua João Batistela, 715 — Guararapes/SP',
        capacidade: 40,
        recursos: ['TV 65"', 'Quadro branco', 'Mesas em grupo'],
      ),
      EspacoFisico(
        id: 'esp-lab',
        nome: 'Laboratório de informática',
        descricao: '20 computadores com internet.',
        localizacao: 'Rua João Batistela, 715 — Guararapes/SP',
        capacidade: 25,
        abre: '07:00',
        fecha: '18:00',
        recursos: ['20 computadores', 'Projetor'],
      ),
      EspacoFisico(
        id: 'esp-quadra',
        nome: 'Quadra poliesportiva coberta',
        descricao: 'Quadra para eventos esportivos e apresentações.',
        localizacao: 'EMEB Adelmo Almeida — Guararapes/SP',
        capacidade: 300,
        dias: {1, 2, 3, 4, 5, 6},
        recursos: ['Arquibancada', 'Iluminação'],
      ),
    ],
    tipos: const [
      TipoEquipamento(id: 'eq-proj', nome: 'Projetor portátil'),
      TipoEquipamento(id: 'eq-note', nome: 'Notebook'),
      TipoEquipamento(id: 'eq-mic', nome: 'Microfone sem fio'),
    ],
    itens: const [
      ItemPatrimonio(id: 'it-1', tipoId: 'eq-proj', plaqueta: 'PAT-004512'),
      ItemPatrimonio(id: 'it-2', tipoId: 'eq-proj', plaqueta: 'PAT-004513'),
      ItemPatrimonio(id: 'it-3', tipoId: 'eq-note', plaqueta: 'PAT-005120'),
      ItemPatrimonio(id: 'it-4', tipoId: 'eq-note', plaqueta: 'PAT-005121'),
      ItemPatrimonio(id: 'it-5', tipoId: 'eq-mic', plaqueta: 'PAT-006033'),
    ],
    bloqueios: [
      Bloqueio(
        id: 'bl-1',
        espacoId: 'esp-lab',
        inicio: em(14, 0),
        fim: em(16, 23, 59),
        motivo: 'Manutenção da rede elétrica',
      ),
    ],
    feriados: [
      for (final f in feriadosGuararapes(d.year))
        Feriado(data: f, nome: 'Feriado', anual: f.month != 4 || f.day != 3),
    ],
    reservas: [
      r(
        'rs-1',
        'esp-aud',
        'Formação de professores — BNCC',
        5,
        8,
        12,
        90,
        'Equipe da Secretaria',
        StatusReserva.aprovada,
        publica: true,
        eq: {'eq-mic': 1},
      ),
      r(
        'rs-2',
        'esp-form',
        'HTPC coletivo — anos iniciais',
        3,
        17,
        19,
        35,
        'Coordenação pedagógica',
        StatusReserva.pendente,
      ),
      r(
        'rs-3',
        'esp-lab',
        'Oficina de planilhas para secretarias escolares',
        7,
        14,
        17,
        18,
        'Equipe da Secretaria',
        StatusReserva.pendente,
        eq: {'eq-note': 1},
      ),
      r(
        'rs-4',
        'esp-quadra',
        'Festival de dança das escolas',
        12,
        18,
        21,
        250,
        'Associação de Pais e Mestres',
        StatusReserva.pendente,
        comunidade: true,
        publica: true,
      ),
      r(
        'rs-5',
        'esp-aud',
        'Reunião do Conselho do FUNDEB',
        -6,
        14,
        16,
        25,
        'Equipe da Secretaria',
        StatusReserva.aprovada,
      ).copiar(noShow: true),
      r(
        'rs-6',
        'esp-form',
        'Formação de AEE',
        -3,
        8,
        12,
        30,
        'Supervisão de Ensino',
        StatusReserva.concluida,
      ).copiar(checkin: em(-3, 7, 55)),
    ],
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class EspacosNotifier extends Notifier<EstadoEspacos> {
  @override
  EstadoEspacos build() => espacosDemo(ref.read(hojeGestaoProvider));

  String get _quem => ref.read(usuarioGestaoProvider).nome;
  DateTime get _agora => DateTime.now();

  void _auditar(
    String tabela,
    String acao, {
    String antes = '',
    String depois = '',
  }) => state = state.copiar(
    auditoria: [
      ...state.auditoria,
      Auditoria(
        em: _agora,
        usuario: _quem,
        tabela: tabela,
        acao: acao,
        antes: antes,
        depois: depois,
      ),
    ],
  );

  void _notificar(String usuario, String texto) => state = state.copiar(
    notificacoes: [
      ...state.notificacoes,
      NotificacaoEspaco(
        id: 'nt-${_agora.microsecondsSinceEpoch}-${state.notificacoes.length}',
        usuario: usuario,
        texto: texto,
        em: _agora,
      ),
    ],
  );

  // espaços (68 a 71, 79)
  void salvarEspaco(EspacoFisico e) {
    final antes = state.espacos.where((x) => x.id == e.id).firstOrNull;
    state = state.copiar(
      espacos: [
        for (final x in state.espacos)
          if (x.id != e.id) x,
        e,
      ],
    );
    _auditar(
      'espacos',
      antes == null ? 'criar' : 'editar',
      antes: antes?.nome ?? '',
      depois:
          '${e.nome} · ${e.capacidade} pessoas · ${e.ativo ? 'ativo' : 'inativo'}',
    );
  }

  String? excluirEspaco(String id) {
    if (state.reservas.any(
      (r) =>
          r.espacoId == id &&
          (r.status == StatusReserva.aprovada ||
              r.status == StatusReserva.pendente),
    )) {
      return 'O espaço tem reservas ativas: inative em vez de excluir';
    }
    state = state.copiar(
      espacos: [
        for (final x in state.espacos)
          if (x.id != id) x,
      ],
    );
    _auditar('espacos', 'excluir', antes: id);
    return null;
  }

  // equipamentos e patrimônio (72 a 75)
  void salvarTipo(TipoEquipamento t) {
    state = state.copiar(
      tipos: [
        for (final x in state.tipos)
          if (x.id != t.id) x,
        t,
      ],
    );
    _auditar('equipamentos', 'salvar', depois: t.nome);
  }

  void excluirTipo(String id) {
    state = state.copiar(
      tipos: [
        for (final x in state.tipos)
          if (x.id != id) x,
      ],
      itens: [
        for (final x in state.itens)
          if (x.tipoId != id) x,
      ],
    );
    _auditar('equipamentos', 'excluir', antes: id);
  }

  void novoItem(String tipoId, String plaqueta) {
    state = state.copiar(
      itens: [
        ...state.itens,
        ItemPatrimonio(
          id: 'it-${_agora.microsecondsSinceEpoch}',
          tipoId: tipoId,
          plaqueta: plaqueta,
        ),
      ],
    );
    _auditar('itens_patrimonio', 'criar', depois: plaqueta);
  }

  String? alocar(String itemId, String reservaId) {
    final it = state.itens.firstWhere((x) => x.id == itemId);
    if (it.reservaId != null) return 'Item já alocado em outra reserva';
    state = state.copiar(
      itens: [
        for (final x in state.itens)
          x.id == itemId
              ? ItemPatrimonio(
                  id: x.id,
                  tipoId: x.tipoId,
                  plaqueta: x.plaqueta,
                  reservaId: reservaId,
                )
              : x,
      ],
      movimentos: [
        ...state.movimentos,
        MovimentoPatrimonio(
          itemId: itemId,
          reservaId: reservaId,
          alocacao: true,
          em: _agora,
          usuario: _quem,
        ),
      ],
    );
    _historico(reservaId, 'Alocou ${it.plaqueta}');
    _auditar(
      'movimentos_patrimonio',
      'alocar',
      depois: '${it.plaqueta} → $reservaId',
    );
    return null;
  }

  void recolher(String itemId) {
    final it = state.itens.firstWhere((x) => x.id == itemId);
    if (it.reservaId == null) return;
    state = state.copiar(
      itens: [
        for (final x in state.itens)
          x.id == itemId
              ? ItemPatrimonio(id: x.id, tipoId: x.tipoId, plaqueta: x.plaqueta)
              : x,
      ],
      movimentos: [
        ...state.movimentos,
        MovimentoPatrimonio(
          itemId: itemId,
          reservaId: it.reservaId!,
          alocacao: false,
          em: _agora,
          usuario: _quem,
        ),
      ],
    );
    _historico(it.reservaId!, 'Recolheu ${it.plaqueta}');
    _auditar('movimentos_patrimonio', 'recolher', depois: it.plaqueta);
  }

  // bloqueios, feriados, parâmetros e termo (76 a 80)
  void bloquear(Bloqueio b) {
    state = state.copiar(bloqueios: [...state.bloqueios, b]);
    _auditar('bloqueios', 'criar', depois: b.motivo);
  }

  void desbloquear(String id) {
    state = state.copiar(
      bloqueios: [
        for (final x in state.bloqueios)
          if (x.id != id) x,
      ],
    );
    _auditar('bloqueios', 'remover', antes: id);
  }

  void feriado(Feriado f) {
    state = state.copiar(feriados: [...state.feriados, f]);
    _auditar('feriados', 'criar', depois: f.nome);
  }

  void removerFeriado(Feriado f) {
    state = state.copiar(
      feriados: [
        for (final x in state.feriados)
          if (x != f) x,
      ],
    );
    _auditar('feriados', 'remover', antes: f.nome);
  }

  void configurar(ConfigAgendamento c) {
    state = state.copiar(config: c);
    _auditar(
      'configuracoes',
      'editar',
      depois: 'comunitário ${c.comunitario ? 'ligado' : 'desligado'}',
    );
  }

  // reservas
  void _historico(String id, String acao, [String detalhe = '']) =>
      state = state.copiar(
        reservas: [
          for (final x in state.reservas)
            x.id == id
                ? x.copiar(
                    historico: [
                      ...x.historico,
                      EventoReserva(_agora, _quem, acao, detalhe),
                    ],
                  )
                : x,
        ],
      );

  Reserva? reserva(String id) =>
      state.reservas.where((x) => x.id == id).firstOrNull;

  /// Cria a reserva (ou a série): valida cada ocorrência antes (item 167).
  /// Devolve os erros; vazio = criou.
  List<String> solicitar(
    Reserva base, {
    Recorrencia recorrencia = Recorrencia.nenhuma,
    int vezes = 1,
  }) {
    final datas = ocorrencias(
      base.inicio,
      recorrencia,
      recorrencia == Recorrencia.nenhuma ? 1 : vezes,
    );
    final dur = base.fim.difference(base.inicio);
    final serie = recorrencia == Recorrencia.nenhuma
        ? null
        : 'serie-${_agora.microsecondsSinceEpoch}';
    final novas = <Reserva>[];
    for (final (i, d) in datas.indexed) {
      final r = Reserva(
        id: 'rs-${_agora.microsecondsSinceEpoch}-$i',
        espacoId: base.espacoId,
        titulo: base.titulo,
        motivo: base.motivo,
        inicio: d,
        fim: d.add(dur),
        participantes: base.participantes,
        solicitante: base.solicitante,
        observacoes: base.observacoes,
        equipamentos: base.equipamentos,
        comunidade: base.comunidade,
        cpf: base.cpf,
        telefone: base.telefone,
        email: base.email,
        publica: base.publica,
        serieId: serie,
        historico: [EventoReserva(_agora, base.solicitante, 'Solicitou')],
      );
      final erros = validarReserva(state, r, agora: _agora);
      if (erros.isNotEmpty) {
        return [
          '${datas.length > 1 ? 'Ocorrência de ${d.day}/${d.month}: ' : ''}${erros.first}',
        ];
      }
      novas.add(r);
    }
    if (base.comunidade) {
      final ativas = state.reservas
          .where(
            (x) =>
                x.cpf == base.cpf &&
                (x.status == StatusReserva.pendente ||
                    x.status == StatusReserva.aprovada),
          )
          .length;
      if (ativas + novas.length > state.config.limiteSimultaneas) {
        return [
          'Limite de ${state.config.limiteSimultaneas} reservas ativas por CPF',
        ];
      }
    }
    state = state.copiar(reservas: [...state.reservas, ...novas]);
    _auditar('reservas', 'criar', depois: '${base.titulo} (${novas.length})');
    return const [];
  }

  /// Aprovar revalida (conflito pode ter surgido) — itens 83 e 94.
  String? aprovar(String id) {
    final r = reserva(id);
    if (r == null || r.status != StatusReserva.pendente) {
      return 'Só reserva pendente pode ser aprovada';
    }
    final erros = validarReserva(state, r, agora: DateTime(2000));
    final conflito = erros
        .where(
          (e) =>
              e.startsWith('Conflita') ||
              e.startsWith('Espaço bloqueado') ||
              e.startsWith('Feriado') ||
              e.startsWith('O espaço'),
        )
        .firstOrNull;
    if (conflito != null) return conflito;
    _status(r, StatusReserva.aprovada, 'Aprovou');
    _notificar(r.solicitante, 'Reserva aprovada: ${r.titulo}');
    return null;
  }

  String? rejeitar(String id, String justificativa) {
    final r = reserva(id);
    if (r == null || r.status != StatusReserva.pendente) {
      return 'Só reserva pendente pode ser rejeitada';
    }
    if (justificativa.trim().isEmpty) return 'Justificativa obrigatória';
    _status(r, StatusReserva.rejeitada, 'Rejeitou', justificativa.trim());
    _notificar(
      r.solicitante,
      'Reserva rejeitada: ${r.titulo} — ${justificativa.trim()}',
    );
    return null;
  }

  String? cancelar(String id, {bool peloSolicitante = false}) {
    final r = reserva(id);
    if (r == null) return 'Reserva não encontrada';
    if (r.status != StatusReserva.pendente &&
        r.status != StatusReserva.aprovada) {
      return 'Essa reserva não pode mais ser cancelada';
    }
    _status(
      r,
      StatusReserva.cancelada,
      peloSolicitante ? 'Cancelou (solicitante)' : 'Cancelou (gestor)',
    );
    return null;
  }

  /// Edição: o solicitante só enquanto pendente; o gestor também na
  /// aprovada (itens 86 e 105). Revalida.
  List<String> editar(Reserva nova, {bool peloGestor = false}) {
    final r = reserva(nova.id);
    if (r == null) return ['Reserva não encontrada'];
    final pode =
        r.status == StatusReserva.pendente ||
        (peloGestor && r.status == StatusReserva.aprovada);
    if (!pode) {
      return [
        'A reserva ${r.status.rotulo.toLowerCase()} não pode ser editada',
      ];
    }
    final erros = validarReserva(
      state,
      nova,
      agora: peloGestor ? DateTime(2000) : _agora,
    );
    if (erros.isNotEmpty) return erros;
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == nova.id
              ? nova.copiar(
                  historico: [
                    ...r.historico,
                    EventoReserva(_agora, _quem, 'Editou'),
                  ],
                )
              : x,
      ],
    );
    _auditar(
      'reservas',
      'editar',
      antes: '${r.titulo} ${r.inicio}',
      depois: '${nova.titulo} ${nova.inicio}',
    );
    return const [];
  }

  String? checkin(String id) {
    final r = reserva(id);
    if (r == null || r.status != StatusReserva.aprovada) {
      return 'Check-in só em reserva aprovada';
    }
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == id
              ? x.copiar(checkin: _agora, status: StatusReserva.concluida)
              : x,
      ],
    );
    _historico(id, 'Check-in');
    _auditar('reservas', 'check-in', depois: r.titulo);
    return null;
  }

  String? noShow(String id) {
    final r = reserva(id);
    if (r == null || r.status != StatusReserva.aprovada || r.checkin != null) {
      return 'No-show só em reserva aprovada sem check-in';
    }
    state = state.copiar(
      reservas: [
        for (final x in state.reservas) x.id == id ? x.copiar(noShow: true) : x,
      ],
    );
    _historico(id, 'Marcou no-show');
    _auditar('reservas', 'no-show', depois: r.titulo);
    return null;
  }

  /// Aprovar ou cancelar a série inteira (itens 89 e 107).
  int lote(String serieId, {required bool aprovar}) {
    var n = 0;
    for (final r in [...state.reservas]) {
      if (r.serieId != serieId) continue;
      final erro = aprovar ? this.aprovar(r.id) : cancelar(r.id);
      if (erro == null) n++;
    }
    return n;
  }

  void _status(
    Reserva r,
    StatusReserva s,
    String acao, [
    String justificativa = '',
  ]) {
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == r.id
              ? x.copiar(
                  status: s,
                  justificativa: justificativa.isEmpty ? null : justificativa,
                )
              : x,
      ],
    );
    _historico(r.id, acao, justificativa);
    _auditar(
      'reservas',
      acao.toLowerCase(),
      antes: r.status.rotulo,
      depois: s.rotulo,
    );
  }

  // documentos, convites, seguir (109 a 113, 141 a 143)
  void anexar(String id, String nome, Uint8List? bytes) {
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == id
              ? x.copiar(documentos: [...x.documentos, (nome, bytes)])
              : x,
      ],
    );
    _historico(id, 'Anexou', nome);
    _auditar('documentos', 'anexar', depois: nome);
  }

  void removerDocumento(String id, String nome) {
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == id
              ? x.copiar(
                  documentos: [
                    for (final d in x.documentos)
                      if (d.$1 != nome) d,
                  ],
                )
              : x,
      ],
    );
    _historico(id, 'Excluiu documento', nome);
    _auditar('documentos', 'excluir', antes: nome);
  }

  void convidar(String id, String usuario) {
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == id
              ? x.copiar(
                  convites: [
                    ...x.convites,
                    Convite(usuario: usuario),
                  ],
                )
              : x,
      ],
    );
    _historico(id, 'Convidou', usuario);
    _notificar(usuario, 'Você foi convidado(a) para: ${reserva(id)?.titulo}');
    _auditar('convites', 'criar', depois: usuario);
  }

  void responder(String id, String usuario, RespostaConvite resposta) {
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == id
              ? x.copiar(
                  convites: [
                    for (final c in x.convites)
                      c.usuario == usuario
                          ? Convite(usuario: usuario, resposta: resposta)
                          : c,
                  ],
                )
              : x,
      ],
    );
    _historico(id, 'Respondeu convite', '$usuario: ${resposta.name}');
    _auditar('convites', 'responder', depois: resposta.name);
  }

  void seguir(String id, String usuario, bool seguir) {
    state = state.copiar(
      reservas: [
        for (final x in state.reservas)
          x.id == id
              ? x.copiar(
                  seguidores: seguir
                      ? {...x.seguidores, usuario}
                      : {
                          for (final s in x.seguidores)
                            if (s != usuario) s,
                        },
                )
              : x,
      ],
    );
  }

  // notificações (144 a 148)
  void lerNotificacao(String id) => state = state.copiar(
    notificacoes: [
      for (final n in state.notificacoes)
        n.id == id
            ? NotificacaoEspaco(
                id: n.id,
                usuario: n.usuario,
                texto: n.texto,
                em: n.em,
                lida: true,
              )
            : n,
    ],
  );

  void lerTodas(String usuario) => state = state.copiar(
    notificacoes: [
      for (final n in state.notificacoes)
        n.usuario == usuario
            ? NotificacaoEspaco(
                id: n.id,
                usuario: n.usuario,
                texto: n.texto,
                em: n.em,
                lida: true,
              )
            : n,
    ],
  );
}

final espacosProvider = NotifierProvider<EspacosNotifier, EstadoEspacos>(
  EspacosNotifier.new,
);

/// Validação pública: CPF pelos dígitos e formato do e-mail (133 e 134).
String? validarSolicitante({
  required String nome,
  required String cpf,
  required String telefone,
  required String email,
}) {
  if (nome.trim().split(' ').length < 2) return 'Informe o nome completo';
  if (!cpfValido(cpf)) return 'CPF inválido';
  if (telefone.replaceAll(RegExp(r'\D'), '').length < 10) {
    return 'Telefone com DDD';
  }
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
    return 'E-mail inválido';
  }
  return null;
}
