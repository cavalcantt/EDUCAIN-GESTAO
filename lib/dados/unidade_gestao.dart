import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Cadastros e controles da unidade escolar (TR do PE 056/2026): atos
// legais e telefones (862 a 865), APM (1173 a 1175), uniformes (1080 a
// 1086), reunião de pais (1176 a 1178) e o fechamento das manutenções
// prediais com registro e avaliação (1072 a 1077). Exemplos fictícios.

class AtoLegal {
  const AtoLegal({
    required this.escolaId,
    required this.numero,
    required this.ocorrencia,
    required this.tipo,
    required this.data,
    required this.publicacao,
  });
  final String escolaId;
  final String numero;
  final String ocorrencia;
  final String tipo;
  final DateTime data;
  final DateTime publicacao;
}

class TelefoneUnidade {
  const TelefoneUnidade({
    required this.escolaId,
    required this.ddd,
    required this.numero,
    required this.uso,
    this.principal = false,
  });
  final String escolaId;
  final String ddd;
  final String numero;
  final String uso;
  final bool principal;
}

class MembroApm {
  const MembroApm({
    required this.nome,
    required this.entidade,
    required this.cargo,
    required this.entrada,
    this.saida,
  });
  final String nome;

  /// Pais, professores, funcionários, comunidade.
  final String entidade;
  final String cargo;
  final DateTime entrada;
  final DateTime? saida;
}

class Apm {
  const Apm({
    required this.escolaId,
    required this.nome,
    required this.inicio,
    this.fim,
    this.decreto = '',
    this.nomeacao,
    this.membros = const [],
    this.documentos = const [],
  });
  final String escolaId;
  final String nome;
  final DateTime inicio;
  final DateTime? fim;
  final String decreto;
  final DateTime? nomeacao;
  final List<MembroApm> membros;
  final List<String> documentos;

  Apm copiar({List<MembroApm>? membros, List<String>? documentos}) => Apm(
    escolaId: escolaId,
    nome: nome,
    inicio: inicio,
    fim: fim,
    decreto: decreto,
    nomeacao: nomeacao,
    membros: membros ?? this.membros,
    documentos: documentos ?? this.documentos,
  );
}

const pecasUniforme = [
  'Camiseta',
  'Bermuda/short',
  'Calça',
  'Agasalho',
  'Tênis',
];
const tamanhosUniforme = [
  '2',
  '4',
  '6',
  '8',
  '10',
  '12',
  '14',
  '16',
  'P',
  'M',
  'G',
  'GG',
];

class UniformeAluno {
  const UniformeAluno({
    required this.alunoId,
    required this.ano,
    required this.tamanhos,
    this.recebido = false,
  });
  final String alunoId;
  final int ano;

  /// peça → tamanho.
  final Map<String, String> tamanhos;
  final bool recebido;
}

class ReuniaoRegistro {
  const ReuniaoRegistro({
    required this.id,
    required this.turmaId,
    required this.data,
    this.presentes = const {},
    this.listas = const [],
  });
  final String id;
  final String turmaId;
  final DateTime data;

  /// Alunos cujo responsável compareceu.
  final Set<String> presentes;

  /// PDFs das listas assinadas (nome, bytes).
  final List<(String, Uint8List?)> listas;

  ReuniaoRegistro copiar({
    Set<String>? presentes,
    List<(String, Uint8List?)>? listas,
  }) => ReuniaoRegistro(
    id: id,
    turmaId: turmaId,
    data: data,
    presentes: presentes ?? this.presentes,
    listas: listas ?? this.listas,
  );
}

/// Fechamento e avaliação da manutenção (1073, 1074): notas de 1 a 5.
class AvaliacaoManutencao {
  const AvaliacaoManutencao({
    required this.realizada,
    required this.descricao,
    this.qualidade,
    this.servidor,
    this.tempo,
  });
  final bool realizada;

  /// O que foi feito, ou a justificativa de não ter sido feito.
  final String descricao;
  final int? qualidade;
  final int? servidor;
  final int? tempo;
}

