import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Calendário escolar (TR do PE 056/2026, itens 198 a 215): a escola monta,
// a supervisão ratifica ou devolve com justificativa e a Secretaria de
// Educação homologa. A escola só edita enquanto está em elaboração ou
// devolvido.

/// Data sem hora, no formato 2026-02-05 (chave dos dias do calendário).
String diaIso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime soDia(DateTime d) => DateTime(d.year, d.month, d.day);

/// Legenda de um dia ("Dia letivo", "Feriado"…). A cor muda em todos os
/// calendários que usam a legenda, porque eles guardam só o id.
class LegendaCalendario {
  const LegendaCalendario({
    required this.id,
    required this.titulo,
    required this.abreviacao,
    required this.cor,
    required this.letivo,
  });

  final String id;
  final String titulo;
  final String abreviacao;
  final Color cor;

  /// Conta como dia letivo (é assim que o sistema soma os dias).
  final bool letivo;

  LegendaCalendario copiar({
    String? titulo,
    String? abreviacao,
    Color? cor,
    bool? letivo,
  }) => LegendaCalendario(
    id: id,
    titulo: titulo ?? this.titulo,
    abreviacao: abreviacao ?? this.abreviacao,
    cor: cor ?? this.cor,
    letivo: letivo ?? this.letivo,
  );
}

const legendasPadrao = [
  LegendaCalendario(
    id: 'letivo',
    titulo: 'Dia letivo',
    abreviacao: 'L',
    cor: Color(0xFF16A34A),
    letivo: true,
  ),
  LegendaCalendario(
    id: 'sabado',
    titulo: 'Sábado letivo',
    abreviacao: 'SL',
    cor: Color(0xFF0891B2),
    letivo: true,
  ),
  LegendaCalendario(
    id: 'reposicao',
    titulo: 'Reposição de aula',
    abreviacao: 'RP',
    cor: Color(0xFF0D9488),
    letivo: true,
  ),
  LegendaCalendario(
    id: 'feriado',
    titulo: 'Feriado',
    abreviacao: 'F',
    cor: Color(0xFFDC2626),
    letivo: false,
  ),
  LegendaCalendario(
    id: 'facultativo',
    titulo: 'Ponto facultativo',
    abreviacao: 'PF',
    cor: Color(0xFFEA580C),
    letivo: false,
  ),
  LegendaCalendario(
    id: 'recesso',
    titulo: 'Recesso escolar',
    abreviacao: 'R',
    cor: Color(0xFFCA8A04),
    letivo: false,
  ),
  LegendaCalendario(
    id: 'ferias',
    titulo: 'Férias',
    abreviacao: 'FE',
    cor: Color(0xFF2563EB),
    letivo: false,
  ),
  LegendaCalendario(
    id: 'planejamento',
    titulo: 'Planejamento / formação',
    abreviacao: 'P',
    cor: Color(0xFF7C3AED),
    letivo: false,
  ),
];

/// Séries/anos que podem ser vinculados a um calendário.
const seriesRede = [
  'Berçário',
  'Maternal I',
  'Maternal II',
  'Pré I',
  'Pré II',
  '1º ano',
  '2º ano',
  '3º ano',
  '4º ano',
  '5º ano',
  '6º ano',
  '7º ano',
  '8º ano',
  '9º ano',
  'EJA',
];

enum StatusCalendario {
  rascunho('Em elaboração', Color(0xFF6B6960)),
  enviado('Aguardando ratificação', Color(0xFFCA8A04)),
  devolvido('Devolvido para correção', Color(0xFFDC2626)),
  ratificado('Ratificado · aguardando homologação', Color(0xFF0891B2)),
  homologado('Homologado', Color(0xFF16A34A));

  const StatusCalendario(this.rotulo, this.cor);
  final String rotulo;
  final Color cor;

  /// A escola só mexe no calendário nessas fases (item 215).
  bool get editavel =>
      this == StatusCalendario.rascunho || this == StatusCalendario.devolvido;
}

/// Uma mudança de fase: quem fez, quando e por quê (itens 213 e 214).
class PassoCalendario {
  const PassoCalendario({
    required this.status,
    required this.usuario,
    required this.quando,
    this.justificativa = '',
  });
  final StatusCalendario status;
  final String usuario;
  final DateTime quando;
  final String justificativa;
}

