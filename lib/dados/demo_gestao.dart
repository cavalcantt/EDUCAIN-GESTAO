import 'dart:math' as math;

// Rede municipal de Guararapes (SP).
//
// DO CENSO ESCOLAR 2025 (bases públicas do Inep): nome, endereço, etapas e o
// total de matrículas de cada unidade (17 unidades, 2.875 matrículas).
// A divisão das matrículas por etapa é estimada a partir das etapas
// atendidas. Todo o resto (frequência, rendimento, IDEB, professores,
// programas, alunos, turmas, chamados, orçamento) é EXEMPLO pra demonstrar o
// EducaIN — troque pelos dados da Secretaria antes de usar.

import 'modelos_gestao.dart';

const fonteMatriculas = 'Censo Escolar 2025 (Inep)';
const avisoExemplo =
    'Matrículas e endereços: Censo Escolar 2025. Demais indicadores são '
    'exemplos para demonstração, não dados oficiais da rede.';

const usuarioDemoGestao = UsuarioGestao(
  nome: 'Equipe da Secretaria',
  cargo: 'Secretaria Municipal de Educação',
  secretaria: 'Secretaria Municipal de Educação',
  municipio: 'Guararapes / SP',
  email: emailSecretariaDemo,
);

const usuarioSupervisaoDemo = UsuarioGestao(
  nome: 'Supervisão de Ensino',
  cargo: 'Supervisora escolar',
  secretaria: 'Secretaria Municipal de Educação',
  municipio: 'Guararapes / SP',
  email: emailSupervisaoDemo,
  perfil: PerfilAcesso.supervisaoEscolar,
);

// ── contas de acesso (demonstração; no ar, vêm do Supabase Auth) ───────

const senhaDemo = 'educain';
const emailSecretariaDemo = 'secretaria@educain.app';
const emailSupervisaoDemo = 'supervisao@educain.app';

/// Professor(a): prof-01 → prof01@educain.app (o diário abre as turmas
/// em que é regente).
String emailProfessorDemo(String professorId) =>
    '${professorId.replaceAll('-', '')}@educain.app';

UsuarioGestao usuarioProfessorDemo(Professor p, {String escola = ''}) =>
    UsuarioGestao(
      nome: p.nome,
      cargo: 'Professor(a)',
      secretaria: escola,
      municipio: 'Guararapes / SP',
      email: emailProfessorDemo(p.id),
      perfil: PerfilAcesso.professor,
      escolaId: p.escolaId,
      professorId: p.id,
    );

/// Coordenação pedagógica da unidade: esc-01 → coord01@educain.app.
String emailCoordenacaoDemo(String escolaId) =>
    'coord${escolaId.substring(4)}@educain.app';

UsuarioGestao usuarioCoordenacaoDemo(EscolaMunicipal e) => UsuarioGestao(
  nome: 'Coordenação pedagógica',
  cargo: 'Coordenador(a) pedagógico(a)',
  secretaria: e.nome,
  municipio: 'Guararapes / SP',
  email: emailCoordenacaoDemo(e.id),
  perfil: PerfilAcesso.coordenacao,
  escolaId: e.id,
);

/// E-mail da secretaria escolar: esc-03 → esc03@educain.app.
String emailEscolaDemo(String escolaId) =>
    '${escolaId.replaceAll('-', '')}@educain.app';

UsuarioGestao usuarioEscolaDemo(EscolaMunicipal e) => UsuarioGestao(
  nome: e.secretarioEscolar.isEmpty
      ? 'Secretaria escolar'
      : e.secretarioEscolar,
  cargo: 'Secretaria escolar',
  secretaria: e.nome,
  municipio: 'Guararapes / SP',
  email: emailEscolaDemo(e.id),
  perfil: PerfilAcesso.secretariaEscolar,
  escolaId: e.id,
);

/// Matrículas de 2026 dos alunos de exemplo. A Ana Júlia (al-4) veio
/// transferida da EMEB Adelmo Almeida em abril.
List<Matricula> matriculasDemo() {
  const todos = {...DocumentoMatricula.values};
  final lista = <Matricula>[
    Matricula(
      id: 'mat-0',
      numero: '2026.0102',
      alunoId: 'al-4',
      escolaId: 'esc-03',
      turmaId: '',
      anoLetivo: 2026,
      data: DateTime(2026, 2, 2),
      tipo: TipoMatricula.rematricula,
      situacao: SituacaoMatricula.transferida,
      documentos: todos,
      dataSaida: DateTime(2026, 4, 13),
      motivoSaida: 'Mudança de endereço',
      destino: 'EMEB Prof.ª Ivete Abdo Theodoro de Oliveira',
    ),
  ];
  for (final (i, a) in [
    ...alunosDemo,
    ...alunosGeradosDemo,
    ...alunosInfantisDemo,
  ].indexed) {
    final transferida = a.id == 'al-4';
    lista.add(
      Matricula(
        id: 'mat-${i + 1}',
        numero: a.matricula,
        alunoId: a.id,
        escolaId: a.escolaId,
        turmaId: a.turmaId,
        anoLetivo: 2026,
        data: transferida ? DateTime(2026, 4, 14) : DateTime(2026, 2, 2),
        tipo: transferida
            ? TipoMatricula.transferenciaRede
            : a.turmaId.contains('-p') || a.turmaId.endsWith('-1a')
            ? TipoMatricula.nova
            : TipoMatricula.rematricula,
        origem: transferida ? 'EMEB Adelmo Almeida' : '',
        // alguns com documento pendente, pra lista de pendências ter o que
        // mostrar
        documentos: switch (a.id) {
          'al-2' => todos.difference({DocumentoMatricula.vacinacao}),
          'al-8' => todos.difference({
            DocumentoMatricula.sus,
            DocumentoMatricula.foto,
          }),
          _ => todos,
        },
      ),
    );
  }
  return lista;
}

/// Frequência de fevereiro a outubro em volta de [base] (queda no inverno).
List<double> _frequencia(double base) => [
  for (final d in const [1.4, 0.9, 0.4, -0.4, -1.6, 0.1, -0.3, -0.8, 0.0])
    double.parse((base + d).toStringAsFixed(1)),
];

/// O que falta em cada unidade (exemplo). As demais seguem um padrão
/// pelo número da unidade, pra rede ter de tudo um pouco.
const _faltaInfra = <String, Set<ItemInfra>>{
  'esc-01': {ItemInfra.climatizacao},
  'esc-02': {ItemInfra.avcb, ItemInfra.climatizacao},
  'esc-03': {
    ItemInfra.acessibilidade,
    ItemInfra.banheiroAcessivel,
    ItemInfra.avcb,
    ItemInfra.climatizacao,
  },
  'esc-04': {ItemInfra.salaRecursos, ItemInfra.climatizacao},
  'esc-11': {ItemInfra.avcb, ItemInfra.climatizacao},
};

Set<ItemInfra> _infra(String id) {
  final falta =
      _faltaInfra[id] ??
      switch (int.parse(id.substring(4)) % 4) {
        0 => {ItemInfra.climatizacao},
        1 => {ItemInfra.avcb, ItemInfra.biblioteca},
        2 => {
          ItemInfra.internet,
          ItemInfra.banheiroAcessivel,
          ItemInfra.climatizacao,
        },
        _ => {ItemInfra.salaRecursos},
      };
  return {
    for (final i in ItemInfra.values)
      if (!falta.contains(i)) i,
  };
}

