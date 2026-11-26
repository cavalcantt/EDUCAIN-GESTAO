import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'frequencia_gestao.dart';
import 'lotacao_gestao.dart';
import 'modelos_gestao.dart';

// Atribuição de classes/turmas e prontuário funcional (TR do PE 056/2026,
// itens 667 a 714).
//
// Inscrição só de efetivos (perfil do professor) → análise do gestor da
// unidade → o candidato valida ou recorre → a SME (administrador) julga os
// recursos → classificação por unidade e cargo → a unidade atribui as
// classes na ordem → lotação docente automática. A pontuação busca o tempo
// na Ficha 100 (frequência) e os títulos dos certificados homologados. Os
// pesos são os "valores em resolução" que a SME informa; os padrões abaixo
// são de exemplo. Certificados, fichas e recursos de exemplo são fictícios.

class PesosAtribuicao {
  const PesosAtribuicao({
    this.funcaoDia = .001,
    this.cargoAtualDia = .005,
    this.cargoAnteriorDia = .002,
    this.ueDia = .001,
    this.titulos = const {
      TipoFormacao.doutorado: 5,
      TipoFormacao.mestrado: 3,
      TipoFormacao.especializacao: 1,
      TipoFormacao.aperfeicoamento: .5,
      TipoFormacao.extensao: .1,
    },
    this.cargaMinimaCurso = 30,
    this.validadeAnos = 5,
    this.tetoCursos = 1,
  });
  final double funcaoDia;
  final double cargoAtualDia;
  final double cargoAnteriorDia;
  final double ueDia;
  final Map<TipoFormacao, double> titulos;

  /// Curso livre só conta com essa carga mínima, dentro da validade.
  final int cargaMinimaCurso;
  final int validadeAnos;

  /// Teto somado dos cursos de extensão e aperfeiçoamento.
  final double tetoCursos;
}

enum TipoFormacao {
  doutorado('Doutorado'),
  mestrado('Mestrado'),
  especializacao('Especialização (pós lato sensu)'),
  aperfeicoamento('Aperfeiçoamento'),
  extensao('Extensão / curso livre');

  const TipoFormacao(this.rotulo);
  final String rotulo;
}

enum StatusCertificado {
  enviado('Enviado'),
  homologado('Homologado'),
  recusado('Recusado');

  const StatusCertificado(this.rotulo);
  final String rotulo;
}

class Certificado {
  const Certificado({
    required this.id,
    required this.servidorId,
    required this.curso,
    required this.ies,
    required this.cargaHoraria,
    required this.tipo,
    required this.inicio,
    required this.fim,
    this.areaEducacao = true,
    this.anexoNome = '',
    this.anexo,
    this.statusUe = StatusCertificado.enviado,
    this.statusSme = StatusCertificado.enviado,
    this.observacao = '',
    this.homologadoPor,
    this.homologadoEm,
    this.progressao,
  });
  final String id;
  final String servidorId;
  final String curso;
  final String ies;
  final int cargaHoraria;
  final TipoFormacao tipo;
  final DateTime inicio;
  final DateTime fim;
  final bool areaEducacao;
  final String anexoNome;
  final Uint8List? anexo;
  final StatusCertificado statusUe;
  final StatusCertificado statusSme;
  final String observacao;
  final String? homologadoPor;
  final DateTime? homologadoEm;

  /// Usado em progressão funcional (684): tipo, ou nulo.
  final String? progressao;

  Certificado copiar({
    StatusCertificado? statusUe,
    StatusCertificado? statusSme,
    String? observacao,
    String? homologadoPor,
    DateTime? homologadoEm,
    String? progressao,
  }) => Certificado(
    id: id,
    servidorId: servidorId,
    curso: curso,
    ies: ies,
    cargaHoraria: cargaHoraria,
    tipo: tipo,
    inicio: inicio,
    fim: fim,
    areaEducacao: areaEducacao,
    anexoNome: anexoNome,
    anexo: anexo,
    statusUe: statusUe ?? this.statusUe,
    statusSme: statusSme ?? this.statusSme,
    observacao: observacao ?? this.observacao,
    homologadoPor: homologadoPor ?? this.homologadoPor,
    homologadoEm: homologadoEm ?? this.homologadoEm,
    progressao: progressao ?? this.progressao,
  );
}

