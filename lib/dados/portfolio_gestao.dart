import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendario_gestao.dart';
import 'diario_gestao.dart' show HipoteseEscrita;
import 'estado_gestao.dart';
import 'modelos_gestao.dart';
import 'vagas_gestao.dart' show dataBasePadrao;

// Portfólio pedagógico anual da educação infantil (TR do PE 056/2026,
// itens 336 a 434).
//
// Fluxo: docente → coordenação → direção → responsável (rascunho, enviado
// ao coordenador, devolvido, validado, liberado, assinado). As regras por
// série seguem o TR: M1 uma produção por semestre e grafismo; M2 uma no 1º e
// duas no 2º, grafismo; E1 duas por semestre, autorretrato e escrita do nome;
// E2 duas por semestre, autorretrato e sondagem da escrita nos dois
// semestres. O TR não define as siglas; aqui M1/M2 = Maternal I/II e
// E1/E2 = Pré I/II (a SME pode trocar). A série real sai da data de
// nascimento pelo corte de 31/3 (Resolução CNE/CEB nº 2/2018). Campos de
// experiência: BNCC (Resolução CNE/CP nº 2/2017); computação como
// complemento (Resolução CNE/CEB nº 1/2022). Textos e imagens: fictícios.

enum SeriePortfolio {
  m1('M1', 'Maternal I'),
  m2('M2', 'Maternal II'),
  e1('E1', 'Pré I'),
  e2('E2', 'Pré II');

  const SeriePortfolio(this.sigla, this.serieRede);
  final String sigla;
  final String serieRede;

  /// Produções exigidas no semestre (374 a 377).
  int producoes(int semestre) => switch (this) {
    m1 => 1,
    m2 => semestre == 1 ? 1 : 2,
    e1 || e2 => 2,
  };

  bool get grafismo => this == m1 || this == m2;
  bool get autorretrato => this == e1 || this == e2;
  bool get escritaNome => this == e1;
  bool get sondagem => this == e2;
}

/// Série da rede → sigla do portfólio (leitura adotada; a SME pode trocar).
const mapaSeriesPadrao = {
  'Maternal I': SeriePortfolio.m1,
  'Maternal II': SeriePortfolio.m2,
  'Pré I': SeriePortfolio.e1,
  'Pré II': SeriePortfolio.e2,
};

enum TipoImagem {
  foto('Foto do semestre'),
  producao('Produção da criança'),
  grafismo('Grafismo'),
  autorretrato('Autorretrato'),
  escritaNome('Escrita do nome'),
  sondagem('Sondagem da escrita');

  const TipoImagem(this.rotulo);
  final String rotulo;
}

class ImagemPortfolio {
  const ImagemPortfolio({
    required this.id,
    required this.tipo,
    this.legenda = '',
    this.bytes,
    this.hipotese,
  });
  final String id;
  final TipoImagem tipo;
  final String legenda;
  final Uint8List? bytes;

  /// Só na sondagem da escrita (hipóteses de Ferreiro e Teberosky).
  final HipoteseEscrita? hipotese;

  ImagemPortfolio comLegenda(String l) => ImagemPortfolio(
    id: id,
    tipo: tipo,
    legenda: l,
    bytes: bytes,
    hipotese: hipotese,
  );
}

class SemestrePortfolio {
  const SemestrePortfolio({
    this.diasLetivos = 0,
    this.faltas = 0,
    this.relatorio = '',
    this.campos = const {},
    this.imagens = const [],
  });
  final int diasLetivos;
  final int faltas;
  final String relatorio;
  final Set<String> campos;
  final List<ImagemPortfolio> imagens;

  List<ImagemPortfolio> doTipo(TipoImagem t) => [
    for (final i in imagens)
      if (i.tipo == t) i,
  ];

  SemestrePortfolio copiar({
    int? diasLetivos,
    int? faltas,
    String? relatorio,
    Set<String>? campos,
    List<ImagemPortfolio>? imagens,
  }) => SemestrePortfolio(
    diasLetivos: diasLetivos ?? this.diasLetivos,
    faltas: faltas ?? this.faltas,
    relatorio: relatorio ?? this.relatorio,
    campos: campos ?? this.campos,
    imagens: imagens ?? this.imagens,
  );
}

enum StatusPortfolio {
  rascunho('Rascunho'),
  enviado('Enviado ao coordenador'),
  devolvido('Devolvido para ajustes'),
  validado('Validado'),
  liberado('Liberado ao responsável'),
  assinado('Assinado');

  const StatusPortfolio(this.rotulo);
  final String rotulo;

  bool get editavel => this == rascunho || this == devolvido;

  /// O responsável só vê liberado ou assinado (409, 419).
  bool get visivelFamilia => this == liberado || this == assinado;
}