EscolaMunicipal _unidade({
  required String id,
  required String nome,
  required String bairro,
  required String endereco,
  required Map<Etapa, int> etapas,
  required int turmas,
  required double frequencia,
  required int professores,
  int faltamProfessores = 0,
  required int aee,
  required int bolsaFamilia,
  double presenca = 97,
  int transportados = 0,
  required double pdde,
  required double censo,
  double? aprovacao,
  double? reprovacao,
  double? abandono,
  double? distorcao,
  double? media,
  double? idebAi,
  double? metaAi,
  double? idebAf,
  double? metaAf,
  int entrada = 0,
  int saida = 0,
}) {
  final total = etapas.values.fold(0, (s, n) => s + n);
  final creche = nome.startsWith('Creche');
  return EscolaMunicipal(
    id: id,
    nome: nome,
    tipo: creche ? TipoUnidade.creche : TipoUnidade.emeb,
    codigoInep: '',
    diretor: '',
    bairro: bairro,
    endereco: endereco,
    matriculasPorEtapa: etapas,
    // capacidade de exemplo: cada unidade com uma folga diferente
    capacidade:
        (total *
                ((creche ? 1.01 : 1.04) + int.parse(id.substring(4)) % 5 * .04))
            .round(),
    qtdTurmas: turmas,
    frequenciaMensal: _frequencia(frequencia),
    professores: professores,
    professoresNecessarios: professores + faltamProfessores,
    alunosAee: aee,
    alunosBolsaFamilia: bolsaFamilia,
    presencaInformada: presenca,
    // creche é integral (4 refeições); escola, 1 a 2 por turno
    refeicoesDia: (total * (creche ? 4 : 1.6)).round(),
    alunosTransportados: transportados,
    saldoPdde: pdde,
    censoConferido: censo,
    aprovacao: aprovacao,
    reprovacao: reprovacao,
    abandono: abandono,
    distorcaoIdadeSerie: distorcao,
    mediaNotas: media,
    idebAnosIniciais: idebAi,
    metaAnosIniciais: metaAi,
    idebAnosFinais: idebAf,
    metaAnosFinais: metaAf,
    transferidosEntrada: entrada,
    transferidosSaida: saida,
    telefone: '(18) 3606-${(4100 + int.parse(id.substring(4)) * 37)}',
    infraestrutura: _infra(id),
  );
}

final escolasDemo = <EscolaMunicipal>[
  _unidade(
    id: 'esc-01',
    nome: 'EMEB Dr. Antônio Pinto de Oliveira',
    bairro: 'Centro',
    endereco: 'R. Marechal Floriano, 1451',
    etapas: {Etapa.preEscola: 64, Etapa.anosIniciais: 426},
    turmas: 19,
    frequencia: 93.1,
    professores: 27,
    aee: 14,
    bolsaFamilia: 96,
    transportados: 38,
    pdde: 18400,
    censo: 96,
    aprovacao: 97.2,
    reprovacao: 2.4,
    abandono: 0.4,
    distorcao: 4.1,
    media: 7.4,
    idebAi: 6.4,
    metaAi: 6.3,
    entrada: 9,
    saida: 6,
  ),
  _unidade(
    id: 'esc-02',
    nome: 'EMEB Prof.ª Ivete Abdo Theodoro de Oliveira',
    bairro: 'Jardim Industrial',
    endereco: 'R. Rui Barbosa, 432',
    etapas: {Etapa.preEscola: 52, Etapa.anosIniciais: 376},
    turmas: 17,
    frequencia: 89.4,
    professores: 23,
    faltamProfessores: 2,
    aee: 12,
    bolsaFamilia: 118,
    presenca: 92,
    transportados: 64,
    pdde: 9100,
    censo: 88,
    aprovacao: 95.8,
    reprovacao: 3.6,
    abandono: 0.6,
    distorcao: 6.2,
    media: 7.0,
    idebAi: 6.0,
    metaAi: 6.2,
    entrada: 7,
    saida: 11,
  ),
  _unidade(
    id: 'esc-03',
    nome: 'EMEB Adelmo Almeida',
    bairro: 'Centro',
    endereco: 'R. João Baptista Peres Marques, 904',
    etapas: {Etapa.anosIniciais: 168, Etapa.anosFinais: 176, Etapa.eja: 42},
    turmas: 16,
    frequencia: 82.6,
    professores: 26,
    faltamProfessores: 3,
    aee: 11,
    bolsaFamilia: 104,
    presenca: 86,
    transportados: 71,
    pdde: 12750,
    censo: 74,
    aprovacao: 91.5,
    reprovacao: 6.3,
    abandono: 2.2,
    distorcao: 13.8,
    media: 6.6,
    idebAi: 5.9,
    metaAi: 6.0,
    idebAf: 5.1,
    metaAf: 5.4,
    entrada: 5,
    saida: 14,
  ),
  _unidade(
    id: 'esc-04',
    nome: 'Creche Elsa Fumie Umebayashi Nacagami',
    bairro: 'Vila Medeiros',
    endereco: 'R. Ettore Mestriner, 45',
    etapas: {Etapa.creche: 118, Etapa.preEscola: 67},
    turmas: 10,
    frequencia: 88.2,
    professores: 14,
    aee: 3,
    bolsaFamilia: 41,
    pdde: 6300,
    censo: 92,
  ),
  _unidade(
    id: 'esc-05',
    nome: 'Creche Eurides Amaral Marques de Oliveira',
    bairro: 'Residencial Antônio Português',
    endereco: 'R. Rui Barbosa, 555',
    etapas: {Etapa.creche: 104, Etapa.preEscola: 58},
    turmas: 9,
    frequencia: 86.9,
    professores: 12,
    faltamProfessores: 1,
    aee: 2,
    bolsaFamilia: 47,
    pdde: 5200,
    censo: 81,
  ),
  _unidade(
    id: 'esc-06',
    nome: 'Creche Dr. Joaquim Marques de Oliveira',
    bairro: 'Conj. Hab. Tenente Rio Branco Antunes',
    endereco: 'R. Izabel Parrilha Bonilha, 57',
    etapas: {Etapa.creche: 98, Etapa.preEscola: 60},
    turmas: 9,
    frequencia: 84.8,
    professores: 12,
    aee: 2,
    bolsaFamilia: 52,
    presenca: 94,
    pdde: 4700,
    censo: 85,
  ),
  _unidade(
    id: 'esc-07',
    nome: 'Creche Dr. Clineu Almeida',
    bairro: 'Jardim Copacabana',
    endereco: 'R. Corifeu de Azevedo Marques, 922',
    etapas: {Etapa.creche: 96, Etapa.preEscola: 56},
    turmas: 8,
    frequencia: 90.3,
    professores: 11,
    aee: 1,
    bolsaFamilia: 33,
    pdde: 7800,
    censo: 100,
  ),
  _unidade(
    id: 'esc-08',
    nome: 'Creche Prof.ª Judith Niemeyer dos Santos',
    bairro: 'Vila Nova',
    endereco: 'R. Thomaz Gonzaga, 70',
    etapas: {Etapa.creche: 81, Etapa.preEscola: 46},
    turmas: 7,
    frequencia: 87.5,
    professores: 9,
    aee: 2,
    bolsaFamilia: 29,
    pdde: 3900,
    censo: 90,
  ),
  _unidade(
    id: 'esc-09',
    nome: 'EMEB Prof.ª Brígida Cagnin Zancaner',
    bairro: 'Centro',
    endereco: 'R. Campos Sales, 976',
    etapas: {Etapa.preEscola: 110},
    turmas: 6,
    frequencia: 91.6,
    professores: 8,
    aee: 3,
    bolsaFamilia: 21,
    pdde: 4100,
    censo: 98,
  ),
  _unidade(
    id: 'esc-10',
    nome: 'Creche Maria de Lourdes Almeida Martins',
    bairro: 'Centro',
    endereco: 'R. dos Fundadores, 117',
    etapas: {Etapa.creche: 70, Etapa.preEscola: 32},
    turmas: 6,
    frequencia: 89.1,
    professores: 8,
    aee: 1,
    bolsaFamilia: 18,
    pdde: 2600,
    censo: 94,
  ),
  _unidade(
    id: 'esc-11',
    nome: 'Creche Prof.ª Neyde Arruda Hernandez',
    bairro: 'Conj. Hab. Whitaker de Miranda',
    endereco: 'R. Álvaro Orsi, 371',
    etapas: {Etapa.creche: 64, Etapa.preEscola: 32},
    turmas: 6,
    frequencia: 76.4,
    professores: 7,
    faltamProfessores: 1,
    aee: 1,
    bolsaFamilia: 38,
    presenca: 79,
    pdde: 2200,
    censo: 63,
  ),
  _unidade(
    id: 'esc-12',
    nome: 'EMEB Prof.ª Íris de Freitas Costa',
    bairro: 'Continental',
    endereco: 'R. Corifeu de Azevedo Marques, 922',
    etapas: {Etapa.preEscola: 93},
    turmas: 5,
    frequencia: 90.7,
    professores: 6,
    aee: 2,
    bolsaFamilia: 24,
    pdde: 3300,
    censo: 97,
  ),
  _unidade(
    id: 'esc-13',
    nome: 'EMEB Luzia Deangelo Sanches',
    bairro: 'Industrial',
    endereco: 'R. Rui Barbosa, 555',
    etapas: {Etapa.preEscola: 93},
    turmas: 5,
    frequencia: 79.2,
    professores: 6,
    aee: 2,
    bolsaFamilia: 35,
    presenca: 83,
    pdde: 1800,
    censo: 71,
  ),
  _unidade(
    id: 'esc-14',
    nome: 'EMEB Dr. Abdul Aziz El Kadre',
    bairro: 'Conj. Hab. Tenente Rio Branco Antunes',
    endereco: 'R. Izabel Parrilha Bonilha, 46',
    etapas: {Etapa.preEscola: 90},
    turmas: 5,
    frequencia: 88.0,
    professores: 6,
    aee: 1,
    bolsaFamilia: 31,
    pdde: 2900,
    censo: 89,
  ),
  _unidade(
    id: 'esc-15',
    nome: 'EMEB Prof. Francisco de Almeida Ribeiro',
    bairro: 'Centro',
    endereco: 'R. Campos Sales, 1746',
    etapas: {Etapa.preEscola: 73},
    turmas: 4,
    frequencia: 92.4,
    professores: 5,
    aee: 1,
    bolsaFamilia: 12,
    pdde: 2500,
    censo: 100,
  ),
  _unidade(
    id: 'esc-16',
    nome: 'EMEB Prof.ª Zelma Venâncio',
    bairro: 'Jardim Aeroporto',
    endereco: 'R. Joaquim Pinto de Oliveira, s/n',
    etapas: {Etapa.preEscola: 73},
    turmas: 4,
    frequencia: 86.1,
    professores: 5,
    aee: 2,
    bolsaFamilia: 22,
    transportados: 18,
    pdde: 2100,
    censo: 86,
  ),
  _unidade(
    id: 'esc-17',
    nome: 'EMEB Prof.ª Aimone Sala',
    bairro: 'Jardim São Judas Tadeu I',
    endereco: 'R. Quintino Bocaiúva, 816',
    etapas: {Etapa.preEscola: 57},
    turmas: 3,
    frequencia: 89.8,
    professores: 4,
    aee: 1,
    bolsaFamilia: 17,
    pdde: 1500,
    censo: 93,
  ),
];