/// Títulos a partir dos certificados homologados pela SME (681).
double pontosTitulos(
  List<Certificado> certs,
  PesosAtribuicao p,
  DateTime dataBase,
) {
  var maiores = 0.0, cursos = 0.0;
  for (final c in certs) {
    if (c.statusSme != StatusCertificado.homologado || !c.areaEducacao) {
      continue;
    }
    final v = p.titulos[c.tipo] ?? 0;
    if (c.tipo == TipoFormacao.extensao ||
        c.tipo == TipoFormacao.aperfeicoamento) {
      final valido =
          c.cargaHoraria >= p.cargaMinimaCurso &&
          dataBase.difference(c.fim).inDays <= p.validadeAnos * 365;
      if (valido) cursos += v;
    } else {
      maiores += v;
    }
  }
  return maiores + (cursos > p.tetoCursos ? p.tetoCursos : cursos);
}

/// Contagem com 3 casas por parcela e 2 no total (669).
class Pontuacao {
  const Pontuacao({
    required this.diasFuncao,
    required this.diasCargo,
    required this.diasAnterior,
    required this.diasUe,
    required this.titulos,
    required this.pesos,
  });
  final int diasFuncao;
  final int diasCargo;
  final int diasAnterior;
  final int diasUe;
  final double titulos;
  final PesosAtribuicao pesos;

  double _r3(double v) => (v * 1000).roundToDouble() / 1000;
  double get funcao => _r3(diasFuncao * pesos.funcaoDia);
  double get cargo => _r3(diasCargo * pesos.cargoAtualDia);
  double get anterior => _r3(diasAnterior * pesos.cargoAnteriorDia);
  double get ue => _r3(diasUe * pesos.ueDia);
  double get total =>
      ((funcao + cargo + anterior + ue + titulos) * 100).roundToDouble() / 100;
}

/// Tempo da Ficha 100 até a data base (fim do ano anterior) + títulos.
Pontuacao calcularPontuacao(
  EstadoFrequencia f,
  Servidor s,
  List<Certificado> certs,
  PesosAtribuicao p,
  int ano,
) {
  final ant = acumuladoAnterior(f, s, ano);
  final anterior = f.fichas[s.id]?.tempoAnterior['Cargo anterior'] ?? 0;
  return Pontuacao(
    diasFuncao: ant.liquido,
    diasCargo: ant.liquido,
    diasAnterior: anterior,
    diasUe: ant.ue,
    titulos: pontosTitulos(
      [
        for (final c in certs)
          if (c.servidorId == s.id) c,
      ],
      p,
      DateTime(ano),
    ),
    pesos: p,
  );
}

enum StatusInscricao {
  inscrito('Inscrito'),
  analisada('Pontuação analisada pela unidade'),
  validada('Validada pelo candidato'),
  recurso('Em recurso'),
  deferido('Recurso deferido'),
  indeferido('Recurso indeferido');

  const StatusInscricao(this.rotulo);
  final String rotulo;
}

class Inscricao {
  const Inscricao({
    required this.id,
    required this.ano,
    required this.servidorId,
    required this.escolaId,
    required this.cargo,
    required this.em,
    this.status = StatusInscricao.inscrito,
    this.ajusteUe = 0,
    this.recurso = '',
    this.respostaRecurso = '',
  });
  final String id;
  final int ano;
  final String servidorId;
  final String escolaId;
  final String cargo;
  final DateTime em;
  final StatusInscricao status;

  /// Ajuste em pontos concedido no recurso deferido.
  final double ajusteUe;
  final String recurso;
  final String respostaRecurso;

  Inscricao copiar({
    StatusInscricao? status,
    double? ajusteUe,
    String? recurso,
    String? respostaRecurso,
  }) => Inscricao(
    id: id,
    ano: ano,
    servidorId: servidorId,
    escolaId: escolaId,
    cargo: cargo,
    em: em,
    status: status ?? this.status,
    ajusteUe: ajusteUe ?? this.ajusteUe,
    recurso: recurso ?? this.recurso,
    respostaRecurso: respostaRecurso ?? this.respostaRecurso,
  );
}

