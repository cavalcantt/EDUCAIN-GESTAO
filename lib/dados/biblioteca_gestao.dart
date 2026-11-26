import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Bibliotecas escolares (TR do PE 056/2026, itens 876 a 900): acervo
// unificado da rede (obras com autores, ISBN/ISSN, CDD/CDU, palavras-chave,
// resenha), exemplares por número de tombo com localização e status,
// etiquetas com código de barras, leitores (alunos, professores, servidores
// e comunidade, importando os da rede), empréstimo, devolução, renovação e
// reserva com prazos por grupo, carteirinhas e relatórios.
//
// Classificação: CDD com o prefixo B para literatura brasileira (B869.3
// romance, B869.1 poesia), uso corrente nas bibliotecas brasileiras, e CDU
// 821.134.3(81). Obras de domínio público (Machado de Assis, †1908; Monteiro
// Lobato, †1948 — Lei 9.610/1998, art. 41). Editoras, ISBN de edição,
// tombos, prazos e leitores são de exemplo.

enum StatusExemplar {
  circulante('Circulante'),
  naoCirculante('Não circulante'),
  indisponivel('Indisponível');

  const StatusExemplar(this.rotulo);
  final String rotulo;
}

enum GrupoLeitor {
  aluno('Aluno', 7, 2, 2),
  professor('Professor', 15, 5, 3),
  servidor('Servidor', 15, 3, 2),
  comunidade('Comunidade', 7, 2, 1);

  const GrupoLeitor(this.rotulo, this.prazoDias, this.limite, this.renovacoes);
  final String rotulo;

  /// Parametrização de exemplo: prazo, obras ao mesmo tempo e renovações.
  final int prazoDias;
  final int limite;
  final int renovacoes;
}

class Obra {
  const Obra({
    required this.id,
    required this.titulo,
    required this.autores,
    this.tipo = 'Livro',
    this.idioma = 'Português',
    this.editora = '',
    this.colecao = '',
    this.tradutor = '',
    this.isbn = '',
    this.issn = '',
    this.cdd = '',
    this.cdu = '',
    this.palavrasChave = const [],
    this.resenha = '',
    this.ano,
  });
  final String id;
  final String titulo;
  final List<String> autores;
  final String tipo;
  final String idioma;
  final String editora;
  final String colecao;
  final String tradutor;
  final String isbn;
  final String issn;
  final String cdd;
  final String cdu;
  final List<String> palavrasChave;
  final String resenha;
  final int? ano;
}

class Exemplar {
  const Exemplar({
    required this.tombo,
    required this.obraId,
    required this.bibliotecaId,
    required this.localizacao,
    this.status = StatusExemplar.circulante,
    this.aquisicao,
    this.modoAquisicao = 'Compra',
    this.fornecedor = '',
    this.valor = 0,
  });

  /// Número único na rede.
  final String tombo;
  final String obraId;

  /// Escola onde fica a biblioteca.
  final String bibliotecaId;

  /// Estante/prateleira.
  final String localizacao;
  final StatusExemplar status;
  final DateTime? aquisicao;
  final String modoAquisicao;
  final String fornecedor;
  final double valor;
}

class Leitor {
  const Leitor({
    required this.id,
    required this.nome,
    required this.grupo,
    this.nascimento,
    this.cpf = '',
    this.endereco = '',
    this.telefone = '',
    this.origemId,
  });
  final String id;
  final String nome;
  final GrupoLeitor grupo;
  final DateTime? nascimento;
  final String cpf;
  final String endereco;
  final String telefone;

  /// Aluno ou servidor da rede de onde veio o cadastro (888).
  final String? origemId;
}

class Emprestimo {
  const Emprestimo({
    required this.id,
    required this.tombo,
    required this.leitorId,
    required this.saida,
    required this.prevista,
    this.devolucao,
    this.renovacoes = 0,
  });
  final String id;
  final String tombo;
  final String leitorId;
  final DateTime saida;
  final DateTime prevista;
  final DateTime? devolucao;
  final int renovacoes;

