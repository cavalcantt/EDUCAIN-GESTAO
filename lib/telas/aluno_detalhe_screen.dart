import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'alunos_screen.dart';
import 'matriculas_screen.dart';

class AlunoDetalheScreen extends ConsumerWidget {
  const AlunoDetalheScreen({super.key, required this.alunoId});
  final String alunoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = alunoPorId(ref.watch(alunosProvider), alunoId);
    if (a == null) {
      return PaginaGestao(
        titulo: 'Aluno não encontrado',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Não achamos esse aluno',
            texto:
                'A matrícula pode ter sido transferida ou o endereço está '
                'errado.',
            acao: FilledButton(
              onPressed: () => context.go('/alunos'),
              child: const Text('Ver alunos'),
            ),
          ),
        ],
      );
    }
    final escola = escolaPorId(ref.watch(escolasProvider), a.escolaId);
    final turma = turmaPorId(ref.watch(turmasProvider), a.turmaId);
    final cor = corDoAluno(a);
    final corFreq = CorGestao.frequencia(a.frequenciaPercent);
    final largo = ehLargo(context);
    final text = Theme.of(context).textTheme;

    final ficha = CardGestao(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarIniciais(a.iniciais, cor: cor, raio: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.nome,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  turma == null
                      ? 'Sem turma — enturmar no cadastro'
                      : '${turma.nome} · ${turma.etapa.curto} · ${turma.turno}',
                  style: text.bodyMedium,
                ),
                Text(
                  escola?.nome ?? '',
                  style: text.bodySmall?.copyWith(
                    color: CorGestao.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    EtiquetaGestao(
                      'Matrícula ${a.matricula}',
                      cor: CorGestao.textSecondary,
                    ),
                    EtiquetaGestao(
                      'Nasc. ${a.dataNascimento}',
                      cor: CorGestao.textSecondary,
                    ),
                    if (a.temAee)
                      const EtiquetaGestao('AEE', cor: CorGestao.roxo),
                    if (a.bolsaFamilia)
                      const EtiquetaGestao(
                        'Bolsa Família',
                        cor: CorGestao.laranja,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final responsavel = CardGestao(
      titulo: 'Responsável',
      icone: Icons.family_restroom_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            a.responsavelParentesco.isEmpty
                ? a.responsavelNome
                : '${a.responsavelNome} (${a.responsavelParentesco})',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          SelectableText(a.responsavelContato),
          if (a.responsavelEmail.isNotEmpty) SelectableText(a.responsavelEmail),
          if (a.contatoEmergencia.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Emergência: ${a.contatoEmergencia}'),
          ],
          if (a.autorizadosBuscar.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Pode buscar: ${a.autorizadosBuscar}'),
          ],
        ],
      ),
    );

    final historico = [
      for (final m in ref.watch(matriculasRedeProvider))
        if (m.alunoId == a.id) m,
    ]..sort((x, y) => y.data.compareTo(x.data));
    final escolasRede = ref.watch(escolasRedeProvider);
    final dados = CardGestao(
      titulo: 'Dados pessoais e documentos',
      icone: Icons.badge_rounded,
      acao: TextButton(
        onPressed: () => context.go('/alunos/${a.id}/editar'),
        child: const Text('Completar'),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 10,
        children: [
          for (final (rotulo, valor) in [
            ('Nome social', a.nomeSocial),
            ('Sexo', a.sexo),
            ('Cor/raça', a.corRaca),
            ('Nacionalidade', a.nacionalidade),
            ('Naturalidade', a.naturalidade),
            ('CPF', a.cpf),
            ('RG', a.rg),
            ('Certidão de nascimento', a.certidaoNascimento),
            ('Cartão SUS', a.cartaoSus),
            ('RA', a.ra),
            ('NIS', a.nis),
            ('Mãe', a.nomeMae),
            ('Pai', a.nomePai),
            ('Endereço', a.enderecoCompleto),
            ('Restrição alimentar', a.restricaoAlimentar),
            ('Medicamentos', a.medicamentos),
          ])
            if (valor.isNotEmpty && valor != 'Não declarada')
              SizedBox(
                width: 220,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rotulo,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: CorGestao.textSecondary,
                      ),
                    ),
                    SelectableText(valor),
                  ],
                ),
              ),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (a.zonaRural)
                  const EtiquetaGestao('Zona rural', cor: CorGestao.laranja),
                if (a.usaTransporte)
                  const EtiquetaGestao(
                    'Transporte escolar',
                    cor: CorGestao.ciano,
                  ),
                if (!a.vacinacaoEmDia)
                  const EtiquetaGestao(
                    'Vacinação pendente',
                    cor: CorGestao.danger,
                  ),
                EtiquetaGestao(
                  a.autorizaImagem
                      ? 'Autoriza uso de imagem'
                      : 'Sem autorização de imagem',
                  cor: a.autorizaImagem
                      ? CorGestao.success
                      : CorGestao.textSecondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final matriculas = CardGestao(
      titulo: 'Histórico de matrículas',
      icone: Icons.assignment_ind_rounded,
      corIcone: CorGestao.success,
      child: historico.isEmpty
          ? const Text('Nenhuma matrícula registrada no sistema.')
          : ListaComVerMais(
              children: [
                for (final m in historico)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      m.ativa
                          ? Icons.check_circle_rounded
                          : Icons.history_rounded,
                      color: corDaSituacao(m.situacao),
                    ),
                    title: Text(
                      '${m.anoLetivo} · '
                      '${escolaPorId(escolasRede, m.escolaId)?.nome ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Nº ${m.numero} · ${m.tipo.rotulo} em ${fmtData(m.data)}'
                      '${m.ativa ? '' : ' · ${m.situacao.rotulo.toLowerCase()} em ${m.dataSaida == null ? '—' : fmtData(m.dataSaida!)}'}',
                    ),
                    trailing: EtiquetaGestao(
                      m.situacao.rotulo,
                      cor: corDaSituacao(m.situacao),
                    ),
                  ),
              ],
            ),
    );

    return PaginaGestao(
      titulo: a.nome,
      subtitulo: escola?.nome,
      voltar: true,
      acoes: [
        FilledButton.icon(
          onPressed: () => context.go('/alunos/${a.id}/editar'),
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Editar'),
        ),
        FilledButton.tonalIcon(
          onPressed: () => context.push('/alunos/${a.id}/prontuario'),
          icon: const Icon(Icons.folder_shared_rounded, size: 18),
          label: const Text('Prontuário'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/certificado?aluno=${a.id}'),
          icon: const Icon(Icons.workspace_premium_rounded, size: 18),
          label: const Text('Certificado'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/declaracao?aluno=${a.id}'),
          icon: const Icon(Icons.description_rounded, size: 18),
          label: const Text('Declaração'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/historico?aluno=${a.id}'),
          icon: const Icon(Icons.school_rounded, size: 18),
          label: const Text('Histórico'),
        ),
      ],
      children: [
        if (largo)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: Entrada(child: ficha)),
              const SizedBox(width: 12),
              Expanded(child: Entrada(indice: 1, child: responsavel)),
            ],
          )
        else ...[
          Entrada(child: ficha),
          const SizedBox(height: 12),
          Entrada(indice: 1, child: responsavel),
        ],
        const SizedBox(height: 12),
        if (largo)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: Entrada(indice: 2, child: dados)),
              const SizedBox(width: 12),
              Expanded(child: Entrada(indice: 2, child: matriculas)),
            ],
          )
        else ...[
          Entrada(indice: 2, child: dados),
          const SizedBox(height: 12),
          Entrada(indice: 2, child: matriculas),
        ],
        const SizedBox(height: 12),
        GradeGestao(
          larguraCard: 165,
          maxColunas: 3,
          children: [
            IndicadorGestao(
              rotulo: 'Frequência',
              valor: a.frequenciaPercent,
              formato: (v) => fmtPct(v),
              detalhe: a.frequenciaPercent < 75
                  ? 'Abaixo do mínimo de 75%'
                  : 'Acima do mínimo de 75%',
              icone: Icons.event_available_rounded,
              cor: corFreq,
              corValor: corFreq,
            ),
            IndicadorGestao(
              rotulo: 'Faltas seguidas',
              valor: a.faltasConsecutivas.toDouble(),
              detalhe: a.faltasConsecutivas >= 3
                  ? 'Acionar a busca ativa'
                  : 'Sem alerta',
              icone: Icons.event_busy_rounded,
              cor: a.faltasConsecutivas >= 3
                  ? CorGestao.danger
                  : CorGestao.success,
            ),
            if (a.mediaGeral != null)
              IndicadorGestao(
                rotulo: 'Média geral',
                valor: a.mediaGeral!,
                formato: (v) => fmtDec(v),
                detalhe: 'Média mínima de aprovação: 6,0',
                icone: Icons.grade_rounded,
                cor: CorGestao.nota(a.mediaGeral!),
                corValor: CorGestao.nota(a.mediaGeral!),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Entrada(
          indice: 3,
          child: CardGestao(
            titulo: a.notasPorDisciplina.isEmpty
                ? 'Avaliação'
                : 'Notas por componente curricular',
            subtitulo: '3º bimestre · linha escura: média 6,0',
            icone: Icons.grading_rounded,
            child: a.notasPorDisciplina.isEmpty
                ? const Text(
                    'Na educação infantil a avaliação é feita por relatório '
                    'descritivo do desenvolvimento, sem notas.',
                  )
                : BarrasHorizontais(
                    maximo: 10,
                    itens: [
                      for (final MapEntry(:key, :value)
                          in a.notasPorDisciplina.entries)
                        ItemBarra(
                          key,
                          value,
                          texto: fmtDec(value),
                          cor: CorGestao.nota(value),
                          marca: 6,
                        ),
                    ],
                  ),
          ),
        ),
        if (a.temAee) ...[
          const SizedBox(height: 12),
          Entrada(
            indice: 4,
            child: CardGestao(
              titulo: 'Atendimento educacional especializado',
              icone: Icons.accessibility_new_rounded,
              corIcone: CorGestao.roxo,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (a.deficiencias.isNotEmpty) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final d in a.deficiencias)
                          EtiquetaGestao(d.rotulo, cor: CorGestao.roxo),
                        EtiquetaGestao(
                          a.temLaudo ? 'Com laudo' : 'Sem laudo',
                          cor: CorGestao.textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(a.descricaoAee ?? ''),
                ],
              ),
            ),
          ),
        ],
        if (a.situacao == SituacaoAluno.riscoEvasao) ...[
          const SizedBox(height: 12),
          Entrada(
            indice: 5,
            child: CardGestao(
              titulo: 'Busca ativa: próximos passos',
              icone: Icons.person_search_rounded,
              corIcone: CorGestao.danger,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Passo(1, 'Ligar pro responsável e registrar o motivo.'),
                  _Passo(
                    2,
                    'Sem retorno em 3 dias: visita da equipe da escola ou da '
                    'assistência social.',
                  ),
                  _Passo(
                    3,
                    'Faltas persistindo: encaminhar ao Conselho Tutelar '
                    '(ECA, art. 56).',
                  ),
                  _Passo(
                    4,
                    'Se for beneficiário do Bolsa Família, registrar o motivo '
                    'da baixa frequência no Sistema Presença.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Passo extends StatelessWidget {
  const _Passo(this.n, this.texto);
  final int n;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 11,
          backgroundColor: CorGestao.dangerSoft,
          child: Text(
            '$n',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: CorGestao.danger,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(texto)),
      ],
    ),
  );
}