enum TipoVaga {
  efetivos('Atribuição de efetivos'),
  contratados('Contratados'),
  ingressantes('Ingressantes');

  const TipoVaga(this.rotulo);
  final String rotulo;
}

class VagaClasse {
  const VagaClasse({
    required this.id,
    required this.ano,
    required this.escolaId,
    required this.turmaId,
    required this.tipo,
    this.atribuidaA,
    this.atribuidaEm,
  });
  final String id;
  final int ano;
  final String escolaId;
  final String turmaId;
  final TipoVaga tipo;
  final String? atribuidaA;
  final DateTime? atribuidaEm;
}

/// Dados do prontuário funcional que não estão no cadastro do professor
/// (680, 688, 689).
class FichaFuncional {
  const FichaFuncional({
    this.estadoCivil = '',
    this.deficiencia = 'Nenhuma',
    this.tipoContrato = '',
    this.empresa = '',
    this.rg = '',
    this.nacionalidade = 'Brasileira',
    this.municipioNascimento = '',
    this.nis = '',
    this.experiencia = '',
    this.endereco = '',
    this.contato = '',
    this.horario = '',
    this.escolaridade = '',
    this.especializacao = '',
    this.graduacoes = 1,
    this.disciplinas = '',
    this.sede = '',
    this.motivoBaixa = '',
    this.documentos = const [],
  });
  final String estadoCivil;
  final String deficiencia;
  final String tipoContrato;
  final String empresa;
  final String rg;
  final String nacionalidade;
  final String municipioNascimento;
  final String nis;
  final String experiencia;
  final String endereco;
  final String contato;
  final String horario;
  final String escolaridade;
  final String especializacao;
  final int graduacoes;
  final String disciplinas;
  final String sede;
  final String motivoBaixa;
  final List<(String, DateTime, Uint8List?)> documentos;

  Map<String, String> get campos => {
    'Estado civil': estadoCivil,
    'Deficiência': deficiencia,
    'Tipo de contrato': tipoContrato,
    'Empresa (terceirizada)': empresa,
    'RG': rg,
    'Nacionalidade': nacionalidade,
    'Município de nascimento': municipioNascimento,
    'NIS': nis,
    'Experiência profissional': experiencia,
    'Endereço': endereco,
    'Contato': contato,
    'Tabela de horário': horario,
    'Grau de escolaridade': escolaridade,
    'Especialização': especializacao,
    'Graduações': '$graduacoes',
    'Disciplinas habilitadas': disciplinas,
    'Sede do cargo': sede,
    'Motivo de baixa': motivoBaixa,
  };

  FichaFuncional comCampos(
    Map<String, String> m, {
    List<(String, DateTime, Uint8List?)>? documentos,
  }) => FichaFuncional(
    estadoCivil: m['Estado civil'] ?? estadoCivil,
    deficiencia: m['Deficiência'] ?? deficiencia,
    tipoContrato: m['Tipo de contrato'] ?? tipoContrato,
    empresa: m['Empresa (terceirizada)'] ?? empresa,
    rg: m['RG'] ?? rg,
    nacionalidade: m['Nacionalidade'] ?? nacionalidade,
    municipioNascimento: m['Município de nascimento'] ?? municipioNascimento,
    nis: m['NIS'] ?? nis,
    experiencia: m['Experiência profissional'] ?? experiencia,
    endereco: m['Endereço'] ?? endereco,
    contato: m['Contato'] ?? contato,
    horario: m['Tabela de horário'] ?? horario,
    escolaridade: m['Grau de escolaridade'] ?? escolaridade,
    especializacao: m['Especialização'] ?? especializacao,
    graduacoes: int.tryParse(m['Graduações'] ?? '') ?? graduacoes,
    disciplinas: m['Disciplinas habilitadas'] ?? disciplinas,
    sede: m['Sede do cargo'] ?? sede,
    motivoBaixa: m['Motivo de baixa'] ?? motivoBaixa,
    documentos: documentos ?? this.documentos,
  );
}

