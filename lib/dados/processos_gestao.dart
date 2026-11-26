import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';
import 'frequencia_gestao.dart';
import 'rendimento_gestao.dart';

// Processos e documentos (TR do PE 056/2026): gestão processual com
// tramitação entre setores (1429 a 1438), acúmulo de cargo com comissão
// (1102 a 1108), certificados emitidos pela rede (1179 a 1184), permissões
// por usuário (170 a 177) e histórico escolar de conclusão e de
// transferência (617 a 621).

const setoresSme = [
  'Gabinete',
  'Supervisão de ensino',
  'Recursos humanos',
  'Departamento pedagógico',
  'Compras e almoxarifado',
  'Jurídico',
];

enum StatusProcesso { enviado, analise, deferido, indeferido }

String rotuloStatus(StatusProcesso s) => switch (s) {
  StatusProcesso.enviado => 'Enviado',
  StatusProcesso.analise => 'Em análise',
  StatusProcesso.deferido => 'Deferido',
  StatusProcesso.indeferido => 'Indeferido',
};

class Tramite {
  const Tramite({
    required this.em,
    required this.de,
    required this.para,
    required this.status,
    this.parecer = '',
    this.anexo,
  });
  final DateTime em;
  final String de;
  final String para;
  final StatusProcesso status;
  final String parecer;
  final String? anexo;
}

class Processo {
  const Processo({
    required this.id,
    required this.nome,
    required this.solicitante,
    required this.origem,
    required this.criadoEm,
    this.tramites = const [],
  });
  final String id;
  final String nome;
  final String solicitante;

  /// Escola ou setor que abriu.
  final String origem;
  final DateTime criadoEm;
  final List<Tramite> tramites;

  StatusProcesso get status =>
      tramites.isEmpty ? StatusProcesso.enviado : tramites.last.status;
  String get localAtual => tramites.isEmpty ? origem : tramites.last.para;
}

enum ParecerComissao { semRegistro, devolvido, assinado }

class Acumulo {
  const Acumulo({
    required this.id,
    required this.servidorId,
    required this.cargos,
    required this.ato,
    this.pareceres = const {},
    this.observacao = '',
  });
  final String id;
  final String servidorId;

  /// (cargo, local, carga semanal, comprovante).
  final List<(String, String, int, String)> cargos;
  final String ato;

  /// integrante da comissão → parecer.
  final Map<String, ParecerComissao> pareceres;
  final String observacao;

  Acumulo copiar({
    List<(String, String, int, String)>? cargos,
    Map<String, ParecerComissao>? pareceres,
    String? observacao,
  }) => Acumulo(
    id: id,
    servidorId: servidorId,
    ato: ato,
    cargos: cargos ?? this.cargos,
    pareceres: pareceres ?? this.pareceres,
    observacao: observacao ?? this.observacao,
  );
}

const comissaoAcumulo = [
  'Integrante 1 (RH)',
  'Integrante 2 (Jurídico)',
  'Integrante 3 (Pedagógico)',
];

/// Carga semanal máxima somada para acumulação (exemplo; a comissão aplica
/// a norma municipal — CF, art. 37, XVI exige compatibilidade de horários).
const cargaMaximaAcumulo = 64;

class CertificadoRede {
  const CertificadoRede({
    required this.id,
    required this.titulo,
    required this.nome,
    required this.rg,
    required this.cpf,
    required this.cargaHoraria,
    required this.data,
    required this.mesInicio,
    required this.mesFim,
    required this.ano,
    this.verso = '',
    this.textoLivre = '',
  });
  final String id;
  final String titulo;
  final String nome;
  final String rg;
  final String cpf;
  final int cargaHoraria;
  final DateTime data;
  final String mesInicio;
  final String mesFim;
  final int ano;

  /// Conteúdo programático no verso (1183).
  final String verso;

  /// Certificado personalizado (1184).
  final String textoLivre;
}

