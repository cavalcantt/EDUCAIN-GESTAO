import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'professores_screen.dart';

/// Ficha do professor: formação, onde e no que atua, frequência no ano e
/// documentos entregues à Secretaria.
class ProfessorDetalheScreen extends ConsumerWidget {
  const ProfessorDetalheScreen({super.key, required this.professorId});
  final String professorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref
        .watch(professoresProvider)
        .where((x) => x.id == professorId)
        .firstOrNull;
    if (p == null) {
      return PaginaGestao(
        titulo: 'Professor não encontrado',
        voltar: true,
        children: [
          VazioGestao(
            titulo: 'Esse cadastro não existe',
            acao: FilledButton(
              onPressed: () => context.go('/professores'),
              child: const Text('Ver professores'),
            ),
          ),
        ],
      );
    }
    final escola = escolaPorId(ref.watch(escolasProvider), p.escolaId);
    final turmas = [
      for (final t in ref.watch(turmasProvider))
        if (t.professorRegente == p.nome) t,
    ];
    final cor = corDaFuncao(p.funcao);
    final faltas = p.faltasJustificadas + p.faltasInjustificadas;
    final corFreq = CorGestao.frequencia(p.frequencia);
    final docsOk =
        DocumentoProfessor.values.length - p.documentosFaltando.length;