class EstadoAtribuicao {
  const EstadoAtribuicao({
    this.inscricoes = const [],
    this.vagas = const [],
    this.certificados = const [],
    this.fichas = const {},
    this.pesos = const PesosAtribuicao(),
    this.inscricoesAbertas = true,
    this.recursosAbertos = true,
  });
  final List<Inscricao> inscricoes;
  final List<VagaClasse> vagas;
  final List<Certificado> certificados;
  final Map<String, FichaFuncional> fichas;
  final PesosAtribuicao pesos;
  final bool inscricoesAbertas;
  final bool recursosAbertos;

  EstadoAtribuicao copiar({
    List<Inscricao>? inscricoes,
    List<VagaClasse>? vagas,
    List<Certificado>? certificados,
    Map<String, FichaFuncional>? fichas,
    bool? inscricoesAbertas,
    bool? recursosAbertos,
  }) => EstadoAtribuicao(
    inscricoes: inscricoes ?? this.inscricoes,
    vagas: vagas ?? this.vagas,
    certificados: certificados ?? this.certificados,
    fichas: fichas ?? this.fichas,
    pesos: pesos,
    inscricoesAbertas: inscricoesAbertas ?? this.inscricoesAbertas,
    recursosAbertos: recursosAbertos ?? this.recursosAbertos,
  );
}

EstadoAtribuicao atribuicaoDemo(int ano) => EstadoAtribuicao(
  certificados: [
    Certificado(
      id: 'cert-1',
      servidorId: 'sv-prof-01',
      curso: 'Alfabetização e Letramento',
      ies: 'Instituição de exemplo',
      cargaHoraria: 360,
      tipo: TipoFormacao.especializacao,
      inicio: DateTime(2016, 3),
      fim: DateTime(2017, 6),
      anexoNome: 'especializacao.pdf',
      statusUe: StatusCertificado.homologado,
      statusSme: StatusCertificado.homologado,
      homologadoPor: 'Equipe da Secretaria',
      homologadoEm: DateTime(ano - 1, 8, 10, 14, 20),
    ),
    Certificado(
      id: 'cert-2',
      servidorId: 'sv-prof-01',
      curso: 'Educação inclusiva na sala comum',
      ies: 'Instituição de exemplo',
      cargaHoraria: 40,
      tipo: TipoFormacao.extensao,
      inicio: DateTime(ano - 1, 3),
      fim: DateTime(ano - 1, 5),
      anexoNome: 'inclusiva.pdf',
      statusUe: StatusCertificado.homologado,
    ),
  ],
  inscricoes: [
    Inscricao(
      id: 'ins-1',
      ano: ano,
      servidorId: 'sv-prof-01',
      escolaId: 'esc-01',
      cargo: 'PEB — Professor(a) de Educação Básica',
      em: DateTime(ano, 10, 6),
      status: StatusInscricao.analisada,
    ),
  ],
);

// ── estado ───────────────────────────────────────────────────────────────

