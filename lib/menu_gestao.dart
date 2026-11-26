import 'package:flutter/material.dart';

import 'dados/modelos_gestao.dart';

// Módulos agrupados por assunto (o que é da sala de aula fica junto, o que
// é de pessoal fica junto, o que é do prédio fica junto...). A lateral do
// computador mostra cada grupo como submenu recolhível e, no celular, a tela
// da Secretaria/Perfil lista os mesmos grupos.

class ItemMenuGestao {
  const ItemMenuGestao(
    this.rota,
    this.rotulo,
    this.icone,
    this.iconeAtivo,
    this.descricao,
  );
  final String rota;
  final String rotulo;
  final IconData icone;
  final IconData iconeAtivo;
  final String descricao;
}

class GrupoMenuGestao {
  const GrupoMenuGestao(this.titulo, this.icone, this.iconeAtivo, this.itens);
  final String titulo;
  final IconData icone;
  final IconData iconeAtivo;
  final List<ItemMenuGestao> itens;

  bool contem(String caminho) =>
      itens.any((i) => caminho == i.rota || caminho.startsWith('${i.rota}/'));
}

const gruposMenu = <GrupoMenuGestao>[
  GrupoMenuGestao(
    'Vagas e matrícula',
    Icons.how_to_reg_outlined,
    Icons.how_to_reg_rounded,
    [
      ItemMenuGestao(
        '/central-vagas',
        'Central de vagas',
        Icons.event_seat_outlined,
        Icons.event_seat_rounded,
        'Lista de espera e convocação',
      ),
      ItemMenuGestao(
        '/quadro-escolar',
        'Projeção do quadro',
        Icons.table_chart_outlined,
        Icons.table_chart_rounded,
        'Turmas previstas para o próximo ano',
      ),
      ItemMenuGestao(
        '/enderecos',
        'Bairros e ruas',
        Icons.signpost_outlined,
        Icons.signpost_rounded,
        'Endereços do município',
      ),
    ],
  ),
  GrupoMenuGestao(
    'Sala de aula',
    Icons.co_present_outlined,
    Icons.co_present_rounded,
    [
      ItemMenuGestao(
        '/calendarios',
        'Calendário escolar',
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
        'Dias letivos e homologação',
      ),
      ItemMenuGestao(
        '/diario',
        'Diário de classe',
        Icons.menu_book_outlined,
        Icons.menu_book_rounded,
        'Chamada, conteúdos e notas',
      ),
      ItemMenuGestao(
        '/tarefas',
        'Tarefas escolares',
        Icons.assignment_outlined,
        Icons.assignment_rounded,
        'Atividades, entregas e correção',
      ),
      ItemMenuGestao(
        '/portfolio',
        'Portfólio infantil',
        Icons.photo_album_outlined,
        Icons.photo_album_rounded,
        'Registros da educação infantil',
      ),
      ItemMenuGestao(
        '/simulados',
        'Simulados',
        Icons.quiz_outlined,
        Icons.quiz_rounded,
        'Provas, gabaritos e resultados',
      ),
      ItemMenuGestao(
        '/rendimento',
        'Rendimento escolar',
        Icons.grading_outlined,
        Icons.grading_rounded,
        'Fechamento, ata e dependências',
      ),
      ItemMenuGestao(
        '/pei',
        'PEI',
        Icons.diversity_1_outlined,
        Icons.diversity_1_rounded,
        'Plano educacional individualizado',
      ),
      ItemMenuGestao(
        '/curriculo-adaptado',
        'Currículo adaptado',
        Icons.accessibility_new_outlined,
        Icons.accessibility_new_rounded,
        'Anamnese e registros por professor',
      ),
    ],
  ),
  GrupoMenuGestao('Equipe escolar', Icons.badge_outlined, Icons.badge_rounded, [
    ItemMenuGestao(
      '/professores',
      'Professores',
      Icons.badge_outlined,
      Icons.badge_rounded,
      'Cadastro e ficha funcional',
    ),
    ItemMenuGestao(
      '/selecao',
      'Seleção de profissionais',
      Icons.person_search_outlined,
      Icons.person_search_rounded,
      'Processo seletivo e cadastro reserva',
    ),
    ItemMenuGestao(
      '/atribuicao',
      'Atribuição e pessoal',
      Icons.assignment_ind_outlined,
      Icons.assignment_ind_rounded,
      'Classes, títulos e certificados',
    ),
    ItemMenuGestao(
      '/lotacao',
      'Lotação docente',
      Icons.view_timeline_outlined,
      Icons.view_timeline_rounded,
      'Turmas, horários e substituições',
    ),
    ItemMenuGestao(
      '/frequencia',
      'Frequência dos servidores',
      Icons.how_to_reg_outlined,
      Icons.how_to_reg_rounded,
      'Ponto, faltas e Ficha 100',
    ),
    ItemMenuGestao(
      '/suporte-pedagogico',
      'Suporte pedagógico',
      Icons.workspaces_outline,
      Icons.workspaces_rounded,
      'Substituição de coordenação e direção',
    ),
    ItemMenuGestao(
      '/remocao',
      'Concurso de remoção',
      Icons.compare_arrows_outlined,
      Icons.compare_arrows_rounded,
      'Inscrição, classificação e remoção',
    ),
  ]),
  GrupoMenuGestao(
    'Formação e eventos',
    Icons.school_outlined,
    Icons.school_rounded,
    [
      ItemMenuGestao(
        '/htpc',
        'HTPC',
        Icons.groups_outlined,
        Icons.groups_rounded,
        'Pautas, presença e atas',
      ),
      ItemMenuGestao(
        '/formacao',
        'Formação continuada',
        Icons.cast_for_education_outlined,
        Icons.cast_for_education_rounded,
        'Cursos, fórum e certificados',
      ),
      ItemMenuGestao(
        '/eventos',
        'Eventos',
        Icons.event_outlined,
        Icons.event_rounded,
        'Inscrições e presença',
      ),
      ItemMenuGestao(
        '/noticias',
        'Notícias e portal',
        Icons.newspaper_outlined,
        Icons.newspaper_rounded,
        'Notícias para profissionais, famílias e comunidade',
      ),
    ],
  ),
  GrupoMenuGestao(
    'Supervisão e dados',
    Icons.insights_outlined,
    Icons.insights_rounded,
    [
      ItemMenuGestao(
        '/supervisao',
        'Supervisão escolar',
        Icons.supervisor_account_outlined,
        Icons.supervisor_account_rounded,
        'Visitas, termos e diários',
      ),
      ItemMenuGestao(
        '/vaar',
        'VAAR — equidade',
        Icons.balance_outlined,
        Icons.balance_rounded,
        'Condicionalidades e indicadores',
      ),
      ItemMenuGestao(
        '/relatorios-gerais',
        'Relatórios gerais',
        Icons.summarize_outlined,
        Icons.summarize_rounded,
        'Listas e cruzamentos da rede',
      ),
      ItemMenuGestao(
        '/censo',
        'Educacenso',
        Icons.fact_check_outlined,
        Icons.fact_check_rounded,
        'Conferência do Censo Escolar',
      ),
    ],
  ),
  GrupoMenuGestao(
    'Apoio ao aluno',
    Icons.volunteer_activism_outlined,
    Icons.volunteer_activism_rounded,
    [
      ItemMenuGestao(
        '/transporte',
        'Transporte escolar',
        Icons.directions_bus_outlined,
        Icons.directions_bus_rounded,
        'Requisições, rotas e frota',
      ),
      ItemMenuGestao(
        '/alimentacao',
        'Alimentação escolar',
        Icons.restaurant_outlined,
        Icons.restaurant_rounded,
        'Cardápios, receitas e estoque',
      ),
      ItemMenuGestao(
        '/biblioteca',
        'Bibliotecas',
        Icons.local_library_outlined,
        Icons.local_library_rounded,
        'Acervo, leitores e empréstimos',
      ),
    ],
  ),
  GrupoMenuGestao(
    'Prédio e materiais',
    Icons.domain_outlined,
    Icons.domain_rounded,
    [
      ItemMenuGestao(
        '/unidade',
        'Unidade escolar',
        Icons.apartment_outlined,
        Icons.apartment_rounded,
        'Atos, APM, uniformes, reunião de pais',
      ),
      ItemMenuGestao(
        '/espacos',
        'Espaços físicos',
        Icons.meeting_room_outlined,
        Icons.meeting_room_rounded,
        'Reservas de salas e equipamentos',
      ),
      ItemMenuGestao(
        '/solicitacoes',
        'Solicitações',
        Icons.inbox_outlined,
        Icons.inbox_rounded,
        'Serviço, manutenção e compra',
      ),
      ItemMenuGestao(
        '/almoxarifado',
        'Almoxarifado e patrimônio',
        Icons.warehouse_outlined,
        Icons.warehouse_rounded,
        'Estoque, pedidos e bens',
      ),
      ItemMenuGestao(
        '/servicos',
        'Serviços da unidade',
        Icons.miscellaneous_services_outlined,
        Icons.miscellaneous_services_rounded,
        'Consumos, telefonia e suporte de TI',
      ),
      ItemMenuGestao(
        '/qualidade',
        'Qualidade dos serviços',
        Icons.cleaning_services_outlined,
        Icons.cleaning_services_rounded,
        'Avaliação de limpeza e terceirizados',
      ),
    ],
  ),
  GrupoMenuGestao(
    'Secretaria e sistema',
    Icons.settings_outlined,
    Icons.settings_rounded,
    [
      ItemMenuGestao(
        '/processos',
        'Processos e documentos',
        Icons.folder_copy_outlined,
        Icons.folder_copy_rounded,
        'Tramitação, certificados e histórico',
      ),
      ItemMenuGestao(
        '/integracao-sed',
        'Integração SED',
        Icons.sync_alt_outlined,
        Icons.sync_alt_rounded,
        'Serviços da Secretaria Estadual',
      ),
      ItemMenuGestao(
        '/sistema',
        'Sistema',
        Icons.settings_suggest_outlined,
        Icons.settings_suggest_rounded,
        'Acessos, mapa, e-mail e documentos',
      ),
      ItemMenuGestao(
        '/financeiro',
        'Financeiro',
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded,
        'Orçamento e contas',
      ),
    ],
  ),
];

