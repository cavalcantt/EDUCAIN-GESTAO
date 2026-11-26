import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/relatorios_gestao.dart';
import '../widgets_gestao.dart';

/// Documentos de vida escolar: busca o aluno e emite. Explica de onde sai
/// cada informação (histórico, certificado, declarações).
class DocumentosScreen extends ConsumerStatefulWidget {
  const DocumentosScreen({super.key});

  @override
  ConsumerState<DocumentosScreen> createState() => _DocumentosScreenState();
}

const _documentos = [
  'declaracao',
  'historico',
  'certificado',
  'transferencia',
  'boletim_aluno',
];

class _DocumentosScreenState extends ConsumerState<DocumentosScreen> {
  var _busca = '';
  String? _aluno;

  @override
  Widget build(BuildContext context) {
    final alunos = ref.watch(alunosProvider);
    final escolas = ref.watch(escolasProvider);
    final turmas = ref.watch(turmasProvider);
    final b = _busca.toLowerCase();
    final achados = b.isEmpty
        ? alunos
        : [
            for (final a in alunos)
              if (a.nome.toLowerCase().contains(b) || a.matricula.contains(b))
                a,
          ];
    final escolhido = _aluno == null ? null : alunoPorId(alunos, _aluno!);
    return PaginaGestao(
      titulo: 'Documentos escolares',
      subtitulo: 'Histórico, certificado de conclusão, declarações e boletim',
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Buscar aluno por nome ou matrícula',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => setState(() => _busca = v.trim()),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final a in achados)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor: CorGestao.primarySoft,
                      child: Text(
                        a.iniciais,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                    label: Text(a.nome),
                    selected: a.id == _aluno,
                    onSelected: (_) => setState(() => _aluno = a.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (escolhido == null)
          const CardGestao(
            child: VazioGestao(
              titulo: 'Escolha um aluno',
              texto: 'Os documentos dele aparecem aqui, prontos pra emitir.',
              icone: Icons.description_rounded,
            ),
          )
        else ...[
          Entrada(
            child: CardGestao(
              child: Row(
                children: [
                  AvatarIniciais(escolhido.iniciais, raio: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          escolhido.nome,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${turmaPorId(turmas, escolhido.turmaId)?.nome ?? 'Sem turma'}'
                          ' · ${escolaPorId(escolas, escolhido.escolaId)?.nome ?? ''}'
                          ' · matrícula ${escolhido.matricula}',
                          style: const TextStyle(
                            color: CorGestao.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GradeGestao(
            key: ValueKey(escolhido.id),
            larguraCard: 300,
            alturaCard: 150,
            children: [
              for (final id in _documentos)
                if (relatorioPorId(id) case final r?)
                  CardGestao(
                    onTap: () =>
                        context.go('/relatorios/${r.id}?aluno=${escolhido.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(r.icone, color: CorGestao.roxo),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                r.titulo,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: CorGestao.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          r.descricao,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: CorGestao.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ],
        const TituloSecao(
          'De onde vem cada documento',
          subtitulo: 'Regras gerais — confira o regimento da rede municipal',
        ),
        const Entrada(
          indice: 2,
          child: CardGestao(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Explica(
                  Icons.school_rounded,
                  'Histórico escolar',
                  'Emitido pela secretaria da escola onde o aluno está. '
                      'Junta os anos cursados nesta unidade (atas de '
                      'resultados finais e fichas individuais arquivadas) '
                      'com o histórico que veio da escola anterior. Na '
                      'transferência no meio do ano sai como parcial.',
                ),
                _Explica(
                  Icons.workspace_premium_rounded,
                  'Certificado de conclusão',
                  'Na educação básica não existe diploma: ao terminar o '
                      '9º ano (ou a EJA), a escola emite o certificado de '
                      'conclusão do ensino fundamental, que só vale junto '
                      'com o histórico. Diploma é de curso técnico e '
                      'superior.',
                ),
                _Explica(
                  Icons.history_edu_rounded,
                  'Ata de resultados finais',
                  'É a base do histórico e do certificado: registra a '
                      'situação final de cada aluno no ano. Fica arquivada '
                      'na escola (e copiada na Secretaria).',
                ),
                _Explica(
                  Icons.search_rounded,
                  'Aluno de anos anteriores',
                  'Pra quem já saiu da rede, os dados vêm do arquivo da '
                      'escola (livros de matrícula, atas e fichas). Se a '
                      'escola foi extinta, o arquivo fica com a Secretaria '
                      'Municipal de Educação.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Explica extends StatelessWidget {
  const _Explica(this.icone, this.titulo, this.texto);
  final IconData icone;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: CorGestao.roxoSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icone, size: 18, color: CorGestao.roxo),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                texto,
                style: const TextStyle(
                  fontSize: 13,
                  color: CorGestao.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
