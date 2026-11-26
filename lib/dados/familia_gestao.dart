import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mascaras.dart';
import 'diario_gestao.dart';
import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Portal da família (TR do PE 056/2026, itens 1185 a 1194): o responsável
// cria o acesso só se tiver dependente matriculado (RA + nascimento + CPF
// ou nome do responsável do cadastro) e acompanha frequência, boletim,
// mensagens, calendário, cardápio e turma, e pode trocar a foto do
// dependente. Frequência e notas vêm do diário de classe; mensagens, das
// ocorrências do diário e dos comunicados da escola. Contas, comunicados e
// cardápio de exemplo são fictícios.

class ContaFamilia {
  const ContaFamilia({
    required this.cpf,
    required this.nome,
    required this.senha,
    required this.alunos,
    this.lidas = const {},
  });
  final String cpf;
  final String nome;

  /// Só em demonstração: no ar, a autenticação é do Supabase Auth.
  final String senha;
  final Set<String> alunos;

  /// Mensagens já lidas (id).
  final Set<String> lidas;

  ContaFamilia copiar({Set<String>? alunos, Set<String>? lidas}) =>
      ContaFamilia(
        cpf: cpf,
        nome: nome,
        senha: senha,
        alunos: alunos ?? this.alunos,
        lidas: lidas ?? this.lidas,
      );
}

class Comunicado {
  const Comunicado({
    required this.id,
    required this.escolaId,
    required this.titulo,
    required this.texto,
    required this.em,
    this.turmaId,
  });
  final String id;
  final String escolaId;
  final String? turmaId;
  final String titulo;
  final String texto;
  final DateTime em;
}

enum TipoMensagem { ausencia, ocorrencia, comunicado }

class MensagemFamilia {
  const MensagemFamilia({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.texto,
    required this.em,
    required this.alunoId,
  });
  final String id;
  final TipoMensagem tipo;
  final String titulo;
  final String texto;
  final DateTime em;
  final String alunoId;
}

/// Cardápio de exemplo de uma semana (PNAE: elaborado pela nutricionista
/// responsável técnica, Lei 11.947/2009, art. 12).
const cardapioExemplo = [
  (
    'Segunda-feira',
    'Arroz, feijão, frango ensopado com legumes, salada de alface, laranja',
  ),
  ('Terça-feira', 'Macarrão à bolonhesa, salada de tomate, banana'),
  (
    'Quarta-feira',
    'Arroz, feijão, carne moída com abóbora, couve refogada, mamão',
  ),
  ('Quinta-feira', 'Sopa de legumes com carne, pão, melancia'),
  (
    'Sexta-feira',
    'Arroz, feijão, peixe assado, purê de batata, salada de cenoura, maçã',
  ),
];

class EstadoFamilia {
  const EstadoFamilia({
    this.contas = const [],
    this.comunicados = const [],
    this.fotos = const {},
  });
  final List<ContaFamilia> contas;
  final List<Comunicado> comunicados;

  /// aluno → foto enviada pelo responsável (1194).
  final Map<String, Uint8List> fotos;

  ContaFamilia? conta(String cpf) =>
      contas.where((c) => c.cpf == cpf).firstOrNull;

  EstadoFamilia copiar({
    List<ContaFamilia>? contas,
    List<Comunicado>? comunicados,
    Map<String, Uint8List>? fotos,
  }) => EstadoFamilia(
    contas: contas ?? this.contas,
    comunicados: comunicados ?? this.comunicados,
    fotos: fotos ?? this.fotos,
  );
}