class AssinaturaCiencia {
  const AssinaturaCiencia({
    required this.nome,
    required this.documento,
    required this.em,
    required this.comprovante,
  });
  final String nome;
  final String documento;
  final DateTime em;
  final String comprovante;
}

class EventoPortfolio {
  const EventoPortfolio({
    required this.em,
    required this.usuario,
    required this.perfil,
    required this.acao,
    this.antes = '',
    this.depois = '',
    this.portfolioId = '',
  });
  final DateTime em;
  final String usuario;
  final String perfil;
  final String acao;
  final String antes;
  final String depois;
  final String portfolioId;
}

class Portfolio {
  const Portfolio({
    required this.id,
    required this.codigo,
    required this.ano,
    required this.escolaId,
    required this.turmaId,
    required this.alunoId,
    required this.serie,
    this.secretaria = 'sme-guararapes',
    this.s1 = const SemestrePortfolio(),
    this.s2 = const SemestrePortfolio(),
    this.status = StatusPortfolio.rascunho,
    this.motivoDevolucao = '',
    this.assinatura,
    this.historico = const [],
  });
  final String id;

  /// Código que o responsável usa para abrir (vai no bilhete/app).
  final String codigo;
  final int ano;
  final String secretaria;
  final String escolaId;

  /// Turma real de matrícula, mesmo para aluno integral (431).
  final String turmaId;
  final String alunoId;

  /// Série efetiva da criança (382).
  final SeriePortfolio serie;
  final SemestrePortfolio s1;
  final SemestrePortfolio s2;
  final StatusPortfolio status;
  final String motivoDevolucao;
  final AssinaturaCiencia? assinatura;
  final List<EventoPortfolio> historico;

  SemestrePortfolio semestre(int s) => s == 1 ? s1 : s2;

  Portfolio copiar({
    SemestrePortfolio? s1,
    SemestrePortfolio? s2,
    StatusPortfolio? status,
    String? motivoDevolucao,
    AssinaturaCiencia? assinatura,
    List<EventoPortfolio>? historico,
  }) => Portfolio(
    id: id,
    codigo: codigo,
    ano: ano,
    secretaria: secretaria,
    escolaId: escolaId,
    turmaId: turmaId,
    alunoId: alunoId,
    serie: serie,
    s1: s1 ?? this.s1,
    s2: s2 ?? this.s2,
    status: status ?? this.status,
    motivoDevolucao: motivoDevolucao ?? this.motivoDevolucao,
    assinatura: assinatura ?? this.assinatura,
    historico: historico ?? this.historico,
  );
}

class CampoExperiencia {
  const CampoExperiencia(
    this.id,
    this.nome, {
    this.ativo = true,
    this.computacao = false,
  });
  final String id;
  final String nome;
  final bool ativo;

  /// Campo complementar de computação (355).
  final bool computacao;
}

/// Os cinco campos de experiência da BNCC e o complemento de computação.
const camposBncc = [
  CampoExperiencia('eu', 'O eu, o outro e o nós'),
  CampoExperiencia('corpo', 'Corpo, gestos e movimentos'),
  CampoExperiencia('tracos', 'Traços, sons, cores e formas'),
  CampoExperiencia('escuta', 'Escuta, fala, pensamento e imaginação'),
  CampoExperiencia(
    'espacos',
    'Espaços, tempos, quantidades, relações e transformações',
  ),
  CampoExperiencia(
    'computacao',
    'Computação — pensamento computacional (complemento à BNCC)',
    computacao: true,
  ),
];

/// Parâmetros por escola e ano (421 a 423, 356).
class ParametroPortfolio {
  const ParametroPortfolio({
    this.maxCampos = 3,
    this.publicacao1,
    this.publicacao2,
    this.prazoAssinatura,
  });
  final int maxCampos;
  final DateTime? publicacao1;
  final DateTime? publicacao2;
  final DateTime? prazoAssinatura;

  ParametroPortfolio copiar({
    int? maxCampos,
    DateTime? publicacao1,
    DateTime? publicacao2,
    DateTime? prazoAssinatura,
  }) => ParametroPortfolio(
    maxCampos: maxCampos ?? this.maxCampos,
    publicacao1: publicacao1 ?? this.publicacao1,
    publicacao2: publicacao2 ?? this.publicacao2,
    prazoAssinatura: prazoAssinatura ?? this.prazoAssinatura,
  );
}

class EstadoPortfolio {
  const EstadoPortfolio({
    required this.portfolios,
    this.campos = camposBncc,
    this.parametros = const {},
    this.auditoria = const [],
    this.mapaSeries = mapaSeriesPadrao,
  });
  final List<Portfolio> portfolios;
  final List<CampoExperiencia> campos;

