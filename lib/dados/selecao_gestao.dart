import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mascaras.dart';
import 'estado_gestao.dart';
import 'frequencia_gestao.dart';

// Seleção de profissionais (TR do PE 056/2026): Cadastro Reserva de
// Professores Eventuais (itens 798 a 809) e Processo Seletivo Externo
// (itens 1109 a 1147). Inscrição pública com edital, declarações e anexos;
// comprovante e acesso do candidato (nº + CPF) para nova via e recursos;
// análise da SME por documento, deferimento/indeferimento, recursos em três
// fases; isenção e boleto; ensalamento, gabaritos, correção das provas,
// prova prática, títulos e classificação.
//
// Desempate: primeiro a idade, preferindo a mais elevada (Estatuto da
// Pessoa Idosa, Lei 10.741/2003, art. 27, parágrafo único), depois a
// maior nota na prova objetiva. O boleto real depende do convênio bancário
// da Prefeitura: aqui sai um documento de arrecadação de demonstração.

enum TipoProcesso {
  reserva('Cadastro reserva de eventuais'),
  seletivo('Processo seletivo externo');

  const TipoProcesso(this.rotulo);
  final String rotulo;
}

class FuncaoSelecao {
  const FuncaoSelecao(
    this.id,
    this.nome, {
    this.quadro = 'QM',
    this.taxa = 0,
    this.disciplina = '',
  });
  final String id;
  final String nome;

  /// QM (magistério) ou QAE (apoio escolar), item 1112.
  final String quadro;
  final double taxa;
  final String disciplina;
}

class SalaProva {
  const SalaProva(this.local, this.sala, this.capacidade);
  final String local;
  final String sala;
  final int capacidade;
}

class ProcessoSelecao {
  const ProcessoSelecao({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.ano,
    required this.edital,
    required this.funcoes,
    required this.inscricaoAte,
    this.salas = const [],
    this.gabarito = const {},
    this.questoes = 10,
    this.encerrado = false,
  });
  final String id;
  final TipoProcesso tipo;
  final String titulo;
  final int ano;
  final String edital;
  final List<FuncaoSelecao> funcoes;
  final DateTime inscricaoAte;
  final List<SalaProva> salas;

  /// funcao → respostas oficiais (A–E), item 1139.
  final Map<String, String> gabarito;
  final int questoes;
  final bool encerrado;

  ProcessoSelecao copiar({
    List<SalaProva>? salas,
    Map<String, String>? gabarito,
    bool? encerrado,
  }) => ProcessoSelecao(
    id: id,
    tipo: tipo,
    titulo: titulo,
    ano: ano,
    edital: edital,
    funcoes: funcoes,
    inscricaoAte: inscricaoAte,
    salas: salas ?? this.salas,
    gabarito: gabarito ?? this.gabarito,
    questoes: questoes,
    encerrado: encerrado ?? this.encerrado,
  );
}

enum Situacao { analise, deferido, indeferido }

enum FaseRecurso {
  inscricao('Contra o indeferimento'),
  gabarito('Contra gabarito ou questão'),
  classificacao('Contra a classificação');

  const FaseRecurso(this.rotulo);
  final String rotulo;
}

class Recurso {
  const Recurso({
    required this.fase,
    required this.texto,
    required this.em,
    this.anexos = const [],
    this.deferido,
    this.resposta = '',
  });
  final FaseRecurso fase;
  final String texto;
  final DateTime em;
  final List<String> anexos;
  final bool? deferido;
  final String resposta;
}

class DocumentoCandidato {
  const DocumentoCandidato(this.tipo, this.nome, {this.bytes, this.valido});
  final String tipo;
  final String nome;
  final Uint8List? bytes;

  /// Validação da SME por documento (802, 1123).
  final bool? valido;
}

enum Boleto { pendente, pago, isencaoSolicitada, isento }

class Candidatura {
  const Candidatura({
    required this.numero,
    required this.processoId,
    required this.funcaoId,
    required this.nome,
    required this.cpf,
    required this.rg,
    required this.nascimento,
    required this.email,
    required this.telefone,
    required this.endereco,
    required this.em,
    this.documentos = const [],
    this.jurado = false,
    this.condicaoEspecial = '',
    this.respondeProcesso = false,
    this.deficiencia = '',
    this.boleto = Boleto.pendente,
    this.situacao = Situacao.analise,
    this.motivo = '',
    this.recursos = const [],
    this.sala,
    this.respostas = '',
    this.pratica,
    this.titulos = 0,
  });
  final String numero;
  final String processoId;
  final String funcaoId;
  final String nome;
  final String cpf;
  final String rg;