  bool get aberto => devolucao == null;
  bool atrasado(DateTime hoje) => aberto && hoje.isAfter(prevista);

  Emprestimo copiar({
    DateTime? prevista,
    DateTime? devolucao,
    int? renovacoes,
  }) => Emprestimo(
    id: id,
    tombo: tombo,
    leitorId: leitorId,
    saida: saida,
    prevista: prevista ?? this.prevista,
    devolucao: devolucao ?? this.devolucao,
    renovacoes: renovacoes ?? this.renovacoes,
  );
}

/// ISBN-10 (pesos 10..1, módulo 11, X = 10) ou ISBN-13 (pesos 1 e 3,
/// módulo 10), conforme a ISO 2108.
bool isbnValido(String s) {
  final d = s.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  if (RegExp(r'^\d{9}[\dX]$').hasMatch(d)) {
    var soma = 0;
    for (var i = 0; i < 10; i++) {
      soma += (d[i] == 'X' ? 10 : int.parse(d[i])) * (10 - i);
    }
    return soma % 11 == 0;
  }
  if (RegExp(r'^97[89]\d{10}$').hasMatch(d)) {
    var soma = 0;
    for (var i = 0; i < 13; i++) {
      soma += int.parse(d[i]) * (i.isEven ? 1 : 3);
    }
    return soma % 10 == 0;
  }
  return false;
}

class EstadoBiblioteca {
  const EstadoBiblioteca({
    this.obras = const [],
    this.exemplares = const [],
    this.leitores = const [],
    this.emprestimos = const [],
    this.reservas = const [],
  });
  final List<Obra> obras;
  final List<Exemplar> exemplares;
  final List<Leitor> leitores;
  final List<Emprestimo> emprestimos;

  /// (obra, leitor) na ordem do pedido.
  final List<(String, String)> reservas;

  Obra? obra(String id) => obras.where((o) => o.id == id).firstOrNull;
  Exemplar? exemplar(String t) =>
      exemplares.where((e) => e.tombo == t).firstOrNull;
  Leitor? leitor(String id) => leitores.where((l) => l.id == id).firstOrNull;
  Emprestimo? aberto(String tombo) =>
      emprestimos.where((e) => e.tombo == tombo && e.aberto).firstOrNull;
  bool disponivel(Exemplar e) =>
      e.status == StatusExemplar.circulante && aberto(e.tombo) == null;

  EstadoBiblioteca copiar({
    List<Obra>? obras,
    List<Exemplar>? exemplares,
    List<Leitor>? leitores,
    List<Emprestimo>? emprestimos,
    List<(String, String)>? reservas,
  }) => EstadoBiblioteca(
    obras: obras ?? this.obras,
    exemplares: exemplares ?? this.exemplares,
    leitores: leitores ?? this.leitores,
    emprestimos: emprestimos ?? this.emprestimos,
    reservas: reservas ?? this.reservas,
  );
}