String _dig(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Situação de cada dia com chamada: true = presente, false = falta (1187).
Map<DateTime, bool> frequenciaDoAluno(DiarioDados d, AlunoEscolar a) {
  final dias = d.chamadas[a.turmaId] ?? const {};
  final faltas = d.faltas[a.turmaId] ?? const {};
  return {
    for (final dia in dias)
      DateTime.parse(dia): !(faltas[dia]?.contains(a.id) ?? false),
  };
}

/// Mensagens do aluno: ausências, ocorrências e comunicados (1189, 1190).
List<MensagemFamilia> mensagensDoAluno(
  DiarioDados d,
  EstadoFamilia f,
  AlunoEscolar a,
) {
  final l = <MensagemFamilia>[
    for (final MapEntry(key: dia, value: presente) in frequenciaDoAluno(
      d,
      a,
    ).entries)
      if (!presente)
        MensagemFamilia(
          id: 'f-${a.id}-${dia.toIso8601String()}',
          tipo: TipoMensagem.ausencia,
          titulo: 'Ausência registrada',
          texto:
              '${a.nome.split(' ').first} faltou em ${dia.day.toString().padLeft(2, '0')}/${dia.month.toString().padLeft(2, '0')}.',
          em: dia,
          alunoId: a.id,
        ),
    for (final o in d.ocorrencias)
      if (o.alunoId == a.id)
        MensagemFamilia(
          id: 'o-${o.id}',
          tipo: TipoMensagem.ocorrencia,
          titulo: 'Ocorrência ${o.tipo.rotulo.toLowerCase()}',
          texto: o.descricao,
          em: o.data,
          alunoId: a.id,
        ),
    for (final c in f.comunicados)
      if (c.escolaId == a.escolaId &&
          (c.turmaId == null || c.turmaId == a.turmaId))
        MensagemFamilia(
          id: 'c-${c.id}',
          tipo: TipoMensagem.comunicado,
          titulo: c.titulo,
          texto: c.texto,
          em: c.em,
          alunoId: a.id,
        ),
  ];
  l.sort((x, y) => y.em.compareTo(x.em));
  return l;
}

class FamiliaNotifier extends Notifier<EstadoFamilia> {
  @override
  EstadoFamilia build() {
    final h = ref.read(hojeGestaoProvider);
    return EstadoFamilia(
      contas: const [
        ContaFamilia(
          cpf: '52998224725',
          nome: 'Responsável de exemplo',
          senha: 'familia',
          alunos: {'al-1'},
        ),
      ],
      comunicados: [
        Comunicado(
          id: 'cm-1',
          escolaId: 'esc-01',
          titulo: 'Reunião de pais do bimestre',
          texto: 'Reunião na quinta-feira, às 18h30, no pátio da escola.',
          em: h.subtract(const Duration(days: 3)),
        ),
        Comunicado(
          id: 'cm-2',
          escolaId: 'esc-01',
          turmaId: 't-01-5a',
          titulo: 'Passeio ao museu',
          texto: 'Trazer a autorização assinada até sexta-feira.',
          em: h.subtract(const Duration(days: 1)),
        ),
      ],
    );
  }

  List<AlunoEscolar> get _alunos => ref.read(alunosRedeProvider);

  /// Encontra o dependente pelo RA (ou matrícula) e pela data de nascimento.
  AlunoEscolar? _dependente(String ra, String nascimento) => _alunos
      .where(
        (a) =>
            (a.ra == ra.trim() || a.matricula == ra.trim()) &&
            a.dataNascimento == nascimento.trim(),
      )
      .firstOrNull;

  bool _confere(AlunoEscolar a, String cpf, String nome) {
    if (a.responsavelCpf.isNotEmpty) return _dig(a.responsavelCpf) == cpf;
    final primeiro = a.responsavelNome.trim().split(' ').first.toLowerCase();
    return primeiro.isNotEmpty &&
        nome.trim().toLowerCase().startsWith(primeiro);
  }

  /// Cadastro do acesso, só para quem tem dependente matriculado (1186).
  String? cadastrar({
    required String cpf,
    required String nome,
    required String senha,
    required String ra,
    required String nascimento,
  }) {
    final c = _dig(cpf);
    if (!cpfValido(c)) return 'CPF inválido';
    if (nome.trim().split(RegExp(r'\s+')).length < 2) {
      return 'Informe o nome completo';
    }
    if (senha.length < 6) return 'A senha precisa de 6 caracteres';
    final a = _dependente(ra, nascimento);
    if (a == null) {
      return 'Não encontramos aluno com esse RA e data de nascimento';
    }
    if (!_confere(a, c, nome)) {
      return 'Os dados do responsável não conferem com o cadastro da escola';
    }
    final ja = state.conta(c);
    state = state.copiar(
      contas: [
        for (final x in state.contas)
          if (x.cpf != c) x,
        ja == null
            ? ContaFamilia(
                cpf: c,
                nome: nome.trim(),
                senha: senha,
                alunos: {a.id},
              )
            : ja.copiar(alunos: {...ja.alunos, a.id}),
      ],
    );
    return null;
  }

  ContaFamilia? entrar(String cpf, String senha) {
    final c = state.conta(_dig(cpf));
    return c != null && c.senha == senha ? c : null;
  }

  /// Acesso do aluno às tarefas: RA + nascimento (1200).
  AlunoEscolar? entrarAluno(String ra, String nascimento) =>
      _dependente(ra, nascimento);

  void lida(String cpf, String mensagemId) {
    final c = state.conta(cpf);
    if (c == null) return;
    state = state.copiar(
      contas: [
        for (final x in state.contas)
          x.cpf == cpf ? x.copiar(lidas: {...x.lidas, mensagemId}) : x,
      ],
    );
  }

  String? foto(String cpf, String alunoId, Uint8List bytes) {
    if (!(state.conta(cpf)?.alunos.contains(alunoId) ?? false)) {
      return 'Aluno não vinculado ao seu acesso';
    }
    state = state.copiar(fotos: {...state.fotos, alunoId: bytes});
    return null;
  }

  /// Comunicado da escola para a família (aparece nas mensagens).
  String? comunicar(
    String escolaId,
    String titulo,
    String texto, {
    String? turmaId,
  }) {
    if (titulo.trim().isEmpty || texto.trim().isEmpty) {
      return 'Informe título e texto';
    }
    state = state.copiar(
      comunicados: [
        ...state.comunicados,
        Comunicado(
          id: 'cm-${DateTime.now().microsecondsSinceEpoch}',
          escolaId: escolaId,
          turmaId: turmaId,
          titulo: titulo.trim(),
          texto: texto.trim(),
          em: DateTime.now(),
        ),
      ],
    );
    return null;
  }
}

final familiaProvider = NotifierProvider<FamiliaNotifier, EstadoFamilia>(
  FamiliaNotifier.new,
);