  /// dd/mm/aaaa.
  final String nascimento;
  final String email;
  final String telefone;
  final String endereco;
  final DateTime em;
  final List<DocumentoCandidato> documentos;
  final bool jurado;
  final String condicaoEspecial;
  final bool respondeProcesso;
  final String deficiencia;
  final Boleto boleto;
  final Situacao situacao;
  final String motivo;
  final List<Recurso> recursos;
  final String? sala;

  /// Respostas lidas do cartão (A–E).
  final String respostas;
  final double? pratica;
  final double titulos;

  DateTime get dataNascimento {
    final p = nascimento.split('/');
    return DateTime(int.parse(p[2]), int.parse(p[1]), int.parse(p[0]));
  }

  Candidatura copiar({
    List<DocumentoCandidato>? documentos,
    Boleto? boleto,
    Situacao? situacao,
    String? motivo,
    List<Recurso>? recursos,
    String? sala,
    String? respostas,
    double? pratica,
    double? titulos,
  }) => Candidatura(
    numero: numero,
    processoId: processoId,
    funcaoId: funcaoId,
    nome: nome,
    cpf: cpf,
    rg: rg,
    nascimento: nascimento,
    email: email,
    telefone: telefone,
    endereco: endereco,
    em: em,
    documentos: documentos ?? this.documentos,
    jurado: jurado,
    condicaoEspecial: condicaoEspecial,
    respondeProcesso: respondeProcesso,
    deficiencia: deficiencia,
    boleto: boleto ?? this.boleto,
    situacao: situacao ?? this.situacao,
    motivo: motivo ?? this.motivo,
    recursos: recursos ?? this.recursos,
    sala: sala ?? this.sala,
    respostas: respostas ?? this.respostas,
    pratica: pratica ?? this.pratica,
    titulos: titulos ?? this.titulos,
  );
}

/// Acertos na prova objetiva contra o gabarito oficial (1139).
int acertos(Candidatura c, ProcessoSelecao p) {
  final g = p.gabarito[c.funcaoId] ?? '';
  var n = 0;
  for (var i = 0; i < g.length && i < c.respostas.length; i++) {
    if (c.respostas[i].toUpperCase() == g[i].toUpperCase()) n++;
  }
  return n;
}

/// Nota objetiva de 0 a 10.
double notaObjetiva(Candidatura c, ProcessoSelecao p) =>
    p.questoes == 0 ? 0 : acertos(c, p) / p.questoes * 10;

/// Total: objetiva + prática + títulos (1142).
double totalSelecao(Candidatura c, ProcessoSelecao p) =>
    notaObjetiva(c, p) + (c.pratica ?? 0) + c.titulos;

/// Classificação por função: total, depois idade mais elevada, depois
/// maior nota objetiva (1143, 1146).
List<Candidatura> classificarCandidatos(
  List<Candidatura> l,
  ProcessoSelecao p,
) {
  final r = [
    for (final c in l)
      if (c.situacao == Situacao.deferido) c,
  ];
  r.sort((a, b) {
    final t = totalSelecao(b, p).compareTo(totalSelecao(a, p));
    if (t != 0) return t;
    final idade = a.dataNascimento.compareTo(b.dataNascimento);
    if (idade != 0) return idade;
    return notaObjetiva(b, p).compareTo(notaObjetiva(a, p));
  });
  return r;
}

/// Linha digitável de demonstração (sem convênio bancário).
String codigoBoleto(Candidatura c, FuncaoSelecao f) {
  final valor = (f.taxa * 100).round().toString().padLeft(10, '0');
  final base =
      '${c.numero.replaceAll(RegExp(r'\D'), '')}${c.cpf.substring(0, 6)}'
          .padRight(29, '0')
          .substring(0, 29);
  return '00190$base$valor'.substring(0, 44);
}