// ── exemplos de turmas e alunos (fictícios) ─────────────────────────────

const turmasDemo = <TurmaEscolar>[
  TurmaEscolar(
    id: 't-01-1a',
    escolaId: 'esc-01',
    nome: '1º ano A',
    etapa: Etapa.anosIniciais,
    turno: 'Manhã',
    professorRegente: 'Prof.ª Renata Camargo',
    qtdAlunos: 24,
    capacidade: 25,
    frequenciaMedia: 94.6,
    mediaNotas: 7.8,
  ),
  TurmaEscolar(
    id: 't-01-3b',
    escolaId: 'esc-01',
    nome: '3º ano B',
    etapa: Etapa.anosIniciais,
    turno: 'Tarde',
    professorRegente: 'Prof. Diego Martins',
    qtdAlunos: 23,
    capacidade: 25,
    frequenciaMedia: 92.1,
    mediaNotas: 7.3,
  ),
  TurmaEscolar(
    id: 't-01-5a',
    escolaId: 'esc-01',
    nome: '5º ano A',
    etapa: Etapa.anosIniciais,
    turno: 'Manhã',
    professorRegente: 'Prof.ª Juliana Prado',
    qtdAlunos: 26,
    capacidade: 28,
    frequenciaMedia: 93.0,
    mediaNotas: 7.2,
  ),
  TurmaEscolar(
    id: 't-02-2a',
    escolaId: 'esc-02',
    nome: '2º ano A',
    etapa: Etapa.anosIniciais,
    turno: 'Manhã',
    professorRegente: 'Prof.ª Patrícia Moura',
    qtdAlunos: 25,
    capacidade: 25,
    frequenciaMedia: 90.2,
    mediaNotas: 7.1,
  ),
  TurmaEscolar(
    id: 't-02-4a',
    escolaId: 'esc-02',
    nome: '4º ano A',
    etapa: Etapa.anosIniciais,
    turno: 'Tarde',
    professorRegente: 'Prof. Rafael Nogueira',
    qtdAlunos: 27,
    capacidade: 28,
    frequenciaMedia: 86.7,
    mediaNotas: 6.8,
  ),
  TurmaEscolar(
    id: 't-03-5a',
    escolaId: 'esc-03',
    nome: '5º ano A',
    etapa: Etapa.anosIniciais,
    turno: 'Manhã',
    professorRegente: 'Prof.ª Marta Siqueira',
    qtdAlunos: 28,
    capacidade: 28,
    frequenciaMedia: 85.9,
    mediaNotas: 6.7,
  ),
  TurmaEscolar(
    id: 't-03-7a',
    escolaId: 'esc-03',
    nome: '7º ano A',
    etapa: Etapa.anosFinais,
    turno: 'Tarde',
    professorRegente: 'Prof. André Lopes',
    qtdAlunos: 30,
    capacidade: 32,
    frequenciaMedia: 80.4,
    mediaNotas: 6.2,
  ),
  TurmaEscolar(
    id: 't-03-9a',
    escolaId: 'esc-03',
    nome: '9º ano A',
    etapa: Etapa.anosFinais,
    turno: 'Tarde',
    professorRegente: 'Prof.ª Cristina Faria',
    qtdAlunos: 29,
    capacidade: 32,
    frequenciaMedia: 78.8,
    mediaNotas: 6.1,
  ),
  TurmaEscolar(
    id: 't-03-eja',
    escolaId: 'esc-03',
    nome: 'EJA — Termo I',
    etapa: Etapa.eja,
    turno: 'Noite',
    professorRegente: 'Prof. Sérgio Bastos',
    qtdAlunos: 21,
    capacidade: 30,
    frequenciaMedia: 71.5,
    mediaNotas: 6.4,
  ),
  TurmaEscolar(
    id: 't-04-bII',
    escolaId: 'esc-04',
    nome: 'Berçário II',
    etapa: Etapa.creche,
    turno: 'Integral',
    professorRegente: 'Prof.ª Aline Ribeiro',
    qtdAlunos: 16,
    capacidade: 16,
    frequenciaMedia: 87.0,
  ),
  TurmaEscolar(
    id: 't-04-pII',
    escolaId: 'esc-04',
    nome: 'Pré II A',
    etapa: Etapa.preEscola,
    turno: 'Manhã',
    professorRegente: 'Prof.ª Carla Mendes',
    qtdAlunos: 22,
    capacidade: 22,
    frequenciaMedia: 89.4,
  ),
  TurmaEscolar(
    id: 't-13-pI',
    escolaId: 'esc-13',
    nome: 'Pré I A',
    etapa: Etapa.preEscola,
    turno: 'Tarde',
    professorRegente: 'Prof.ª Débora Alves',
    qtdAlunos: 19,
    capacidade: 22,
    frequenciaMedia: 77.6,
  ),
];

const _notasBoas = {
  'Língua Portuguesa': 8.5,
  'Matemática': 8.0,
  'Ciências': 8.7,
  'História': 8.2,
  'Geografia': 8.4,
  'Arte': 9.4,
  'Educação Física': 9.2,
};

