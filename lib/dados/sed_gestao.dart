import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'estado_gestao.dart';
import 'indicacoes_gestao.dart'
    show coordenadasEscolas, coordenadasRuas, distanciaKm;
import 'modelos_gestao.dart';

// Integração com a Secretaria Escolar Digital (SED/SEDUC-SP) — serviços do
// Cadastro de Alunos (NCA), itens 1496 a 1537 do TR.
//
// Dois modos: "simulado" responde com os dados desta rede, no formato JSON,
// sem gravar nada na SED; "SED" chama o endereço configurado com o token
// obtido no login do usuário de integração. Os caminhos de cada serviço
// ficam editáveis porque dependem da documentação entregue pela SEDUC na
// homologação; sem credenciais, o modo SED não funciona.

enum ModoSed { simulado, sed }

class ServicoSed {
  const ServicoSed(
    this.codigo,
    this.nome,
    this.item,
    this.parametros, {
    this.grava = false,
  });
  final String codigo;
  final String nome;
  final int item;
  final List<String> parametros;

  /// Altera dados na SED (criação, manutenção, encerramento…).
  final bool grava;
}

const servicosSed = [
  ServicoSed('NCA002', 'Lista de alunos cadastrados', 1497, ['escola']),
  ServicoSed('NCA003', 'Ficha do aluno', 1498, ['ra']),
  ServicoSed('NCA004', 'Lista de matrículas do aluno', 1499, ['ra']),
  ServicoSed('NCA005', 'Exibição de matrícula', 1500, ['matricula']),
  ServicoSed('NCA006', 'Inscrições do aluno', 1526, ['ra']),
  ServicoSed('NCA007', 'Inscrições acadêmicas', 1527, [
    'escola',
    'ano',
    'tipo',
  ]),
  ServicoSed('NCA008', 'Relação de classes', 1501, ['escola', 'ano']),
  ServicoSed('NCA009', 'Formação da classe', 1502, ['turma']),
  ServicoSed('NCA011', 'Criação de matrículas', 1503, [
    'ra',
    'turma',
    'tipo',
  ], grava: true),
  ServicoSed('NCA012', 'Inscrição para transferência', 1504, [
    'ra',
    'escolaDestino',
  ], grava: true),
  ServicoSed('NCA016', 'Criação da ficha do aluno', 1505, [
    'nome',
    'nascimento',
    'mae',
  ], grava: true),
  ServicoSed('NCA017', 'Manutenção da ficha do aluno', 1506, [
    'ra',
    'campo',
    'valor',
  ], grava: true),
  ServicoSed('NCA018', 'Busca de aluno por dados', 1507, [
    'nome',
    'mae',
    'nascimento',
    'escola',
  ]),
  ServicoSed('NCA025', 'Manutenção de inscrições', 1528, [
    'inscricao',
    'situacao',
  ], grava: true),
  ServicoSed('NCA027', 'Associação de irmãos', 1508, [
    'ra',
    'raIrmao',
    'gemeo',
  ], grava: true),
  ServicoSed('NCA028', 'Desassociação de irmãos', 1509, [
    'ra',
    'raIrmao',
  ], grava: true),
  ServicoSed('NCA029', 'Validação da ficha do aluno', 1510, ['ra']),
  ServicoSed('NCA030', 'Remanejamento de matrículas', 1511, [
    'matricula',
    'turmaDestino',
  ], grava: true),
  ServicoSed('NCA031', 'Reclassificação de matrícula', 1529, [
    'matricula',
    'serie',
  ], grava: true),
  ServicoSed('NCA032', 'Troca de aluno entre turmas', 1512, [
    'matricula',
    'turmaDestino',
  ], grava: true),
  ServicoSed('NCA033', 'Baixa de ficha por falecimento', 1513, [
    'ra',
    'data',
  ], grava: true),
  ServicoSed('NCA034', 'Exclusão de matrículas ativas', 1514, [
    'matricula',
  ], grava: true),
  ServicoSed('NCA035', 'Encerramento de matrículas', 1515, [
    'matricula',
    'motivo',
  ], grava: true),
  ServicoSed('NCA036', 'Estorno de matrículas encerradas', 1516, [
    'matricula',
  ], grava: true),
  ServicoSed('NCA037', 'Classificação por número de chamada', 1517, [
    'turma',
    'criterio',
  ], grava: true),
  ServicoSed('NCA038', 'Alteração de número de chamada', 1518, [
    'matricula',
    'numero',
  ], grava: true),
  ServicoSed('NCA041', 'Certificado de conclusão (base64)', 1530, ['ra']),
  ServicoSed('NCA042', 'Histórico escolar (base64)', 1531, ['ra']),
  ServicoSed('NCA045', 'Criação de turmas', 1519, [
    'escola',
    'serie',
    'turno',
  ], grava: true),
  ServicoSed('NCA046', 'Manutenção de turmas', 1520, [
    'turma',
    'campo',
    'valor',
  ], grava: true),
  ServicoSed('NCA047', 'Exclusão de turmas', 1521, ['turma'], grava: true),
  ServicoSed('NCA048', 'Consulta de turmas', 1522, ['turma']),
  ServicoSed('NCA049', 'Inclusão de rendimento escolar', 1523, [
    'matricula',
    'resultado',
  ], grava: true),
  ServicoSed('NCA050', 'Manutenção de rendimento escolar', 1524, [
    'matricula',
    'resultado',
  ], grava: true),
  ServicoSed('NCA055', 'Foto do aluno (base64)', 1532, ['ra']),
  ServicoSed('NCA057', 'Tipos de classes', 1533, []),
  ServicoSed('NCA101', 'Diretorias de ensino', 1534, []),
  ServicoSed('NCA102', 'Municípios por diretoria', 1535, ['diretoria']),
  ServicoSed('NCA103', 'Escolas por município', 1536, ['municipio', 'rede']),
  ServicoSed('NCA104', 'Tabelas de domínio', 1537, ['tabela']),
  ServicoSed('NCA122', 'Consulta de rendimento da classe', 1525, ['turma']),
  ServicoSed('NCA001', 'Validar usuário (token)', 1543, ['usuario']),
  ServicoSed('NCA015', 'Cancelar inscrição/definição', 1544, [
    'ra',
    'escola',
    'ano',
  ], grava: true),
  ServicoSed('NCA051', 'Consulta responsável do aluno', 1545, ['ra']),
  ServicoSed('NCA052', 'Excluir responsável do aluno', 1546, [
    'ra',
    'cpfResponsavel',
  ], grava: true),
  ServicoSed('NCA053', 'Adicionar/alterar responsável', 1547, [
    'ra',
    'nome',
    'cpfResponsavel',
  ], grava: true),
  ServicoSed('NCA114', 'Unidades por escola', 1538, ['escola']),
  ServicoSed('NCA115', 'Escola próxima', 1539, ['ra']),
  ServicoSed('NCA123', 'Consulta atividade complementar', 1540, [
    'escola',
    'ano',
  ]),
  ServicoSed('NCA126', 'Consulta quadro resumo', 1541, ['escola', 'ano']),
  ServicoSed('NCA127', 'Consulta escolas nominais', 1542, ['nome']),
];