class EstadoSelecao {
  const EstadoSelecao({
    this.processos = const [],
    this.candidaturas = const [],
  });
  final List<ProcessoSelecao> processos;
  final List<Candidatura> candidaturas;

  ProcessoSelecao? processo(String id) =>
      processos.where((p) => p.id == id).firstOrNull;
  Candidatura? candidatura(String numero) =>
      candidaturas.where((c) => c.numero == numero).firstOrNull;

  EstadoSelecao copiar({
    List<ProcessoSelecao>? processos,
    List<Candidatura>? candidaturas,
  }) => EstadoSelecao(
    processos: processos ?? this.processos,
    candidaturas: candidaturas ?? this.candidaturas,
  );
}

const _editalExemplo =
    'Edital de exemplo. O texto oficial é publicado pela Secretaria Municipal de Educação. '
    'Requisitos: habilitação para a função, documentos de identificação com foto e comprovantes. '
    'Critério de desempate: idade mais elevada (Lei 10.741/2003, art. 27, parágrafo único).';

EstadoSelecao selecaoDemo(DateTime hoje) {
  final ano = hoje.year;
  return EstadoSelecao(
    processos: [
      ProcessoSelecao(
        id: 'ps-res-$ano',
        tipo: TipoProcesso.reserva,
        titulo: 'Cadastro reserva de professores eventuais $ano',
        ano: ano,
        edital: _editalExemplo,
        funcoes: const [
          FuncaoSelecao(
            'ev-peb1',
            'Professor eventual — PEB I (anos iniciais)',
          ),
          FuncaoSelecao('ev-ei', 'Professor eventual — Educação Infantil'),
        ],
        inscricaoAte: hoje.add(const Duration(days: 20)),
      ),
      ProcessoSelecao(
        id: 'ps-ext-$ano',
        tipo: TipoProcesso.seletivo,
        titulo: 'Processo seletivo externo $ano/${ano + 1}',
        ano: ano,
        edital: _editalExemplo,
        funcoes: const [
          FuncaoSelecao('pse-peb1', 'Professor PEB I', taxa: 60),
          FuncaoSelecao(
            'pse-mat',
            'Professor PEB II — Matemática',
            taxa: 70,
            disciplina: 'Matemática',
          ),
          FuncaoSelecao(
            'pse-agente',
            'Agente escolar',
            quadro: 'QAE',
            taxa: 40,
          ),
        ],
        inscricaoAte: hoje.add(const Duration(days: 10)),
        salas: const [
          SalaProva('EMEB Dr. Antônio Pinto de Oliveira', 'Sala 1', 2),
          SalaProva('EMEB Dr. Antônio Pinto de Oliveira', 'Sala 2', 30),
        ],
        gabarito: const {
          'pse-peb1': 'ABCDEABCDE',
          'pse-mat': 'BBCADCABDE',
          'pse-agente': 'CCABDEABCA',
        },
      ),
    ],
    candidaturas: [
      Candidatura(
        numero: 'PSE-$ano-0001',
        processoId: 'ps-ext-$ano',
        funcaoId: 'pse-peb1',
        nome: 'Ana Paula Ferreira Lima',
        cpf: '52998224725',
        rg: '12.345.678-9',
        nascimento: '10/03/1985',
        email: 'ana@exemplo.com',
        telefone: '(18) 99700-1122',
        endereco: 'Rua Marechal Deodoro, 100 — Guararapes/SP',
        em: hoje.subtract(const Duration(days: 4)),
        documentos: const [
          DocumentoCandidato('Documento com foto (frente)', 'rg-frente.jpg'),
          DocumentoCandidato('Documento com foto (verso)', 'rg-verso.jpg'),
          DocumentoCandidato('Diploma de Pedagogia', 'diploma.pdf'),
        ],
        boleto: Boleto.pago,
      ),
      Candidatura(
        numero: 'PSE-$ano-0002',
        processoId: 'ps-ext-$ano',
        funcaoId: 'pse-peb1',
        nome: 'José Carlos Oliveira',
        cpf: '11144477735',
        rg: '98.765.432-1',
        nascimento: '22/11/1979',
        email: 'jose@exemplo.com',
        telefone: '(18) 99633-4455',
        endereco: 'Rua Minas Gerais, 300 — Guararapes/SP',
        em: hoje.subtract(const Duration(days: 3)),
        documentos: const [
          DocumentoCandidato('Documento com foto (frente)', 'cnh-frente.jpg'),
          DocumentoCandidato('Documento com foto (verso)', 'cnh-verso.jpg'),
        ],
        boleto: Boleto.isencaoSolicitada,
        condicaoEspecial: 'Sala térrea (mobilidade reduzida)',
      ),
    ],
  );
}

