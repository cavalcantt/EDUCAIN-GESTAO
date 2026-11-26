import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/prontuario_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

/// Consistência de dados e estatísticas de completude (itens 493 e 494):
/// quantos cadastros estão incompletos ou inválidos em cada campo, com a
/// lista dos alunos pra corrigir.
class ConsistenciaScreen extends ConsumerWidget {
  const ConsistenciaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todos = ref.watch(alunosComProntuarioProvider);
    final total = todos.length;
    final escolas = ref.watch(escolasRedeProvider);

    Widget grupo(
      String rotulo,
      List<AlunoEscolar> alunos, {
      required bool problema,
    }) {
      final pct = total == 0 ? 0.0 : alunos.length / total * 100;
      final cor = !problema
          ? CorGestao.primary
          : alunos.isEmpty
          ? CorGestao.success
          : pct > 30
          ? CorGestao.danger
          : CorGestao.warning;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: CardGestao(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            leading: CircleAvatar(
              backgroundColor: cor.withValues(alpha: .12),
              child: Text(
                '${alunos.length}',
                style: TextStyle(color: cor, fontWeight: FontWeight.w800),
              ),
            ),
            title: Text(
              rotulo,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${fmtPct(pct)} dos $total alunos'
              '${problema ? (alunos.isEmpty ? ' · tudo certo' : ' · a regularizar') : ''}',
            ),
            children: [
              for (final a in alunos)
                ListTile(
                  dense: true,
                  title: Text(a.nome),
                  subtitle: Text(escolaPorId(escolas, a.escolaId)?.nome ?? ''),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/alunos/${a.id}/prontuario'),
                ),
            ],
          ),
        ),
      );
    }

    return PaginaGestao(
      titulo: 'Consistência de dados',
      subtitulo:
          'Cadastros incompletos ou inválidos (CPF, CNS e NIS pelos '
          'dígitos verificadores oficiais)',
      voltar: true,
      children: [
        const TituloSecao(
          'Campos do cadastro',
          subtitulo: 'Toque pra ver quem precisa corrigir',
        ),
        for (final c in camposConsistencia)
          grupo(c.rotulo, [
            for (final (a, p) in todos)
              if (c.problema(a, p)) a,
          ], problema: true),
        const TituloSecao('Estatísticas'),
        for (final (rotulo, entra) in estatisticasConsistencia)
          grupo(rotulo, [
            for (final (a, p) in todos)
              if (entra(a, p)) a,
          ], problema: rotulo == 'Sem geolocalização'),
      ],
    );
  }
}