class AtribuicaoNotifier extends Notifier<EstadoAtribuicao> {
  @override
  EstadoAtribuicao build() => atribuicaoDemo(ref.read(hojeGestaoProvider).year);

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);
  DateTime get _agora => DateTime.now();
  var _seq = 0;
  String _id(String p) => '$p-${_agora.microsecondsSinceEpoch}-${_seq++}';

  Servidor? _servidorDoUsuario() {
    final pid = _u.professorId;
    if (pid == null) return null;
    return ref
        .read(frequenciaProvider)
        .servidores
        .where((s) => s.professorId == pid)
        .firstOrNull;
  }

  Pontuacao pontuacao(Inscricao i) {
    final f = ref.read(frequenciaProvider);
    final s = f.servidor(i.servidorId)!;
    return calcularPontuacao(f, s, state.certificados, state.pesos, i.ano);
  }

  double total(Inscricao i) =>
      ((pontuacao(i).total + i.ajusteUe) * 100).roundToDouble() / 100;

  // inscrição e análise (667 a 672)
  String? inscrever(int ano) {
    if (!state.inscricoesAbertas) return 'Inscrições encerradas';
    final s = _servidorDoUsuario();
    if (s == null) return 'Só o professor inscreve-se pelo próprio perfil';
    if (!s.vinculo.efetivo) {
      return 'Só profissionais efetivos podem se inscrever';
    }
    if (state.inscricoes.any((i) => i.servidorId == s.id && i.ano == ano)) {
      return 'Você já está inscrito(a) em $ano';
    }
    state = state.copiar(
      inscricoes: [
        ...state.inscricoes,
        Inscricao(
          id: _id('ins'),
          ano: ano,
          servidorId: s.id,
          escolaId: s.escolaId,
          cargo: s.cargo,
          em: _agora,
        ),
      ],
    );
    return null;
  }

  String? _trocar(String id, Inscricao Function(Inscricao) f) {
    state = state.copiar(
      inscricoes: [for (final i in state.inscricoes) i.id == id ? f(i) : i],
    );
    return null;
  }

  String? analisar(String id) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (_u.daRede || _u.ehProfessor || _u.escolaId != i.escolaId) {
      return 'Só o gestor da unidade analisa';
    }
    if (i.status != StatusInscricao.inscrito) return 'Inscrição já analisada';
    return _trocar(id, (x) => x.copiar(status: StatusInscricao.analisada));
  }

  String? validarPontuacao(String id) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (_servidorDoUsuario()?.id != i.servidorId) {
      return 'Só o próprio candidato valida';
    }
    if (i.status != StatusInscricao.analisada) {
      return 'A unidade ainda não analisou';
    }
    return _trocar(id, (x) => x.copiar(status: StatusInscricao.validada));
  }

  String? recorrer(String id, String texto) {
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (_servidorDoUsuario()?.id != i.servidorId) {
      return 'Só o próprio candidato recorre';
    }
    if (!state.recursosAbertos) return 'Período de recurso encerrado';
    if (i.status != StatusInscricao.analisada) {
      return 'Recurso só depois da análise e antes de validar';
    }
    if (texto.trim().isEmpty) return 'Descreva o recurso';
    return _trocar(
      id,
      (x) => x.copiar(status: StatusInscricao.recurso, recurso: texto.trim()),
    );
  }

  /// Só o administrador julga recursos (671).
  String? julgar(
    String id,
    bool deferir,
    String observacao, {
    double ajuste = 0,
  }) {
    if (!_u.secretarioEducacao) {
      return 'Só o administrador da SME julga recursos';
    }
    final i = state.inscricoes.firstWhere((x) => x.id == id);
    if (i.status != StatusInscricao.recurso) {
      return 'Inscrição sem recurso pendente';
    }
    if (observacao.trim().isEmpty) return 'Informe a observação';
    return _trocar(
      id,
      (x) => x.copiar(
        status: deferir ? StatusInscricao.deferido : StatusInscricao.indeferido,
        respostaRecurso: observacao.trim(),
        ajusteUe: deferir ? ajuste : 0,
      ),
    );
  }

  void periodos({bool? inscricoes, bool? recursos}) => state = state.copiar(
    inscricoesAbertas: inscricoes,
    recursosAbertos: recursos,
  );

  /// Classificação da unidade por cargo (670): pontos, depois tempo no cargo.
  List<Inscricao> classificacao(String escolaId, int ano, {String? cargo}) {
    final l = [
      for (final i in state.inscricoes)
        if (i.escolaId == escolaId &&
            i.ano == ano &&
            (cargo == null || i.cargo == cargo) &&
            i.status != StatusInscricao.inscrito &&
            i.status != StatusInscricao.recurso)
          i,
    ];
    l.sort((a, b) {
      final t = total(b).compareTo(total(a));
      return t != 0
          ? t
          : pontuacao(b).diasCargo.compareTo(pontuacao(a).diasCargo);
    });
    return l;
  }

  // classes disponíveis e atribuição (673, 675 a 679)
  String? abrirVaga(String escolaId, String turmaId, TipoVaga tipo, int ano) {
    if (state.vagas.any(
      (v) => v.turmaId == turmaId && v.ano == ano && v.atribuidaA == null,
    )) {
      return 'Classe já cadastrada como vaga';
    }
    state = state.copiar(
      vagas: [
        ...state.vagas,
        VagaClasse(
          id: _id('vg'),
          ano: ano,
          escolaId: escolaId,
          turmaId: turmaId,
          tipo: tipo,
        ),
      ],
    );
    return null;
  }

  /// Efetivos só na ordem da classificação; gera a lotação na turma.
  String? atribuir(String vagaId, String servidorId) {
    final v = state.vagas.firstWhere((x) => x.id == vagaId);
    if (v.atribuidaA != null) return 'Classe já atribuída';
    if (!_u.daRede && _u.escolaId != v.escolaId) {
      return 'Só a unidade da classe atribui';
    }
    final f = ref.read(frequenciaProvider);
    final s = f.servidor(servidorId);
    if (s == null) return 'Profissional não encontrado';
    if (v.tipo == TipoVaga.efetivos) {
      final ja = {
        for (final x in state.vagas)
          if (x.atribuidaA != null && x.ano == v.ano) x.atribuidaA,
      };
      final fila = [
        for (final i in classificacao(v.escolaId, v.ano))
          if (!ja.contains(i.servidorId)) i,
      ];
      if (fila.isEmpty) return 'Não há inscritos classificados';
      if (fila.first.servidorId != servidorId) {
        return 'Pela classificação, a vez é de ${f.servidor(fila.first.servidorId)?.nome}';
      }
    } else if (v.tipo == TipoVaga.contratados &&
        s.vinculo != Vinculo.contratado) {
      return 'Vaga reservada a contratados';
    }
    state = state.copiar(
      vagas: [
        for (final x in state.vagas)
          x.id == vagaId
              ? VagaClasse(
                  id: x.id,
                  ano: x.ano,
                  escolaId: x.escolaId,
                  turmaId: x.turmaId,
                  tipo: x.tipo,
                  atribuidaA: servidorId,
                  atribuidaEm: _agora,
                )
              : x,
      ],
    );
    ref.read(turmasRedeProvider.notifier).definirRegente(v.turmaId, s.nome);
    final turma = ref
        .read(turmasRedeProvider)
        .firstWhere((t) => t.id == v.turmaId);
    ref
        .read(lotacaoProvider.notifier)
        .incluir(
          v.turmaId,
          s.id,
          disciplina: turma.etapa == Etapa.anosFinais
              ? 'Língua Portuguesa'
              : 'Polivalente (anos iniciais)',
          funcao: 'Regente',
          periodo: turma.turno,
          inicio: _agora,
          origem: 'Atribuição',
        );
    return null;
  }

  // certificados (681 a 687)
  String? enviarCertificado(Certificado c) {
    if (c.curso.trim().isEmpty || c.ies.trim().isEmpty || c.cargaHoraria <= 0) {
      return 'Informe curso, instituição e carga horária';
    }
    if (c.fim.isBefore(c.inicio)) return 'Fim antes do início';
    state = state.copiar(certificados: [...state.certificados, c]);
    return null;
  }

  String? decidirCertificado(
    String id,
    bool homologar, {
    String observacao = '',
    String? progressao,
  }) {
    final c = state.certificados.firstWhere((x) => x.id == id);
    if (!homologar && observacao.trim().isEmpty) {
      return 'Informe o motivo da recusa';
    }
    final st = homologar
        ? StatusCertificado.homologado
        : StatusCertificado.recusado;
    final novo = _u.daRede
        ? c.copiar(
            statusSme: st,
            observacao: observacao,
            homologadoPor: _u.nome,
            homologadoEm: _agora,
            progressao: progressao,
          )
        : c.copiar(statusUe: st, observacao: observacao);
    if (_u.daRede && c.statusUe != StatusCertificado.homologado && homologar) {
      return 'A unidade escolar ainda não validou';
    }
    state = state.copiar(
      certificados: [for (final x in state.certificados) x.id == id ? novo : x],
    );
    return null;
  }

  // prontuário funcional (680, 688, 689)
  void salvarFicha(String servidorId, FichaFuncional f) =>
      state = state.copiar(fichas: {...state.fichas, servidorId: f});
}

final atribuicaoProvider =
    NotifierProvider<AtribuicaoNotifier, EstadoAtribuicao>(
      AtribuicaoNotifier.new,
    );