class ConfigSed {
  const ConfigSed({
    this.modo = ModoSed.simulado,
    this.baseUrl = '',
    this.usuario = '',
    this.senha = '',
    this.caminhos = const {},
  });
  final ModoSed modo;
  final String baseUrl;
  final String usuario;
  final String senha;

  /// Código do serviço → caminho relativo (da documentação da SEDUC).
  final Map<String, String> caminhos;

  ConfigSed copiar({
    ModoSed? modo,
    String? baseUrl,
    String? usuario,
    String? senha,
    Map<String, String>? caminhos,
  }) => ConfigSed(
    modo: modo ?? this.modo,
    baseUrl: baseUrl ?? this.baseUrl,
    usuario: usuario ?? this.usuario,
    senha: senha ?? this.senha,
    caminhos: caminhos ?? this.caminhos,
  );
}

class ChamadaSed {
  const ChamadaSed({
    required this.em,
    required this.codigo,
    required this.modo,
    required this.parametros,
    required this.status,
    required this.resposta,
    required this.usuario,
  });
  final DateTime em;
  final String codigo;
  final ModoSed modo;
  final Map<String, String> parametros;
  final int status;
  final String resposta;
  final String usuario;
}

class EstadoSed {
  const EstadoSed({this.config = const ConfigSed(), this.chamadas = const []});
  final ConfigSed config;
  final List<ChamadaSed> chamadas;
}