class BibliotecaNotifier extends Notifier<EstadoBiblioteca> {
  @override
  EstadoBiblioteca build() {
    final h = ref.read(hojeGestaoProvider);
    return EstadoBiblioteca(
      obras: const [
        Obra(
          id: 'ob-1',
          titulo: 'Dom Casmurro',
          autores: ['Machado de Assis'],
          editora: 'Editora de exemplo',
          cdd: 'B869.3',
          cdu: '821.134.3(81)-31',
          palavrasChave: ['romance', 'realismo'],
          resenha: 'Bento Santiago narra sua história com Capitu.',
          ano: 1899,
        ),
        Obra(
          id: 'ob-2',
          titulo: 'Memórias póstumas de Brás Cubas',
          autores: ['Machado de Assis'],
          editora: 'Editora de exemplo',
          cdd: 'B869.3',
          cdu: '821.134.3(81)-31',
          palavrasChave: ['romance', 'realismo'],
          ano: 1881,
        ),
        Obra(
          id: 'ob-3',
          titulo: 'Reinações de Narizinho',
          autores: ['Monteiro Lobato'],
          editora: 'Editora de exemplo',
          colecao: 'Sítio do Picapau Amarelo',
          cdd: 'B869.3',
          cdu: '821.134.3(81)-93',
          palavrasChave: ['infantojuvenil', 'fantasia'],
          ano: 1931,
        ),
      ],
      exemplares: [
        Exemplar(
          tombo: '000001',
          obraId: 'ob-1',
          bibliotecaId: 'esc-01',
          localizacao: 'Estante A · prateleira 2',
          aquisicao: DateTime(h.year - 1, 4, 3),
          modoAquisicao: 'PNLD Literário',
        ),
        Exemplar(
          tombo: '000002',
          obraId: 'ob-1',
          bibliotecaId: 'esc-03',
          localizacao: 'Estante B · prateleira 1',
          aquisicao: DateTime(h.year - 1, 4, 3),
          modoAquisicao: 'Doação',
        ),
        Exemplar(
          tombo: '000003',
          obraId: 'ob-3',
          bibliotecaId: 'esc-01',
          localizacao: 'Estante infantil · 1',
          aquisicao: DateTime(h.year, 2, 10),
          fornecedor: 'Fornecedor de exemplo',
          valor: 39.9,
        ),
        Exemplar(
          tombo: '000004',
          obraId: 'ob-2',
          bibliotecaId: 'esc-01',
          localizacao: 'Acervo de referência',
          status: StatusExemplar.naoCirculante,
        ),
      ],
      leitores: const [
        Leitor(
          id: 'le-1',
          nome: 'Leitor da comunidade (exemplo)',
          grupo: GrupoLeitor.comunidade,
          cpf: '***.***.***-**',
          telefone: '(18) 99000-0000',
          endereco: 'Rua Rio de Janeiro, 10 — Centro',
        ),
      ],
      emprestimos: [
        Emprestimo(
          id: 'em-1',
          tombo: '000003',
          leitorId: 'le-1',
          saida: h.subtract(const Duration(days: 10)),
          prevista: h.subtract(const Duration(days: 3)),
        ),
      ],
    );
  }

  DateTime get _hoje => ref.read(hojeGestaoProvider);

  String? salvarObra(Obra o) {
    if (o.titulo.trim().isEmpty || o.autores.isEmpty) {
      return 'Informe título e autor';
    }
    if (o.isbn.isNotEmpty && !isbnValido(o.isbn)) {
      return 'ISBN inválido (dígito verificador)';
    }
    if (o.issn.isNotEmpty &&
        !RegExp(r'^\d{4}-?\d{3}[\dX]$').hasMatch(o.issn.toUpperCase())) {
      return 'ISSN inválido';
    }
    state = state.copiar(
      obras: [
        for (final x in state.obras)
          if (x.id != o.id) x,
        o,
      ],
    );
    return null;
  }

  /// Tombo único na rede (878, 884).
  String? tombar(Exemplar e) {
    if (state.obra(e.obraId) == null) return 'Obra não encontrada';
    if (e.tombo.trim().isEmpty) return 'Informe o tombo';
    if (state.exemplar(e.tombo) != null) return 'Tombo já usado';
    state = state.copiar(exemplares: [...state.exemplares, e]);
    return null;
  }

  /// Próximo número de tombo livre.
  String proximoTombo() {
    final n = state.exemplares
        .map((e) => int.tryParse(e.tombo) ?? 0)
        .fold(0, (a, b) => a > b ? a : b);
    return '${n + 1}'.padLeft(6, '0');
  }

  void statusExemplar(String tombo, StatusExemplar s) => state = state.copiar(
    exemplares: [
      for (final x in state.exemplares)
        x.tombo == tombo
            ? Exemplar(
                tombo: x.tombo,
                obraId: x.obraId,
                bibliotecaId: x.bibliotecaId,
                localizacao: x.localizacao,
                status: s,
                aquisicao: x.aquisicao,
                modoAquisicao: x.modoAquisicao,
                fornecedor: x.fornecedor,
                valor: x.valor,
              )
            : x,
    ],
  );