/// Linha do histórico escolar: da rede (do rendimento) ou de fora (618).
class LinhaHistorico {
  const LinhaHistorico({
    required this.alunoId,
    required this.ano,
    required this.serie,
    required this.escola,
    required this.notas,
    required this.resultado,
    this.foraDaRede = false,
  });
  final String alunoId;
  final int ano;
  final String serie;
  final String escola;
  final Map<String, double> notas;
  final String resultado;
  final bool foraDaRede;
}

class EstadoProcessos {
  const EstadoProcessos({
    this.processos = const [],
    this.acumulos = const [],
    this.certificados = const [],
    this.bloqueios = const {},
    this.historicoExterno = const [],
    this.log = const [],
  });
  final List<Processo> processos;
  final List<Acumulo> acumulos;
  final List<CertificadoRede> certificados;

  /// e-mail do usuário → rotas bloqueadas (ícones ocultos, 175).
  final Map<String, Set<String>> bloqueios;
  final List<LinhaHistorico> historicoExterno;

  /// (quando, usuário, ação) — consulta de alterações (176, 621).
  final List<(DateTime, String, String)> log;

  EstadoProcessos copiar({
    List<Processo>? processos,
    List<Acumulo>? acumulos,
    List<CertificadoRede>? certificados,
    Map<String, Set<String>>? bloqueios,
    List<LinhaHistorico>? historicoExterno,
    List<(DateTime, String, String)>? log,
  }) => EstadoProcessos(
    processos: processos ?? this.processos,
    acumulos: acumulos ?? this.acumulos,
    certificados: certificados ?? this.certificados,
    bloqueios: bloqueios ?? this.bloqueios,
    historicoExterno: historicoExterno ?? this.historicoExterno,
    log: log ?? this.log,
  );
}

class ProcessosNotifier extends Notifier<EstadoProcessos> {
  @override
  EstadoProcessos build() => const EstadoProcessos();

  String get _u => ref.read(sessaoProvider)?.nome ?? '';
  void _log(String acao) =>
      state = state.copiar(log: [...state.log, (DateTime.now(), _u, acao)]);

  // gestão processual
  String? abrir(
    String nome,
    String origem,
    String para, {
    String parecer = '',
    String? anexo,
  }) {
    if (nome.trim().isEmpty) return 'Informe o nome do processo';
    final id = 'pr-${state.processos.length + 1}';
    state = state.copiar(
      processos: [
        ...state.processos,
        Processo(
          id: id,
          nome: nome.trim(),
          solicitante: _u,
          origem: origem,
          criadoEm: DateTime.now(),
          tramites: [
            Tramite(
              em: DateTime.now(),
              de: origem,
              para: para,
              status: StatusProcesso.enviado,
              parecer: parecer,
              anexo: anexo,
            ),
          ],
        ),
      ],
    );
    _log('Abriu o processo $id');
    return null;
  }

  /// Tramita para outro setor/unidade com status e parecer (1431, 1432, 1434).
  String? tramitar(
    String id,
    String para,
    StatusProcesso status, {
    String parecer = '',
    String? anexo,
  }) {
    final p = state.processos.firstWhere((x) => x.id == id);
    if ((status == StatusProcesso.indeferido ||
            status == StatusProcesso.deferido) &&
        parecer.trim().isEmpty) {
      return 'Decisão exige parecer';
    }
    state = state.copiar(
      processos: [
        for (final x in state.processos)
          x.id == id
              ? Processo(
                  id: x.id,
                  nome: x.nome,
                  solicitante: x.solicitante,
                  origem: x.origem,
                  criadoEm: x.criadoEm,
                  tramites: [
                    ...x.tramites,
                    Tramite(
                      em: DateTime.now(),
                      de: p.localAtual,
                      para: para,
                      status: status,
                      parecer: parecer.trim(),
                      anexo: anexo,
                    ),
                  ],
                )
              : x,
      ],
    );
    _log('Tramitou $id para $para (${rotuloStatus(status)})');
    return null;
  }