enum TipoEventoCalendario {
  reuniao('Reunião', Icons.groups_rounded),
  prova('Prova', Icons.assignment_rounded),
  evento('Evento', Icons.celebration_rounded);

  const TipoEventoCalendario(this.rotulo, this.icone);
  final String rotulo;
  final IconData icone;
}

class EventoCalendario {
  const EventoCalendario({
    required this.id,
    required this.data,
    required this.tipo,
    required this.titulo,
  });
  final String id;
  final DateTime data;
  final TipoEventoCalendario tipo;
  final String titulo;
}

class PeriodoLetivo {
  const PeriodoLetivo(this.inicio, this.fim);
  final DateTime inicio;
  final DateTime fim;

  bool contem(DateTime d) {
    final x = soDia(d);
    return !x.isBefore(inicio) && !x.isAfter(fim);
  }
}

class CalendarioEscolar {
  const CalendarioEscolar({
    required this.id,
    required this.escolaId,
    required this.nome,
    required this.ano,
    this.dias = const {},
    this.bimestres = const [],
    this.semestres = const [],
    this.series = const {},
    this.observacoes = '',
    this.eventos = const [],
    this.historico = const [],
  });

  final String id;
  final String escolaId;
  final String nome;
  final int ano;

  /// Dia (2026-02-05) → id da legenda. Dia sem legenda não conta.
  final Map<String, String> dias;
  final List<PeriodoLetivo> bimestres;
  final List<PeriodoLetivo> semestres;
  final Set<String> series;
  final String observacoes;
  final List<EventoCalendario> eventos;
  final List<PassoCalendario> historico;

  StatusCalendario get status =>
      historico.isEmpty ? StatusCalendario.rascunho : historico.last.status;

  CalendarioEscolar copiar({
    String? nome,
    Map<String, String>? dias,
    List<PeriodoLetivo>? bimestres,
    List<PeriodoLetivo>? semestres,
    Set<String>? series,
    String? observacoes,
    List<EventoCalendario>? eventos,
    List<PassoCalendario>? historico,
  }) => CalendarioEscolar(
    id: id,
    escolaId: escolaId,
    nome: nome ?? this.nome,
    ano: ano,
    dias: dias ?? this.dias,
    bimestres: bimestres ?? this.bimestres,
    semestres: semestres ?? this.semestres,
    series: series ?? this.series,
    observacoes: observacoes ?? this.observacoes,
    eventos: eventos ?? this.eventos,
    historico: historico ?? this.historico,
  );

  /// Aplica a [legendaId] (nula = limpa) de [inicio] a [fim]. Por padrão
  /// pula sábado e domingo (item 207).
  CalendarioEscolar aplicar(
    String? legendaId,
    DateTime inicio,
    DateTime fim, {
    bool fimDeSemana = false,
  }) {
    final novos = {...dias};
    for (
      var d = soDia(inicio);
      !d.isAfter(fim);
      d = d.add(const Duration(days: 1))
    ) {
      if (!fimDeSemana && d.weekday > 5) continue;
      if (legendaId == null) {
        novos.remove(diaIso(d));
      } else {
        novos[diaIso(d)] = legendaId;
      }
    }
    return copiar(dias: novos);
  }
}

/// Dias letivos entre [inicio] e [fim], pela legenda de cada dia (item 205).
int diasLetivos(
  CalendarioEscolar c,
  Map<String, LegendaCalendario> legendas,
  DateTime inicio,
  DateTime fim,
) {
  var n = 0;
  for (
    var d = soDia(inicio);
    !d.isAfter(fim);
    d = d.add(const Duration(days: 1))
  ) {
    if (legendas[c.dias[diaIso(d)]]?.letivo ?? false) n++;
  }
  return n;
}

int letivosNoAno(CalendarioEscolar c, Map<String, LegendaCalendario> l) =>
    diasLetivos(c, l, DateTime(c.ano), DateTime(c.ano, 12, 31));

int letivosNoMes(
  CalendarioEscolar c,
  Map<String, LegendaCalendario> l,
  int mes,
) => diasLetivos(c, l, DateTime(c.ano, mes), DateTime(c.ano, mes + 1, 0));

