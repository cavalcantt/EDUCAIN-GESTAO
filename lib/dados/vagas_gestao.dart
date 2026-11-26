import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'demo_gestao.dart' show enderecosReaisGuararapes;
import 'estado_gestao.dart';
import 'indicacoes_gestao.dart' show coordenadasRuas;
import 'modelos_gestao.dart';

// Central de vagas e lista de espera (TR do PE 056/2026, itens 514 a 581).
//
// Base real dos critérios:
// • criança com deficiência: prioridade pela legislação federal (LBI, Lei
//   13.146/2015; material "Critérios de priorização" do MEC, Gestão
//   Presente);
// • filho(a) de mulher sob medida protetiva: Lei 13.882/2019 (Lei Maria
//   da Penha, art. 9º, §7º);
// • irmão matriculado: pontua só na unidade do irmão (MEC, Gestão Presente);
// • desempate: criança mais velha primeiro, depois data e hora da
//   inscrição (MEC, Gestão Presente);
// • CadÚnico e responsável trabalhador: critérios MUNICIPAIS de exemplo —
//   cada município define os seus; os pesos são editáveis.

class CriterioVaga {
  const CriterioVaga({
    required this.id,
    required this.nome,
    required this.peso,
    this.prioridade,
    this.base = '',
    this.soNaUnidadeDoIrmao = false,
  });
  final String id;
  final String nome;
  final int peso;

  /// Ordem de prioridade absoluta (1 passa na frente de 2, que passa na
  /// frente de quem não tem prioridade). Nulo = só soma peso.
  final int? prioridade;
  final String base;
  final bool soNaUnidadeDoIrmao;

  CriterioVaga copiar({
    String? nome,
    int? peso,
    int? prioridade,
    bool limparPrioridade = false,
  }) => CriterioVaga(
    id: id,
    nome: nome ?? this.nome,
    peso: peso ?? this.peso,
    prioridade: limparPrioridade ? null : prioridade ?? this.prioridade,
    base: base,
    soNaUnidadeDoIrmao: soNaUnidadeDoIrmao,
  );
}

const criteriosPadrao = [
  CriterioVaga(
    id: 'deficiencia',
    nome: 'Criança com deficiência',
    peso: 0,
    prioridade: 1,
    base: 'Lei 13.146/2015 (LBI)',
  ),
  CriterioVaga(
    id: 'protetiva',
    nome: 'Mãe sob medida protetiva (Maria da Penha)',
    peso: 0,
    prioridade: 2,
    base: 'Lei 13.882/2019',
  ),
  CriterioVaga(
    id: 'irmao',
    nome: 'Irmão matriculado na unidade',
    peso: 30,
    base: 'MEC — Gestão Presente',
    soNaUnidadeDoIrmao: true,
  ),
  CriterioVaga(
    id: 'cadunico',
    nome: 'Família no CadÚnico / Bolsa Família',
    peso: 20,
    base: 'Critério municipal (exemplo)',
  ),
  CriterioVaga(
    id: 'trabalho',
    nome: 'Responsável trabalhando ou estudando',
    peso: 10,
    base: 'Critério municipal (exemplo)',
  ),
];

/// Faixa de nascimento de cada série no ano letivo [ano], pelo corte de
/// 31/3 (Resolução CNE/CEB nº 2/2018). Editável (item 524).
class DataBaseSerie {
  const DataBaseSerie(this.serie, this.inicio, this.fim);
  final String serie;
  final DateTime inicio;
  final DateTime fim;

  bool aceita(DateTime nascimento) =>
      !nascimento.isBefore(inicio) && !nascimento.isAfter(fim);
}

List<DataBaseSerie> dataBasePadrao(int ano) => [
  DataBaseSerie('Berçário I', DateTime(ano - 1, 4, 1), DateTime(ano, 12, 31)),
  DataBaseSerie(
    'Berçário II',
    DateTime(ano - 2, 4, 1),
    DateTime(ano - 1, 3, 31),
  ),
  DataBaseSerie(
    'Maternal I',
    DateTime(ano - 3, 4, 1),
    DateTime(ano - 2, 3, 31),
  ),
  DataBaseSerie(
    'Maternal II',
    DateTime(ano - 4, 4, 1),
    DateTime(ano - 3, 3, 31),
  ),
  DataBaseSerie('Pré I', DateTime(ano - 5, 4, 1), DateTime(ano - 4, 3, 31)),
  DataBaseSerie('Pré II', DateTime(ano - 6, 4, 1), DateTime(ano - 5, 3, 31)),
  DataBaseSerie('1º ano', DateTime(ano - 7, 4, 1), DateTime(ano - 6, 3, 31)),
];