const alunosDemo = <AlunoEscolar>[
  AlunoEscolar(
    id: 'al-1',
    matricula: '2026.0142',
    sexo: 'Masculino',
    corRaca: 'Branca',
    endereco: 'R. Coronel Fernando Prestes, 210 — Centro',
    autorizadosBuscar: 'Tereza (mãe), Antônio (avô)',
    nome: 'Lucas Gabriel Silveira',
    escolaId: 'esc-01',
    turmaId: 't-01-5a',
    dataNascimento: '14/05/2015',
    responsavelNome: 'Tereza Cristina Silveira',
    responsavelContato: '(18) 99812-4301',
    frequenciaPercent: 96.5,
    situacao: SituacaoAluno.regular,
    faltasConsecutivas: 0,
    notasPorDisciplina: _notasBoas,
  ),
  AlunoEscolar(
    id: 'al-2',
    matricula: '2026.0388',
    sexo: 'Feminino',
    corRaca: 'Parda',
    nis: '204.51883.21-7',
    endereco: 'R. Sete de Setembro, 88 — Vila Nova',
    usaTransporte: true,
    nome: 'Beatriz Vasconcelos Lima',
    escolaId: 'esc-03',
    turmaId: 't-03-7a',
    dataNascimento: '22/09/2013',
    responsavelNome: 'Maria das Graças Lima',
    responsavelContato: '(18) 98744-1290',
    frequenciaPercent: 71.4,
    situacao: SituacaoAluno.riscoEvasao,
    faltasConsecutivas: 4,
    bolsaFamilia: true,
    notasPorDisciplina: {
      'Língua Portuguesa': 5.5,
      'Matemática': 5.0,
      'Ciências': 6.0,
      'História': 5.8,
      'Geografia': 6.0,
      'Arte': 7.5,
      'Educação Física': 8.0,
    },
  ),
  AlunoEscolar(
    id: 'al-3',
    matricula: '2026.0157',
    sexo: 'Masculino',
    corRaca: 'Branca',
    endereco: 'R. Floriano Peixoto, 932 — Centro',
    restricaoAlimentar: 'Seletividade alimentar (TEA) — cardápio adaptado',
    autorizadosBuscar: 'José Roberto (pai)',
    nome: 'Enzo Gabriel Ferreira',
    escolaId: 'esc-01',
    turmaId: 't-01-5a',
    dataNascimento: '08/02/2015',
    responsavelNome: 'José Roberto Ferreira',
    responsavelContato: '(18) 99655-7721',
    frequenciaPercent: 91.0,
    situacao: SituacaoAluno.aee,
    faltasConsecutivas: 1,
    temAee: true,
    deficiencias: {Deficiencia.tea},
    descricaoAee:
        'TEA — plano de atendimento individual com mediação pedagógica '
        'duas vezes por semana na sala de recursos multifuncionais.',
    notasPorDisciplina: {
      'Língua Portuguesa': 7.5,
      'Matemática': 8.5,
      'Ciências': 8.0,
      'História': 7.8,
      'Geografia': 8.0,
      'Arte': 9.5,
      'Educação Física': 9.0,
    },
  ),
  AlunoEscolar(
    id: 'al-4',
    matricula: '2026.0231',
    sexo: 'Feminino',
    corRaca: 'Preta',
    nis: '167.33420.98-1',
    usaTransporte: true,
    nome: 'Helena Duarte Fontes',
    escolaId: 'esc-02',
    turmaId: 't-02-2a',
    dataNascimento: '30/11/2018',
    responsavelNome: 'Camila Duarte Fontes',
    responsavelContato: '(18) 99120-9988',
    frequenciaPercent: 98.2,
    situacao: SituacaoAluno.regular,
    faltasConsecutivas: 0,
    notasPorDisciplina: {
      'Língua Portuguesa': 9.5,
      'Matemática': 9.8,
      'Ciências': 9.2,
      'História': 9.0,
      'Geografia': 9.4,
      'Arte': 10.0,
      'Educação Física': 10.0,
    },
  ),
  AlunoEscolar(
    id: 'al-5',
    matricula: '2026.0264',
    sexo: 'Masculino',
    corRaca: 'Parda',
    restricaoAlimentar: 'Intolerância à lactose',
    nome: 'Cauã Rodrigues Nogueira',
    escolaId: 'esc-02',
    turmaId: 't-02-4a',
    dataNascimento: '11/07/2016',
    responsavelNome: 'Antônia Rodrigues',
    responsavelContato: '(18) 98112-3344',
    frequenciaPercent: 68.5,
    situacao: SituacaoAluno.riscoEvasao,
    faltasConsecutivas: 6,
    bolsaFamilia: true,
    notasPorDisciplina: {
      'Língua Portuguesa': 5.0,
      'Matemática': 4.5,
      'Ciências': 5.5,
      'História': 5.0,
      'Geografia': 5.2,
      'Arte': 7.0,
      'Educação Física': 7.5,
    },
  ),
  AlunoEscolar(
    id: 'al-6',
    matricula: '2026.0279',
    sexo: 'Feminino',
    corRaca: 'Branca',
    nome: 'Sophia Albuquerque Castro',
    escolaId: 'esc-02',
    turmaId: 't-02-4a',
    dataNascimento: '19/04/2016',
    responsavelNome: 'Letícia Albuquerque',
    responsavelContato: '(18) 99778-5500',
    frequenciaPercent: 88.0,
    situacao: SituacaoAluno.aee,
    faltasConsecutivas: 1,
    temAee: true,
    deficiencias: {Deficiencia.baixaVisao},
    descricaoAee:
        'Baixa visão — material ampliado e contraste adaptado; atendimento '
        'na sala de recursos multifuncionais.',
    notasPorDisciplina: {
      'Língua Portuguesa': 8.0,
      'Matemática': 7.5,
      'Ciências': 8.2,
      'História': 8.0,
      'Geografia': 7.8,
      'Arte': 9.0,
      'Educação Física': 8.5,
    },
  ),
  AlunoEscolar(
    id: 'al-7',
    matricula: '2026.0412',
    sexo: 'Masculino',
    corRaca: 'Parda',
    usaTransporte: true,
    nome: 'Miguel Antunes Prado',
    escolaId: 'esc-03',
    turmaId: 't-03-9a',
    dataNascimento: '03/03/2011',
    responsavelNome: 'Rosana Antunes',
    responsavelContato: '(18) 99201-8812',
    frequenciaPercent: 73.9,
    situacao: SituacaoAluno.riscoEvasao,
    faltasConsecutivas: 3,
    notasPorDisciplina: {
      'Língua Portuguesa': 6.0,
      'Matemática': 5.4,
      'Ciências': 6.1,
      'História': 6.5,
      'Geografia': 6.2,
      'Arte': 7.8,
      'Educação Física': 8.1,
    },
  ),
  AlunoEscolar(
    id: 'al-8',
    matricula: '2026.0533',
    sexo: 'Feminino',
    corRaca: 'Não declarada',
    restricaoAlimentar: 'Alergia a amendoim',
    nome: 'Valentina Souza Reis',
    escolaId: 'esc-13',
    turmaId: 't-13-pI',
    dataNascimento: '17/08/2021',
    responsavelNome: 'Priscila Souza',
    responsavelContato: '(18) 98877-6610',
    frequenciaPercent: 70.2,
    situacao: SituacaoAluno.riscoEvasao,
    faltasConsecutivas: 5,
    bolsaFamilia: true,
    notasPorDisciplina: {},
  ),
  AlunoEscolar(
    id: 'al-9',
    matricula: '2026.0611',
    sexo: 'Masculino',
    corRaca: 'Indígena',
    nome: 'Arthur Lima Coelho',
    escolaId: 'esc-04',
    turmaId: 't-04-pII',
    dataNascimento: '25/01/2021',
    responsavelNome: 'Fernanda Lima',
    responsavelContato: '(18) 99654-0021',
    frequenciaPercent: 92.0,
    situacao: SituacaoAluno.aee,
    faltasConsecutivas: 0,
    temAee: true,
    descricaoAee:
        'Atraso no desenvolvimento da fala — acompanhamento com '
        'fonoaudiologia e comunicação alternativa na sala de referência.',
    notasPorDisciplina: {},
  ),
];