class SelecaoNotifier extends Notifier<EstadoSelecao> {
  @override
  EstadoSelecao build() => selecaoDemo(ref.read(hojeGestaoProvider));

  bool get _admin => ref.read(sessaoProvider)?.daRede ?? false;

  void _trocar(Candidatura c) => state = state.copiar(
    candidaturas: [
      for (final x in state.candidaturas) x.numero == c.numero ? c : x,
    ],
  );

  // processos (809, 1112)
  String? criarProcesso(ProcessoSelecao p) {
    if (!_admin) return 'Acesso restrito à SME';
    if (p.funcoes.isEmpty) return 'Cadastre ao menos uma função';
    state = state.copiar(processos: [...state.processos, p]);
    return null;
  }

  void configurar(ProcessoSelecao p) => state = state.copiar(
    processos: [for (final x in state.processos) x.id == p.id ? p : x],
  );

  // inscrição pública (798, 799, 1111, 1113 a 1117)
  ({Candidatura? candidatura, String? erro}) inscrever({
    required String processoId,
    required String funcaoId,
    required bool ciente,
    required String nome,
    required String cpf,
    required String rg,
    required String nascimento,
    required String email,
    required String emailConfirmacao,
    required String telefone,
    required String endereco,
    required List<DocumentoCandidato> documentos,
    bool jurado = false,
    String condicaoEspecial = '',
    bool respondeProcesso = false,
    String deficiencia = '',
    bool pedeIsencao = false,
  }) {
    final p = state.processo(processoId);
    final c = cpf.replaceAll(RegExp(r'\D'), '');
    if (p == null) return (candidatura: null, erro: 'Processo não encontrado');
    if (DateTime.now().isAfter(p.inscricaoAte)) {
      return (candidatura: null, erro: 'Inscrições encerradas');
    }
    if (!ciente) {
      return (candidatura: null, erro: 'Declare estar ciente do edital');
    }
    if (!cpfValido(c)) return (candidatura: null, erro: 'CPF inválido');
    if (nome.trim().split(RegExp(r'\s+')).length < 2) {
      return (candidatura: null, erro: 'Informe o nome completo');
    }
    if (!RegExp(r'^\d{2}/\d{2}/\d{4}$').hasMatch(nascimento.trim())) {
      return (candidatura: null, erro: 'Nascimento em dd/mm/aaaa');
    }
    if (email.trim().toLowerCase() != emailConfirmacao.trim().toLowerCase() ||
        !email.contains('@')) {
      return (candidatura: null, erro: 'Confirme o e-mail');
    }
    if (documentos
            .where((d) => d.tipo.startsWith('Documento com foto'))
            .length <
        2) {
      return (
        candidatura: null,
        erro: 'Anexe o documento com foto (frente e verso)',
      );
    }
    if (deficiencia.trim().isNotEmpty &&
        !documentos.any((d) => d.tipo.startsWith('Laudo'))) {
      return (candidatura: null, erro: 'Anexe o laudo da deficiência');
    }
    if (state.candidaturas.any(
      (x) => x.processoId == processoId && x.cpf == c,
    )) {
      return (candidatura: null, erro: 'CPF já inscrito neste processo');
    }
    // novo cadastro reserva: só quem não participou do anterior (809)
    if (p.tipo == TipoProcesso.reserva) {
      final anteriores = {
        for (final x in state.processos)
          if (x.tipo == TipoProcesso.reserva && x.id != p.id && x.ano < p.ano)
            x.id,
      };
      if (state.candidaturas.any(
        (x) => anteriores.contains(x.processoId) && x.cpf == c,
      )) {
        return (
          candidatura: null,
          erro: 'Quem participou do processo anterior não pode se inscrever neste',
        );
      }
    }
    final f = p.funcoes.firstWhere((x) => x.id == funcaoId);
    final prefixo = p.tipo == TipoProcesso.reserva ? 'CRE' : 'PSE';
    final n =
        state.candidaturas.where((x) => x.processoId == processoId).length + 1;
    final cand = Candidatura(
      numero: '$prefixo-${p.ano}-${n.toString().padLeft(4, '0')}',
      processoId: processoId,
      funcaoId: funcaoId,
      nome: nome.trim(),
      cpf: c,
      rg: rg.trim(),
      nascimento: nascimento.trim(),
      email: email.trim(),
      telefone: telefone.trim(),
      endereco: endereco.trim(),
      em: DateTime.now(),
      documentos: documentos,
      jurado: jurado,
      condicaoEspecial: condicaoEspecial.trim(),
      respondeProcesso: respondeProcesso,
      deficiencia: deficiencia.trim(),
      boleto: f.taxa == 0
          ? Boleto.isento
          : pedeIsencao
          ? Boleto.isencaoSolicitada
          : Boleto.pendente,
    );
    state = state.copiar(candidaturas: [...state.candidaturas, cand]);
    return (candidatura: cand, erro: null);
  }