  /// 'escola|ano' → parâmetros; sem chave vale o padrão.
  final Map<String, ParametroPortfolio> parametros;
  final List<EventoPortfolio> auditoria;

  /// Série da rede → sigla do portfólio (editável pela SME).
  final Map<String, SeriePortfolio> mapaSeries;

  ParametroPortfolio parametro(String escolaId, int ano) =>
      parametros['$escolaId|$ano'] ?? const ParametroPortfolio();

  Portfolio? porId(String id) =>
      portfolios.where((p) => p.id == id).firstOrNull;

  Portfolio? doAluno(String alunoId, String turmaId, int ano) => portfolios
      .where(
        (p) => p.alunoId == alunoId && p.turmaId == turmaId && p.ano == ano,
      )
      .firstOrNull;

  EstadoPortfolio copiar({
    List<Portfolio>? portfolios,
    List<CampoExperiencia>? campos,
    Map<String, ParametroPortfolio>? parametros,
    List<EventoPortfolio>? auditoria,
  }) => EstadoPortfolio(
    portfolios: portfolios ?? this.portfolios,
    campos: campos ?? this.campos,
    parametros: parametros ?? this.parametros,
    auditoria: auditoria ?? this.auditoria,
    mapaSeries: mapaSeries,
  );
}

DateTime? _data(String ddmmaaaa) {
  final p = ddmmaaaa.split('/');
  if (p.length != 3) return null;
  return DateTime(int.parse(p[2]), int.parse(p[1]), int.parse(p[0]));
}

/// Série efetiva pela data de nascimento (373, 382). Nulo = fora de M1 a E2.
SeriePortfolio? serieReal(
  AlunoEscolar a,
  int ano,
  Map<String, SeriePortfolio> mapa,
) {
  final n = _data(a.dataNascimento);
  if (n == null) return null;
  final s = dataBasePadrao(ano).where((d) => d.aceita(n)).firstOrNull;
  return s == null ? null : mapa[s.serie];
}

/// O que falta para enviar ao coordenador (369, 378 a 381).
List<String> pendencias(Portfolio p, EstadoPortfolio e) {
  final l = <String>[];
  for (final s in [1, 2]) {
    final x = p.semestre(s);
    final r = '$sº semestre';
    if (x.diasLetivos <= 0) l.add('$r: dias letivos');
    if (x.faltas > x.diasLetivos) {
      l.add('$r: faltas maiores que os dias letivos');
    }
    if (x.relatorio.trim().length < 40) {
      l.add('$r: relatório do desenvolvimento');
    }
    if (x.campos.isEmpty) l.add('$r: ao menos um campo de experiência');
    final prod = x.doTipo(TipoImagem.producao).length;
    if (prod != p.serie.producoes(s)) {
      l.add('$r: ${p.serie.producoes(s)} produção(ões) da criança (há $prod)');
    }
    if (p.serie.grafismo && x.doTipo(TipoImagem.grafismo).isEmpty) {
      l.add('$r: grafismo');
    }
    if (p.serie.autorretrato && x.doTipo(TipoImagem.autorretrato).isEmpty) {
      l.add('$r: autorretrato');
    }
    if (p.serie.escritaNome && x.doTipo(TipoImagem.escritaNome).isEmpty) {
      l.add('$r: escrita do nome');
    }
    if (p.serie.sondagem && x.doTipo(TipoImagem.sondagem).isEmpty) {
      l.add('$r: sondagem da escrita');
    }
  }
  return l;
}

/// Tipos de imagem que a série aceita e o limite no semestre (361 a 363).
int limiteImagem(SeriePortfolio s, TipoImagem t, int semestre) => switch (t) {
  TipoImagem.foto => 12,
  TipoImagem.producao => s.producoes(semestre),
  TipoImagem.grafismo => s.grafismo ? 1 : 0,
  TipoImagem.autorretrato => s.autorretrato ? 1 : 0,
  TipoImagem.escritaNome => s.escritaNome ? 1 : 0,
  TipoImagem.sondagem => s.sondagem ? 1 : 0,
};

/// Ordem pedagógica única para tela, prévia, impressão e PDF (387 a 390):
/// dados e relatório do semestre, campos de experiência, produções da
/// criança, grafismo/autorretrato/escrita/sondagem e, por fim, as fotos.
const ordemImagens = [
  TipoImagem.producao,
  TipoImagem.grafismo,
  TipoImagem.autorretrato,
  TipoImagem.escritaNome,
  TipoImagem.sondagem,
  TipoImagem.foto,
];

// ── exemplo ──────────────────────────────────────────────────────────────