enum SituacaoEspera {
  aguardando('Aguardando vaga'),
  chamado('Chamado — matrícula provisória'),
  matriculado('Matriculado'),
  devolvido('Devolvido pela unidade'),
  desistente('Desistiu');

  const SituacaoEspera(this.rotulo);
  final String rotulo;
  bool get ativa => this == aguardando || this == chamado || this == devolvido;
}

/// Uma escola indicada na inscrição (o responsável pode indicar várias).
class EscolhaEscola {
  const EscolhaEscola({
    required this.escolaId,
    this.situacao = SituacaoEspera.aguardando,
    this.turmaProvisoriaId,
    this.chamadoEm,
    this.prazo,
    this.motivo = '',
  });
  final String escolaId;
  final SituacaoEspera situacao;
  final String? turmaProvisoriaId;
  final DateTime? chamadoEm;
  final DateTime? prazo;
  final String motivo;

  EscolhaEscola copiar({
    SituacaoEspera? situacao,
    String? turmaProvisoriaId,
    DateTime? chamadoEm,
    DateTime? prazo,
    String? motivo,
  }) => EscolhaEscola(
    escolaId: escolaId,
    situacao: situacao ?? this.situacao,
    turmaProvisoriaId: turmaProvisoriaId ?? this.turmaProvisoriaId,
    chamadoEm: chamadoEm ?? this.chamadoEm,
    prazo: prazo ?? this.prazo,
    motivo: motivo ?? this.motivo,
  );
}

class InscricaoEspera {
  const InscricaoEspera({
    required this.id,
    required this.protocolo,
    required this.nome,
    required this.sexo,
    required this.nascimento,
    required this.mae,
    required this.serie,
    required this.solicitadaEm,
    required this.escolhas,
    this.ra = '',
    this.pai = '',
    this.periodo = 'Integral',
    this.cep = '',
    this.cidade = 'Guararapes',
    this.uf = 'SP',
    this.logradouro = '',
    this.numero = '',
    this.complemento = '',
    this.bairro = '',
    this.observacao = '',
    this.telefone = '',
    this.criterios = const {},
    this.irmaoNaEscola,
    this.pelaFamilia = false,
    this.validada = true,
    this.documentos = const [],
    this.latitude,
    this.longitude,
  });
  final String id;

  /// Número público da inscrição (o portal mostra só ele).
  final String protocolo;
  final String ra;
  final String nome;
  final String sexo;
  final DateTime nascimento;
  final String mae;
  final String pai;
  final String serie;
  final String periodo;
  final String cep;
  final String cidade;
  final String uf;
  final String logradouro;
  final String numero;
  final String complemento;
  final String bairro;
  final String observacao;
  final String telefone;
  final DateTime solicitadaEm;
  final List<EscolhaEscola> escolhas;
  final Set<String> criterios;
  final String? irmaoNaEscola;

  /// Feita pela família no portal: precisa ser validada pela central
  /// (item 532).
  final bool pelaFamilia;
  final bool validada;
  final List<(String, Uint8List?)> documentos;
  final double? latitude;
  final double? longitude;

  (double, double)? get coordenada => latitude != null && longitude != null
      ? (latitude!, longitude!)
      : coordenadasRuas[logradouro];

  bool get ativa => escolhas.any((e) => e.situacao.ativa);

  SituacaoEspera get situacao {
    bool tem(SituacaoEspera s) => escolhas.any((e) => e.situacao == s);
    if (tem(SituacaoEspera.matriculado)) return SituacaoEspera.matriculado;
    if (tem(SituacaoEspera.chamado)) return SituacaoEspera.chamado;
    return escolhas.every((e) => e.situacao == SituacaoEspera.desistente)
        ? SituacaoEspera.desistente
        : SituacaoEspera.aguardando;
  }