String _json(Object o) => const JsonEncoder.withIndent('  ').convert(o);

class SedNotifier extends Notifier<EstadoSed> {
  @override
  EstadoSed build() => const EstadoSed();

  void configurar(ConfigSed c) =>
      state = EstadoSed(config: c, chamadas: state.chamadas);

  Future<ChamadaSed> chamar(
    String codigo,
    Map<String, String> p, {
    http.Client? cliente,
  }) async {
    final c = state.config;
    final (int, String) r;
    if (c.modo == ModoSed.simulado) {
      r = simular(codigo, p);
    } else {
      r = await _real(codigo, p, cliente ?? http.Client());
    }
    final ch = ChamadaSed(
      em: DateTime.now(),
      codigo: codigo,
      modo: c.modo,
      parametros: p,
      status: r.$1,
      resposta: r.$2,
      usuario: ref.read(usuarioGestaoProvider).nome,
    );
    state = EstadoSed(config: c, chamadas: [...state.chamadas, ch]);
    return ch;
  }

  Future<(int, String)> _real(
    String codigo,
    Map<String, String> p,
    http.Client cli,
  ) async {
    final c = state.config;
    final caminho = c.caminhos[codigo] ?? '';
    if (c.baseUrl.isEmpty || caminho.isEmpty) {
      return (
        0,
        'Configure o endereço da SED e o caminho do $codigo (documentação da SEDUC)',
      );
    }
    if (c.usuario.isEmpty || c.senha.isEmpty) {
      return (0, 'Informe o usuário e a senha de integração');
    }
    try {
      final login = c.caminhos['login'] ?? '';
      if (login.isEmpty) return (0, 'Configure o caminho do login (token)');
      final auth = await cli.get(
        Uri.parse('${c.baseUrl}$login'),
        headers: {
          'Authorization':
              'Basic ${base64Encode(utf8.encode('${c.usuario}:${c.senha}'))}',
        },
      );
      if (auth.statusCode != 200) {
        return (auth.statusCode, 'Login recusado pela SED: ${auth.body}');
      }
      final token =
          (jsonDecode(auth.body) as Map)['outAutenticacao']?.toString() ??
          auth.body;
      final res = await cli.get(
        Uri.parse('${c.baseUrl}$caminho').replace(queryParameters: p),
        headers: {'Authorization': 'Bearer $token'},
      );
      return (res.statusCode, res.body);
    } catch (e) {
      return (0, 'Falha de conexão: $e');
    }
  }

  // ── simulador: responde com os dados desta rede ────────────────────────