/// Ficha do funcionário não docente (item 663): os campos do edital.
const camposFichaNaoDocente = [
  'CPF',
  'Nome',
  'Data de nascimento (dd/mm/aaaa)',
  'Sexo',
  'Estado civil',
  'Deficiência (tabela MEC/SEDUC)',
  'Raça/cor (tabela MEC/SEDUC)',
  'Nome da mãe',
  'RG — número',
  'RG — dígito',
  'RG — órgão expedidor',
  'Número de identificação social (NIS)',
  'Município de nascimento',
  'UF de nascimento',
  'Nacionalidade',
  'Documento de estrangeiro',
  'País de origem',
  'CEP',
  'Cidade',
  'UF',
  'Logradouro',
  'Número',
  'Complemento',
  'Bairro',
  'Telefone',
  'Celular',
  'Recado',
  'E-mail',
  'Escolaridade (tabela SEDUC)',
  'Pós-graduação — especialização (sim/não)',
  'Pós-graduação — mestrado (sim/não)',
  'Pós-graduação — doutorado (sim/não)',
  'Código da instituição de ensino superior (e-MEC)',
  'Código do curso de graduação (e-MEC)',
  'Ano de conclusão da graduação (AAAA)',
  'Início do contrato (dd/mm/aaaa)',
  'Fim do contrato (dd/mm/aaaa)',
  'Tipo de vínculo empregatício',
  'Cargo',
];

class EstadoUnidade {
  const EstadoUnidade({
    this.atos = const [],
    this.telefones = const [],
    this.apms = const [],
    this.uniformes = const [],
    this.reunioes = const [],
    this.manutencoes = const {},
    this.logo,
    this.fichas = const {},
  });
  final List<AtoLegal> atos;
  final List<TelefoneUnidade> telefones;
  final List<Apm> apms;
  final List<UniformeAluno> uniformes;
  final List<ReuniaoRegistro> reunioes;
  final Map<String, AvaliacaoManutencao> manutencoes;

  /// Brasão oficial do município, impresso nas listas (1178).
  final Uint8List? logo;

  /// servidor → (campos da ficha, foto).
  final Map<String, (Map<String, String>, Uint8List?)> fichas;

  EstadoUnidade copiar({
    List<AtoLegal>? atos,
    List<TelefoneUnidade>? telefones,
    List<Apm>? apms,
    List<UniformeAluno>? uniformes,
    List<ReuniaoRegistro>? reunioes,
    Map<String, AvaliacaoManutencao>? manutencoes,
    Uint8List? logo,
    Map<String, (Map<String, String>, Uint8List?)>? fichas,
  }) => EstadoUnidade(
    atos: atos ?? this.atos,
    telefones: telefones ?? this.telefones,
    apms: apms ?? this.apms,
    uniformes: uniformes ?? this.uniformes,
    reunioes: reunioes ?? this.reunioes,
    manutencoes: manutencoes ?? this.manutencoes,
    logo: logo ?? this.logo,
    fichas: fichas ?? this.fichas,
  );
}

class UnidadeNotifier extends Notifier<EstadoUnidade> {
  @override
  EstadoUnidade build() {
    final h = ref.read(hojeGestaoProvider);
    return EstadoUnidade(
      atos: [
        AtoLegal(
          escolaId: 'esc-01',
          numero: 'Decreto 0000/2010',
          ocorrencia: 'Criação da unidade',
          tipo: 'Decreto',
          data: DateTime(2010, 2, 1),
          publicacao: DateTime(2010, 2, 5),
        ),
      ],
      telefones: const [
        TelefoneUnidade(
          escolaId: 'esc-01',
          ddd: '18',
          numero: '3606-0001',
          uso: 'Secretaria',
          principal: true,
        ),
      ],
      apms: [
        Apm(
          escolaId: 'esc-01',
          nome: 'APM da EMEB de exemplo',
          inicio: DateTime(h.year - 1, 3),
          decreto: 'Estatuto padrão',
          membros: [
            MembroApm(
              nome: 'Membro de exemplo',
              entidade: 'Pais',
              cargo: 'Presidente do Conselho Deliberativo',
              entrada: DateTime(h.year - 1, 3),
            ),
          ],
        ),
      ],
    );
  }

  void ato(AtoLegal a) => state = state.copiar(
    atos: [
      for (final x in state.atos)
        if (!(x.escolaId == a.escolaId && x.numero == a.numero)) x,
      a,
    ],
  );

  String? telefone(TelefoneUnidade t) {
    if (t.ddd.length != 2 ||
        t.numero.replaceAll(RegExp(r'\D'), '').length < 8) {
      return 'Informe DDD e número';
    }
    state = state.copiar(
      telefones: [
        for (final x in state.telefones)
          if (!(x.escolaId == t.escolaId && x.numero == t.numero))
            t.principal && x.escolaId == t.escolaId
                ? TelefoneUnidade(
                    escolaId: x.escolaId,
                    ddd: x.ddd,
                    numero: x.numero,
                    uso: x.uso,
                  )
                : x,
        t,
      ],
    );
    return null;
  }

