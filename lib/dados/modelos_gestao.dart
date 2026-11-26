// Modelos do EducaIN (gestão da rede municipal de ensino).

import 'dart:typed_data';

enum SituacaoAluno {
  regular,
  riscoEvasao, // frequência abaixo de 75%
  aee, // Atendimento Educacional Especializado
}

enum PrioridadeSolicitacao {
  baixa('Baixa'),
  media('Média'),
  alta('Alta'),
  urgente('Urgente');

  const PrioridadeSolicitacao(this.rotulo);
  final String rotulo;
}

/// Caminho da solicitação: a escola envia, a Secretaria analisa e libera a
/// verba (ou devolve/recusa), a escola executa e conclui.
enum StatusSolicitacao {
  enviada('Enviada'),
  emAnalise('Em análise'),
  ajustes('Devolvida pra ajustes'),
  aprovada('Verba liberada'),
  emExecucao('Em execução'),
  concluida('Concluída'),
  recusada('Recusada');

  const StatusSolicitacao(this.rotulo);
  final String rotulo;

  /// Esperando a Secretaria decidir.
  bool get pendenteSecretaria => this == enviada || this == emAnalise;

  /// Ainda não terminou (nem foi recusada).
  bool get emAberto => this != concluida && this != recusada;
}

/// O que a escola está pedindo.
enum CategoriaSolicitacao {
  manutencao(
    'Manutenção predial',
    'Ex.: telhado, parte elétrica, hidráulica, pintura',
  ),
  limpeza(
    'Limpeza e higienização',
    'Ex.: limpeza de caixa d\'água, dedetização, desratização',
  ),
  terceiros(
    'Serviço de terceiros',
    'Ex.: poda de árvores, conserto de geladeira, ar-condicionado',
  ),
  compra(
    'Compra de material ou equipamento',
    'Ex.: material de limpeza, ventiladores, mobiliário',
  ),
  outro('Outro pedido', 'Descreva o que a unidade precisa');

  const CategoriaSolicitacao(this.rotulo, this.exemplo);
  final String rotulo;
  final String exemplo;
}

enum TipoNotificacaoGestao {
  alertaEvasao,
  censoEscolar,
  fechamentoBimestre,
  manutencao,
  geral,
}

/// Tipo da unidade: EMEB (Escola Municipal de Educação Básica) ou creche.
enum TipoUnidade {
  emeb('EMEB'),
  creche('Creche');

  const TipoUnidade(this.rotulo);
  final String rotulo;
}

/// Etapas e modalidades da educação básica (como no Censo Escolar).
enum Etapa {
  creche('Creche (0 a 3 anos)', 'Creche'),
  preEscola('Pré-escola (4 e 5 anos)', 'Pré-escola'),
  anosIniciais('Ensino Fundamental — anos iniciais', 'Anos iniciais'),
  anosFinais('Ensino Fundamental — anos finais', 'Anos finais'),
  eja('Educação de Jovens e Adultos', 'EJA');

  const Etapa(this.nome, this.curto);
  final String nome;
  final String curto;

  bool get infantil => this == creche || this == preEscola;
}

/// Uma unidade da rede municipal. As matrículas vêm do Censo Escolar; os
/// indicadores marcados como exemplo servem só pra demonstrar o sistema.
class EscolaMunicipal {
  const EscolaMunicipal({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.codigoInep,
    required this.diretor,
    required this.bairro,
    required this.endereco,
    required this.matriculasPorEtapa,
    required this.capacidade,
    required this.qtdTurmas,
    required this.frequenciaMensal,
    required this.professores,
    required this.professoresNecessarios,
    required this.alunosAee,
    required this.alunosBolsaFamilia,
    required this.presencaInformada,
    required this.refeicoesDia,
    required this.alunosTransportados,
    required this.saldoPdde,
    required this.censoConferido,
    this.aprovacao,
    this.reprovacao,
    this.abandono,
    this.distorcaoIdadeSerie,
    this.mediaNotas,
    this.idebAnosIniciais,
    this.metaAnosIniciais,
    this.idebAnosFinais,
    this.metaAnosFinais,
    this.transferidosEntrada = 0,
    this.transferidosSaida = 0,
    this.indicadoresPendentes = false,
    this.telefone = '',
    this.email = '',
    this.zonaRural = false,
    this.infraestrutura = const {},
    this.cnpj = '',
    this.cep = '',
    this.viceDiretor = '',
    this.coordenador = '',
    this.secretarioEscolar = '',
    this.turnos = const {},
    this.atoCriacao = '',
    this.localizacaoDiferenciada = LocalizacaoDiferenciada.nenhuma,
    this.latitude,
    this.longitude,
  });

  /// CNPJ da unidade executora (APM/Caixa Escolar), que recebe o PDDE.
  final String cnpj;
  final String cep;
  final String viceDiretor;
  final String coordenador;
  final String secretarioEscolar;

  /// Manhã, Tarde, Integral, Noite.
  final Set<String> turnos;

  /// Decreto ou resolução de criação/autorização de funcionamento.
  final String atoCriacao;
  final LocalizacaoDiferenciada localizacaoDiferenciada;