/// O que impede de mandar pra ratificação (vazio = pode mandar).
List<String> pendenciasDoCalendario(
  CalendarioEscolar c,
  Map<String, LegendaCalendario> l,
) => [
  if (c.bimestres.length != 4) 'Informe o período dos 4 bimestres',
  if (c.semestres.length != 2) 'Informe o período dos 2 semestres',
  if (c.series.isEmpty) 'Vincule ao menos uma série/ano',
  for (var i = 1; i < c.bimestres.length; i++)
    if (!c.bimestres[i].inicio.isAfter(c.bimestres[i - 1].fim))
      'O ${i + 1}º bimestre começa antes do fim do $iº',
  if (letivosNoAno(c, l) < 200)
    'São ${letivosNoAno(c, l)} dias letivos; a LDB pede no mínimo 200',
];

// ── modelo da rede ───────────────────────────────────────────────────────
//
// Fontes (pesquisadas em 01/11/2026):
// • Datas do ano letivo: Resolução SEDUC-SP nº 125, de 22/09/2025, art. 2º e
//   3º. O art. 4º permite que a rede municipal adote o calendário estadual
//   por adesão na SED — é o que este modelo supõe pra Guararapes, que não
//   publicou calendário próprio on-line.
// • Feriados: nacionais (Lei 662/1949, Lei 6.802/1980, Lei 14.759/2023 —
//   Consciência Negra), estadual de 9 de julho (Lei SP 9.497/1997) e o
//   municipal de 6 de junho (aniversário de Guararapes). Carnaval, Corpus
//   Christi e Dia do Servidor (28/10) entram como ponto facultativo.
// • A data de fundação (8/12, padroeira N. Sra. da Conceição) aparece em
//   documentos da Alesp; como não achamos lei municipal tornando o dia
//   feriado, ela fica fora (a confirmar com a Prefeitura).

/// Domingo de Páscoa (algoritmo de Meeus/Jones/Butcher).
DateTime pascoa(int ano) {
  final a = ano % 19, b = ano ~/ 100, c = ano % 100;
  final d = b ~/ 4, e = b % 4, f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4, k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final mes = (h + l - 7 * m + 114) ~/ 31;
  final dia = (h + l - 7 * m + 114) % 31 + 1;
  return DateTime(ano, mes, dia);
}

/// Feriados de Guararapes no [ano].
List<DateTime> feriadosGuararapes(int ano) {
  final p = pascoa(ano);
  return [
    DateTime(ano, 1, 1),
    p.subtract(const Duration(days: 2)), // Sexta-feira Santa
    DateTime(ano, 4, 21),
    DateTime(ano, 5, 1),
    DateTime(ano, 6, 6), // aniversário da cidade
    DateTime(ano, 7, 9), // Revolução Constitucionalista (SP)
    DateTime(ano, 9, 7),
    DateTime(ano, 10, 12),
    DateTime(ano, 11, 2),
    DateTime(ano, 11, 15),
    DateTime(ano, 11, 20),
    DateTime(ano, 12, 25),
  ];
}

/// Pontos facultativos em que a rede costuma não ter aula.
List<DateTime> facultativosGuararapes(int ano) {
  final p = pascoa(ano);
  return [
    p.subtract(const Duration(days: 48)), // segunda de Carnaval
    p.subtract(const Duration(days: 47)), // Carnaval
    p.add(const Duration(days: 60)), // Corpus Christi
    DateTime(ano, 10, 28), // Dia do Servidor Público
  ];
}