/// Rotas do professor (o termo de ciência libera a supervisão).
bool _doProfessor(String rota, bool termo) =>
    rota == '/diario' ||
    rota == '/pei' ||
    rota == '/portfolio' ||
    rota == '/tarefas' ||
    rota == '/rendimento' ||
    rota == '/formacao' ||
    rota == '/curriculo-adaptado' ||
    rota == '/calendarios' ||
    rota == '/atribuicao' ||
    rota == '/htpc' ||
    rota == '/remocao' ||
    rota == '/suporte-pedagogico' ||
    (termo && rota == '/supervisao');

/// Só a Secretaria de Educação (a escola não usa).
const _soDaRede = {
  '/integracao-sed',
  '/eventos',
  '/noticias',
  '/sistema',
  '/selecao',
  '/vaar',
};

/// Grupos visíveis para o perfil, sem os módulos bloqueados; grupo vazio
/// some.
List<GrupoMenuGestao> gruposDe(
  UsuarioGestao u, {
  bool termo = false,
  Set<String> bloqueadas = const {},
}) => [
  for (final g in gruposMenu)
    if ([
          for (final i in g.itens)
            if (!bloqueadas.contains(i.rota) &&
                (u.ehProfessor
                    ? _doProfessor(i.rota, termo)
                    : (u.secretarioEducacao || i.rota != '/financeiro') &&
                          (u.daRede || !_soDaRede.contains(i.rota))))
              i,
        ]
        case final itens when itens.isNotEmpty)
      GrupoMenuGestao(g.titulo, g.icone, g.iconeAtivo, itens),
];