/// Solicitações das escolas à Secretaria, em vários pontos do caminho.
final solicitacoesDemo = <Solicitacao>[
  Solicitacao(
    id: 'sol-1',
    escolaId: 'esc-03',
    categoria: CategoriaSolicitacao.manutencao,
    titulo: 'Infiltração no telhado da ala do 7º ano',
    descricao:
        'Telhas quebradas após a chuva; precisa trocar e impermeabilizar a '
        'laje antes do próximo temporal.',
    prioridade: PrioridadeSolicitacao.urgente,
    status: StatusSolicitacao.enviada,
    dataAbertura: DateTime(2026, 10, 22),
    custoEstimado: 3800,
    orcamentos: const [
      Orcamento(
        fornecedor: 'Telhados Noroeste Ltda.',
        documento: '12.345.678/0001-90',
        valor: 3800,
        arquivo: 'orcamento-telhados-noroeste.pdf',
      ),
      Orcamento(
        fornecedor: 'Construmais Reformas',
        documento: '23.456.789/0001-01',
        valor: 4350,
        arquivo: 'orcamento-construmais.pdf',
      ),
    ],
    historico: [
      EventoSolicitacao(
        DateTime(2026, 10, 22),
        'EMEB Adelmo Almeida',
        'Solicitação enviada com 2 orçamentos.',
      ),
    ],
  ),
  Solicitacao(
    id: 'sol-2',
    escolaId: 'esc-03',
    categoria: CategoriaSolicitacao.limpeza,
    titulo: 'Limpeza e desinfecção da caixa d\'água',
    descricao:
        'A última limpeza foi em abril; a vigilância sanitária pede a cada '
        '6 meses. Reservatório de 10 mil litros.',
    prioridade: PrioridadeSolicitacao.media,
    status: StatusSolicitacao.emAnalise,
    dataAbertura: DateTime(2026, 10, 15),
    custoEstimado: 680,
    orcamentos: const [
      Orcamento(
        fornecedor: 'Águas Limpas Higienização',
        documento: '34.567.890/0001-12',
        valor: 680,
        arquivo: 'orcamento-aguas-limpas.pdf',
      ),
      Orcamento(
        fornecedor: 'Hidro Serviços Guararapes',
        documento: '45.678.901/0001-23',
        valor: 750,
        arquivo: 'orcamento-hidro.jpg',
      ),
      Orcamento(
        fornecedor: 'Sanear Prestadora',
        documento: '56.789.012/0001-34',
        valor: 820,
        arquivo: 'orcamento-sanear.pdf',
      ),
    ],
    historico: [
      EventoSolicitacao(
        DateTime(2026, 10, 15),
        'EMEB Adelmo Almeida',
        'Solicitação enviada com 3 orçamentos.',
      ),
      EventoSolicitacao(
        DateTime(2026, 10, 17),
        'Secretaria de Educação',
        'Em análise pelo setor de compras.',
      ),
    ],
  ),
  Solicitacao(
    id: 'sol-3',
    escolaId: 'esc-02',
    categoria: CategoriaSolicitacao.terceiros,
    titulo: 'Revisão da fiação do laboratório de informática',
    descricao: 'Tomadas aquecendo; disjuntor desarmando no período da tarde.',
    prioridade: PrioridadeSolicitacao.alta,
    status: StatusSolicitacao.emExecucao,
    dataAbertura: DateTime(2026, 10, 8),
    custoEstimado: 2150,
    orcamentos: const [
      Orcamento(
        fornecedor: 'Eletro Forte Instalações',
        documento: '67.890.123/0001-45',
        valor: 2150,
        arquivo: 'orcamento-eletro-forte.pdf',
      ),
      Orcamento(
        fornecedor: 'JR Elétrica',
        documento: '78.901.234/0001-56',
        valor: 2480,
        arquivo: 'orcamento-jr.pdf',
      ),
    ],
    orcamentoEscolhido: 0,
    valorLiberado: 2150,
    fonte: 'PDDE',
    historico: [
      EventoSolicitacao(
        DateTime(2026, 10, 8),
        'EMEB Prof.ª Ivete Abdo Theodoro de Oliveira',
        'Solicitação enviada com 2 orçamentos.',
      ),
      EventoSolicitacao(
        DateTime(2026, 10, 13),
        'Secretaria de Educação',
        'Verba liberada: R\$ 2.150 (PDDE) para Eletro Forte Instalações.',
      ),
      EventoSolicitacao(
        DateTime(2026, 10, 18),
        'EMEB Prof.ª Ivete Abdo Theodoro de Oliveira',
        'Serviço iniciado.',
      ),
    ],
  ),
  Solicitacao(
    id: 'sol-4',
    escolaId: 'esc-04',
    categoria: CategoriaSolicitacao.manutencao,
    titulo: 'Manutenção dos brinquedos do parquinho',
    descricao: 'Balanço com corrente solta e escorregador com farpas.',
    prioridade: PrioridadeSolicitacao.media,
    status: StatusSolicitacao.ajustes,
    dataAbertura: DateTime(2026, 10, 10),
    custoEstimado: 1200,
    orcamentos: const [
      Orcamento(
        fornecedor: 'Playground Center',
        documento: '89.012.345/0001-67',
        valor: 1200,
        arquivo: 'orcamento-playground.pdf',
      ),
    ],
    historico: [
      EventoSolicitacao(
        DateTime(2026, 10, 10),
        'Creche Elsa Fumie Umebayashi Nacagami',
        'Solicitação enviada com 1 orçamento.',
      ),
      EventoSolicitacao(
        DateTime(2026, 10, 14),
        'Secretaria de Educação',
        'Devolvida: anexar mais 2 orçamentos (pesquisa de preços).',
      ),
    ],
  ),
  Solicitacao(
    id: 'sol-5',
    escolaId: 'esc-11',
    categoria: CategoriaSolicitacao.compra,
    titulo: 'Troca do aquecedor de água do lactário',
    descricao: 'Equipamento sem aquecer; mamadeiras sendo aquecidas no fogão.',
    prioridade: PrioridadeSolicitacao.alta,
    status: StatusSolicitacao.enviada,
    dataAbertura: DateTime(2026, 10, 20),
    custoEstimado: 890,
    historico: [
      EventoSolicitacao(
        DateTime(2026, 10, 20),
        'Creche Prof.ª Neyde Arruda Hernandez',
        'Solicitação enviada sem orçamento.',
      ),
    ],
  ),
  Solicitacao(
    id: 'sol-6',
    escolaId: 'esc-01',
    categoria: CategoriaSolicitacao.manutencao,
    titulo: 'Troca de torneiras dos banheiros dos alunos',
    descricao: 'Torneiras com vazamento contínuo.',
    prioridade: PrioridadeSolicitacao.baixa,
    status: StatusSolicitacao.concluida,
    dataAbertura: DateTime(2026, 9, 25),
    custoEstimado: 640,
    orcamentos: const [
      Orcamento(
        fornecedor: 'Casa das Torneiras',
        documento: '90.123.456/0001-78',
        valor: 640,
        arquivo: 'orcamento-casa-torneiras.pdf',
      ),
    ],
    orcamentoEscolhido: 0,
    valorLiberado: 640,
    fonte: 'Recursos próprios (MDE)',
    historico: [
      EventoSolicitacao(
        DateTime(2026, 9, 25),
        'EMEB Dr. Antônio Pinto de Oliveira',
        'Solicitação enviada com 1 orçamento.',
      ),
      EventoSolicitacao(
        DateTime(2026, 9, 29),
        'Secretaria de Educação',
        'Verba liberada: R\$ 640 (Recursos próprios).',
      ),
      EventoSolicitacao(
        DateTime(2026, 10, 2),
        'EMEB Dr. Antônio Pinto de Oliveira',
        'Serviço concluído.',
      ),
    ],
  ),
  Solicitacao(
    id: 'sol-7',
    escolaId: 'esc-01',
    categoria: CategoriaSolicitacao.terceiros,
    titulo: 'Poda das árvores do pátio',
    descricao: 'Galhos sobre a fiação e encostando no telhado.',
    prioridade: PrioridadeSolicitacao.baixa,
    status: StatusSolicitacao.recusada,
    dataAbertura: DateTime(2026, 9, 18),
    custoEstimado: 1500,
    historico: [
      EventoSolicitacao(
        DateTime(2026, 9, 18),
        'EMEB Dr. Antônio Pinto de Oliveira',
        'Solicitação enviada sem orçamento.',
      ),
      EventoSolicitacao(
        DateTime(2026, 9, 22),
        'Secretaria de Educação',
        'Recusada: a poda é feita pela equipe da Prefeitura (Serviços '
            'Urbanos). Pedido encaminhado pra lá.',
      ),
    ],
  ),
];

const itensCensoDemo = <ItemCensoEscolar>[
  ItemCensoEscolar(
    id: 'cen-1',
    titulo: 'Alunos sem CPF ou certidão de nascimento',
    escolaId: 'esc-03',
    tipoPendencia: 'Documentação',
    quantidadeRegistros: 12,
    concluido: false,
  ),
  ItemCensoEscolar(
    id: 'cen-2',
    titulo: 'Profissionais sem turma ou componente atribuído',
    escolaId: 'esc-02',
    tipoPendencia: 'Quadro docente',
    quantidadeRegistros: 3,
    concluido: false,
  ),
  ItemCensoEscolar(
    id: 'cen-3',
    titulo: 'Turmas com divergência de horário',
    escolaId: 'esc-11',
    tipoPendencia: 'Calendário e turno',
    quantidadeRegistros: 2,
    concluido: false,
  ),
  ItemCensoEscolar(
    id: 'cen-4',
    titulo: 'Alunos com laudo sem marcação de AEE',
    escolaId: 'esc-13',
    tipoPendencia: 'Educação especial',
    quantidadeRegistros: 2,
    concluido: false,
  ),
  ItemCensoEscolar(
    id: 'cen-5',
    titulo: 'Endereços sem CEP válido',
    escolaId: 'esc-07',
    tipoPendencia: 'Cadastro',
    quantidadeRegistros: 0,
    concluido: true,
  ),
];

