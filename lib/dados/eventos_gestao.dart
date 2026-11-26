import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mascaras.dart';
import 'estado_gestao.dart';

// Controle de Eventos (TR do PE 056/2026, itens 30 a 64): eventos com
// vagas e banner, lista de pessoas autorizadas (manual ou importada de
// CSV/XLSX, sem sobrescrever), inscrição pública validada por CPF e data
// de nascimento, comprovante com QR Code gerado de um hash SHA-256 da
// inscrição, presença por leitura do QR Code (uma por dia) e lista diária.
//
// O envio de e-mail depende do servidor de e-mail da Prefeitura: aqui a
// mensagem completa vai para a caixa de saída do módulo. Eventos e
// pessoas de exemplo são fictícios.

class Evento {
  const Evento({
    required this.id,
    required this.titulo,
    required this.descricao,
    required this.inicio,
    required this.fim,
    required this.inscricaoInicio,
    required this.inscricaoFim,
    required this.vagas,
    this.banner,
    this.local = '',
  });
  final String id;
  final String titulo;
  final String descricao;
  final DateTime inicio;
  final DateTime fim;
  final DateTime inscricaoInicio;
  final DateTime inscricaoFim;
  final int vagas;
  final Uint8List? banner;
  final String local;

  bool inscricoesAbertas(DateTime agora) =>
      !_d(agora).isBefore(_d(inscricaoInicio)) &&
      !_d(agora).isAfter(_d(inscricaoFim));
  bool acontece(DateTime dia) =>
      !_d(dia).isBefore(_d(inicio)) && !_d(dia).isAfter(_d(fim));
}

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

class PessoaAutorizada {
  const PessoaAutorizada({
    required this.eventoId,
    required this.nome,
    required this.cpf,
    required this.nascimento,
    required this.cargo,
    required this.local,
  });
  final String eventoId;
  final String nome;

  /// Só dígitos.
  final String cpf;

  /// dd/mm/aaaa.
  final String nascimento;
  final String cargo;
  final String local;
}

class InscricaoEvento {
  const InscricaoEvento({
    required this.id,
    required this.eventoId,
    required this.cpf,
    required this.email,
    required this.telefone,
    required this.em,
    required this.hash,
    this.ativa = true,
  });
  final String id;
  final String eventoId;
  final String cpf;
  final String email;
  final String telefone;
  final DateTime em;

  /// SHA-256 da inscrição: é o conteúdo do QR Code (54, 55).
  final String hash;
  final bool ativa;
}

class PresencaEvento {
  const PresencaEvento({
    required this.inscricaoId,
    required this.dia,
    required this.em,
    required this.operador,
  });
  final String inscricaoId;
  final DateTime dia;
  final DateTime em;
  final String operador;
}

enum PapelEvento {
  administrador('Administrador do módulo'),
  presenca('Só registra presença');

  const PapelEvento(this.rotulo);
  final String rotulo;
}

/// Usuário do módulo vinculado a um funcionário da SME (44, 45).
class OperadorEvento {
  const OperadorEvento({
    required this.servidorId,
    required this.nome,
    required this.papel,
    required this.pin,
  });
  final String servidorId;
  final String nome;
  final PapelEvento papel;
  final String pin;
}

class EmailSaida {
  const EmailSaida({
    required this.para,
    required this.assunto,
    required this.corpo,
    required this.em,
    required this.inscricaoId,
  });
  final String para;
  final String assunto;
  final String corpo;
  final DateTime em;
  final String inscricaoId;
}

class LogEvento {
  const LogEvento(this.em, this.usuario, this.acao);
  final DateTime em;
  final String usuario;
  final String acao;
}

class EstadoEventos {
  const EstadoEventos({
    this.eventos = const [],
    this.autorizados = const [],
    this.inscricoes = const [],
    this.presencas = const [],
    this.operadores = const [],
    this.emails = const [],
    this.log = const [],
  });
  final List<Evento> eventos;
  final List<PessoaAutorizada> autorizados;
  final List<InscricaoEvento> inscricoes;
  final List<PresencaEvento> presencas;
  final List<OperadorEvento> operadores;
  final List<EmailSaida> emails;
  final List<LogEvento> log;

