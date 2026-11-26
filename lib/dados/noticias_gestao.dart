import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'estado_gestao.dart';

// Espaço virtual da Educação (TR do PE 056/2026, item 21): notícias e
// informações da Secretaria para profissionais, responsáveis e comunidade,
// com os próximos eventos e o acesso à vida escolar pelo Portal da
// Família. Notícias de exemplo, fictícias.

enum PublicoNoticia {
  todos('Todos'),
  profissionais('Profissionais da Educação'),
  responsaveis('Pais e responsáveis'),
  comunidade('Comunidade escolar');

  const PublicoNoticia(this.rotulo);
  final String rotulo;
}

class Noticia {
  const Noticia({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.publico,
    required this.em,
    required this.autor,
  });
  final String id;
  final String titulo;
  final String texto;
  final PublicoNoticia publico;
  final DateTime em;
  final String autor;
}

class NoticiasNotifier extends Notifier<List<Noticia>> {
  @override
  List<Noticia> build() {
    final h = ref.read(hojeGestaoProvider);
    return [
      Noticia(
        id: 'nt-1',
        titulo: 'Rematrícula da rede municipal (exemplo)',
        texto: 'A rematrícula dos alunos já matriculados é feita pela escola. Confira os documentos no Portal da Família.',
        publico: PublicoNoticia.responsaveis,
        em: h.subtract(const Duration(days: 2)),
        autor: 'Secretaria Municipal de Educação',
      ),
      Noticia(
        id: 'nt-2',
        titulo: 'Formação continuada: inscrições abertas (exemplo)',
        texto: 'Os professores podem se inscrever pela área de Formação continuada do sistema.',
        publico: PublicoNoticia.profissionais,
        em: h.subtract(const Duration(days: 5)),
        autor: 'Departamento pedagógico',
      ),
    ];
  }

  String? publicar(String titulo, String texto, PublicoNoticia publico) {
    if (titulo.trim().isEmpty || texto.trim().isEmpty) {
      return 'Informe título e texto';
    }
    state = [
      Noticia(
        id: 'nt-${DateTime.now().microsecondsSinceEpoch}',
        titulo: titulo.trim(),
        texto: texto.trim(),
        publico: publico,
        em: DateTime.now(),
        autor: ref.read(usuarioGestaoProvider).nome,
      ),
      ...state,
    ];
    return null;
  }

  void excluir(String id) => state = [
    for (final n in state)
      if (n.id != id) n,
  ];
}

final noticiasProvider = NotifierProvider<NoticiasNotifier, List<Noticia>>(
  NoticiasNotifier.new,
);