  String? salvarLeitor(Leitor l) {
    if (l.nome.trim().isEmpty) return 'Informe o nome';
    if (l.origemId != null &&
        state.leitores.any((x) => x.origemId == l.origemId && x.id != l.id)) {
      return 'Já cadastrado como leitor';
    }
    state = state.copiar(
      leitores: [
        for (final x in state.leitores)
          if (x.id != l.id) x,
        l,
      ],
    );
    return null;
  }

  String novoIdLeitor() => 'le-${state.leitores.length + 1}';

  /// Empréstimo com as regras do grupo: exemplar circulante e livre,
  /// limite de obras, sem atraso pendente; reserva de outro leitor bloqueia.
  String? emprestar(String tombo, String leitorId) {
    final e = state.exemplar(tombo);
    final l = state.leitor(leitorId);
    if (e == null || l == null) return 'Tombo ou leitor não encontrado';
    if (e.status != StatusExemplar.circulante) {
      return 'Exemplar ${e.status.rotulo.toLowerCase()}';
    }
    if (state.aberto(tombo) != null) return 'Exemplar já emprestado';
    final meus = [
      for (final x in state.emprestimos)
        if (x.leitorId == leitorId && x.aberto) x,
    ];
    if (meus.any((x) => x.atrasado(_hoje))) {
      return 'Leitor com devolução em atraso';
    }
    if (meus.length >= l.grupo.limite) {
      return 'Limite de ${l.grupo.limite} obras do grupo ${l.grupo.rotulo}';
    }
    final fila = [
      for (final r in state.reservas)
        if (r.$1 == e.obraId) r.$2,
    ];
    if (fila.isNotEmpty &&
        fila.first != leitorId &&
        state.exemplares
                .where((x) => x.obraId == e.obraId && state.disponivel(x))
                .length <=
            1) {
      return 'Obra reservada para outro leitor';
    }
    state = state.copiar(
      emprestimos: [
        ...state.emprestimos,
        Emprestimo(
          id: 'em-${state.emprestimos.length + 1}',
          tombo: tombo,
          leitorId: leitorId,
          saida: _hoje,
          prevista: _hoje.add(Duration(days: l.grupo.prazoDias)),
        ),
      ],
      reservas: [
        for (final r in state.reservas)
          if (!(r.$1 == e.obraId && r.$2 == leitorId)) r,
      ],
    );
    return null;
  }

  String? devolver(String tombo) {
    final a = state.aberto(tombo);
    if (a == null) return 'Exemplar não está emprestado';
    state = state.copiar(
      emprestimos: [
        for (final x in state.emprestimos)
          x.id == a.id ? x.copiar(devolucao: _hoje) : x,
      ],
    );
    return null;
  }

  String? renovar(String tombo) {
    final a = state.aberto(tombo);
    if (a == null) return 'Exemplar não está emprestado';
    final l = state.leitor(a.leitorId)!;
    if (a.atrasado(_hoje)) {
      return 'Empréstimo atrasado: devolva para regularizar';
    }
    if (a.renovacoes >= l.grupo.renovacoes) {
      return 'Limite de ${l.grupo.renovacoes} renovações';
    }
    final obra = state.exemplar(tombo)!.obraId;
    if (state.reservas.any((r) => r.$1 == obra && r.$2 != a.leitorId)) {
      return 'Obra reservada: não pode renovar';
    }
    state = state.copiar(
      emprestimos: [
        for (final x in state.emprestimos)
          x.id == a.id
              ? x.copiar(
                  prevista: _hoje.add(Duration(days: l.grupo.prazoDias)),
                  renovacoes: x.renovacoes + 1,
                )
              : x,
      ],
    );
    return null;
  }

  String? reservar(String obraId, String leitorId) {
    if (state.reservas.contains((obraId, leitorId))) return 'Já reservado';
    if (state.exemplares.any(
      (x) => x.obraId == obraId && state.disponivel(x),
    )) {
      return 'Há exemplar disponível: retire na biblioteca';
    }
    state = state.copiar(reservas: [...state.reservas, (obraId, leitorId)]);
    return null;
  }
}

final bibliotecaProvider =
    NotifierProvider<BibliotecaNotifier, EstadoBiblioteca>(
      BibliotecaNotifier.new,
    );