  InscricaoEspera copiar({
    List<EscolhaEscola>? escolhas,
    bool? validada,
    Set<String>? criterios,
    List<(String, Uint8List?)>? documentos,
  }) => InscricaoEspera(
    id: id,
    protocolo: protocolo,
    ra: ra,
    nome: nome,
    sexo: sexo,
    nascimento: nascimento,
    mae: mae,
    pai: pai,
    serie: serie,
    periodo: periodo,
    cep: cep,
    cidade: cidade,
    uf: uf,
    logradouro: logradouro,
    numero: numero,
    complemento: complemento,
    bairro: bairro,
    observacao: observacao,
    telefone: telefone,
    solicitadaEm: solicitadaEm,
    escolhas: escolhas ?? this.escolhas,
    criterios: criterios ?? this.criterios,
    irmaoNaEscola: irmaoNaEscola,
    pelaFamilia: pelaFamilia,
    validada: validada ?? this.validada,
    documentos: documentos ?? this.documentos,
    latitude: latitude,
    longitude: longitude,
  );
}

/// Pontos da inscrição numa escola (o irmão só conta na escola dele).
int pontos(InscricaoEspera i, String escolaId, List<CriterioVaga> criterios) {
  var p = 0;
  for (final c in criterios) {
    if (!i.criterios.contains(c.id)) continue;
    if (c.soNaUnidadeDoIrmao && i.irmaoNaEscola != escolaId) continue;
    p += c.peso;
  }
  return p;
}

/// Melhor prioridade (1 é a mais alta; 99 = nenhuma).
int prioridadeDe(InscricaoEspera i, List<CriterioVaga> criterios) => [
  for (final c in criterios)
    if (c.prioridade != null && i.criterios.contains(c.id)) c.prioridade!,
  99,
].reduce((a, b) => a < b ? a : b);

/// Fila da escola/série: prioridade, pontos, mais velha, inscrição mais
/// antiga (item 518 e desempate do MEC).
List<InscricaoEspera> fila(
  List<InscricaoEspera> todas,
  String escolaId,
  String serie,
  List<CriterioVaga> criterios,
) {
  final l = [
    for (final i in todas)
      if (i.validada &&
          i.serie == serie &&
          i.escolhas.any(
            (e) =>
                e.escolaId == escolaId &&
                e.situacao == SituacaoEspera.aguardando,
          ))
        i,
  ];
  l.sort((a, b) {
    final pa = prioridadeDe(a, criterios), pb = prioridadeDe(b, criterios);
    if (pa != pb) return pa.compareTo(pb);
    final x = pontos(
      b,
      escolaId,
      criterios,
    ).compareTo(pontos(a, escolaId, criterios));
    if (x != 0) return x;
    final idade = a.nascimento.compareTo(b.nascimento);
    if (idade != 0) return idade;
    return a.solicitadaEm.compareTo(b.solicitadaEm);
  });
  return l;
}

// ── exemplos ─────────────────────────────────────────────────────────────