  final String telefone;
  final String email;
  final bool zonaRural;

  /// Coordinates of the school's confirmed location, never a city centroid.
  final double? latitude;
  final double? longitude;

  /// Itens de infraestrutura que a unidade tem (Censo Escolar).
  final Set<ItemInfra> infraestrutura;

  /// Itens que fazem sentido pra unidade (creche não precisa de quadra nem
  /// laboratório; escola só de fundamental não precisa de parque infantil).
  List<ItemInfra> get infraEsperada => [
    for (final i in ItemInfra.values)
      if (!(tipo == TipoUnidade.creche &&
              (i == ItemInfra.quadra || i == ItemInfra.informatica)) &&
          !(!matriculasPorEtapa.keys.any((e) => e.infantil) &&
              i == ItemInfra.parque))
        i,
  ];

  List<ItemInfra> get infraFaltando => [
    for (final i in infraEsperada)
      if (!infraestrutura.contains(i)) i,
  ];

  /// 0 a 1: quanto da infraestrutura esperada a unidade tem.
  double get infraAtendida => 1 - infraFaltando.length / infraEsperada.length;

  /// Unidade recém-cadastrada: ainda sem frequência, rendimento etc.
  final bool indicadoresPendentes;

  /// Cópia com os dados de cadastro trocados (os indicadores ficam).
  EscolaMunicipal copiarCadastro({
    String? nome,
    TipoUnidade? tipo,
    String? codigoInep,
    String? diretor,
    String? bairro,
    String? endereco,
    Map<Etapa, int>? matriculasPorEtapa,
    int? capacidade,
    int? qtdTurmas,
    String? telefone,
    String? email,
    bool? zonaRural,
    Set<ItemInfra>? infraestrutura,
    String? cnpj,
    String? cep,
    String? viceDiretor,
    String? coordenador,
    String? secretarioEscolar,
    Set<String>? turnos,
    String? atoCriacao,
    LocalizacaoDiferenciada? localizacaoDiferenciada,
    double? latitude,
    double? longitude,
    bool limparCoordenadas = false,
  }) => EscolaMunicipal(
    id: id,
    nome: nome ?? this.nome,
    tipo: tipo ?? this.tipo,
    codigoInep: codigoInep ?? this.codigoInep,
    diretor: diretor ?? this.diretor,
    bairro: bairro ?? this.bairro,
    endereco: endereco ?? this.endereco,
    matriculasPorEtapa: matriculasPorEtapa ?? this.matriculasPorEtapa,
    capacidade: capacidade ?? this.capacidade,
    qtdTurmas: qtdTurmas ?? this.qtdTurmas,
    frequenciaMensal: frequenciaMensal,
    professores: professores,
    professoresNecessarios: professoresNecessarios,
    alunosAee: alunosAee,
    alunosBolsaFamilia: alunosBolsaFamilia,
    presencaInformada: presencaInformada,
    refeicoesDia: refeicoesDia,
    alunosTransportados: alunosTransportados,
    saldoPdde: saldoPdde,
    censoConferido: censoConferido,
    aprovacao: aprovacao,
    reprovacao: reprovacao,
    abandono: abandono,
    distorcaoIdadeSerie: distorcaoIdadeSerie,
    mediaNotas: mediaNotas,
    idebAnosIniciais: idebAnosIniciais,
    metaAnosIniciais: metaAnosIniciais,
    idebAnosFinais: idebAnosFinais,
    metaAnosFinais: metaAnosFinais,
    transferidosEntrada: transferidosEntrada,
    transferidosSaida: transferidosSaida,
    indicadoresPendentes: indicadoresPendentes,
    telefone: telefone ?? this.telefone,
    email: email ?? this.email,
    zonaRural: zonaRural ?? this.zonaRural,
    infraestrutura: infraestrutura ?? this.infraestrutura,
    cnpj: cnpj ?? this.cnpj,
    cep: cep ?? this.cep,
    viceDiretor: viceDiretor ?? this.viceDiretor,
    coordenador: coordenador ?? this.coordenador,
    secretarioEscolar: secretarioEscolar ?? this.secretarioEscolar,
    turnos: turnos ?? this.turnos,
    atoCriacao: atoCriacao ?? this.atoCriacao,
    localizacaoDiferenciada:
        localizacaoDiferenciada ?? this.localizacaoDiferenciada,
    latitude: limparCoordenadas ? null : latitude ?? this.latitude,
    longitude: limparCoordenadas ? null : longitude ?? this.longitude,
  );

  final String id;
  final String nome;
  final TipoUnidade tipo;

  /// Código da escola no Inep (exemplo: ainda não conferido).
  final String codigoInep;
  final String diretor;
  final String bairro;
  final String endereco;

  /// Matrículas do Censo Escolar 2025, divididas por etapa.
  final Map<Etapa, int> matriculasPorEtapa;
  final int capacidade;
  final int qtdTurmas;

  /// Frequência média de fevereiro a outubro (em %).
  final List<double> frequenciaMensal;
  final int professores;
  final int professoresNecessarios;
  final int alunosAee;
  final int alunosBolsaFamilia;