/// Acumulado de 2026 (exemplo).
const despesasDemo = <DespesaEscolar>[
  DespesaEscolar(
    id: 'desp-1',
    categoria: 'Remuneração dos profissionais',
    fonte: 'FUNDEB',
    valorOrcado: 6850000,
    valorLiquidado: 5640000,
  ),
  DespesaEscolar(
    id: 'desp-2',
    categoria: 'Alimentação escolar',
    fonte: 'PNAE + recursos próprios',
    valorOrcado: 520000,
    valorLiquidado: 431000,
  ),
  DespesaEscolar(
    id: 'desp-3',
    categoria: 'Transporte escolar',
    fonte: 'PNATE + recursos próprios',
    valorOrcado: 260000,
    valorLiquidado: 214500,
  ),
  DespesaEscolar(
    id: 'desp-4',
    categoria: 'Manutenção das unidades',
    fonte: 'Recursos próprios (MDE)',
    valorOrcado: 180000,
    valorLiquidado: 96300,
  ),
  DespesaEscolar(
    id: 'desp-5',
    categoria: 'Material pedagógico',
    fonte: 'PDDE + recursos próprios',
    valorOrcado: 140000,
    valorLiquidado: 128900,
  ),
];

const notificacoesDemo = <NotificacaoGestao>[
  NotificacaoGestao(
    id: 'notif-1',
    titulo: 'Alunos com frequência abaixo de 75%',
    mensagem:
        '4 alunos acompanhados estão abaixo de 75% de frequência. A busca '
        'ativa precisa ser registrada até sexta-feira.',
    data: 'Hoje, 08:12',
    tipo: TipoNotificacaoGestao.alertaEvasao,
  ),
  NotificacaoGestao(
    id: 'notif-2',
    titulo: 'Sistema Presença: registro do bimestre',
    mensagem:
        'Duas unidades estão com menos de 85% da frequência dos beneficiários '
        'do Bolsa Família informada.',
    data: 'Ontem, 16:40',
    tipo: TipoNotificacaoGestao.fechamentoBimestre,
  ),
  NotificacaoGestao(
    id: 'notif-3',
    titulo: 'Educacenso: conferência da matrícula',
    mensagem: '19 registros ainda têm pendência de cadastro.',
    data: '24/10/2026',
    tipo: TipoNotificacaoGestao.censoEscolar,
    lida: true,
  ),
  NotificacaoGestao(
    id: 'notif-4',
    titulo: 'Chamado urgente de infraestrutura',
    mensagem: 'EMEB Adelmo Almeida: infiltração no telhado da ala do 7º ano.',
    data: '22/10/2026',
    tipo: TipoNotificacaoGestao.manutencao,
    lida: true,
  ),
];

/// Prazos de referência — confirme as datas no calendário oficial de cada
/// órgão (Inep, MDS, FNDE).
const prazosDemo = <PrazoOficial>[
  PrazoOficial(
    titulo: 'Frequência dos beneficiários do Bolsa Família',
    orgao: 'MDS · Sistema Presença',
    data: '28/11/2026',
    diasRestantes: 32,
    relatorioId: 'presenca_pbf',
  ),
  PrazoOficial(
    titulo: 'Relatório bimestral de receitas e despesas',
    orgao: 'FNDE · SIOPE',
    data: '30/11/2026',
    diasRestantes: 34,
    relatorioId: 'fundeb',
  ),
  PrazoOficial(
    titulo: 'Fechamento do 4º bimestre e conselho de classe',
    orgao: 'Secretaria Municipal',
    data: '15/12/2026',
    diasRestantes: 49,
    relatorioId: 'boletim',
  ),
  PrazoOficial(
    titulo: 'Situação do aluno (2ª etapa do Censo)',
    orgao: 'Inep · Educacenso',
    data: 'fev/2027',
    diasRestantes: 100,
    relatorioId: 'rendimento',
  ),
];

// ── professores (fictícios) ─────────────────────────────────────────────

const professoresDemo = <Professor>[
  Professor(
    id: 'prof-01',
    nome: 'Prof.ª Juliana Prado',
    matriculaFuncional: 'PMG-1042',
    admissao: '03/02/2014',
    escolaridade: Escolaridade.especializacao,
    posGraduacao: 'Alfabetização e Letramento',
    formacaoContinuada: [
      'Pacto pela Alfabetização',
      'Educação inclusiva na sala comum',
    ],
    faltasJustificadas: 2,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.antecedentes,
      DocumentoProfessor.admissional,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-01',
    funcao: FuncaoProfessor.regente,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Pedagogia',
    cargaHoraria: 30,
    etapas: [Etapa.anosIniciais],
    email: 'juliana.prado@exemplo.edu',
  ),
  Professor(
    id: 'prof-02',
    nome: 'Prof. Diego Martins',
    matriculaFuncional: 'PMG-1107',
    admissao: '06/02/2026',
    formacaoContinuada: ['Currículo Paulista — anos iniciais'],
    faltasJustificadas: 3,
    faltasInjustificadas: 4,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.residencia,
      DocumentoProfessor.contaBancaria,
    },
    escolaId: 'esc-01',
    funcao: FuncaoProfessor.regente,
    vinculo: VinculoProfessor.contratado,
    formacao: 'Pedagogia',
    cargaHoraria: 30,
    etapas: [Etapa.anosIniciais],
  ),
  Professor(
    id: 'prof-03',
    nome: 'Prof.ª Renata Camargo',
    matriculaFuncional: 'PMG-0988',
    admissao: '01/03/2011',
    escolaridade: Escolaridade.especializacao,
    posGraduacao: 'Educação Especial e Inclusiva',
    formacaoContinuada: [
      'Comunicação alternativa',
      'TEA na escola',
      'Libras básico',
    ],
    faltasJustificadas: 1,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.antecedentes,
      DocumentoProfessor.admissional,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-01',
    funcao: FuncaoProfessor.aee,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Pedagogia — especialização em Educação Especial',
    cargaHoraria: 40,
    etapas: [Etapa.preEscola, Etapa.anosIniciais],
  ),
  Professor(
    id: 'prof-04',
    nome: 'Prof. Rafael Nogueira',
    matriculaFuncional: 'PMG-1150',
    admissao: '15/07/2019',
    formacaoContinuada: ['Jogos e brincadeiras na BNCC'],
    faltasJustificadas: 5,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.antecedentes,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-02',
    funcao: FuncaoProfessor.especialista,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Educação Física',
    cargaHoraria: 24,
    componente: 'Educação Física',
    etapas: [Etapa.anosIniciais],
  ),
  Professor(
    id: 'prof-05',
    nome: 'Prof.ª Patrícia Moura',
    matriculaFuncional: 'PMG-1011',
    admissao: '10/02/2016',
    escolaridade: Escolaridade.mestrado,
    posGraduacao: 'Mestrado em Educação (Unesp)',
    formacaoContinuada: ['Avaliação formativa'],
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.antecedentes,
      DocumentoProfessor.admissional,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-02',
    funcao: FuncaoProfessor.regente,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Pedagogia',
    cargaHoraria: 30,
    etapas: [Etapa.anosIniciais],
  ),
  Professor(
    id: 'prof-06',
    nome: 'Prof. André Lopes',
    matriculaFuncional: 'PMG-0876',
    admissao: '02/02/2009',
    escolaridade: Escolaridade.especializacao,
    posGraduacao: 'Leitura e produção de texto',
    formacaoContinuada: ['Prova Paulista — análise de resultados'],
    faltasJustificadas: 4,
    faltasInjustificadas: 1,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.antecedentes,
      DocumentoProfessor.admissional,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-03',
    funcao: FuncaoProfessor.especialista,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Letras — Português',
    cargaHoraria: 32,
    componente: 'Língua Portuguesa',
    etapas: [Etapa.anosFinais],
  ),
  Professor(
    id: 'prof-07',
    nome: 'Prof.ª Cristina Faria',
    matriculaFuncional: 'PMG-0902',
    admissao: '05/02/2026',
    formacaoContinuada: [],
    faltasJustificadas: 2,
    faltasInjustificadas: 6,
    documentos: {DocumentoProfessor.rgCpf, DocumentoProfessor.diploma},
    escolaId: 'esc-03',
    funcao: FuncaoProfessor.especialista,
    vinculo: VinculoProfessor.contratado,
    formacao: 'Matemática',
    cargaHoraria: 32,
    componente: 'Matemática',
    etapas: [Etapa.anosFinais],
  ),
  Professor(
    id: 'prof-08',
    nome: 'Prof. Sérgio Bastos',
    matriculaFuncional: 'PMG-0791',
    admissao: '20/03/2007',
    escolaridade: Escolaridade.especializacao,
    posGraduacao: 'Educação de Jovens e Adultos',
    formacaoContinuada: ['EJA e mundo do trabalho'],
    faltasJustificadas: 6,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.antecedentes,
      DocumentoProfessor.admissional,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-03',
    funcao: FuncaoProfessor.regente,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Pedagogia',
    cargaHoraria: 20,
    etapas: [Etapa.eja],
  ),
  Professor(
    id: 'prof-09',
    nome: 'Prof.ª Aline Ribeiro',
    matriculaFuncional: 'PMG-1203',
    admissao: '12/08/2020',
    formacaoContinuada: ['Primeira infância e o brincar', 'Primeiros socorros'],
    faltasJustificadas: 1,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.residencia,
      DocumentoProfessor.admissional,
      DocumentoProfessor.pisPasep,
      DocumentoProfessor.contaBancaria,
      DocumentoProfessor.titulo,
    },
    escolaId: 'esc-04',
    funcao: FuncaoProfessor.regente,
    vinculo: VinculoProfessor.efetivo,
    formacao: 'Pedagogia',
    cargaHoraria: 40,
    etapas: [Etapa.creche],
  ),
  Professor(
    id: 'prof-10',
    nome: 'Prof.ª Débora Alves',
    matriculaFuncional: 'PMG-1219',
    admissao: '09/02/2026',
    escolaridade: Escolaridade.graduacao,
    formacaoContinuada: ['Primeira infância e o brincar'],
    faltasInjustificadas: 2,
    documentos: {
      DocumentoProfessor.rgCpf,
      DocumentoProfessor.diploma,
      DocumentoProfessor.habilitacao,
      DocumentoProfessor.pisPasep,
    },
    escolaId: 'esc-13',
    funcao: FuncaoProfessor.regente,
    vinculo: VinculoProfessor.contratado,
    formacao: 'Pedagogia',
    cargaHoraria: 30,
    etapas: [Etapa.preEscola],
  ),
];