  /// Acesso do candidato: nº de inscrição + CPF (801, 804, 1127).
  Candidatura? acessar(String numero, String cpf) {
    final c = state.candidatura(numero.trim().toUpperCase());
    return c != null && c.cpf == cpf.replaceAll(RegExp(r'\D'), '') ? c : null;
  }

  String? recorrer(
    String numero,
    FaseRecurso fase,
    String texto, {
    List<String> anexos = const [],
  }) {
    final c = state.candidatura(numero);
    if (c == null) return 'Inscrição não encontrada';
    if (texto.trim().isEmpty) return 'Escreva o recurso';
    if (fase == FaseRecurso.inscricao && c.situacao != Situacao.indeferido) {
      return 'Só cabe recurso contra indeferimento';
    }
    if (fase != FaseRecurso.inscricao && c.situacao != Situacao.deferido) {
      return 'Recurso disponível só para inscrições deferidas';
    }
    if (c.recursos.any((r) => r.fase == fase)) {
      return 'Recurso desta fase já enviado';
    }
    _trocar(
      c.copiar(
        recursos: [
          ...c.recursos,
          Recurso(
            fase: fase,
            texto: texto.trim(),
            em: DateTime.now(),
            anexos: anexos,
          ),
        ],
      ),
    );
    return null;
  }

  // SME: boleto, isenção, documentos e análise (802, 805, 808, 1121 a 1128)
  String? compensar(String numero) {
    final c = state.candidatura(numero)!;
    if (c.boleto != Boleto.pendente) return 'Sem boleto pendente';
    _trocar(c.copiar(boleto: Boleto.pago));
    return null;
  }

  String? decidirIsencao(String numero, bool deferir) {
    if (!_admin) return 'Acesso restrito à SME';
    final c = state.candidatura(numero)!;
    if (c.boleto != Boleto.isencaoSolicitada) return 'Sem pedido de isenção';
    _trocar(c.copiar(boleto: deferir ? Boleto.isento : Boleto.pendente));
    return null;
  }

  void validarDocumento(String numero, int indice, bool valido) {
    final c = state.candidatura(numero)!;
    _trocar(
      c.copiar(
        documentos: [
          for (final (i, d) in c.documentos.indexed)
            i == indice
                ? DocumentoCandidato(
                    d.tipo,
                    d.nome,
                    bytes: d.bytes,
                    valido: valido,
                  )
                : d,
        ],
      ),
    );
  }

  String? analisar(String numero, bool deferir, {String motivo = ''}) {
    if (!_admin) return 'Acesso restrito à SME';
    final c = state.candidatura(numero)!;
    final p = state.processo(c.processoId)!;
    if (p.tipo == TipoProcesso.seletivo &&
        !(c.boleto == Boleto.pago || c.boleto == Boleto.isento)) {
      return 'Aguardando a compensação do boleto';
    }
    if (!deferir && motivo.trim().isEmpty) {
      return 'Informe o motivo do indeferimento';
    }
    if (deferir && c.documentos.any((d) => d.valido == false)) {
      return 'Há documento invalidado';
    }
    _trocar(
      c.copiar(
        situacao: deferir ? Situacao.deferido : Situacao.indeferido,
        motivo: deferir ? '' : motivo.trim(),
      ),
    );
    if (deferir && p.tipo == TipoProcesso.reserva) _contratarEventual(c);
    return null;
  }