  /// % dos beneficiários do Bolsa Família com frequência informada no
  /// Sistema Presença no bimestre.
  final double presencaInformada;

  /// Alimentação escolar (PNAE): refeições servidas por dia.
  final int refeicoesDia;

  /// Transporte escolar (PNATE / municipal).
  final int alunosTransportados;

  /// Saldo do PDDE (Programa Dinheiro Direto na Escola), em R$.
  final double saldoPdde;

  /// % dos registros da escola já conferidos pro Educacenso.
  final double censoConferido;

  // Rendimento (só ensino fundamental e EJA: educação infantil não reprova).
  final double? aprovacao;
  final double? reprovacao;
  final double? abandono;
  final double? distorcaoIdadeSerie;
  final double? mediaNotas;
  final double? idebAnosIniciais;
  final double? metaAnosIniciais;
  final double? idebAnosFinais;
  final double? metaAnosFinais;

  final int transferidosEntrada;
  final int transferidosSaida;

  int get qtdAlunos => matriculasPorEtapa.values.fold(0, (s, n) => s + n);

  /// Frequência do mês mais recente.
  double get frequenciaMedia => frequenciaMensal.last;

  double get ocupacao => capacidade == 0 ? 0 : qtdAlunos / capacidade;

  int get alunosPorTurma =>
      qtdTurmas == 0 ? 0 : (qtdAlunos / qtdTurmas).round();

  bool get atendeFundamental => matriculasPorEtapa.keys.any((e) => !e.infantil);

  List<Etapa> get etapas => [
    for (final e in Etapa.values)
      if ((matriculasPorEtapa[e] ?? 0) > 0) e,
  ];

  /// Nome sem o prefixo do tipo (pro cartão ficar curto).
  String get nomeCurto => nome
      .replaceFirst(RegExp(r'^(EMEB|Creche)\s+'), '')
      .replaceFirst(RegExp(r'^(Dr\.|Prof\.ª|Prof\.)\s+'), '');
}

class TurmaEscolar {
  const TurmaEscolar({
    required this.id,
    required this.escolaId,
    required this.nome,
    required this.etapa,
    required this.turno,
    required this.professorRegente,
    required this.qtdAlunos,
    required this.capacidade,
    required this.frequenciaMedia,
    this.mediaNotas,
    this.anoLetivo = 2026,
    this.dependenciaId = '',
    this.horaEntrada = '',
    this.horaSaida = '',
    this.inicio,
    this.fim,
    this.semestral = false,
    this.multisseriada = false,
    this.seriesMulti = const {},
    this.autorizada = true,
    this.definitiva = true,
    this.codigoCadastro = '',
  });

  /// Ano letivo da turma (a coleta do ano seguinte convive com a atual).
  final int anoLetivo;

  /// Sala (dependência física) onde a turma tem aula.
  final String dependenciaId;

  /// Horário de atendimento, HH:MM.
  final String horaEntrada;
  final String horaSaida;
  final DateTime? inicio;
  final DateTime? fim;
  final bool semestral;

  /// Turma com mais de uma série na mesma sala (itens 454 e 499).
  final bool multisseriada;
  final Set<String> seriesMulti;

  /// "Autorizar turma" (itens 473 e 495): só turma autorizada recebe
  /// matrícula e lotação de professor.
  final bool autorizada;

  /// Lista definitiva (período ativo) × provisória (em formação).
  final bool definitiva;

  /// Número da turma no cadastro de alunos da SED.
  final String codigoCadastro;

  /// Série/ano tirado do nome ("5º ano A" → "5º ano").
  String get serie {
    final p = nome.trim().split(RegExp(r'\s+'));
    return p.length > 1 && p.last.length <= 2
        ? p.sublist(0, p.length - 1).join(' ')
        : nome;
  }

  TurmaEscolar copiar({
    String? nome,
    Etapa? etapa,
    String? turno,
    String? professorRegente,
    int? qtdAlunos,
    int? capacidade,
    int? anoLetivo,
    String? dependenciaId,
    String? horaEntrada,
    String? horaSaida,
    DateTime? inicio,
    DateTime? fim,
    bool? semestral,
    bool? multisseriada,
    Set<String>? seriesMulti,
    bool? autorizada,
    bool? definitiva,
    String? codigoCadastro,
  }) => TurmaEscolar(
    id: id,
    escolaId: escolaId,
    nome: nome ?? this.nome,
    etapa: etapa ?? this.etapa,
    turno: turno ?? this.turno,
    professorRegente: professorRegente ?? this.professorRegente,
    qtdAlunos: qtdAlunos ?? this.qtdAlunos,
    capacidade: capacidade ?? this.capacidade,
    frequenciaMedia: frequenciaMedia,
    mediaNotas: mediaNotas,
    anoLetivo: anoLetivo ?? this.anoLetivo,
    dependenciaId: dependenciaId ?? this.dependenciaId,
    horaEntrada: horaEntrada ?? this.horaEntrada,
    horaSaida: horaSaida ?? this.horaSaida,
    inicio: inicio ?? this.inicio,
    fim: fim ?? this.fim,
    semestral: semestral ?? this.semestral,
    multisseriada: multisseriada ?? this.multisseriada,
    seriesMulti: seriesMulti ?? this.seriesMulti,
    autorizada: autorizada ?? this.autorizada,
    definitiva: definitiva ?? this.definitiva,
    codigoCadastro: codigoCadastro ?? this.codigoCadastro,
  );