/// Modelo da rede (Res. SEDUC 125/2025): ano letivo de 2/2 a 18/12,
/// planejamento 19–20/2, férias docentes 7–21/7, replanejamento 22–23/7,
/// bimestres oficiais — 204 dias letivos em 2026. Pra outros anos usa as
/// mesmas datas como ponto de partida (a escola ajusta).
CalendarioEscolar calendarioModelo({
  required String id,
  required String escolaId,
  String nome = 'Calendário 2026 — Ensino regular',
  int ano = 2026,
  Set<String> series = const {...seriesRede},
  List<PassoCalendario> historico = const [],
}) {
  var c = CalendarioEscolar(
    id: id,
    escolaId: escolaId,
    nome: nome,
    ano: ano,
    series: series,
    historico: historico,
    bimestres: [
      PeriodoLetivo(DateTime(ano, 2, 4), DateTime(ano, 4, 22)),
      PeriodoLetivo(DateTime(ano, 4, 23), DateTime(ano, 7, 6)),
      PeriodoLetivo(DateTime(ano, 7, 24), DateTime(ano, 10, 2)),
      PeriodoLetivo(DateTime(ano, 10, 5), DateTime(ano, 12, 18)),
    ],
    semestres: [
      PeriodoLetivo(DateTime(ano, 2, 2), DateTime(ano, 7, 6)),
      PeriodoLetivo(DateTime(ano, 7, 24), DateTime(ano, 12, 18)),
    ],
    observacoes:
        'Datas conforme a Resolução SEDUC nº 125/2025 (adesão da rede '
        'municipal pela SED).',
    eventos: [
      // conselho de classe até o fim de cada bimestre (art. 3º)
      for (final (i, d) in [
        DateTime(ano, 4, 22),
        DateTime(ano, 7, 6),
        DateTime(ano, 10, 2),
        DateTime(ano, 12, 18),
      ].indexed)
        EventoCalendario(
          id: 'ev-cc${i + 1}',
          data: d,
          tipo: TipoEventoCalendario.reuniao,
          titulo: 'Conselho de classe — ${i + 1}º bimestre',
        ),
      EventoCalendario(
        id: 'ev-pais1',
        data: DateTime(ano, 4, 28),
        tipo: TipoEventoCalendario.reuniao,
        titulo: 'Reunião de pais e responsáveis — 1º bimestre',
      ),
    ],
  );
  c = c
      .aplicar('ferias', DateTime(ano, 1, 2), DateTime(ano, 1, 16))
      .aplicar('recesso', DateTime(ano, 1, 17), DateTime(ano, 1, 31))
      .aplicar('letivo', DateTime(ano, 2, 2), DateTime(ano, 7, 6))
      .aplicar('planejamento', DateTime(ano, 2, 19), DateTime(ano, 2, 20))
      .aplicar('ferias', DateTime(ano, 7, 7), DateTime(ano, 7, 21))
      .aplicar('planejamento', DateTime(ano, 7, 22), DateTime(ano, 7, 23))
      .aplicar('letivo', DateTime(ano, 7, 24), DateTime(ano, 12, 18))
      .aplicar('recesso', DateTime(ano, 12, 19), DateTime(ano, 12, 31));
  for (final d in facultativosGuararapes(ano)) {
    c = c.aplicar('facultativo', d, d, fimDeSemana: true);
  }
  for (final d in feriadosGuararapes(ano)) {
    c = c.aplicar('feriado', d, d, fimDeSemana: true);
  }
  return c;
}

/// Três unidades em fases diferentes, nos prazos do art. 6º da resolução
/// (direção até 31/12/2025; supervisão e homologação até 23/01/2026).
List<CalendarioEscolar> calendariosDemo() => [
  calendarioModelo(
    id: 'cal-1',
    escolaId: 'esc-03',
    historico: [
      PassoCalendario(
        status: StatusCalendario.enviado,
        usuario: 'Secretaria escolar',
        quando: DateTime(2025, 12, 17, 10, 12),
      ),
      PassoCalendario(
        status: StatusCalendario.ratificado,
        usuario: 'Supervisão de Ensino',
        quando: DateTime(2026, 1, 12, 15, 40),
      ),
      PassoCalendario(
        status: StatusCalendario.homologado,
        usuario: 'Equipe da Secretaria',
        quando: DateTime(2026, 1, 20, 9, 5),
      ),
    ],
  ),
  calendarioModelo(
    id: 'cal-2',
    escolaId: 'esc-01',
    historico: [
      PassoCalendario(
        status: StatusCalendario.enviado,
        usuario: 'Secretaria escolar',
        quando: DateTime(2025, 12, 22, 14, 30),
      ),
    ],
  ),
  calendarioModelo(
    id: 'cal-3',
    escolaId: 'esc-02',
    nome: 'Calendário 2026 — Educação infantil',
    series: const {'Berçário', 'Maternal I', 'Maternal II', 'Pré I', 'Pré II'},
    historico: [
      PassoCalendario(
        status: StatusCalendario.enviado,
        usuario: 'Secretaria escolar',
        quando: DateTime(2025, 12, 19, 9, 0),
      ),
      PassoCalendario(
        status: StatusCalendario.devolvido,
        usuario: 'Supervisão de Ensino',
        quando: DateTime(2026, 1, 9, 11, 20),
        justificativa:
            'Incluir a reunião de pais do 1º bimestre e o replanejamento de '
            '22 e 23/7 previsto na Resolução SEDUC 125/2025.',
      ),
    ],
  ),
];