/// Inscrições fictícias: nomes do Censo 2022 (IBGE), ruas reais de
/// Guararapes (ViaCEP), idades dentro da data-base de cada série.
List<InscricaoEspera> inscricoesEsperaDemo() {
  final r = enderecosReaisGuararapes;
  InscricaoEspera i(
    int n,
    String nome,
    String sexo,
    DateTime nasc,
    String mae,
    String serie,
    int rua,
    List<String> escolas,
    DateTime em, {
    Set<String> criterios = const {},
    String? irmao,
    bool familia = false,
    bool validada = true,
  }) => InscricaoEspera(
    id: 'le-$n',
    protocolo: '2026${n.toString().padLeft(5, '0')}',
    nome: nome,
    sexo: sexo,
    nascimento: nasc,
    mae: mae,
    serie: serie,
    cep: r[rua].$1,
    logradouro: r[rua].$2,
    bairro: r[rua].$3,
    numero: '${100 + n * 37}',
    telefone:
        '(18) 99${(410 + n * 13) % 900 + 100}-${(2000 + n * 571) % 9000 + 1000}',
    solicitadaEm: em,
    escolhas: [for (final e in escolas) EscolhaEscola(escolaId: e)],
    criterios: criterios,
    irmaoNaEscola: irmao,
    pelaFamilia: familia,
    validada: validada,
  );

  return [
    i(
      1,
      'Helena Silva Santos',
      'Feminino',
      DateTime(2023, 6, 12),
      'Juliana Silva Santos',
      'Maternal I',
      4,
      ['esc-07', 'esc-10'],
      DateTime(2026, 3, 2, 9, 14),
      criterios: {'cadunico'},
    ),
    i(
      2,
      'Miguel Oliveira Souza',
      'Masculino',
      DateTime(2023, 9, 3),
      'Patricia Oliveira Souza',
      'Maternal I',
      12,
      ['esc-07'],
      DateTime(2026, 3, 5, 14, 2),
      criterios: {'deficiencia'},
    ),
    i(
      3,
      'Theo Pereira Lima',
      'Masculino',
      DateTime(2023, 4, 22),
      'Fernanda Pereira Lima',
      'Maternal I',
      0,
      ['esc-07', 'esc-04'],
      DateTime(2026, 2, 18, 8, 40),
      criterios: {'trabalho'},
    ),
    i(
      4,
      'Maria Clara Alves Costa',
      'Feminino',
      DateTime(2022, 7, 30),
      'Adriana Alves Costa',
      'Maternal II',
      18,
      ['esc-10'],
      DateTime(2026, 4, 1, 10, 0),
      criterios: {'irmao', 'trabalho'},
      irmao: 'esc-10',
    ),
    i(
      5,
      'Gael Rodrigues Ferreira',
      'Masculino',
      DateTime(2022, 11, 9),
      'Marcia Rodrigues Ferreira',
      'Maternal II',
      6,
      ['esc-10', 'esc-11'],
      DateTime(2026, 4, 3, 16, 25),
      criterios: {'protetiva'},
    ),
    i(
      6,
      'Ana Julia Santos Pereira',
      'Feminino',
      DateTime(2025, 8, 15),
      'Francisca Santos Pereira',
      'Berçário I',
      9,
      ['esc-11'],
      DateTime(2026, 9, 10, 11, 5),
      criterios: {'cadunico', 'trabalho'},
    ),
    i(
      7,
      'Heitor Costa Silva',
      'Masculino',
      DateTime(2025, 5, 2),
      'Antonia Costa Silva',
      'Berçário I',
      20,
      ['esc-11', 'esc-04'],
      DateTime(2026, 8, 21, 15, 48),
    ),
    i(
      8,
      'Julia Lima Oliveira',
      'Feminino',
      DateTime(2023, 12, 1),
      'Ana Paula Lima Oliveira',
      'Maternal I',
      14,
      ['esc-07'],
      DateTime(2026, 10, 28, 20, 11),
      familia: true,
      validada: false,
    ),
    // rua que o OpenStreetMap não localizou: fica sem coordenada no mapa
    InscricaoEspera(
      id: 'le-9',
      protocolo: '202600009',
      nome: 'Gabriel Souza Alves',
      sexo: 'Masculino',
      nascimento: DateTime(2021, 10, 4),
      mae: 'Marcia Souza Alves',
      serie: 'Pré I',
      logradouro: 'Rua Sete de Setembro',
      numero: '88',
      bairro: 'Vila Nova',
      telefone: '(18) 99640-3318',
      solicitadaEm: DateTime(2026, 7, 14, 9, 30),
      escolhas: const [EscolhaEscola(escolaId: 'esc-13')],
    ),
  ];
}

// ── estado ───────────────────────────────────────────────────────────────

class CriteriosNotifier extends Notifier<List<CriterioVaga>> {
  @override
  List<CriterioVaga> build() => criteriosPadrao;

  void salvar(CriterioVaga c) => state = state.any((x) => x.id == c.id)
      ? [for (final x in state) x.id == c.id ? c : x]
      : [...state, c];
}

final criteriosVagaProvider =
    NotifierProvider<CriteriosNotifier, List<CriterioVaga>>(
      CriteriosNotifier.new,
    );

class DataBaseNotifier extends Notifier<List<DataBaseSerie>> {
  @override
  List<DataBaseSerie> build() =>
      dataBasePadrao(ref.read(hojeGestaoProvider).year);

  void salvar(DataBaseSerie d) =>
      state = [for (final x in state) x.serie == d.serie ? d : x];
}

final dataBaseProvider =
    NotifierProvider<DataBaseNotifier, List<DataBaseSerie>>(
      DataBaseNotifier.new,
    );

/// Aviso enviado à família (item 540). Na demonstração fica na fila; no
/// ar, sai por SMS (provedor contratado) e pelo app da família.
class AvisoFamilia {
  const AvisoFamilia({
    required this.inscricaoId,
    required this.telefone,
    required this.texto,
    required this.em,
  });
  final String inscricaoId;
  final String telefone;
  final String texto;
  final DateTime em;
}

/// Saída da compatibilização: quem foi chamado e pra qual turma.
class Chamada {
  const Chamada(this.inscricaoId, this.escolaId, this.turmaId);
  final String inscricaoId;
  final String escolaId;
  final String turmaId;
}

class ListaEsperaNotifier extends Notifier<List<InscricaoEspera>> {
  @override
  List<InscricaoEspera> build() => inscricoesEsperaDemo();