  void salvarApm(Apm a) => state = state.copiar(
    apms: [
      for (final x in state.apms)
        if (!(x.escolaId == a.escolaId && x.nome == a.nome)) x,
      a,
    ],
  );

  String? uniforme(UniformeAluno u) {
    if (u.tamanhos.isEmpty) return 'Informe ao menos uma peça';
    state = state.copiar(
      uniformes: [
        for (final x in state.uniformes)
          if (!(x.alunoId == u.alunoId && x.ano == u.ano)) x,
        u,
      ],
    );
    return null;
  }

  void entregar(String alunoId, int ano, bool recebido) => state = state.copiar(
    uniformes: [
      for (final x in state.uniformes)
        x.alunoId == alunoId && x.ano == ano
            ? UniformeAluno(
                alunoId: x.alunoId,
                ano: x.ano,
                tamanhos: x.tamanhos,
                recebido: recebido,
              )
            : x,
    ],
  );

  String novaReuniao(String turmaId, DateTime data) {
    final id = 'rp-${DateTime.now().microsecondsSinceEpoch}';
    state = state.copiar(
      reunioes: [
        ...state.reunioes,
        ReuniaoRegistro(id: id, turmaId: turmaId, data: data),
      ],
    );
    return id;
  }

  void presenca(String id, String alunoId, bool v) {
    final r = state.reunioes.firstWhere((x) => x.id == id);
    state = state.copiar(
      reunioes: [
        for (final x in state.reunioes)
          x.id == id
              ? r.copiar(
                  presentes: v
                      ? {...r.presentes, alunoId}
                      : {
                          for (final a in r.presentes)
                            if (a != alunoId) a,
                        },
                )
              : x,
      ],
    );
  }

  String? anexarLista(String id, String nome, Uint8List? bytes) {
    if (!nome.toLowerCase().endsWith('.pdf')) return 'Envie a lista em PDF';
    final r = state.reunioes.firstWhere((x) => x.id == id);
    state = state.copiar(
      reunioes: [
        for (final x in state.reunioes)
          x.id == id ? r.copiar(listas: [...r.listas, (nome, bytes)]) : x,
      ],
    );
    return null;
  }

  void excluirLista(String id, int i) {
    final r = state.reunioes.firstWhere((x) => x.id == id);
    state = state.copiar(
      reunioes: [
        for (final x in state.reunioes)
          x.id == id ? r.copiar(listas: [...r.listas]..removeAt(i)) : x,
      ],
    );
  }

  String? avaliarManutencao(String solicitacaoId, AvaliacaoManutencao a) {
    if (a.descricao.trim().isEmpty) {
      return a.realizada
          ? 'Descreva a manutenção feita'
          : 'Justifique por que não foi feita';
    }
    for (final n in [a.qualidade, a.servidor, a.tempo]) {
      if (n != null && (n < 1 || n > 5)) return 'Notas de 1 a 5';
    }
    state = state.copiar(manutencoes: {...state.manutencoes, solicitacaoId: a});
    return null;
  }

  void definirLogo(Uint8List bytes) => state = state.copiar(logo: bytes);

  /// CPF com a pontuação e foto de até 15 MB (o edital pede ao menos 10 MB).
  String? salvarFicha(
    String servidorId,
    Map<String, String> campos,
    Uint8List? foto,
  ) {
    final cpf = campos['CPF'] ?? '';
    if (!RegExp(r'^\d{3}\.\d{3}\.\d{3}-\d{2}$').hasMatch(cpf)) {
      return 'CPF no formato 000.000.000-00';
    }
    if ((campos['Nome'] ?? '').trim().isEmpty) return 'Informe o nome';
    if (foto != null && foto.length > 15 * 1024 * 1024) {
      return 'Foto acima de 15 MB';
    }
    state = state.copiar(
      fichas: {
        ...state.fichas,
        servidorId: (campos, foto ?? state.fichas[servidorId]?.$2),
      },
    );
    return null;
  }
}

final unidadeProvider = NotifierProvider<UnidadeNotifier, EstadoUnidade>(
  UnidadeNotifier.new,
);