  Evento? evento(String id) => eventos.where((e) => e.id == id).firstOrNull;
  int ocupadas(String eventoId) =>
      inscricoes.where((i) => i.eventoId == eventoId && i.ativa).length;
  PessoaAutorizada? autorizado(String eventoId, String cpf) => autorizados
      .where((a) => a.eventoId == eventoId && a.cpf == cpf)
      .firstOrNull;
  InscricaoEvento? inscricaoAtiva(String eventoId, String cpf) => inscricoes
      .where((i) => i.eventoId == eventoId && i.cpf == cpf && i.ativa)
      .firstOrNull;

  EstadoEventos copiar({
    List<Evento>? eventos,
    List<PessoaAutorizada>? autorizados,
    List<InscricaoEvento>? inscricoes,
    List<PresencaEvento>? presencas,
    List<OperadorEvento>? operadores,
    List<EmailSaida>? emails,
    List<LogEvento>? log,
  }) => EstadoEventos(
    eventos: eventos ?? this.eventos,
    autorizados: autorizados ?? this.autorizados,
    inscricoes: inscricoes ?? this.inscricoes,
    presencas: presencas ?? this.presencas,
    operadores: operadores ?? this.operadores,
    emails: emails ?? this.emails,
    log: log ?? this.log,
  );
}

String soDigitos(String s) => s.replaceAll(RegExp(r'\D'), '');

/// CPF mascarado no comprovante (52): ***.456.789-**.
String cpfMascarado(String cpf) {
  final d = soDigitos(cpf);
  return d.length == 11
      ? '***.${d.substring(3, 6)}.${d.substring(6, 9)}-**'
      : '***';
}

bool emailValido(String e) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

/// Telefone com DDD válido (11 a 99) e 10 ou 11 dígitos (49).
bool telefoneValido(String t) {
  final d = soDigitos(t);
  if (d.length != 10 && d.length != 11) return false;
  final ddd = int.parse(d.substring(0, 2));
  return ddd >= 11 && ddd <= 99 && !d.startsWith('0', 2);
}

/// Hash unidirecional da inscrição (54).
String hashInscricao(
  String inscricaoId,
  String eventoId,
  String cpf,
  DateTime em,
) => sha256
    .convert(
      utf8.encode(
        'educain-eventos|$inscricaoId|$eventoId|$cpf|${em.microsecondsSinceEpoch}',
      ),
    )
    .toString();

// ── importação (38 a 40) ─────────────────────────────────────────────────