  final avisos = <AvisoFamilia>[];

  void _trocar(InscricaoEspera i) =>
      state = [for (final x in state) x.id == i.id ? i : x];

  InscricaoEspera? de(String id) => state.where((x) => x.id == id).firstOrNull;

  String novoProtocolo() =>
      '2026${(state.length + 1).toString().padLeft(5, '0')}';

  /// Mesma criança já inscrita (nome + nascimento), em qualquer unidade
  /// (item 529).
  InscricaoEspera? jaInscrita(String nome, DateTime nascimento) => state
      .where(
        (x) =>
            x.nome.toLowerCase() == nome.trim().toLowerCase() &&
            x.nascimento == nascimento &&
            x.ativa,
      )
      .firstOrNull;

  /// Série pela data-base (a ficha só oferece a série da idade, item 543).
  String? serieDaIdade(DateTime nascimento) => ref
      .read(dataBaseProvider)
      .where((d) => d.aceita(nascimento))
      .firstOrNull
      ?.serie;

  String? inscrever(InscricaoEspera i) {
    if (jaInscrita(i.nome, i.nascimento) != null) {
      return 'Essa criança já está na lista de espera';
    }
    if (i.escolhas.isEmpty) return 'Indique ao menos uma unidade';
    state = [...state, i];
    return null;
  }

  void validar(String id, bool ok) {
    final i = de(id);
    if (i != null) _trocar(i.copiar(validada: ok));
  }

  void editarCriterios(String id, Set<String> criterios) {
    final i = de(id);
    if (i != null) _trocar(i.copiar(criterios: criterios));
  }

  void anexar(String id, String nome, Uint8List? bytes) {
    final i = de(id);
    if (i == null) return;
    _trocar(i.copiar(documentos: [...i.documentos, (nome, bytes)]));
  }

  void _escolha(
    String id,
    String escolaId,
    EscolhaEscola Function(EscolhaEscola) f,
  ) {
    final i = de(id);
    if (i == null) return;
    _trocar(
      i.copiar(
        escolhas: [
          for (final e in i.escolhas) e.escolaId == escolaId ? f(e) : e,
        ],
      ),
    );
  }

  void desistir(String id, String motivo) {
    final i = de(id);
    if (i == null) return;
    _trocar(
      i.copiar(
        escolhas: [
          for (final e in i.escolhas)
            e.situacao.ativa
                ? e.copiar(situacao: SituacaoEspera.desistente, motivo: motivo)
                : e,
        ],
      ),
    );
  }

  /// Vagas livres por turma da série no ano (capacidade − ocupadas −
  /// chamados provisórios).
  Map<String, int> vagasPorTurma(String serie) {
    final turmas = ref.read(turmasRedeProvider);
    final mats = ref.read(matriculasRedeProvider);
    final ano = ref.read(hojeGestaoProvider).year;
    final provisorios = <String, int>{};
    for (final i in state) {
      for (final e in i.escolhas) {
        if (e.situacao == SituacaoEspera.chamado &&
            e.turmaProvisoriaId != null) {
          provisorios.update(
            e.turmaProvisoriaId!,
            (n) => n + 1,
            ifAbsent: () => 1,
          );
        }
      }
    }
    return {
      for (final t in turmas)
        if (t.anoLetivo == ano &&
            t.autorizada &&
            (t.serie == serie || t.seriesMulti.contains(serie)))
          t.id:
              t.capacidade -
              ocupadasNaTurma(t, mats) -
              (provisorios[t.id] ?? 0),
    };
  }