// ── contas a pagar e a receber (exemplo, datas a partir de hoje) ───────

List<ContaFinanceira> contasDemo(DateTime hoje) {
  DateTime d(int dias) =>
      DateTime(hoje.year, hoje.month, hoje.day).add(Duration(days: dias));
  return [
    ContaFinanceira(
      id: 'cp-1',
      tipo: TipoConta.pagar,
      descricao: 'Gêneros alimentícios — hortifrúti de outubro',
      favorecido: 'Cooperativa da Agricultura Familiar (exemplo)',
      categoria: 'Alimentação escolar',
      fonte: 'PNAE',
      valor: 38420,
      vencimento: d(-3),
      documento: 'NF 4.512 · Empenho 1.204/2026',
    ),
    ContaFinanceira(
      id: 'cp-2',
      tipo: TipoConta.pagar,
      descricao: 'Transporte escolar — rotas rurais (medição de outubro)',
      favorecido: 'Viação Rota Escolar Ltda. (exemplo)',
      categoria: 'Transporte escolar',
      fonte: 'PNATE + recursos próprios',
      valor: 46800,
      vencimento: d(4),
      documento: 'NF 982 · Contrato 018/2025',
    ),
    ContaFinanceira(
      id: 'cp-3',
      tipo: TipoConta.pagar,
      descricao: 'Energia elétrica das unidades',
      favorecido: 'Distribuidora de energia',
      categoria: 'Manutenção das unidades',
      fonte: 'Recursos próprios (MDE)',
      valor: 21960,
      vencimento: d(6),
      documento: 'Fatura agrupada 10/2026',
    ),
    ContaFinanceira(
      id: 'cp-4',
      tipo: TipoConta.pagar,
      descricao: 'Troca de telhas e impermeabilização — ala do 7º ano',
      favorecido: 'Construtora Exemplo ME',
      categoria: 'Manutenção das unidades',
      fonte: 'Recursos próprios (MDE)',
      valor: 3800,
      vencimento: d(15),
      documento: 'Ordem de serviço 77/2026',
      escolaId: 'esc-03',
    ),
    ContaFinanceira(
      id: 'cp-5',
      tipo: TipoConta.pagar,
      descricao: 'Kits de material pedagógico — educação infantil',
      favorecido: 'Papelaria e Livraria Exemplo',
      categoria: 'Material pedagógico',
      fonte: 'PDDE',
      valor: 12350,
      vencimento: d(22),
      documento: 'NF 3.307',
    ),
    ContaFinanceira(
      id: 'cp-6',
      tipo: TipoConta.pagar,
      descricao: 'Água e esgoto das unidades',
      favorecido: 'Serviço de água do município',
      categoria: 'Manutenção das unidades',
      fonte: 'Recursos próprios (MDE)',
      valor: 8740,
      vencimento: d(-12),
      quitadaEm: d(-13),
      documento: 'Fatura 09/2026',
    ),
    ContaFinanceira(
      id: 'cp-7',
      tipo: TipoConta.pagar,
      descricao: 'Gêneros alimentícios — estocáveis de setembro',
      favorecido: 'Atacadista Exemplo Ltda.',
      categoria: 'Alimentação escolar',
      fonte: 'PNAE + recursos próprios',
      valor: 52190,
      vencimento: d(-20),
      quitadaEm: d(-21),
      documento: 'NF 11.870',
    ),
    ContaFinanceira(
      id: 'cp-8',
      tipo: TipoConta.pagar,
      descricao: 'Aquecedor de água do lactário',
      favorecido: 'Comercial de Equipamentos Exemplo',
      categoria: 'Manutenção das unidades',
      fonte: 'PDDE',
      valor: 890,
      vencimento: d(2),
      documento: 'Orçamento aprovado 31/2026',
      escolaId: 'esc-11',
    ),
    ContaFinanceira(
      id: 'cr-1',
      tipo: TipoConta.receber,
      descricao: 'Complementação da União ao FUNDEB (VAAT)',
      favorecido: 'FNDE / Tesouro Nacional',
      categoria: 'Repasse federal',
      fonte: 'FUNDEB',
      valor: 612000,
      vencimento: d(9),
      documento: 'Portaria de repasse mensal',
    ),
    ContaFinanceira(
      id: 'cr-2',
      tipo: TipoConta.receber,
      descricao: 'PNAE — 8ª parcela',
      favorecido: 'FNDE',
      categoria: 'Repasse federal',
      fonte: 'PNAE',
      valor: 41880,
      vencimento: d(-2),
      documento: 'Cronograma FNDE 2026',
    ),
    ContaFinanceira(
      id: 'cr-3',
      tipo: TipoConta.receber,
      descricao: 'PNATE — 3ª parcela',
      favorecido: 'FNDE',
      categoria: 'Repasse federal',
      fonte: 'PNATE',
      valor: 19260,
      vencimento: d(18),
      documento: 'Cronograma FNDE 2026',
    ),
    ContaFinanceira(
      id: 'cr-4',
      tipo: TipoConta.receber,
      descricao: 'Quota municipal do salário-educação',
      favorecido: 'FNDE',
      categoria: 'Repasse federal',
      fonte: 'Salário-educação',
      valor: 73400,
      vencimento: d(-9),
      quitadaEm: d(-9),
      documento: 'Crédito em conta 10/2026',
    ),
    ContaFinanceira(
      id: 'cr-5',
      tipo: TipoConta.receber,
      descricao: 'Convênio estadual de transporte de alunos',
      favorecido: 'Secretaria Estadual da Educação',
      categoria: 'Convênio',
      fonte: 'Recursos estaduais',
      valor: 38500,
      vencimento: d(25),
      documento: 'Termo de convênio 112/2025',
    ),
  ];
}