  final String id;
  final String escolaId;
  final String nome; // ex: "5º ano A"
  final Etapa etapa;
  final String turno; // Manhã, Tarde, Integral, Noite
  final String professorRegente;
  final int qtdAlunos;
  final int capacidade;
  final double frequenciaMedia;
  final double? mediaNotas;
}

class AlunoEscolar {
  const AlunoEscolar({
    required this.id,
    required this.matricula,
    required this.nome,
    required this.escolaId,
    required this.turmaId,
    required this.dataNascimento,
    required this.responsavelNome,
    required this.responsavelContato,
    required this.frequenciaPercent,
    required this.situacao,
    required this.faltasConsecutivas,
    required this.notasPorDisciplina,
    this.temAee = false,
    this.descricaoAee,
    this.bolsaFamilia = false,
    this.sexo = '',
    this.corRaca = 'Não declarada',
    this.cpf = '',
    this.nis = '',
    this.endereco = '',
    this.usaTransporte = false,
    this.restricaoAlimentar = '',
    this.autorizadosBuscar = '',
    this.nomeSocial = '',
    this.nacionalidade = 'Brasileira',
    this.naturalidade = '',
    this.rg = '',
    this.certidaoNascimento = '',
    this.cartaoSus = '',
    this.ra = '',
    this.nomeMae = '',
    this.nomePai = '',
    this.responsavelParentesco = '',
    this.responsavelCpf = '',
    this.responsavelEmail = '',
    this.contatoEmergencia = '',
    this.cep = '',
    this.bairro = '',
    this.zonaRural = false,
    this.deficiencias = const {},
    this.temLaudo = false,
    this.medicamentos = '',
    this.vacinacaoEmDia = true,
    this.autorizaImagem = false,
  });

  /// Nome pelo qual a pessoa quer ser chamada (Decreto 8.727/2016).
  final String nomeSocial;
  final String nacionalidade;

  /// Município/UF de nascimento.
  final String naturalidade;
  final String rg;

  /// Matrícula da certidão de nascimento (32 dígitos).
  final String certidaoNascimento;

  /// Cartão Nacional de Saúde (CNS).
  final String cartaoSus;

  /// Registro do Aluno na Secretaria Escolar Digital (SED) do estado.
  final String ra;
  final String nomeMae;
  final String nomePai;
  final String responsavelParentesco;
  final String responsavelCpf;
  final String responsavelEmail;

  /// Outra pessoa pra avisar se o responsável não atender.
  final String contatoEmergencia;
  final String cep;
  final String bairro;
  final bool zonaRural;

  /// Público da educação especial, como no Educacenso.
  final Set<Deficiencia> deficiencias;
  final bool temLaudo;

  /// Remédios de uso contínuo (e horário, se for na escola).
  final String medicamentos;
  final bool vacinacaoEmDia;

  /// Autorização de uso de imagem (LGPD).
  final bool autorizaImagem;

  /// Endereço numa linha só (rua — bairro — CEP).
  String get enderecoCompleto => [
    if (endereco.isNotEmpty) endereco,
    if (bairro.isNotEmpty) bairro,
    if (cep.isNotEmpty) 'CEP $cep',
  ].join(' — ');

  /// Cópia em outra escola/turma (transferência, remanejamento).
  AlunoEscolar enturmar({
    required String escolaId,
    required String turmaId,
    String? matricula,
  }) => AlunoEscolar(
    id: id,
    matricula: matricula ?? this.matricula,
    nome: nome,
    escolaId: escolaId,
    turmaId: turmaId,
    dataNascimento: dataNascimento,
    responsavelNome: responsavelNome,
    responsavelContato: responsavelContato,
    frequenciaPercent: frequenciaPercent,
    situacao: situacao,
    faltasConsecutivas: faltasConsecutivas,
    notasPorDisciplina: notasPorDisciplina,
    temAee: temAee,
    descricaoAee: descricaoAee,
    bolsaFamilia: bolsaFamilia,
    sexo: sexo,
    corRaca: corRaca,
    cpf: cpf,
    nis: nis,
    endereco: endereco,
    usaTransporte: usaTransporte,
    restricaoAlimentar: restricaoAlimentar,
    autorizadosBuscar: autorizadosBuscar,
    nomeSocial: nomeSocial,
    nacionalidade: nacionalidade,
    naturalidade: naturalidade,
    rg: rg,
    certidaoNascimento: certidaoNascimento,
    cartaoSus: cartaoSus,
    ra: ra,
    nomeMae: nomeMae,
    nomePai: nomePai,
    responsavelParentesco: responsavelParentesco,
    responsavelCpf: responsavelCpf,
    responsavelEmail: responsavelEmail,
    contatoEmergencia: contatoEmergencia,
    cep: cep,
    bairro: bairro,
    zonaRural: zonaRural,
    deficiencias: deficiencias,
    temLaudo: temLaudo,
    medicamentos: medicamentos,
    vacinacaoEmDia: vacinacaoEmDia,
    autorizaImagem: autorizaImagem,
  );

