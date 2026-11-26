import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Currículo adaptado (TR do PE 056/2026, itens 1463 a 1475): o gestor
// cadastra psicopedagogos e os lota nas unidades; o psicopedagogo indica
// alunos para acompanhamento e registra a anamnese; professores de turma
// regular, de AEE e de sala multifuncional preenchem competências,
// relatórios e acompanhamentos (vendo os registros uns dos outros, menos a
// anamnese); coordenação e direção veem tudo e definem a data-limite.

enum PerfilRegistro {
  regular('Professor de turma regular'),
  aee('Professor de AEE'),
  multifuncional('Professor de sala multifuncional');

  const PerfilRegistro(this.rotulo);
  final String rotulo;
}

enum TipoRegistro {
  competencias('Competências curriculares'),
  relatorioAee('Relatório semestral do AEE'),
  salaRecurso('Relatório de sala de recurso'),
  acompanhamento('Acompanhamento');

  const TipoRegistro(this.rotulo);
  final String rotulo;
}

class Psicopedagogo {
  const Psicopedagogo({
    required this.id,
    required this.nome,
    required this.unidades,
    this.ativo = true,
  });
  final String id;
  final String nome;
  final Set<String> unidades;
  final bool ativo;
}

class RegistroCurricular {
  const RegistroCurricular({
    required this.alunoId,
    required this.tipo,
    required this.perfil,
    required this.autor,
    required this.texto,
    required this.em,
  });
  final String alunoId;
  final TipoRegistro tipo;
  final PerfilRegistro perfil;
  final String autor;
  final String texto;
  final DateTime em;
}

class EstadoCurriculo {
  const EstadoCurriculo({
    this.psicopedagogos = const [],
    this.indicados = const {},
    this.anamneses = const {},
    this.registros = const [],
    this.prazos = const {},
  });
  final List<Psicopedagogo> psicopedagogos;

  /// aluno → psicopedagogo que indicou.
  final Map<String, String> indicados;
  final Map<String, String> anamneses;
  final List<RegistroCurricular> registros;

  /// escola → data-limite para os professores (1472).
  final Map<String, DateTime> prazos;

  EstadoCurriculo copiar({
    List<Psicopedagogo>? psicopedagogos,
    Map<String, String>? indicados,
    Map<String, String>? anamneses,
    List<RegistroCurricular>? registros,
    Map<String, DateTime>? prazos,
  }) => EstadoCurriculo(
    psicopedagogos: psicopedagogos ?? this.psicopedagogos,
    indicados: indicados ?? this.indicados,
    anamneses: anamneses ?? this.anamneses,
    registros: registros ?? this.registros,
    prazos: prazos ?? this.prazos,
  );
}

class CurriculoNotifier extends Notifier<EstadoCurriculo> {
  @override
  EstadoCurriculo build() => const EstadoCurriculo(
    psicopedagogos: [
      Psicopedagogo(
        id: 'pp-1',
        nome: 'Psicopedagoga de exemplo',
        unidades: {'esc-01', 'esc-03'},
      ),
    ],
    indicados: {'al-3': 'pp-1'},
    anamneses: {
      'al-3': 'Gestação sem intercorrências; fala aos 3 anos; acompanhamento fonoaudiológico desde os 5. Família relata boa adaptação à rotina com apoio visual.',
    },
  );

  UsuarioGestao get _u => ref.read(usuarioGestaoProvider);

  String? salvarPsicopedagogo(Psicopedagogo p) {
    if (!_u.daRede) return 'Só o gestor (SME) cadastra psicopedagogos';
    if (p.nome.trim().isEmpty) return 'Informe o nome';
    state = state.copiar(
      psicopedagogos: [
        for (final x in state.psicopedagogos)
          if (x.id != p.id) x,
        p,
      ],
    );
    return null;
  }

  String? excluirPsicopedagogo(String id) {
    if (!_u.daRede) return 'Só o gestor exclui';
    if (state.indicados.values.contains(id)) {
      return 'Há alunos indicados por este profissional: inative em vez de excluir';
    }
    state = state.copiar(
      psicopedagogos: [
        for (final x in state.psicopedagogos)
          if (x.id != id) x,
      ],
    );
    return null;
  }

  void indicar(String alunoId, String psicopedagogoId, String anamnese) =>
      state = state.copiar(
        indicados: {...state.indicados, alunoId: psicopedagogoId},
        anamneses: {...state.anamneses, alunoId: anamnese},
      );

  /// Registro do professor conforme o perfil, até a data-limite (1475).
  String? registrar(
    String alunoId,
    TipoRegistro tipo,
    PerfilRegistro perfil,
    String texto, {
    DateTime? agora,
  }) {
    if (!_u.ehProfessor) return 'Registros são feitos pelos professores';
    if (!state.indicados.containsKey(alunoId)) {
      return 'Aluno não indicado para acompanhamento';
    }
    if (texto.trim().isEmpty) return 'Escreva o registro';
    final aluno = ref
        .read(alunosRedeProvider)
        .firstWhere((a) => a.id == alunoId);
    final prazo = state.prazos[aluno.escolaId];
    if (prazo != null &&
        (agora ?? DateTime.now()).isAfter(prazo.add(const Duration(days: 1)))) {
      return 'Prazo de preenchimento encerrado';
    }
    final permitido = switch (perfil) {
      PerfilRegistro.regular =>
        tipo == TipoRegistro.competencias ||
            tipo == TipoRegistro.acompanhamento,
      PerfilRegistro.aee =>
        tipo == TipoRegistro.relatorioAee ||
            tipo == TipoRegistro.acompanhamento,
      PerfilRegistro.multifuncional =>
        tipo == TipoRegistro.salaRecurso || tipo == TipoRegistro.acompanhamento,
    };
    if (!permitido) {
      return '${tipo.rotulo} não é preenchido pelo ${perfil.rotulo.toLowerCase()}';
    }
    state = state.copiar(
      registros: [
        ...state.registros,
        RegistroCurricular(
          alunoId: alunoId,
          tipo: tipo,
          perfil: perfil,
          autor: _u.nome,
          texto: texto.trim(),
          em: DateTime.now(),
        ),
      ],
    );
    return null;
  }

  String? prazo(String escolaId, DateTime data) {
    if (!(_u.ehCoordenacao ||
        _u.perfil == PerfilAcesso.secretariaEscolar ||
        _u.daRede)) {
      return 'Só coordenação ou direção';
    }
    state = state.copiar(prazos: {...state.prazos, escolaId: data});
    return null;
  }

  /// Anamnese: gestor, coordenação e direção veem; professor não (1466, 1471, 1474).
  String? anamnese(String alunoId) =>
      _u.ehProfessor ? null : state.anamneses[alunoId];
}

final curriculoProvider = NotifierProvider<CurriculoNotifier, EstadoCurriculo>(
  CurriculoNotifier.new,
);

/// Alunos indicados visíveis ao professor: só das turmas em que atua (1473).
List<AlunoEscolar> indicadosVisiveis(
  EstadoCurriculo e,
  UsuarioGestao u,
  List<AlunoEscolar> alunos,
  List<TurmaEscolar> turmas,
) {
  final minhas = {
    for (final t in turmas)
      if (!u.ehProfessor || t.professorRegente == u.nome) t.id,
  };
  return [
    for (final a in alunos)
      if (e.indicados.containsKey(a.id) &&
          minhas.contains(a.turmaId) &&
          (u.daRede || u.ehProfessor || a.escolaId == u.escolaId))
        a,
  ];
}