  (int, String) simular(String codigo, Map<String, String> p) {
    final alunos = ref.read(alunosRedeProvider);
    final mats = ref.read(matriculasRedeProvider);
    final turmas = ref.read(turmasRedeProvider);
    final escolas = ref.read(escolasRedeProvider);
    final s = servicosSed.where((x) => x.codigo == codigo).firstOrNull;
    if (s == null) return (404, _json({'erro': 'Serviço desconhecido'}));
    for (final k in s.parametros) {
      if (k != 'tipo' &&
          k != 'gemeo' &&
          k != 'rede' &&
          (p[k] ?? '').trim().isEmpty &&
          s.parametros.isNotEmpty) {
        return (400, _json({'erro': 'Parâmetro obrigatório: $k'}));
      }
    }
    AlunoEscolar? aluno(String? ra) => alunos
        .where((a) => a.ra == ra || a.matricula == ra || a.id == ra)
        .firstOrNull;
    Map<String, Object?> ficha(AlunoEscolar a) => {
      'outRA': raDe(a),
      'outNomeAluno': a.nome,
      'outDataNascimento': a.dataNascimento,
      'outSexo': a.sexo,
      'outCorRaca': a.corRaca,
      'outNomeMae': a.nomeMae,
      'outEndereco': {
        'logradouro': a.endereco,
        'bairro': a.bairro,
        'cep': a.cep,
        'cidade': 'Guararapes',
        'uf': 'SP',
      },
      'outDocumentos': {
        'certidao': a.certidaoNascimento,
        'cpf': a.cpf.isEmpty ? null : '***.***.***-**',
      },
    };
    Map<String, Object?> matricula(Matricula m) => {
      'outNumMatricula': m.numero,
      'outRA': alunos.where((a) => a.id == m.alunoId).map(raDe).firstOrNull,
      'outEscola': escolaPorId(escolas, m.escolaId)?.nome,
      'outCodTurma': m.turmaId,
      'outAnoLetivo': m.anoLetivo,
      'outSituacao': m.ativa ? 'Ativa' : 'Encerrada',
      'outData': m.data.toIso8601String().substring(0, 10),
    };
    Map<String, Object?> turma(TurmaEscolar t) => {
      'outCodTurma': t.id,
      'outNome': t.nome,
      'outTipoEnsino': t.etapa.nome,
      'outSerie': t.nome.split(' ').take(2).join(' '),
      'outTurno': t.turno,
      'outHorario': t.turno == 'Manhã'
          ? '07:00-11:30'
          : t.turno == 'Tarde'
          ? '13:00-17:30'
          : t.turno == 'Noite'
          ? '19:00-22:30'
          : '07:00-17:00',
      'outEscola': escolaPorId(escolas, t.escolaId)?.nome,
    };
    final ok = switch (codigo) {
      'NCA002' => {
        'outAlunos': [
          for (final a in alunos)
            if (a.escolaId == p['escola'])
              {'outRA': raDe(a), 'outNomeAluno': a.nome},
        ],
      },
      'NCA003' => aluno(p['ra']) == null ? null : ficha(aluno(p['ra'])!),
      'NCA004' =>
        aluno(p['ra']) == null
            ? null
            : {
                'outMatriculas': [
                  for (final m in mats)
                    if (m.alunoId == aluno(p['ra'])!.id) matricula(m),
                ],
              },
      'NCA005' =>
        mats
            .where((m) => m.numero == p['matricula'])
            .map(matricula)
            .firstOrNull,
      'NCA008' => {
        'outClasses': [
          for (final t in turmas)
            if (t.escolaId == p['escola']) turma(t),
        ],
      },
      'NCA009' || 'NCA048' || 'NCA122' =>
        turmas
            .where((t) => t.id == p['turma'])
            .map(
              (t) => {
                ...turma(t),
                'outAlunos': [
                  for (final m in mats)
                    if (m.turmaId == t.id)
                      {
                        'outRA': alunos
                            .where((a) => a.id == m.alunoId)
                            .firstOrNull
                            ?.matricula,
                        'outSituacao': m.ativa ? 'Ativa' : 'Encerrada',
                        if (codigo == 'NCA122')
                          'outRendimento':
                              (alunos
                                          .where((a) => a.id == m.alunoId)
                                          .firstOrNull
                                          ?.mediaGeral ??
                                      10) >=
                                  6
                              ? 'Aprovado'
                              : 'Retido',
                      },
                ],
              },
            )
            .firstOrNull,
      'NCA018' => {
        'outAlunos': [
          for (final a in alunos)
            if (a.nome.toLowerCase().contains(p['nome']!.toLowerCase()) &&
                a.dataNascimento == p['nascimento'] &&
                a.escolaId == p['escola'])
              {'outRA': raDe(a), 'outNomeAluno': a.nome},
        ],
      },
      'NCA029' =>
        aluno(p['ra']) == null
            ? null
            : {
                'outInconsistencias': [
                  if (aluno(p['ra'])!.nomeMae.isEmpty)
                    'Nome da mãe não informado',
                  if (aluno(p['ra'])!.certidaoNascimento.isEmpty)
                    'Certidão de nascimento não informada',
                  if (aluno(p['ra'])!.cep.isEmpty) 'CEP não informado',
                ],
              },
      'NCA006' || 'NCA007' => {'outInscricoes': const []},
      'NCA041' || 'NCA042' || 'NCA055' =>
        aluno(p['ra']) == null
            ? null
            : {
                'outArquivoBase64': base64Encode(
                  utf8.encode('Documento simulado de ${aluno(p['ra'])!.nome}'),
                ),
              },
      'NCA057' => {
        'outTiposClasse': [
          'Regular',
          'Multisseriada',
          'Atendimento Educacional Especializado',
          'Atividade complementar',
        ],
      },
      'NCA101' => {
        'outDiretorias': [
          {
            'outCodigo': 'sim',
            'outNome': 'Diretoria de Ensino da região (simulado)',
          },
        ],
      },
      'NCA102' => {
        'outMunicipios': [
          {'outNome': 'Guararapes'},
        ],
      },
      'NCA103' => {
        'outEscolas': [
          for (final e in escolas)
            {
              'outCodigo': e.codigoInep,
              'outNome': e.nome,
              'outEndereco': '${e.endereco} — ${e.bairro}',
            },
        ],
      },
      'NCA104' => {'outTabela': p['tabela'], 'outItens': gruposRacaDominio},
      'NCA001' => {
        'outAutenticacao':
            'token-simulado-${DateTime.now().millisecondsSinceEpoch}',
        'outValidade': '1 hora',
      },
      'NCA051' =>
        aluno(p['ra']) == null
            ? null
            : {
                'outResponsavel': {
                  'outNome': aluno(p['ra'])!.responsavelNome,
                  'outParentesco': aluno(p['ra'])!.responsavelParentesco,
                  'outTelefone': aluno(p['ra'])!.responsavelContato,
                },
              },
      'NCA114' => {
        'outUnidades': [
          for (final e in escolas)
            if (e.id == p['escola'])
              {
                'outCodigo': e.codigoInep,
                'outNome': e.nome,
                'outEndereco': e.endereco,
              },
        ],
      },
      'NCA115' =>
        aluno(p['ra']) == null
            ? null
            : {'outEscolaProxima': escolaProxima(aluno(p['ra'])!, escolas)},
      'NCA123' => {'outAtividades': const []},
      'NCA126' => {
        'outQuadro': [
          for (final t in turmas)
            if (t.escolaId == p['escola'])
              {
                'outTurma': t.nome,
                'outTurno': t.turno,
                'outCapacidade': t.capacidade,
                'outMatriculados': mats
                    .where((m) => m.turmaId == t.id && m.ativa)
                    .length,
              },
        ],
      },
      'NCA127' => {
        'outEscolas': [
          for (final e in escolas)
            if (e.nome.toLowerCase().contains(p['nome']!.toLowerCase()))
              {'outCodigo': e.codigoInep, 'outNome': e.nome},
        ],
      },
      _ => {
        'outSucesso': true,
        'outMensagem':
            'Simulado: a operação ${s.nome} seria enviada à SED com ${_json(p)}. Nada foi gravado.',
      },
    };
    if (ok == null) return (404, _json({'erro': 'Registro não encontrado'}));
    return (200, _json(ok));
  }
}

/// Escola mais próxima em linha reta do endereço do aluno (NCA115).
String? escolaProxima(AlunoEscolar a, List<EscolaMunicipal> escolas) {
  final c = coordenadasRuas[a.endereco.split(',').first.trim()];
  if (c == null) return null;
  EscolaMunicipal? melhor;
  var dist = double.infinity;
  for (final e in escolas) {
    final x = coordenadasEscolas[e.id];
    if (x == null) continue;
    final d = distanciaKm(c, x);
    if (d < dist) {
      dist = d;
      melhor = e;
    }
  }
  return melhor == null
      ? null
      : '${melhor.codigoInep} — ${melhor.nome} (${dist.toStringAsFixed(2)} km)';
}

/// RA da SED; enquanto não sincroniza, a matrícula da rede.
String raDe(AlunoEscolar a) => a.ra.isEmpty ? a.matricula : a.ra;

/// Exemplo de tabela de domínio (cor/raça do Censo/IBGE).
const gruposRacaDominio = [
  'Branca',
  'Preta',
  'Parda',
  'Amarela',
  'Indígena',
  'Não declarada',
];

final sedProvider = NotifierProvider<SedNotifier, EstadoSed>(SedNotifier.new);