const _relatorios = [
  'Chegou com tranquilidade e logo fez vínculo com o grupo. Gosta das rodas de conversa, conta o que fez em casa e escuta os colegas. Explora tintas e massinha com curiosidade e já organiza os brinquedos ao final.',
  'Participa das brincadeiras de roda e circuito com entusiasmo. Reconhece o próprio nome na chamadinha e começa a contar objetos até dez. Nas histórias, antecipa partes conhecidas e pede para recontar.',
  'Ampliou o repertório de músicas e gestos. Demonstra autonomia na alimentação e na higiene. Desenha figuras humanas com mais detalhes e nomeia cores. Ainda precisa de apoio para esperar a vez na fala.',
  'Mostrou avanço na escrita espontânea, arriscando letras do próprio nome em outras palavras. Resolve pequenos problemas nas brincadeiras de faz de conta e negocia regras com os colegas.',
];

EstadoPortfolio portfolioDemo(List<AlunoEscolar> alunos, int ano) {
  final r = math.Random(434);
  // dias letivos de cada semestre pelo calendário modelo da rede
  final cal = calendarioModelo(id: 'pf', escolaId: 'esc-13', ano: ano);
  final leg = {for (final l in legendasPadrao) l.id: l};
  final d1 = diasLetivos(
    cal,
    leg,
    cal.semestres[0].inicio,
    cal.semestres[0].fim,
  );
  final d2 = diasLetivos(
    cal,
    leg,
    cal.semestres[1].inicio,
    cal.semestres[1].fim,
  );
  const mapa = mapaSeriesPadrao;
  final status = [
    StatusPortfolio.assinado,
    StatusPortfolio.assinado,
    StatusPortfolio.liberado,
    StatusPortfolio.liberado,
    StatusPortfolio.validado,
    StatusPortfolio.validado,
    StatusPortfolio.enviado,
    StatusPortfolio.enviado,
    StatusPortfolio.devolvido,
    StatusPortfolio.enviado,
    StatusPortfolio.rascunho,
  ];
  final lista = <Portfolio>[];
  final turma = [
    for (final a in alunos)
      if (a.turmaId == 't-13-pI' && serieReal(a, ano, mapa) != null) a,
  ];
  for (final (i, a) in turma.indexed) {
    if (i >= status.length) break; // a última criança ainda não tem portfólio
    final serie = serieReal(a, ano, mapa)!;
    final st = status[i];
    SemestrePortfolio sem(int s) {
      final dias = s == 1 ? d1 : d2;
      final completo = st != StatusPortfolio.rascunho || s == 1;
      final img = <ImagemPortfolio>[
        ImagemPortfolio(
          id: '${a.id}-$s-f1',
          tipo: TipoImagem.foto,
          legenda: s == 1 ? 'Circuito no pátio' : 'Feira de ciências da turma',
        ),
        if (completo)
          for (var k = 0; k < serie.producoes(s); k++)
            ImagemPortfolio(
              id: '${a.id}-$s-p$k',
              tipo: TipoImagem.producao,
              legenda: ['Pintura com guache', 'Colagem de folhas secas'][k],
            ),
        if (completo && serie.grafismo)
          ImagemPortfolio(
            id: '${a.id}-$s-g',
            tipo: TipoImagem.grafismo,
            legenda: 'Grafismo livre',
          ),
        if (completo && serie.autorretrato)
          ImagemPortfolio(
            id: '${a.id}-$s-a',
            tipo: TipoImagem.autorretrato,
            legenda: 'Autorretrato no espelho',
          ),
        if (completo && serie.escritaNome)
          ImagemPortfolio(
            id: '${a.id}-$s-n',
            tipo: TipoImagem.escritaNome,
            legenda: 'Escrita do nome',
          ),
        if (completo && serie.sondagem)
          ImagemPortfolio(
            id: '${a.id}-$s-s',
            tipo: TipoImagem.sondagem,
            legenda: 'Ditado de lista: frutas',
            hipotese: s == 1
                ? HipoteseEscrita.silabicoSemValor
                : HipoteseEscrita.silabicoComValor,
          ),
      ];
      return SemestrePortfolio(
        diasLetivos: completo ? dias : 0,
        faltas: completo ? r.nextInt(9) : 0,
        relatorio: completo ? _relatorios[(i + s) % _relatorios.length] : '',
        campos: completo
            ? {camposBncc[(i + s) % 5].id, camposBncc[(i + s + 2) % 5].id}
            : const {},
        imagens: img,
      );
    }

    final hist = <EventoPortfolio>[
      EventoPortfolio(
        em: DateTime(ano, 7, 10),
        usuario: 'Prof.ª Débora Alves',
        perfil: 'Professor(a)',
        acao: 'Criou o portfólio',
        depois: 'Rascunho',
      ),
      if (st.index >= StatusPortfolio.enviado.index)
        EventoPortfolio(
          em: DateTime(ano, 10, 20),
          usuario: 'Prof.ª Débora Alves',
          perfil: 'Professor(a)',
          acao: 'Enviou ao coordenador',
          antes: 'Rascunho',
          depois: 'Enviado ao coordenador',
        ),
      if (st == StatusPortfolio.devolvido)
        EventoPortfolio(
          em: DateTime(ano, 10, 22),
          usuario: 'Coordenação pedagógica',
          perfil: 'Coordenação',
          acao: 'Devolveu ao docente',
          antes: 'Enviado ao coordenador',
          depois: 'Devolvido para ajustes',
        ),
      if (st.index >= StatusPortfolio.validado.index)
        EventoPortfolio(
          em: DateTime(ano, 10, 23),
          usuario: 'Coordenação pedagógica',
          perfil: 'Coordenação',
          acao: 'Validou',
          antes: 'Enviado ao coordenador',
          depois: 'Validado',
        ),
      if (st.index >= StatusPortfolio.liberado.index)
        EventoPortfolio(
          em: DateTime(ano, 10, 27),
          usuario: 'Direção',
          perfil: 'Direção',
          acao: 'Liberou ao responsável',
          antes: 'Validado',
          depois: 'Liberado ao responsável',
        ),
      if (st == StatusPortfolio.assinado)
        EventoPortfolio(
          em: DateTime(ano, 10, 29, 19, 12),
          usuario: a.responsavelNome,
          perfil: 'Responsável',
          acao: 'Assinou a ciência',
          antes: 'Liberado ao responsável',
          depois: 'Assinado',
        ),
    ];
    final id = 'pf-$ano-${a.id}';
    lista.add(
      Portfolio(
        id: id,
        codigo: 'PF$ano-${(1000 + 37 * (i + 1)).toString()}',
        ano: ano,
        escolaId: a.escolaId,
        turmaId: a.turmaId,
        alunoId: a.id,
        serie: serie,
        s1: sem(1),
        s2: sem(2),
        status: st,
        motivoDevolucao: st == StatusPortfolio.devolvido
            ? 'Falta a legenda da colagem do 2º semestre e o relatório está curto.'
            : '',
        assinatura: st == StatusPortfolio.assinado
            ? AssinaturaCiencia(
                nome: a.responsavelNome,
                documento: '***.***.***-**',
                em: DateTime(ano, 10, 29, 19, 12),
                comprovante: 'CI-$ano-${(5000 + i).toString()}',
              )
            : null,
        historico: [
          for (final h in hist)
            EventoPortfolio(
              em: h.em,
              usuario: h.usuario,
              perfil: h.perfil,
              acao: h.acao,
              antes: h.antes,
              depois: h.depois,
              portfolioId: id,
            ),
        ],
      ),
    );
  }
  return EstadoPortfolio(
    portfolios: lista,
    auditoria: [for (final p in lista) ...p.historico]
      ..sort((a, b) => a.em.compareTo(b.em)),
    parametros: {
      'esc-13|$ano': ParametroPortfolio(
        publicacao1: DateTime(ano, 7, 31),
        publicacao2: DateTime(ano, 12, 11),
        prazoAssinatura: DateTime(ano, 12, 18),
      ),
    },
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class PortfolioNotifier extends Notifier<EstadoPortfolio> {
  @override
  EstadoPortfolio build() => portfolioDemo(
    ref.read(alunosRedeProvider),
    ref.read(hojeGestaoProvider).year,
  );

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);

  // ids únicos mesmo com anexos no mesmo instante
  var _seq = 0;
  DateTime get _agora => DateTime.now();

  String _perfil(UsuarioGestao u) => u.ehProfessor
      ? 'Professor(a)'
      : u.ehCoordenacao
      ? 'Coordenação'
      : u.perfil == PerfilAcesso.secretariaEscolar
      ? 'Direção'
      : u.daRede
      ? 'SME'
      : u.perfil.rotulo;

  void _registrar(
    Portfolio p,
    String acao, {
    String antes = '',
    String depois = '',
    String? usuario,
    String? perfil,
  }) {
    final ev = EventoPortfolio(
      em: _agora,
      usuario: usuario ?? _u.nome,
      perfil: perfil ?? _perfil(_u),
      acao: acao,
      antes: antes,
      depois: depois,
      portfolioId: p.id,
    );
    final novo = p.copiar(historico: [...p.historico, ev]);
    final existe = state.porId(p.id) != null;
    state = state.copiar(
      portfolios: existe
          ? [for (final x in state.portfolios) x.id == p.id ? novo : x]
          : [...state.portfolios, novo],
      auditoria: [...state.auditoria, ev],
    );
  }

  /// Docente regente da turma do portfólio (344, 433).
  bool _docente(String turmaId) {
    final t = ref
        .read(turmasRedeProvider)
        .where((x) => x.id == turmaId)
        .firstOrNull;
    return _u.ehProfessor && t != null && t.professorRegente == _u.nome;
  }

  bool _daEscola(String escolaId, PerfilAcesso perfil) =>
      _u.perfil == perfil && _u.escolaId == escolaId;

  /// Cria ou recupera o portfólio anual (347, 348).
  String? abrir(String alunoId, String turmaId, {int? ano}) {
    final a0 = ano ?? ref.read(hojeGestaoProvider).year;
    if (!_docente(turmaId)) return 'Só o docente da turma cria o portfólio';
    if (state.doAluno(alunoId, turmaId, a0) != null) return null;
    final aluno = ref
        .read(alunosRedeProvider)
        .where((x) => x.id == alunoId)
        .firstOrNull;
    if (aluno == null) return 'Aluno não encontrado';
    final serie = serieReal(aluno, a0, state.mapaSeries);
    if (serie == null) return 'A série da criança não tem portfólio (M1 a E2)';
    final p = Portfolio(
      id: 'pf-$a0-$alunoId',
      codigo: 'PF$a0-${1000 + state.portfolios.length * 37 + 11}',
      ano: a0,
      escolaId: aluno.escolaId,
      turmaId: turmaId,
      alunoId: alunoId,
      serie: serie,
    );
    _registrar(p, 'Criou o portfólio', depois: StatusPortfolio.rascunho.rotulo);
    return null;
  }

  String? _podeEditar(Portfolio? p) {
    if (p == null) return 'Portfólio não encontrado';
    if (!_docente(p.turmaId)) return 'Só o docente da turma edita';
    if (!p.status.editavel) {
      return 'Portfólio ${p.status.rotulo.toLowerCase()}: não dá para editar';
    }
    return null;
  }

  /// Dados do semestre (349 a 356); preserva as imagens (365).
  String? salvarSemestre(
    String id,
    int s, {
    required int diasLetivos,
    required int faltas,
    required String relatorio,
    required Set<String> campos,
  }) {
    final p = state.porId(id);
    final erro = _podeEditar(p);
    if (erro != null) return erro;
    final param = state.parametro(p!.escolaId, p.ano);
    final atual = p.semestre(s);
    final regulares = {
      for (final c in campos)
        if (!(state.campos.where((x) => x.id == c).firstOrNull?.computacao ??
            false))
          c,
    };
    if (regulares.length > param.maxCampos) {
      return 'No máximo ${param.maxCampos} campos de experiência por semestre';
    }
    final inativos = [
      for (final c in campos.difference(atual.campos))
        if (!(state.campos.where((x) => x.id == c).firstOrNull?.ativo ?? false))
          c,
    ];
    if (inativos.isNotEmpty) return 'Campo de experiência inativo';
    if (faltas < 0 || diasLetivos < 0) return 'Valores inválidos';
    if (faltas > diasLetivos) return 'Faltas maiores que os dias letivos';
    final novo = atual.copiar(
      diasLetivos: diasLetivos,
      faltas: faltas,
      relatorio: relatorio,
      campos: campos,
    );
    _registrar(
      s == 1 ? p.copiar(s1: novo) : p.copiar(s2: novo),
      'Alterou o $sº semestre',
    );
    return null;
  }

  String? adicionarImagem(
    String id,
    int s,
    TipoImagem tipo, {
    String legenda = '',
    Uint8List? bytes,
    HipoteseEscrita? hipotese,
  }) {
    final p = state.porId(id);
    final erro = _podeEditar(p);
    if (erro != null) return erro;
    final sem = p!.semestre(s);
    final limite = limiteImagem(p.serie, tipo, s);
    if (limite == 0) {
      return '${tipo.rotulo} não se aplica à série ${p.serie.sigla}';
    }
    if (sem.doTipo(tipo).length >= limite) {
      return 'Limite de $limite ${tipo.rotulo.toLowerCase()} no $sº semestre (${p.serie.sigla})';
    }
    final img = ImagemPortfolio(
      id: '${p.id}-$s-${_agora.microsecondsSinceEpoch}-${_seq++}',
      tipo: tipo,
      legenda: legenda,
      bytes: bytes,
      hipotese: hipotese,
    );
    final novo = sem.copiar(imagens: [...sem.imagens, img]);
    _registrar(
      s == 1 ? p.copiar(s1: novo) : p.copiar(s2: novo),
      'Anexou ${tipo.rotulo.toLowerCase()} ($sº semestre)',
    );
    return null;
  }

  String? legenda(String id, int s, String imagemId, String legenda) {
    final p = state.porId(id);
    final erro = _podeEditar(p);
    if (erro != null) return erro;
    final sem = p!.semestre(s);
    final novo = sem.copiar(
      imagens: [
        for (final i in sem.imagens)
          i.id == imagemId ? i.comLegenda(legenda) : i,
      ],
    );
    _registrar(
      s == 1 ? p.copiar(s1: novo) : p.copiar(s2: novo),
      'Editou legenda ($sº semestre)',
    );
    return null;
  }

  String? removerImagem(String id, int s, String imagemId) {
    final p = state.porId(id);
    final erro = _podeEditar(p);
    if (erro != null) return erro;
    final sem = p!.semestre(s);
    final img = sem.imagens.where((i) => i.id == imagemId).firstOrNull;
    if (img == null) return 'Imagem não encontrada';
    final novo = sem.copiar(
      imagens: [
        for (final i in sem.imagens)
          if (i.id != imagemId) i,
      ],
    );
    _registrar(
      s == 1 ? p.copiar(s1: novo) : p.copiar(s2: novo),
      'Excluiu ${img.tipo.rotulo.toLowerCase()} ($sº semestre)',
    );
    return null;
  }

  Portfolio _status(
    Portfolio p,
    StatusPortfolio novo,
    String acao, {
    String motivo = '',
    AssinaturaCiencia? assinatura,
    String? usuario,
    String? perfil,
  }) {
    final atual = p.copiar(
      status: novo,
      motivoDevolucao: novo == StatusPortfolio.devolvido ? motivo : '',
      assinatura: assinatura,
    );
    _registrar(
      atual,
      acao,
      antes: p.status.rotulo,
      depois: novo.rotulo,
      usuario: usuario,
      perfil: perfil,
    );
    return state.porId(p.id)!;
  }

  /// Docente envia (369, 370).
  String? enviar(String id) {
    final p = state.porId(id);
    final erro = _podeEditar(p);
    if (erro != null) return erro;
    final pend = pendencias(p!, state);
    if (pend.isNotEmpty) return 'Falta: ${pend.join('; ')}';
    _status(p, StatusPortfolio.enviado, 'Enviou ao coordenador');
    return null;
  }

  /// Coordenação aprova (398, 400).
  String? validar(String id) {
    final p = state.porId(id);
    if (p == null) return 'Portfólio não encontrado';
    if (!_daEscola(p.escolaId, PerfilAcesso.coordenacao)) {
      return 'Só a coordenação da escola valida';
    }
    if (p.status != StatusPortfolio.enviado) {
      return 'Só valida portfólio enviado ao coordenador';
    }
    _status(p, StatusPortfolio.validado, 'Validou');
    return null;
  }

  /// Coordenação devolve, também depois de validado (341, 342, 399, 401).
  String? devolver(String id, String motivo) {
    final p = state.porId(id);
    if (p == null) return 'Portfólio não encontrado';
    if (!_daEscola(p.escolaId, PerfilAcesso.coordenacao)) {
      return 'Só a coordenação da escola devolve';
    }
    if (p.status != StatusPortfolio.enviado &&
        p.status != StatusPortfolio.validado) {
      return 'Só devolve portfólio enviado ou validado';
    }
    if (motivo.trim().isEmpty) return 'Informe o motivo da devolução';
    _status(
      p,
      StatusPortfolio.devolvido,
      'Devolveu ao docente',
      motivo: motivo.trim(),
    );
    return null;
  }

  /// Direção libera ao responsável (404, 406, 408).
  String? liberar(String id) {
    final p = state.porId(id);
    if (p == null) return 'Portfólio não encontrado';
    if (!_daEscola(p.escolaId, PerfilAcesso.secretariaEscolar)) {
      return 'Só a direção da escola libera';
    }
    if (p.status != StatusPortfolio.validado) {
      return 'Só libera portfólio validado pela coordenação';
    }
    _status(p, StatusPortfolio.liberado, 'Liberou ao responsável');
    return null;
  }

  /// Liberação em lote dos validados da turma (405).
  int liberarTurma(String turmaId) {
    var n = 0;
    for (final p in [...state.portfolios]) {
      if (p.turmaId == turmaId && liberar(p.id) == null) n++;
    }
    return n;
  }

  /// Portal do responsável: abre com código e data de nascimento.
  Portfolio? paraFamilia(String codigo, String nascimento) {
    final p = state.portfolios
        .where((x) => x.codigo.toUpperCase() == codigo.trim().toUpperCase())
        .firstOrNull;
    if (p == null || !p.status.visivelFamilia) return null;
    final a = ref
        .read(alunosRedeProvider)
        .where((x) => x.id == p.alunoId)
        .firstOrNull;
    return a?.dataNascimento == nascimento.trim() ? p : null;
  }

  /// Ciência do responsável (413 a 418).
  String? assinar(
    String id, {
    required String nome,
    required String documento,
  }) {
    final p = state.porId(id);
    if (p == null) return 'Portfólio não encontrado';
    if (p.status == StatusPortfolio.assinado || p.assinatura != null) {
      return 'Este portfólio já foi assinado';
    }
    if (p.status != StatusPortfolio.liberado) {
      return 'Portfólio ainda não liberado';
    }
    if (nome.trim().split(RegExp(r'\s+')).length < 2) {
      return 'Informe o nome completo';
    }
    if (documento.replaceAll(RegExp(r'\D'), '').length < 5) {
      return 'Informe o documento';
    }
    final agora = _agora;
    final c = AssinaturaCiencia(
      nome: nome.trim(),
      documento: documento.trim(),
      em: agora,
      comprovante: 'CI-${p.ano}-${agora.millisecondsSinceEpoch % 100000}',
    );
    _status(
      p,
      StatusPortfolio.assinado,
      'Assinou a ciência',
      assinatura: c,
      usuario: nome.trim(),
      perfil: 'Responsável',
    );
    return null;
  }

  // SME (384, 385, 421 a 423)
  void alternarCampo(String campoId) {
    final c = state.campos.firstWhere((x) => x.id == campoId);
    state = state.copiar(
      campos: [
        for (final x in state.campos)
          x.id == campoId
              ? CampoExperiencia(
                  x.id,
                  x.nome,
                  ativo: !x.ativo,
                  computacao: x.computacao,
                )
              : x,
      ],
      auditoria: [
        ...state.auditoria,
        EventoPortfolio(
          em: _agora,
          usuario: _u.nome,
          perfil: 'SME',
          acao: '${c.ativo ? 'Desativou' : 'Ativou'} o campo "${c.nome}"',
          antes: c.ativo ? 'ativo' : 'inativo',
          depois: c.ativo ? 'inativo' : 'ativo',
        ),
      ],
    );
  }

  String? novoCampo(String nome, {bool computacao = false}) {
    if (nome.trim().isEmpty) return 'Informe o nome';
    if (state.campos.any(
      (c) => c.nome.toLowerCase() == nome.trim().toLowerCase(),
    )) {
      return 'Campo já existe';
    }
    state = state.copiar(
      campos: [
        ...state.campos,
        CampoExperiencia(
          'c-${_agora.microsecondsSinceEpoch}',
          nome.trim(),
          computacao: computacao,
        ),
      ],
      auditoria: [
        ...state.auditoria,
        EventoPortfolio(
          em: _agora,
          usuario: _u.nome,
          perfil: 'SME',
          acao: 'Criou o campo "${nome.trim()}"',
        ),
      ],
    );
    return null;
  }

  void parametrizar(String escolaId, int ano, ParametroPortfolio p) {
    final antes = state.parametro(escolaId, ano);
    state = state.copiar(
      parametros: {...state.parametros, '$escolaId|$ano': p},
      auditoria: [
        ...state.auditoria,
        EventoPortfolio(
          em: _agora,
          usuario: _u.nome,
          perfil: 'SME',
          acao: 'Parametrizou $escolaId/$ano',
          antes: 'máx. ${antes.maxCampos} campos',
          depois: 'máx. ${p.maxCampos} campos',
        ),
      ],
    );
  }
}

final portfolioProvider = NotifierProvider<PortfolioNotifier, EstadoPortfolio>(
  PortfolioNotifier.new,
);

/// Portfólios que o perfil pode ver (403, 409, 432, 433).
final portfoliosVisiveisProvider = Provider<List<Portfolio>>((ref) {
  final u = ref.watch(usuarioGestaoProvider);
  final e = ref.watch(portfolioProvider);
  final turmas = ref.watch(turmasRedeProvider);
  if (u.daRede) return e.portfolios;
  if (u.ehProfessor) {
    final minhas = {
      for (final t in turmas)
        if (t.professorRegente == u.nome) t.id,
    };
    return [
      for (final p in e.portfolios)
        if (minhas.contains(p.turmaId)) p,
    ];
  }
  return [
    for (final p in e.portfolios)
      if (p.escolaId == u.escolaId) p,
  ];
});

/// Turmas de educação infantil do docente (344, 345).
final turmasPortfolioProvider = Provider<List<TurmaEscolar>>((ref) {
  final u = ref.watch(usuarioGestaoProvider);
  return [
    for (final t in ref.watch(turmasRedeProvider))
      if ((t.etapa == Etapa.creche || t.etapa == Etapa.preEscola) &&
          (u.daRede ||
              (u.ehProfessor
                  ? t.professorRegente == u.nome
                  : t.escolaId == u.escolaId)))
        t,
  ];
});