    return PaginaGestao(
      titulo: p.nome,
      voltar: true,
      cabecalho: CabecalhoGradiente(
        voltar: true,
        icone: Icons.badge_rounded,
        sobrelinha: escola?.nome ?? 'Sem lotação',
        titulo: p.nome,
        subtitulo:
            'Matrícula ${p.matriculaFuncional} · ${p.vinculo.rotulo} · '
            '${p.cargaHoraria} h/semana',
        chips: [
          p.funcao.rotulo,
          if (p.componente.isNotEmpty) p.componente,
          for (final e in p.etapas) e.curto,
        ],
        acoes: [
          BotaoNoGradiente(
            rotulo: 'Editar cadastro',
            icone: Icons.edit_rounded,
            onPressed: () => context.go('/professores/${p.id}/editar'),
          ),
          BotaoNoGradiente(
            rotulo: 'Quadro docente',
            icone: Icons.table_view_rounded,
            onPressed: () => context.go('/relatorios/professores'),
          ),
        ],
      ),
      children: [
        GradeGestao(
          larguraCard: 180,
          maxColunas: 4,
          children: [
            IndicadorGestao(
              rotulo: 'Frequência no ano',
              valor: p.frequencia,
              formato: (v) => fmtPct(v),
              detalhe:
                  '$faltas falta${faltas == 1 ? '' : 's'} em '
                  '${Professor.diasLetivos} dias',
              icone: Icons.event_available_rounded,
              cor: corFreq,
              corValor: corFreq,
            ),
            IndicadorGestao(
              rotulo: 'Documentos',
              valor: docsOk.toDouble(),
              formato: (v) =>
                  '${v.round()}/${DocumentoProfessor.values.length}',
              detalhe: p.documentosFaltando.isEmpty
                  ? 'Pasta completa'
                  : '${p.documentosFaltando.length} pendente'
                        '${p.documentosFaltando.length > 1 ? 's' : ''}',
              icone: Icons.folder_shared_rounded,
              cor: p.documentosFaltando.isEmpty
                  ? CorGestao.success
                  : CorGestao.warning,
            ),
            IndicadorGestao(
              rotulo: 'Turmas regidas',
              valor: turmas.length.toDouble(),
              detalhe: turmas.isEmpty
                  ? (p.componente.isEmpty ? 'Sem turma' : 'Por componente')
                  : '${turmas.fold(0, (s, t) => s + t.qtdAlunos)} alunos',
              icone: Icons.class_rounded,
              cor: cor,
            ),
            IndicadorGestao(
              rotulo: 'Formação continuada',
              valor: p.formacaoContinuada.length.toDouble(),
              detalhe: 'Cursos no histórico',
              icone: Icons.workspace_premium_rounded,
              cor: CorGestao.roxo,
            ),
          ],
        ),
        const SizedBox(height: 12),
        GradeGestao(
          larguraCard: 420,
          maxColunas: 2,
          children: [
            CardGestao(
              titulo: 'Formação',
              icone: Icons.school_rounded,
              corIcone: CorGestao.roxo,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Linha('Graduação', p.formacao),
                  _Linha('Maior titulação', p.escolaridade.rotulo),
                  if (p.posGraduacao.isNotEmpty)
                    _Linha('Pós-graduação', p.posGraduacao),
                  const SizedBox(height: 8),
                  const Text(
                    'Formação continuada',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: CorGestao.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (p.formacaoContinuada.isEmpty)
                    const EtiquetaGestao(
                      'Nenhum curso registrado',
                      cor: CorGestao.warning,
                      icone: Icons.info_outline_rounded,
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in p.formacaoContinuada)
                          EtiquetaGestao(c, cor: CorGestao.roxo),
                      ],
                    ),
                ],
              ),
            ),
            CardGestao(
              titulo: 'Área de atuação',
              icone: Icons.work_rounded,
              corIcone: cor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Linha('Unidade', escola?.nome ?? '—'),
                  _Linha('Função', p.funcao.rotulo),
                  if (p.componente.isNotEmpty)
                    _Linha('Componente', p.componente),
                  _Linha(
                    'Etapas',
                    p.etapas.isEmpty
                        ? '—'
                        : p.etapas.map((e) => e.nome).join(', '),
                  ),
                  _Linha(
                    'Turmas',
                    turmas.isEmpty
                        ? '—'
                        : turmas
                              .map((t) => '${t.nome} (${t.turno})')
                              .join(', '),
                  ),
                  if (p.admissao.isNotEmpty)
                    _Linha('Na rede desde', p.admissao),
                ],
              ),
            ),
            CardGestao(
              titulo: 'Frequência',
              subtitulo: 'Ano letivo até agora (${Professor.diasLetivos} dias)',
              icone: Icons.event_available_rounded,
              corIcone: corFreq,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: BarraProgresso(
                          valor: p.frequencia / 100,
                          cor: corFreq,
                          altura: 10,
                          marca: .95,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        fmtPct(p.frequencia),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: corFreq,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Linha(
                    'Faltas justificadas',
                    '${p.faltasJustificadas} (atestado, licença, convocação)',
                  ),
                  _Linha('Faltas injustificadas', '${p.faltasInjustificadas}'),
                  const SizedBox(height: 6),
                  if (p.faltasInjustificadas >= 5)
                    const EtiquetaGestao(
                      'Acima de 5 faltas injustificadas: avisar o RH',
                      cor: CorGestao.danger,
                      icone: Icons.warning_amber_rounded,
                    )
                  else if (p.frequencia < 95)
                    const EtiquetaGestao(
                      'Abaixo de 95%: vale conversar com a direção',
                      cor: CorGestao.warning,
                      icone: Icons.info_outline_rounded,
                    )
                  else
                    const EtiquetaGestao(
                      'Frequência em dia',
                      cor: CorGestao.success,
                      icone: Icons.check_circle_rounded,
                    ),
                ],
              ),
            ),
            CardGestao(
              titulo: 'Documentação',
              subtitulo:
                  '$docsOk de ${DocumentoProfessor.values.length} '
                  'entregues à Secretaria',
              icone: Icons.folder_shared_rounded,
              corIcone: p.documentosFaltando.isEmpty
                  ? CorGestao.success
                  : CorGestao.warning,
              child: Column(
                children: [
                  for (final d in DocumentoProfessor.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            p.documentos.contains(d)
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: p.documentos.contains(d)
                                ? CorGestao.success
                                : CorGestao.warning,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              d.rotulo,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: p.documentos.contains(d)
                                    ? CorGestao.textPrimary
                                    : CorGestao.textSecondary,
                              ),
                            ),
                          ),
                          if (!p.documentos.contains(d))
                            const Text(
                              'Pendente',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CorGestao.warning,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Contato',
          icone: Icons.contact_mail_rounded,
          child: Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              _Linha('E-mail', p.email.isEmpty ? '—' : p.email),
              _Linha('Telefone', p.telefone.isEmpty ? '—' : p.telefone),
              _Linha('CPF', p.cpf.isEmpty ? 'Não informado' : p.cpf),
            ],
          ),
        ),
      ],
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha(this.rotulo, this.valor);
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$rotulo: ',
            style: const TextStyle(
              color: CorGestao.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text: valor,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 13.5),
    ),
  );
}