  final String sexo;
  final String corRaca;
  final String cpf;

  /// NIS: obrigatório pra quem é do Bolsa Família (Sistema Presença).
  final String nis;
  final String endereco;
  final bool usaTransporte;

  /// Alergia ou dieta especial (cardápio do PNAE).
  final String restricaoAlimentar;

  /// Quem pode buscar a criança na saída.
  final String autorizadosBuscar;

  final String id;
  final String matricula;
  final String nome;
  final String escolaId;
  final String turmaId;
  final String dataNascimento;
  final String responsavelNome;
  final String responsavelContato;
  final double frequenciaPercent;
  final SituacaoAluno situacao;
  final int faltasConsecutivas;

  /// Vazio na educação infantil (lá é relatório descritivo, sem nota).
  final Map<String, double> notasPorDisciplina;
  final bool temAee;
  final String? descricaoAee;
  final bool bolsaFamilia;

  double? get mediaGeral {
    if (notasPorDisciplina.isEmpty) return null;
    final total = notasPorDisciplina.values.fold(0.0, (acc, n) => acc + n);
    return total / notasPorDisciplina.length;
  }

  String get iniciais {
    final p = nome.trim().split(RegExp(r'\s+'));
    return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
  }
}

enum VinculoProfessor {
  efetivo('Efetivo (concurso)'),
  contratado('Contratado'),
  estagio('Estagiário');

  const VinculoProfessor(this.rotulo);
  final String rotulo;
}

enum FuncaoProfessor {
  regente('Professor(a) regente'),
  especialista('Professor(a) especialista'),
  aee('Professor(a) de AEE'),
  coordenacao('Coordenação pedagógica'),
  direcao('Direção');

  const FuncaoProfessor(this.rotulo);
  final String rotulo;
}

class Professor {
  const Professor({
    required this.id,
    required this.nome,
    required this.matriculaFuncional,
    required this.escolaId,
    required this.funcao,
    required this.vinculo,
    required this.formacao,
    required this.cargaHoraria,
    this.componente = '',
    this.etapas = const [],
    this.email = '',
    this.telefone = '',
    this.cpf = '',
    this.admissao = '',
    this.escolaridade = Escolaridade.graduacao,
    this.posGraduacao = '',
    this.formacaoContinuada = const [],
    this.faltasJustificadas = 0,
    this.faltasInjustificadas = 0,
    this.documentos = const {},
    this.dataNascimento = '',
    this.sexo = '',
    this.corRaca = 'Não declarada',
    this.rg = '',
    this.nomeMae = '',
    this.endereco = '',
    this.cep = '',
    this.pisPasep = '',
    this.turnos = const {},
  });

  final String dataNascimento;
  final String sexo;
  final String corRaca;
  final String rg;

  /// Filiação: o Educacenso pede o nome da mãe dos profissionais.
  final String nomeMae;
  final String endereco;
  final String cep;
  final String pisPasep;

  /// Turnos em que trabalha (Manhã, Tarde, Integral, Noite).
  final Set<String> turnos;

  final String cpf;

  /// Data de admissão (dd/mm/aaaa).
  final String admissao;
  final Escolaridade escolaridade;
  final String posGraduacao;

  /// Cursos de formação continuada concluídos.
  final List<String> formacaoContinuada;
  final int faltasJustificadas;
  final int faltasInjustificadas;

  /// Documentos entregues à Secretaria.
  final Set<DocumentoProfessor> documentos;

  /// Dias letivos até agora no ano (o ano tem 200, LDB art. 24).
  static const diasLetivos = 168;

  double get frequencia =>
      100 *
      (diasLetivos - faltasJustificadas - faltasInjustificadas) /
      diasLetivos;

  List<DocumentoProfessor> get documentosFaltando => [
    for (final d in DocumentoProfessor.values)
      if (!documentos.contains(d)) d,
  ];

  final String id;
  final String nome;
  final String matriculaFuncional;
  final String escolaId;
  final FuncaoProfessor funcao;
  final VinculoProfessor vinculo;

  /// Ex.: "Pedagogia", "Letras — Português".
  final String formacao;

  /// Horas semanais.
  final int cargaHoraria;

  /// Componente que leciona (especialista): Arte, Educação Física, Inglês…
  final String componente;
  final List<Etapa> etapas;
  final String email;
  final String telefone;

  String get iniciais {
    final p = nome
        .replaceAll(RegExp(r'^(Prof\.ª|Prof\.)\s+'), '')
        .trim()
        .split(RegExp(r'\s+'));
    return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
  }
}

/// Orçamento de um fornecedor anexado à solicitação.
class Orcamento {
  const Orcamento({
    required this.fornecedor,
    required this.valor,
    this.documento = '',
    this.arquivo = '',
    this.bytes,
  });

  final String fornecedor;

  /// CNPJ ou CPF do fornecedor.
  final String documento;
  final double valor;

  /// Nome do arquivo anexado (PDF ou foto do orçamento).
  final String arquivo;