/// Linhas de um CSV (vírgula ou ponto e vírgula; aspas simples).
List<List<String>> lerCsv(String texto) {
  final linhas = <List<String>>[];
  for (final l in const LineSplitter().convert(texto.replaceFirst('', ''))) {
    if (l.trim().isEmpty) continue;
    final sep = l.contains(';') ? ';' : ',';
    final campos = <String>[];
    final buf = StringBuffer();
    var aspas = false;
    for (var i = 0; i < l.length; i++) {
      final ch = l[i];
      if (ch == '"') {
        aspas = !aspas;
      } else if (ch == sep && !aspas) {
        campos.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    campos.add(buf.toString().trim());
    linhas.add(campos);
  }
  return linhas;
}

/// Primeira planilha de um XLSX (zip com XML), sem dependências extras.
List<List<String>> lerXlsx(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  String arquivo(String nome) {
    final f = zip.files.where((f) => f.name == nome).firstOrNull;
    return f == null ? '' : utf8.decode(f.content as List<int>);
  }

  String xmlTexto(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
  final compartilhadas = [
    for (final si in RegExp(
      r'<si>(.*?)</si>',
      dotAll: true,
    ).allMatches(arquivo('xl/sharedStrings.xml')))
      xmlTexto(
        RegExp(
          r'<t[^>]*>(.*?)</t>',
          dotAll: true,
        ).allMatches(si.group(1)!).map((m) => m.group(1)).join(),
      ),
  ];
  final linhas = <List<String>>[];
  for (final row in RegExp(
    r'<row[^>]*>(.*?)</row>',
    dotAll: true,
  ).allMatches(arquivo('xl/worksheets/sheet1.xml'))) {
    final celulas = <int, String>{};
    for (final c in RegExp(
      r'<c ([^>]*?)(?:/>|>(.*?)</c>)',
      dotAll: true,
    ).allMatches(row.group(1)!)) {
      final attrs = c.group(1)!;
      final ref = RegExp(r'r="([A-Z]+)\d+"').firstMatch(attrs)?.group(1) ?? 'A';
      final col = ref.codeUnits.fold(0, (a, u) => a * 26 + u - 64) - 1;
      final corpo = c.group(2) ?? '';
      final v = RegExp(
        r'<v>(.*?)</v>',
        dotAll: true,
      ).firstMatch(corpo)?.group(1);
      final inline = RegExp(
        r'<t[^>]*>(.*?)</t>',
        dotAll: true,
      ).firstMatch(corpo)?.group(1);
      celulas[col] = attrs.contains('t="s"') && v != null
          ? compartilhadas[int.parse(v)]
          : xmlTexto(inline ?? v ?? '');
    }
    if (celulas.isEmpty) continue;
    final n = celulas.keys.reduce(math.max) + 1;
    linhas.add([for (var i = 0; i < n; i++) celulas[i] ?? '']);
  }
  return linhas;
}

/// Data do Excel (número de série) ou texto dd/mm/aaaa.
String dataPlanilha(String v) {
  final n = double.tryParse(v);
  if (n != null && n > 1000) {
    final d = DateTime(1899, 12, 30).add(Duration(days: n.floor()));
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(v);
  if (iso != null) return '${iso.group(3)}/${iso.group(2)}/${iso.group(1)}';
  return v.trim();
}

class ResultadoImportacao {
  const ResultadoImportacao(this.novos, this.existentes, this.invalidas);
  final int novos;

  /// CPFs que já estavam (sinalizados, sem atualizar).
  final List<String> existentes;
  final List<String> invalidas;
}

// ── exemplo ──────────────────────────────────────────────────────────────

EstadoEventos eventosDemo(DateTime hoje) {
  final h = _d(hoje);
  const e1 = 'ev-1';
  return EstadoEventos(
    eventos: [
      Evento(
        id: e1,
        titulo: 'Formação: alfabetização na idade certa',
        descricao: 'Encontro formativo para professores do 1º ao 3º ano, com oficinas de leitura e escrita.',
        inicio: h.add(const Duration(days: 10)),
        fim: h.add(const Duration(days: 11)),
        inscricaoInicio: h.subtract(const Duration(days: 5)),
        inscricaoFim: h.add(const Duration(days: 8)),
        vagas: 40,
        local: 'Sede da Educação — Rua João Batistela, 715',
      ),
      Evento(
        id: 'ev-2',
        titulo: 'Seminário de gestão escolar',
        descricao:
            'Diretores e coordenadores: indicadores, Censo e planejamento.',
        inicio: h,
        fim: h,
        inscricaoInicio: h.subtract(const Duration(days: 20)),
        inscricaoFim: h.subtract(const Duration(days: 1)),
        vagas: 30,
        local: 'Sede da Educação',
      ),
    ],
    autorizados: const [
      PessoaAutorizada(
        eventoId: e1,
        nome: 'Juliana Prado',
        cpf: '52998224725',
        nascimento: '12/04/1986',
        cargo: 'Professor(a)',
        local: 'EMEB Dr. Antônio Pinto de Oliveira',
      ),
      PessoaAutorizada(
        eventoId: e1,
        nome: 'Renata Camargo',
        cpf: '11144477735',
        nascimento: '03/09/1990',
        cargo: 'Professor(a)',
        local: 'EMEB Adelmo Almeida',
      ),
      PessoaAutorizada(
        eventoId: 'ev-2',
        nome: 'Renata Camargo',
        cpf: '11144477735',
        nascimento: '03/09/1990',
        cargo: 'Coordenador(a)',
        local: 'EMEB Adelmo Almeida',
      ),
    ],
    operadores: const [
      OperadorEvento(
        servidorId: 'sv-esc-01-0',
        nome: 'Maria Aparecida Souza',
        papel: PapelEvento.presenca,
        pin: '4321',
      ),
    ],
  );
}

// ── estado ───────────────────────────────────────────────────────────────

class EventosNotifier extends Notifier<EstadoEventos> {
  @override
  EstadoEventos build() {
    final e = eventosDemo(ref.read(hojeGestaoProvider));
    // a Renata já está inscrita no seminário de hoje (para testar a presença)
    final em = DateTime.now();
    final ins = InscricaoEvento(
      id: 'ie-1',
      eventoId: 'ev-2',
      cpf: '11144477735',
      email: 'renata@exemplo.com',
      telefone: '(18) 99700-1122',
      em: em,
      hash: hashInscricao('ie-1', 'ev-2', '11144477735', em),
    );
    return e.copiar(inscricoes: [ins]);
  }

  DateTime get _agora => DateTime.now();
  var _seq = 0;
  String _id(String p) => '$p-${_agora.microsecondsSinceEpoch}-${_seq++}';

  String get _usuario => ref.read(sessaoProvider)?.nome ?? 'Público';

  void _log(String acao, {String? usuario}) => state = state.copiar(
    log: [...state.log, LogEvento(_agora, usuario ?? _usuario, acao)],
  );

  /// Área administrativa só com sessão da SME (30).
  bool get _admin => ref.read(sessaoProvider)?.daRede ?? false;

  // eventos (31 a 35)
  String? salvarEvento(Evento e) {
    if (!_admin) return 'Acesso restrito à SME';
    if (e.titulo.trim().isEmpty || e.descricao.trim().isEmpty) {
      return 'Título e descrição são obrigatórios';
    }
    if (e.vagas <= 0) return 'Informe o limite de vagas';
    if (e.fim.isBefore(e.inicio) ||
        e.inscricaoFim.isBefore(e.inscricaoInicio)) {
      return 'Datas inválidas';
    }
    if (e.banner == null &&
        state.evento(e.id)?.banner == null &&
        e.id.startsWith('novo')) {
      return 'Envie o banner do evento';
    }
    final existe = state.evento(e.id) != null;
    final id = existe ? e.id : _id('ev');
    final novo = Evento(
      id: id,
      titulo: e.titulo.trim(),
      descricao: e.descricao.trim(),
      inicio: e.inicio,
      fim: e.fim,
      inscricaoInicio: e.inscricaoInicio,
      inscricaoFim: e.inscricaoFim,
      vagas: e.vagas,
      banner: e.banner ?? state.evento(e.id)?.banner,
      local: e.local,
    );
    if (existe && novo.vagas < state.ocupadas(id)) {
      return 'Já há ${state.ocupadas(id)} inscritos';
    }
    state = state.copiar(
      eventos: existe
          ? [for (final x in state.eventos) x.id == id ? novo : x]
          : [...state.eventos, novo],
    );
    _log('${existe ? 'Editou' : 'Criou'} o evento "${novo.titulo}"');
    return null;
  }

  String? excluirEvento(String id) {
    if (!_admin) return 'Acesso restrito à SME';
    if (state.inscricoes.any((i) => i.eventoId == id)) {
      return 'Evento com inscrições não pode ser excluído';
    }
    state = state.copiar(
      eventos: [
        for (final e in state.eventos)
          if (e.id != id) e,
      ],
      autorizados: [
        for (final a in state.autorizados)
          if (a.eventoId != id) a,
      ],
    );
    _log('Excluiu o evento $id');
    return null;
  }

  // autorizados (36 a 41)
  String? autorizar(PessoaAutorizada p) {
    if (!_admin) return 'Acesso restrito à SME';
    final cpf = soDigitos(p.cpf);
    if (!cpfValido(cpf)) return 'CPF inválido';
    if (p.nome.trim().isEmpty ||
        !RegExp(r'^\d{2}/\d{2}/\d{4}$').hasMatch(p.nascimento.trim())) {
      return 'Nome e nascimento (dd/mm/aaaa) são obrigatórios';
    }
    if (state.autorizado(p.eventoId, cpf) != null) {
      return 'CPF já autorizado neste evento';
    }
    state = state.copiar(
      autorizados: [
        ...state.autorizados,
        PessoaAutorizada(
          eventoId: p.eventoId,
          nome: p.nome.trim(),
          cpf: cpf,
          nascimento: p.nascimento.trim(),
          cargo: p.cargo.trim(),
          local: p.local.trim(),
        ),
      ],
    );
    return null;
  }

  /// Importação incremental: não apaga nem atualiza quem já existe (38 a 40).
  ResultadoImportacao importar(String eventoId, List<List<String>> linhas) {
    final existentes = <String>[], invalidas = <String>[];
    var novos = 0;
    final cab = linhas.isEmpty
        ? <String>[]
        : linhas.first.map((c) => c.toLowerCase()).toList();
    final temCab = cab.any((c) => c.contains('cpf'));
    int col(String nome, int padrao) => temCab
        ? cab.indexWhere((c) => c.contains(nome)).let((i) => i < 0 ? padrao : i)
        : padrao;
    final (iNome, iCpf, iNasc, iCargo, iLocal) = (
      col('nome', 0),
      col('cpf', 1),
      col('nasc', 2),
      col('cargo', 3),
      col('local', 4),
    );
    for (final (k, l) in linhas.indexed) {
      if (k == 0 && temCab) continue;
      String v(int i) => i < l.length ? l[i] : '';
      final cpf = soDigitos(v(iCpf));
      if (state.autorizado(eventoId, cpf) != null) {
        existentes.add(cpfMascarado(cpf));
        continue;
      }
      final r = autorizar(
        PessoaAutorizada(
          eventoId: eventoId,
          nome: v(iNome),
          cpf: cpf,
          nascimento: dataPlanilha(v(iNasc)),
          cargo: v(iCargo),
          local: v(iLocal),
        ),
      );
      if (r == null) {
        novos++;
      } else {
        invalidas.add('linha ${k + 1}: $r');
      }
    }
    _log(
      'Importou $novos pessoa(s) para $eventoId (${existentes.length} já existiam)',
    );
    return ResultadoImportacao(novos, existentes, invalidas);
  }

  String? removerAutorizado(String eventoId, String cpf) {
    if (!_admin) return 'Acesso restrito à SME';
    if (state.inscricoes.any((i) => i.eventoId == eventoId && i.cpf == cpf)) {
      return 'Pessoa com inscrição não pode ser removida';
    }
    state = state.copiar(
      autorizados: [
        for (final a in state.autorizados)
          if (!(a.eventoId == eventoId && a.cpf == cpf)) a,
      ],
    );
    return null;
  }

  // inscrição pública (47 a 56)
  /// Devolve a inscrição (nova ou já existente) ou o erro.
  ({InscricaoEvento? inscricao, String? erro, bool jaExistia}) inscrever(
    String eventoId,
    String cpf,
    String nascimento,
    String email,
    String telefone,
  ) {
    final e = state.evento(eventoId);
    final c = soDigitos(cpf);
    if (e == null) {
      return (inscricao: null, erro: 'Evento não encontrado', jaExistia: false);
    }
    final a = state.autorizado(eventoId, c);
    if (a == null || a.nascimento != nascimento.trim()) {
      return (
        inscricao: null,
        erro: 'CPF e data de nascimento não constam na lista de autorizados',
        jaExistia: false,
      );
    }
    final ja = state.inscricaoAtiva(eventoId, c);
    if (ja != null) return (inscricao: ja, erro: null, jaExistia: true);
    if (!e.inscricoesAbertas(_agora)) {
      return (
        inscricao: null,
        erro: 'Inscrições fora do período',
        jaExistia: false,
      );
    }
    if (state.ocupadas(eventoId) >= e.vagas) {
      return (inscricao: null, erro: 'Vagas esgotadas', jaExistia: false);
    }
    if (!emailValido(email)) {
      return (
        inscricao: null,
        erro: 'Informe um e-mail válido',
        jaExistia: false,
      );
    }
    if (!telefoneValido(telefone)) {
      return (
        inscricao: null,
        erro: 'Informe o telefone com DDD',
        jaExistia: false,
      );
    }
    final id = _id('ie');
    final em = _agora;
    final ins = InscricaoEvento(
      id: id,
      eventoId: eventoId,
      cpf: c,
      email: email.trim(),
      telefone: telefone.trim(),
      em: em,
      hash: hashInscricao(id, eventoId, c, em),
    );
    state = state.copiar(inscricoes: [...state.inscricoes, ins]);
    _enviarComprovante(ins);
    _log('Inscrição de ${cpfMascarado(c)} em "${e.titulo}"', usuario: a.nome);
    return (inscricao: ins, erro: null, jaExistia: false);
  }

  void _enviarComprovante(InscricaoEvento i, {bool reenvio = false}) {
    final e = state.evento(i.eventoId)!;
    final a = state.autorizado(i.eventoId, i.cpf)!;
    state = state.copiar(
      emails: [
        ...state.emails,
        EmailSaida(
          para: i.email,
          assunto:
              '${reenvio ? 'Reenvio — ' : ''}Comprovante de inscrição: ${e.titulo}',
          corpo:
              'Olá, ${a.nome}.\nSua inscrição em "${e.titulo}" foi registrada em ${_dh(i.em)}.\n'
              'Cargo: ${a.cargo} · Local de trabalho: ${a.local} · CPF ${cpfMascarado(i.cpf)}\n'
              'Apresente o QR Code no evento. Código: ${i.hash.substring(0, 16)}…',
          em: _agora,
          inscricaoId: i.id,
        ),
      ],
    );
  }

  /// Reenvio pedido pelo usuário, depois do captcha (57).
  String? reenviar(String inscricaoId, {required bool captchaOk}) {
    if (!captchaOk) return 'Confira os números da imagem';
    final i = state.inscricoes
        .where((x) => x.id == inscricaoId && x.ativa)
        .firstOrNull;
    if (i == null) return 'Inscrição não encontrada';
    _enviarComprovante(i, reenvio: true);
    return null;
  }

  String? cancelar(String inscricaoId, String motivo) {
    if (!_admin) return 'Acesso restrito à SME';
    if (motivo.trim().isEmpty) return 'Informe o motivo';
    final i = state.inscricoes.firstWhere((x) => x.id == inscricaoId);
    state = state.copiar(
      inscricoes: [
        for (final x in state.inscricoes)
          x.id == inscricaoId
              ? InscricaoEvento(
                  id: x.id,
                  eventoId: x.eventoId,
                  cpf: x.cpf,
                  email: x.email,
                  telefone: x.telefone,
                  em: x.em,
                  hash: x.hash,
                  ativa: false,
                )
              : x,
      ],
    );
    _log('Cancelou a inscrição de ${cpfMascarado(i.cpf)} — $motivo');
    return null;
  }

  // operadores (44, 45)
  String? salvarOperador(OperadorEvento o) {
    if (!_admin) return 'Acesso restrito à SME';
    if (!RegExp(r'^\d{4,6}$').hasMatch(o.pin)) return 'PIN de 4 a 6 dígitos';
    state = state.copiar(
      operadores: [
        for (final x in state.operadores)
          if (x.servidorId != o.servidorId) x,
        o,
      ],
    );
    _log('Configurou ${o.nome} como ${o.papel.rotulo.toLowerCase()}');
    return null;
  }

  OperadorEvento? entrarOperador(String servidorId, String pin) => state
      .operadores
      .where((o) => o.servidorId == servidorId && o.pin == pin)
      .firstOrNull;

  // presença (59 a 64)
  /// Valida o QR Code e registra uma presença por dia.
  ({String? erro, String? nome}) presenca(
    String hash,
    String operador, {
    DateTime? agora,
  }) {
    final dia = _d(agora ?? _agora);
    final i = state.inscricoes.where((x) => x.hash == hash.trim()).firstOrNull;
    if (i == null) return (erro: 'QR Code não reconhecido', nome: null);
    if (!i.ativa) return (erro: 'Inscrição cancelada', nome: null);
    final e = state.evento(i.eventoId)!;
    final nome = state.autorizado(i.eventoId, i.cpf)?.nome;
    if (!e.acontece(dia)) {
      return (erro: 'O evento não acontece hoje', nome: nome);
    }
    if (state.presencas.any((p) => p.inscricaoId == i.id && p.dia == dia)) {
      return (erro: 'Presença de hoje já registrada', nome: nome);
    }
    state = state.copiar(
      presencas: [
        ...state.presencas,
        PresencaEvento(
          inscricaoId: i.id,
          dia: dia,
          em: agora ?? _agora,
          operador: operador,
        ),
      ],
    );
    return (erro: null, nome: nome);
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

String _dh(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

final eventosProvider = NotifierProvider<EventosNotifier, EstadoEventos>(
  EventosNotifier.new,
);