// ── 5º ano A da esc-01 completo (lista da turma) ─────────────────────────
//
// Alunos fictícios com base real:
// • nomes: mais frequentes no Censo 2022 (IBGE) — Miguel, Helena, Heitor,
//   Theo e Gael entre os nascidos na década atual; Lucas, Gabriel, Pedro,
//   João, Julia, Ana e Maria no ranking geral; sobrenomes: os 10 mais
//   comuns (Silva, Santos, Oliveira, Souza, Pereira, Ferreira, Lima, Alves,
//   Rodrigues, Costa);
// • cor/raça: proporção nacional do Censo 2022 (parda 45,3%, branca 43,5%,
//   preta 10,2%, indígena 0,8%, amarela 0,4%);
// • idade: 5º ano em 2026 = nascidos de 1/4/2015 a 31/3/2016 (corte etário
//   de 31/3, Resolução CNE/CEB nº 2/2018);
// • endereços: logradouros, bairros e CEPs reais de Guararapes (ViaCEP).

const enderecosReaisGuararapes = [
  ('16700-063', 'Rua Duque de Caxias', 'Centro'),
  ('16708-026', 'Rua Duque de Caxias', 'Jardim Brasil'),
  ('16700-131', 'Rua Duque de Caxias', 'Jardim Dom Luiz Orione I'),
  ('16708-062', 'Rua Duque de Caxias', 'Residencial Antonio Portugues'),
  ('16708-008', 'Rua Rio de Janeiro', 'Jardim Tiradentes'),
  ('16708-116', 'Avenida Tiradentes', 'Jardim Industrial'),
  ('16708-170', 'Avenida Tiradentes', 'Jardim São Vicente'),
  (
    '16708-282',
    'Avenida Tiradentes',
    'Conjunto Habitacional Tenente Rio Branco Antunes',
  ),
  ('16708-352', 'Avenida Tiradentes', 'Residencial Santo Antônio'),
  ('16700-100', 'Rua Marechal Deodoro', 'Jardim Acapulco'),
  ('16700-374', 'Rua Marechal Deodoro', 'Jardim São Judas Tadeu II'),
  ('16700-009', 'Rua Marechal Deodoro', 'Centro'),
  ('16700-017', 'Rua Campos Sales', 'Centro'),
  ('16700-368', 'Rua Campos Sales', 'Jardim São Judas Tadeu II'),
  ('16700-102', 'Avenida Marechal Floriano', 'Jardim Acapulco'),
  ('16700-372', 'Avenida Marechal Floriano', 'Jardim São Judas Tadeu II'),
  ('16700-110', 'Avenida Marechal Floriano', 'Jardim Pioneiro'),
  ('16708-006', 'Rua Minas Gerais', 'Jardim Tiradentes'),
  ('16700-302', 'Avenida Rio Branco', 'Jardim São Judas Tadeu I'),
  ('16700-206', 'Avenida Rio Branco', 'Portal das Palmeiras'),
  ('16708-066', 'Avenida Rio Branco', 'Residencial Antonio Portugues'),
];

const _meninos = [
  'Miguel',
  'Heitor',
  'Theo',
  'Gael',
  'Pedro',
  'Gabriel',
  'Lucas',
  'João',
];
const _meninas = [
  'Helena',
  'Julia',
  'Ana Julia',
  'Maria Clara',
  'Ana Clara',
  'Maria Eduarda',
  'Ana',
  'Maria',
];
const _sobrenomes = [
  'Silva',
  'Santos',
  'Oliveira',
  'Souza',
  'Pereira',
  'Ferreira',
  'Lima',
  'Alves',
  'Rodrigues',
  'Costa',
];
const _maes = [
  'Juliana',
  'Fernanda',
  'Patricia',
  'Adriana',
  'Marcia',
  'Francisca',
  'Antonia',
  'Ana Paula',
];

String _corCenso(double x) => x < .453
    ? 'Parda'
    : x < .888
    ? 'Branca'
    : x < .990
    ? 'Preta'
    : x < .998
    ? 'Indígena'
    : 'Amarela';

final List<AlunoEscolar> alunosGeradosDemo = () {
  final r = math.Random(2026);
  final usados = <String>{'Lucas Gabriel Silveira', 'Enzo Gabriel Ferreira'};
  final lista = <AlunoEscolar>[];
  for (var i = 0; lista.length < 24; i++) {
    final menina = i.isOdd;
    final nome1 = (menina ? _meninas : _meninos)[r.nextInt(8)];
    final sob = _sobrenomes[r.nextInt(10)];
    final nome = '$nome1 ${_sobrenomes[r.nextInt(10)]} $sob';
    if (!usados.add(nome)) continue;
    final nasc = DateTime(2015, 4, 1).add(Duration(days: r.nextInt(365)));
    final (cep, rua, bairro) =
        enderecosReaisGuararapes[r.nextInt(enderecosReaisGuararapes.length)];
    final n = lista.length + 10;
    String dd(int v) => v.toString().padLeft(2, '0');
    double nota() => (55 + r.nextInt(46)) / 10;
    lista.add(
      AlunoEscolar(
        id: 'al-5a-$n',
        matricula: '2026.${(300 + n).toString().padLeft(4, '0')}',
        nome: nome,
        sexo: menina ? 'Feminino' : 'Masculino',
        corRaca: _corCenso(r.nextDouble()),
        escolaId: 'esc-01',
        turmaId: 't-01-5a',
        dataNascimento: '${dd(nasc.day)}/${dd(nasc.month)}/${nasc.year}',
        responsavelNome: '${_maes[r.nextInt(_maes.length)]} $sob',
        responsavelParentesco: 'Mãe',
        responsavelContato:
            '(18) 99${r.nextInt(900) + 100}-${r.nextInt(9000) + 1000}',
        endereco: '$rua, ${r.nextInt(1800) + 20}',
        bairro: bairro,
        cep: cep,
        naturalidade: 'Guararapes/SP',
        frequenciaPercent: 85 + r.nextInt(150) / 10,
        situacao: SituacaoAluno.regular,
        faltasConsecutivas: 0,
        notasPorDisciplina: {for (final d in _notasBoas.keys) d: nota()},
      ),
    );
  }
  return lista;
}();

/// Crianças do Pré I A da EMEB Luzia Deangelo Sanches (t-13-pI), para o
/// portfólio infantil. Nove nasceram na faixa do Pré I e três na do Pré II
/// (corte de 31/3, Resolução CNE/CEB nº 2/2018): turma multisseriada, e a
/// série efetiva de cada criança sai da data de nascimento.
final List<AlunoEscolar> alunosInfantisDemo = () {
  final r = math.Random(413);
  final usados = <String>{};
  final lista = <AlunoEscolar>[];
  for (var i = 0; lista.length < 12; i++) {
    final menina = i.isEven;
    final nome1 = (menina ? _meninas : _meninos)[r.nextInt(8)];
    final sob = _sobrenomes[r.nextInt(10)];
    final nome = '$nome1 ${_sobrenomes[r.nextInt(10)]} $sob';
    if (!usados.add(nome)) continue;
    final pre2 = lista.length >= 9;
    final nasc = (pre2 ? DateTime(2020, 4, 1) : DateTime(2021, 4, 1)).add(
      Duration(days: r.nextInt(364)),
    );
    final (cep, rua, bairro) =
        enderecosReaisGuararapes[r.nextInt(enderecosReaisGuararapes.length)];
    final n = lista.length + 1;
    String dd(int v) => v.toString().padLeft(2, '0');
    lista.add(
      AlunoEscolar(
        id: 'al-pi-$n',
        matricula: '2026.${(500 + n).toString().padLeft(4, '0')}',
        nome: nome,
        sexo: menina ? 'Feminino' : 'Masculino',
        corRaca: _corCenso(r.nextDouble()),
        escolaId: 'esc-13',
        turmaId: 't-13-pI',
        dataNascimento: '${dd(nasc.day)}/${dd(nasc.month)}/${nasc.year}',
        responsavelNome: '${_maes[r.nextInt(_maes.length)]} $sob',
        responsavelParentesco: 'Mãe',
        responsavelContato:
            '(18) 99${r.nextInt(900) + 100}-${r.nextInt(9000) + 1000}',
        endereco: '$rua, ${r.nextInt(1800) + 20}',
        bairro: bairro,
        cep: cep,
        naturalidade: 'Guararapes/SP',
        frequenciaPercent: 80 + r.nextInt(190) / 10,
        situacao: SituacaoAluno.regular,
        faltasConsecutivas: 0,
        notasPorDisciplina: const {},
      ),
    );
  }
  return lista;
}();