  /// Conteúdo do anexo (só enquanto a página está aberta, na demonstração).
  final Uint8List? bytes;
}

/// Um passo do caminho da solicitação.
class EventoSolicitacao {
  const EventoSolicitacao(this.data, this.autor, this.texto);
  final DateTime data;
  final String autor;
  final String texto;
}

/// Pedido da escola à Secretaria de Educação: serviço, manutenção ou compra,
/// com orçamentos anexados, à espera da liberação da verba.
class Solicitacao {
  const Solicitacao({
    required this.id,
    required this.escolaId,
    required this.titulo,
    required this.descricao,
    required this.prioridade,
    required this.status,
    required this.dataAbertura,
    required this.custoEstimado,
    this.categoria = CategoriaSolicitacao.manutencao,
    this.orcamentos = const [],
    this.historico = const [],
    this.orcamentoEscolhido,
    this.valorLiberado,
    this.fonte = '',
    this.contaId,
  });

  final String id;
  final String escolaId;
  final CategoriaSolicitacao categoria;
  final String titulo;
  final String descricao;
  final PrioridadeSolicitacao prioridade;
  final StatusSolicitacao status;
  final DateTime dataAbertura;

  /// Quanto a escola estima (ou o menor orçamento).
  final double custoEstimado;
  final List<Orcamento> orcamentos;
  final List<EventoSolicitacao> historico;

  /// Índice do orçamento que a Secretaria aprovou.
  final int? orcamentoEscolhido;
  final double? valorLiberado;

  /// Fonte do recurso liberado (PDDE, recursos próprios…).
  final String fonte;

  /// Conta a pagar criada no financeiro quando a verba foi liberada.
  final String? contaId;

  /// Menor orçamento anexado.
  Orcamento? get menorOrcamento => orcamentos.isEmpty
      ? null
      : orcamentos.reduce((a, b) => a.valor <= b.valor ? a : b);

  Solicitacao copiar({
    StatusSolicitacao? status,
    List<Orcamento>? orcamentos,
    List<EventoSolicitacao>? historico,
    int? orcamentoEscolhido,
    double? valorLiberado,
    String? fonte,
    String? contaId,
  }) => Solicitacao(
    id: id,
    escolaId: escolaId,
    titulo: titulo,
    descricao: descricao,
    prioridade: prioridade,
    status: status ?? this.status,
    dataAbertura: dataAbertura,
    custoEstimado: custoEstimado,
    categoria: categoria,
    orcamentos: orcamentos ?? this.orcamentos,
    historico: historico ?? this.historico,
    orcamentoEscolhido: orcamentoEscolhido ?? this.orcamentoEscolhido,
    valorLiberado: valorLiberado ?? this.valorLiberado,
    fonte: fonte ?? this.fonte,
    contaId: contaId ?? this.contaId,
  );
}

class ItemCensoEscolar {
  const ItemCensoEscolar({
    required this.id,
    required this.titulo,
    required this.escolaId,
    required this.tipoPendencia,
    required this.quantidadeRegistros,
    required this.concluido,
  });

  final String id;
  final String titulo;
  final String escolaId;
  final String tipoPendencia;
  final int quantidadeRegistros;
  final bool concluido;
}

class DespesaEscolar {
  const DespesaEscolar({
    required this.id,
    required this.categoria,
    required this.fonte,
    required this.valorOrcado,
    required this.valorLiquidado,
  });

  final String id;
  final String categoria;

  /// FUNDEB, PNAE, PNATE, PDDE, recursos próprios…
  final String fonte;
  final double valorOrcado;
  final double valorLiquidado;

  double get execucao => valorOrcado == 0 ? 0 : valorLiquidado / valorOrcado;
}

class NotificacaoGestao {
  const NotificacaoGestao({
    required this.id,
    required this.titulo,
    required this.mensagem,
    required this.data,
    required this.tipo,
    this.lida = false,
  });

  final String id;
  final String titulo;
  final String mensagem;
  final String data;
  final TipoNotificacaoGestao tipo;
  final bool lida;

  NotificacaoGestao copyWith({bool? lida}) => NotificacaoGestao(
    id: id,
    titulo: titulo,
    mensagem: mensagem,
    data: data,
    tipo: tipo,
    lida: lida ?? this.lida,
  );
}

/// Prazo do calendário oficial (Educacenso, Sistema Presença, FNDE…).
class PrazoOficial {
  const PrazoOficial({
    required this.titulo,
    required this.orgao,
    required this.data,
    required this.diasRestantes,
    required this.relatorioId,
  });

  final String titulo;
  final String orgao;
  final String data;
  final int diasRestantes;
  final String relatorioId;
}

/// Quem entra no sistema: a Secretaria de Educação vê a rede toda; a
/// supervisão escolar também acompanha a rede (ratifica o que as escolas
/// enviam), sem o financeiro; a secretaria escolar vê só a própria unidade.
enum PerfilAcesso {
  secretariaEducacao('Secretaria de Educação'),
  supervisaoEscolar('Supervisão escolar'),
  secretariaEscolar('Secretaria escolar'),
  coordenacao('Coordenação pedagógica'),
  professor('Professor(a)');