  /// Compatibilização automática (itens 536 a 540): cruza a fila com as
  /// vagas, põe o chamado na turma de forma provisória, dá prazo pra
  /// família procurar a escola e registra o aviso.
  List<Chamada> compatibilizar({int diasPrazo = 5}) {
    final criterios = ref.read(criteriosVagaProvider);
    final turmas = ref.read(turmasRedeProvider);
    final hoje = ref.read(hojeGestaoProvider);
    final chamadas = <Chamada>[];
    final series = {for (final i in state) i.serie};
    for (final serie in series) {
      final vagas = vagasPorTurma(serie);
      // ordem geral: a mesma da fila (prioridade, pontos, idade, data)
      final candidatos =
          [
            for (final i in state)
              if (i.validada &&
                  i.serie == serie &&
                  i.situacao == SituacaoEspera.aguardando)
                i,
          ]..sort((a, b) {
            final pa = prioridadeDe(a, criterios),
                pb = prioridadeDe(b, criterios);
            if (pa != pb) return pa.compareTo(pb);
            final x = pontos(
              b,
              '',
              criterios,
            ).compareTo(pontos(a, '', criterios));
            if (x != 0) return x;
            final idade = a.nascimento.compareTo(b.nascimento);
            return idade != 0
                ? idade
                : a.solicitadaEm.compareTo(b.solicitadaEm);
          });
      for (final i in candidatos) {
        // a 1ª escola indicada que tem vaga
        for (final e in i.escolhas) {
          final turma = vagas.entries
              .where(
                (v) =>
                    v.value > 0 &&
                    turmaPorId(turmas, v.key)?.escolaId == e.escolaId,
              )
              .firstOrNull;
          if (turma == null) continue;
          vagas[turma.key] = turma.value - 1;
          final prazo = hoje.add(Duration(days: diasPrazo));
          _escolha(
            i.id,
            e.escolaId,
            (x) => x.copiar(
              situacao: SituacaoEspera.chamado,
              turmaProvisoriaId: turma.key,
              chamadoEm: hoje,
              prazo: prazo,
            ),
          );
          final escola = escolaPorId(ref.read(escolasRedeProvider), e.escolaId);
          avisos.add(
            AvisoFamilia(
              inscricaoId: i.id,
              telefone: i.telefone,
              texto:
                  'EducaIN: ${i.nome.split(' ').first} foi chamada(o) para '
                  '${escola?.nome}. Procure a escola até ${prazo.day.toString().padLeft(2, '0')}/'
                  '${prazo.month.toString().padLeft(2, '0')} com os documentos.',
              em: hoje,
            ),
          );
          chamadas.add(Chamada(i.id, e.escolaId, turma.key));
          break;
        }
      }
    }
    return chamadas;
  }

  /// A unidade valida o encaminhamento (vira matrícula) ou devolve com
  /// motivo (itens 534, 535 e 537).
  String? homologar(String id, String escolaId) {
    final i = de(id);
    final e = i?.escolhas.where((x) => x.escolaId == escolaId).firstOrNull;
    if (i == null ||
        e?.turmaProvisoriaId == null ||
        e!.situacao != SituacaoEspera.chamado) {
      return 'Encaminhamento não encontrado';
    }
    final alunos = ref.read(alunosRedeProvider.notifier);
    final id2 = alunos.novoId('al');
    final d = i.nascimento;
    String dd(int x) => x.toString().padLeft(2, '0');
    final aluno = AlunoEscolar(
      id: id2,
      matricula: ref.read(matriculasRedeProvider.notifier).novoNumero(),
      nome: i.nome,
      escolaId: escolaId,
      turmaId: e.turmaProvisoriaId!,
      dataNascimento: '${dd(d.day)}/${dd(d.month)}/${d.year}',
      responsavelNome: i.mae,
      responsavelParentesco: 'Mãe',
      responsavelContato: i.telefone,
      nomeMae: i.mae,
      nomePai: i.pai,
      sexo: i.sexo,
      endereco: '${i.logradouro}, ${i.numero}',
      bairro: i.bairro,
      cep: i.cep,
      frequenciaPercent: 100,
      situacao: SituacaoAluno.regular,
      faltasConsecutivas: 0,
      notasPorDisciplina: const {},
    );
    alunos.salvar(aluno);
    ref
        .read(matriculasRedeProvider.notifier)
        .matricular(
          aluno: aluno,
          tipo: TipoMatricula.nova,
          origem: 'Lista de espera',
        );
    _escolha(
      id,
      escolaId,
      (x) => x.copiar(situacao: SituacaoEspera.matriculado),
    );
    // as outras indicações saem da fila
    final depois = de(id)!;
    _trocar(
      depois.copiar(
        escolhas: [
          for (final x in depois.escolhas)
            x.escolaId == escolaId || !x.situacao.ativa
                ? x
                : x.copiar(
                    situacao: SituacaoEspera.desistente,
                    motivo: 'Matriculado em outra unidade',
                  ),
        ],
      ),
    );
    return null;
  }

  void devolver(String id, String escolaId, String motivo) => _escolha(
    id,
    escolaId,
    (x) => x.copiar(situacao: SituacaoEspera.aguardando, motivo: motivo),
  );
}

final listaEsperaProvider =
    NotifierProvider<ListaEsperaNotifier, List<InscricaoEspera>>(
      ListaEsperaNotifier.new,
    );