  // acúmulo de cargo
  String? requererAcumulo(
    String servidorId,
    String ato,
    List<(String, String, int, String)> cargos,
  ) {
    if (cargos.length < 2) return 'Informe os dois cargos acumulados';
    if (cargos.any((c) => c.$4.isEmpty)) {
      return 'Anexe o comprovante de cada cargo';
    }
    final total = cargos.fold(0, (s, c) => s + c.$3);
    if (total > cargaMaximaAcumulo) {
      return 'Carga somada de $total h passa do limite de $cargaMaximaAcumulo h';
    }
    state = state.copiar(
      acumulos: [
        for (final a in state.acumulos)
          if (a.servidorId != servidorId) a,
        Acumulo(
          id: 'ac-${state.acumulos.length + 1}',
          servidorId: servidorId,
          cargos: cargos,
          ato: ato,
        ),
      ],
    );
    _log('Requereu acúmulo ($servidorId)');
    return null;
  }

  /// Integrante assina ou devolve para correção (1104).
  String? parecer(
    String id,
    String integrante,
    ParecerComissao p, {
    String observacao = '',
  }) {
    if (p == ParecerComissao.devolvido && observacao.trim().isEmpty) {
      return 'Informe o que corrigir';
    }
    final a = state.acumulos.firstWhere((x) => x.id == id);
    state = state.copiar(
      acumulos: [
        for (final x in state.acumulos)
          x.id == id
              ? a.copiar(
                  pareceres: {...a.pareceres, integrante: p},
                  observacao: observacao.trim(),
                )
              : x,
      ],
    );
    _log('$integrante: ${p.name} no acúmulo $id');
    return null;
  }

  /// Validado quando todos os integrantes assinaram (1106).
  bool validado(Acumulo a) =>
      comissaoAcumulo.every((i) => a.pareceres[i] == ParecerComissao.assinado);

  // certificados
  String? certificado(CertificadoRede c) {
    if (c.titulo.trim().isEmpty ||
        c.nome.trim().isEmpty ||
        c.cargaHoraria <= 0) {
      return 'Informe certificado, nome e carga horária';
    }
    state = state.copiar(certificados: [...state.certificados, c]);
    _log('Emitiu certificado "${c.titulo}" para ${c.nome}');
    return null;
  }

  // permissões
  void bloquear(String email, String rota, bool bloqueado) {
    final atual = {...?state.bloqueios[email]};
    bloqueado ? atual.add(rota) : atual.remove(rota);
    state = state.copiar(bloqueios: {...state.bloqueios, email: atual});
    _log('${bloqueado ? 'Bloqueou' : 'Liberou'} $rota para $email');
  }

  // histórico escolar
  String? linhaExterna(LinhaHistorico l) {
    if (l.escola.trim().isEmpty || l.serie.trim().isEmpty) {
      return 'Informe escola e série';
    }
    state = state.copiar(historicoExterno: [...state.historicoExterno, l]);
    _log('Incluiu no histórico de ${l.alunoId}: ${l.serie} (${l.escola})');
    return null;
  }
}

final processosProvider = NotifierProvider<ProcessosNotifier, EstadoProcessos>(
  ProcessosNotifier.new,
);

/// Rotas bloqueadas para o usuário logado (o menu esconde, 175).
final rotasBloqueadasProvider = Provider<Set<String>>((ref) {
  final u = ref.watch(sessaoProvider);
  return u == null
      ? const {}
      : ref.watch(processosProvider).bloqueios[u.email] ?? const {};
});

/// Histórico completo: anos da rede (rendimento, sem edição) + fora da rede.
List<LinhaHistorico> historicoDoAluno(
  EstadoRendimento r,
  EstadoProcessos p,
  String alunoId,
) => [
  for (final h in r.historico)
    if (h.alunoId == alunoId)
      LinhaHistorico(
        alunoId: alunoId,
        ano: h.ano,
        serie: h.serie,
        escola: h.escola,
        notas: h.notas,
        resultado: h.resultado,
      ),
  for (final h in p.historicoExterno)
    if (h.alunoId == alunoId) h,
]..sort((a, b) => a.ano.compareTo(b.ano));

/// Servidores não docentes da unidade (662).
List<Servidor> naoDocentes(EstadoFrequencia f, String escolaId) => [
  for (final s in f.servidores)
    if (s.escolaId == escolaId && s.professorId == null) s,
];