  const PerfilAcesso(this.rotulo);
  final String rotulo;
}

class UsuarioGestao {
  const UsuarioGestao({
    required this.nome,
    required this.cargo,
    required this.secretaria,
    required this.municipio,
    required this.email,
    this.perfil = PerfilAcesso.secretariaEducacao,
    this.escolaId,
    this.professorId,
    this.supervisorId,
  });

  /// Supervisor(a) de ensino com escolas vinculadas (nulo na supervisão
  /// geral).
  final String? supervisorId;

  /// Professor logado (perfil professor): o diário só abre as turmas dele.
  final String? professorId;

  bool get ehProfessor => perfil == PerfilAcesso.professor;
  bool get ehCoordenacao => perfil == PerfilAcesso.coordenacao;

  final PerfilAcesso perfil;

  /// Unidade da secretaria escolar (nulo pra Secretaria de Educação).
  final String? escolaId;

  bool get daRede =>
      perfil == PerfilAcesso.secretariaEducacao ||
      perfil == PerfilAcesso.supervisaoEscolar;

  /// Só a Secretaria de Educação mexe em dinheiro e homologa.
  bool get secretarioEducacao => perfil == PerfilAcesso.secretariaEducacao;

  bool get supervisor => perfil == PerfilAcesso.supervisaoEscolar;

  final String nome;
  final String cargo;
  final String secretaria;
  final String municipio;
  final String email;
}

// ── infraestrutura (itens do Censo Escolar) ─────────────────────────────

enum ItemInfra {
  agua('Água potável'),
  energia('Energia elétrica'),
  esgoto('Esgoto sanitário'),
  internet('Internet banda larga'),
  avcb('Vistoria dos bombeiros (AVCB)'),
  acessibilidade('Rampas e corrimãos'),
  banheiroAcessivel('Banheiro acessível'),
  salaRecursos('Sala de recursos multifuncionais'),
  cozinha('Cozinha adequada (PNAE)'),
  refeitorio('Refeitório'),
  biblioteca('Biblioteca ou sala de leitura'),
  informatica('Laboratório de informática'),
  quadra('Quadra de esportes'),
  parque('Parque infantil'),
  climatizacao('Salas climatizadas');

  const ItemInfra(this.nome);
  final String nome;
}

// ── contas a pagar e a receber ──────────────────────────────────────────

enum TipoConta {
  pagar('A pagar'),
  receber('A receber');

  const TipoConta(this.rotulo);
  final String rotulo;
}

enum SituacaoConta {
  paga('Paga'),
  recebida('Recebida'),
  vencida('Vencida'),
  vencendo('Vence em 7 dias'),
  aberta('Em aberto');

  const SituacaoConta(this.rotulo);
  final String rotulo;
}

class ContaFinanceira {
  const ContaFinanceira({
    required this.id,
    required this.tipo,
    required this.descricao,
    required this.favorecido,
    required this.categoria,
    required this.fonte,
    required this.valor,
    required this.vencimento,
    this.quitadaEm,
    this.documento = '',
    this.escolaId,
  });

  final String id;
  final TipoConta tipo;
  final String descricao;

  /// Fornecedor (a pagar) ou órgão que repassa (a receber).
  final String favorecido;
  final String categoria;

  /// FUNDEB, PNAE, PNATE, PDDE, salário-educação, recursos próprios…
  final String fonte;
  final double valor;
  final DateTime vencimento;
  final DateTime? quitadaEm;

  /// Nota fiscal, empenho ou ofício.
  final String documento;
  final String? escolaId;

  bool get quitada => quitadaEm != null;

  SituacaoConta situacao(DateTime hoje) {
    if (quitada) {
      return tipo == TipoConta.pagar
          ? SituacaoConta.paga
          : SituacaoConta.recebida;
    }
    final dia = DateTime(hoje.year, hoje.month, hoje.day);
    if (vencimento.isBefore(dia)) return SituacaoConta.vencida;
    if (vencimento.difference(dia).inDays <= 7) return SituacaoConta.vencendo;
    return SituacaoConta.aberta;
  }

  ContaFinanceira quitar(DateTime quando) => ContaFinanceira(
    id: id,
    tipo: tipo,
    descricao: descricao,
    favorecido: favorecido,
    categoria: categoria,
    fonte: fonte,
    valor: valor,
    vencimento: vencimento,
    quitadaEm: quando,
    documento: documento,
    escolaId: escolaId,
  );
}

// ── professor: escolaridade e documentos ───────────────────────────────

enum Escolaridade {
  medio('Ensino médio (magistério)'),
  graduacao('Graduação'),
  especializacao('Especialização'),
  mestrado('Mestrado'),
  doutorado('Doutorado');

  const Escolaridade(this.rotulo);
  final String rotulo;
}

enum DocumentoProfessor {
  rgCpf('RG e CPF'),
  diploma('Diploma de graduação'),
  habilitacao('Comprovante de licenciatura'),
  residencia('Comprovante de residência'),
  antecedentes('Certidão de antecedentes criminais'),
  admissional('Exame admissional'),
  pisPasep('PIS/PASEP'),
  contaBancaria('Dados bancários'),
  titulo('Título de eleitor e quitação');

