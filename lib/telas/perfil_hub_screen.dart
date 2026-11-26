import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/processos_gestao.dart' show rotasBloqueadasProvider;
import '../dados/supervisao_gestao.dart' show acessoSupervisaoProfessorProvider;
import '../formato.dart';
import '../menu_gestao.dart';
import '../widgets_gestao.dart';

typedef _Atalho = (String rota, String titulo, String texto, IconData, Color);

/// A Secretaria (ou a unidade, pra secretaria escolar) e os módulos
/// administrativos, nos mesmos grupos da lateral (no celular, é o caminho
/// até eles).
class PerfilHubScreen extends ConsumerWidget {
  const PerfilHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final m = ref.watch(metricasEscopoProvider);
    final escolas = ref.watch(escolasProvider);
    final ativas = ref.watch(matriculasProvider).where((x) => x.ativa).length;

    final cadastros = <_Atalho>[
      if (u.daRede)
        (
          '/escolas/nova',
          'Nova unidade',
          'Cadastrar escola ou creche',
          Icons.add_business_rounded,
          CorGestao.primary,
        )
      else
        (
          '/escolas/${u.escolaId}/editar',
          'Cadastro da escola',
          'Equipe gestora, contatos e turnos',
          Icons.apartment_rounded,
          CorGestao.primary,
        ),
      (
        '/alunos/novo',
        'Nova matrícula',
        'Cadastrar aluno',
        Icons.person_add_alt_1_rounded,
        CorGestao.primary,
      ),
      (
        '/matriculas',
        'Matrículas',
        'Vagas, transferências e documentos',
        Icons.assignment_ind_rounded,
        CorGestao.success,
      ),
      (
        '/professores',
        'Professores',
        'Cadastro e lotação',
        Icons.badge_rounded,
        CorGestao.ciano,
      ),
      (
        '/documentos',
        'Documentos escolares',
        'Histórico, certificado, declarações',
        Icons.description_rounded,
        CorGestao.roxo,
      ),
    ];
    // os mesmos grupos da lateral do computador
    final grupos = gruposDe(
      u,
      termo: ref.watch(acessoSupervisaoProfessorProvider),
      bloqueadas: ref.watch(rotasBloqueadasProvider),
    );
    const cores = [
      CorGestao.primary,
      CorGestao.ciano,
      CorGestao.success,
      CorGestao.roxo,
      CorGestao.laranja,
      CorGestao.textSecondary,
    ];
    final notificacoes = <_Atalho>[
      (
        '/notificacoes',
        'Notificações',
        u.daRede ? 'Alertas e prazos da rede' : 'Alertas e prazos',
        Icons.notifications_rounded,
        CorGestao.primary,
      ),
    ];

    Widget grade(List<_Atalho> atalhos) => GradeGestao(
      larguraCard: 300,
      children: [
        for (final (rota, titulo, texto, icone, cor) in atalhos)
          CardGestao(
            onTap: () => context.go(rota),
            titulo: titulo,
            subtitulo: texto,
            icone: icone,
            corIcone: cor,
            child: const SizedBox.shrink(),
          ),
      ],
    );

    return PaginaGestao(
      titulo: u.daRede ? 'Secretaria' : 'Perfil',
      cabecalho: CabecalhoGradiente(
        icone: u.daRede ? Icons.account_balance_rounded : Icons.school_rounded,
        sobrelinha: u.daRede ? u.secretaria : u.perfil.rotulo,
        titulo: u.daRede ? u.municipio : u.secretaria,
        subtitulo: u.email,
        chips: [
          if (u.daRede) '${escolas.length} unidades',
          '${fmtInt(m.matriculas)} matrículas no Censo',
          '$ativas no sistema',
          '${m.professores} professores',
        ],
        acoes: [
          BotaoNoGradiente(
            rotulo: 'Sair',
            icone: Icons.logout_rounded,
            onPressed: () => ref.read(sessaoProvider.notifier).sair(),
          ),
        ],
      ),
      children: [
        const TituloSecao('Cadastros e documentos'),
        grade(cadastros),
        for (final (k, g) in grupos.indexed) ...[
          TituloSecao(g.titulo),
          grade([
            for (final i in g.itens)
              (i.rota, i.rotulo, i.descricao, i.iconeAtivo, cores[k % 6]),
          ]),
        ],
        const TituloSecao('Avisos'),
        grade(notificacoes),
        const TituloSecao('Sobre os dados'),
        const AvisoExemplo(avisoExemplo),
      ],
    );
  }
}