// ── estado ───────────────────────────────────────────────────────────────

class LegendasNotifier extends Notifier<List<LegendaCalendario>> {
  @override
  List<LegendaCalendario> build() => legendasPadrao;

  void salvar(LegendaCalendario l) => state = state.any((x) => x.id == l.id)
      ? [for (final x in state) x.id == l.id ? l : x]
      : [...state, l];

  String novoId() => 'leg-${DateTime.now().microsecondsSinceEpoch}';
}

final legendasProvider =
    NotifierProvider<LegendasNotifier, List<LegendaCalendario>>(
      LegendasNotifier.new,
    );

final legendasPorIdProvider = Provider<Map<String, LegendaCalendario>>(
  (ref) => {for (final l in ref.watch(legendasProvider)) l.id: l},
);

class CalendariosNotifier extends Notifier<List<CalendarioEscolar>> {
  @override
  List<CalendarioEscolar> build() => calendariosDemo();

  UsuarioGestao get _usuario => ref.read(usuarioGestaoProvider);

  CalendarioEscolar? _de(String id) =>
      state.where((c) => c.id == id).firstOrNull;

  void _trocar(CalendarioEscolar c) =>
      state = [for (final x in state) x.id == c.id ? c : x];

  /// Cria a partir do modelo da rede (o usuário ajusta depois).
  CalendarioEscolar criar({
    required String escolaId,
    required String nome,
    required int ano,
  }) {
    var n = state.length + 1;
    while (state.any((c) => c.id == 'cal-$n')) {
      n++;
    }
    final c = calendarioModelo(
      id: 'cal-$n',
      escolaId: escolaId,
      nome: nome,
      ano: ano,
    ).copiar(eventos: const []);
    state = [...state, c];
    return c;
  }

  /// Salva a edição — só se a fase deixar (item 215).
  bool editar(CalendarioEscolar c) {
    final atual = _de(c.id);
    if (atual == null || !atual.status.editavel) return false;
    _trocar(c);
    return true;
  }

  bool excluir(String id) {
    final c = _de(id);
    if (c == null || c.status != StatusCalendario.rascunho) return false;
    state = [
      for (final x in state)
        if (x.id != id) x,
    ];
    return true;
  }

  void _passo(String id, StatusCalendario s, [String justificativa = '']) {
    final c = _de(id);
    if (c == null) return;
    _trocar(
      c.copiar(
        historico: [
          ...c.historico,
          PassoCalendario(
            status: s,
            usuario: _usuario.nome,
            quando: DateTime.now(),
            justificativa: justificativa,
          ),
        ],
      ),
    );
  }

  /// Escola manda pra supervisão (item 210).
  void enviar(String id) {
    if (_de(id)?.status.editavel ?? false) _passo(id, StatusCalendario.enviado);
  }

  /// Supervisão ratifica (item 211).
  void ratificar(String id) {
    if (_de(id)?.status == StatusCalendario.enviado) {
      _passo(id, StatusCalendario.ratificado);
    }
  }

  /// Supervisão (ou a Secretaria) devolve com justificativa (item 211).
  void devolver(String id, String justificativa) {
    final s = _de(id)?.status;
    if (justificativa.trim().isEmpty) return;
    if (s == StatusCalendario.enviado || s == StatusCalendario.ratificado) {
      _passo(id, StatusCalendario.devolvido, justificativa.trim());
    }
  }

  /// Secretário(a) de Educação homologa (item 212).
  void homologar(String id) {
    if (_de(id)?.status == StatusCalendario.ratificado) {
      _passo(id, StatusCalendario.homologado);
    }
  }
}

final calendariosRedeProvider =
    NotifierProvider<CalendariosNotifier, List<CalendarioEscolar>>(
      CalendariosNotifier.new,
    );

/// Os calendários que o usuário pode ver (a escola vê só os dela).
final calendariosProvider = Provider<List<CalendarioEscolar>>((ref) {
  final escopo = ref.watch(escopoEscolaProvider);
  return [
    for (final c in ref.watch(calendariosRedeProvider))
      if (escopo == null || c.escolaId == escopo) c,
  ];
});