  const DocumentoProfessor(this.rotulo);
  final String rotulo;
}

/// Cor/raça como no Censo Escolar.
const coresRacas = [
  'Não declarada',
  'Branca',
  'Preta',
  'Parda',
  'Amarela',
  'Indígena',
];

/// Turnos de funcionamento.
const turnosEscolares = ['Manhã', 'Tarde', 'Integral', 'Noite'];

/// Localização diferenciada (Educacenso).
enum LocalizacaoDiferenciada {
  nenhuma('Não se aplica'),
  assentamento('Área de assentamento'),
  indigena('Terra indígena'),
  quilombola('Comunidade remanescente de quilombo'),
  tradicional('Povos e comunidades tradicionais');

  const LocalizacaoDiferenciada(this.rotulo);
  final String rotulo;
}

/// Público da educação especial, como no Educacenso.
enum Deficiencia {
  cegueira('Cegueira'),
  baixaVisao('Baixa visão'),
  visaoMonocular('Visão monocular'),
  surdez('Surdez'),
  auditiva('Deficiência auditiva'),
  surdocegueira('Surdocegueira'),
  fisica('Deficiência física'),
  intelectual('Deficiência intelectual'),
  multipla('Deficiência múltipla'),
  tea('Transtorno do espectro autista'),
  altasHabilidades('Altas habilidades/superdotação');

  const Deficiencia(this.rotulo);
  final String rotulo;
}

// ── matrículas ──────────────────────────────────────────────────────────

enum TipoMatricula {
  nova('Matrícula nova'),
  rematricula('Rematrícula'),
  transferenciaRede('Transferência dentro da rede'),
  transferenciaExterna('Transferência de outra rede');

  const TipoMatricula(this.rotulo);
  final String rotulo;
}

enum SituacaoMatricula {
  ativa('Ativa'),
  transferida('Transferida'),
  abandono('Abandono'),
  cancelada('Cancelada'),
  concluida('Concluída'),
  falecimento('Falecimento'),
  naoComparecimento('Não comparecimento');

  const SituacaoMatricula(this.rotulo);
  final String rotulo;
}

/// Documentos que a secretaria escolar confere na matrícula.
enum DocumentoMatricula {
  certidao('Certidão de nascimento'),
  cpf('CPF do aluno'),
  docResponsavel('Documento do responsável'),
  residencia('Comprovante de residência'),
  vacinacao('Carteira de vacinação'),
  sus('Cartão SUS'),
  historico('Histórico ou declaração de transferência'),
  foto('Foto 3x4'),
  laudo('Laudo (educação especial)');

  const DocumentoMatricula(this.rotulo);
  final String rotulo;
}

/// Vínculo do aluno com uma unidade num ano letivo. Transferir encerra a
/// matrícula de origem e abre outra no destino; o histórico fica.
class Matricula {
  const Matricula({
    required this.id,
    required this.numero,
    required this.alunoId,
    required this.escolaId,
    required this.turmaId,
    required this.anoLetivo,
    required this.data,
    required this.tipo,
    this.situacao = SituacaoMatricula.ativa,
    this.documentos = const {},
    this.origem = '',
    this.dataSaida,
    this.motivoSaida = '',
    this.destino = '',
  });

  final String id;

  /// Número da matrícula no formato da rede: 2026.0001.
  final String numero;
  final String alunoId;
  final String escolaId;

  /// Vazio enquanto o aluno não foi enturmado.
  final String turmaId;
  final int anoLetivo;
  final DateTime data;
  final TipoMatricula tipo;
  final SituacaoMatricula situacao;
  final Set<DocumentoMatricula> documentos;

  /// Escola de onde veio (transferência).
  final String origem;
  final DateTime? dataSaida;
  final String motivoSaida;

  /// Para onde foi (transferência).
  final String destino;

  bool get ativa => situacao == SituacaoMatricula.ativa;

  /// Documentos que ainda faltam (laudo e histórico só quando se aplicam).
  List<DocumentoMatricula> faltando({bool comLaudo = false}) => [
    for (final d in DocumentoMatricula.values)
      if (!documentos.contains(d) &&
          (d != DocumentoMatricula.laudo || comLaudo) &&
          (d != DocumentoMatricula.historico ||
              tipo == TipoMatricula.transferenciaRede ||
              tipo == TipoMatricula.transferenciaExterna))
        d,
  ];

  Matricula copiar({
    String? turmaId,
    SituacaoMatricula? situacao,
    Set<DocumentoMatricula>? documentos,
    DateTime? dataSaida,
    String? motivoSaida,
    String? destino,
  }) => Matricula(
    id: id,
    numero: numero,
    alunoId: alunoId,
    escolaId: escolaId,
    turmaId: turmaId ?? this.turmaId,
    anoLetivo: anoLetivo,
    data: data,
    tipo: tipo,
    situacao: situacao ?? this.situacao,
    documentos: documentos ?? this.documentos,
    origem: origem,
    dataSaida: dataSaida ?? this.dataSaida,
    motivoSaida: motivoSaida ?? this.motivoSaida,
    destino: destino ?? this.destino,
  );
}