  /// Deferido no cadastro reserva vira contrato ativo eventual (808).
  void _contratarEventual(Candidatura c) {
    final f = ref.read(frequenciaProvider.notifier);
    final id = 'sv-${c.numero}';
    if (ref.read(frequenciaProvider).servidor(id) != null) return;
    f.incluirNovo(
      Servidor(
        id: id,
        nome: c.nome,
        escolaId: 'rede',
        cargo: 'Professor(a) eventual',
        funcao: state
            .processo(c.processoId)!
            .funcoes
            .firstWhere((x) => x.id == c.funcaoId)
            .nome,
        vinculo: Vinculo.eventual,
        cargaSemanal: 0,
        matricula: c.numero,
        registro: c.numero,
        inicioContrato: DateTime.now(),
        cpf: '***.${c.cpf.substring(3, 6)}.${c.cpf.substring(6, 9)}-**',
        nascimento: c.nascimento,
      ),
    );
  }

  String? julgarRecurso(
    String numero,
    FaseRecurso fase,
    bool deferir,
    String resposta,
  ) {
    if (!_admin) return 'Acesso restrito à SME';
    if (resposta.trim().isEmpty) return 'Informe o motivo';
    final c = state.candidatura(numero)!;
    final r = c.recursos.where((x) => x.fase == fase).firstOrNull;
    if (r == null || r.deferido != null) return 'Sem recurso pendente';
    _trocar(
      c.copiar(
        recursos: [
          for (final x in c.recursos)
            x.fase == fase
                ? Recurso(
                    fase: x.fase,
                    texto: x.texto,
                    em: x.em,
                    anexos: x.anexos,
                    deferido: deferir,
                    resposta: resposta.trim(),
                  )
                : x,
        ],
      ),
    );
    if (fase == FaseRecurso.inscricao && deferir) {
      _trocar(
        state
            .candidatura(numero)!
            .copiar(situacao: Situacao.deferido, motivo: ''),
      );
      if (state.processo(c.processoId)!.tipo == TipoProcesso.reserva) {
        _contratarEventual(c);
      }
    }
    return null;
  }

  // provas (1130, 1139 a 1142)
  /// Distribui os deferidos nas salas, respeitando a capacidade; quem pediu
  /// condição especial vai primeiro para a primeira sala (térrea, por padrão).
  String? ensalar(String processoId) {
    final p = state.processo(processoId)!;
    if (p.salas.isEmpty) return 'Cadastre as salas';
    final l =
        [
          for (final c in state.candidaturas)
            if (c.processoId == processoId && c.situacao == Situacao.deferido)
              c,
        ]..sort((a, b) {
          final esp = (b.condicaoEspecial.isNotEmpty ? 1 : 0).compareTo(
            a.condicaoEspecial.isNotEmpty ? 1 : 0,
          );
          return esp != 0 ? esp : a.nome.compareTo(b.nome);
        });
    final vagas = p.salas.fold(0, (s, x) => s + x.capacidade);
    if (l.length > vagas) return 'Faltam ${l.length - vagas} lugares';
    var i = 0;
    for (final s in p.salas) {
      for (var k = 0; k < s.capacidade && i < l.length; k++, i++) {
        _trocar(l[i].copiar(sala: '${s.local} — ${s.sala}'));
      }
    }
    return null;
  }

  String? lancarRespostas(String numero, String respostas) {
    final c = state.candidatura(numero)!;
    final p = state.processo(c.processoId)!;
    final r = respostas.toUpperCase().replaceAll(RegExp(r'[^A-E]'), '');
    if (r.length != p.questoes) {
      return 'O cartão tem ${p.questoes} questões (lidas ${r.length})';
    }
    _trocar(c.copiar(respostas: r));
    return null;
  }

  void pontuar(String numero, {double? pratica, double? titulos}) {
    final c = state.candidatura(numero)!;
    _trocar(c.copiar(pratica: pratica, titulos: titulos));
  }
}

final selecaoProvider = NotifierProvider<SelecaoNotifier, EstadoSelecao>(
  SelecaoNotifier.new,
);
