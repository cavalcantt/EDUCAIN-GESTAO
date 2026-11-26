import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'cadastros_gestao.dart';

Color corDaFuncao(FuncaoProfessor f) => switch (f) {
  FuncaoProfessor.regente => CorGestao.primary,
  FuncaoProfessor.especialista => CorGestao.ciano,
  FuncaoProfessor.aee => CorGestao.roxo,
  FuncaoProfessor.coordenacao => CorGestao.laranja,
  FuncaoProfessor.direcao => CorGestao.success,
};

class ProfessoresScreen extends ConsumerStatefulWidget {
  const ProfessoresScreen({super.key});

  @override
  ConsumerState<ProfessoresScreen> createState() => _ProfessoresScreenState();
}

class _ProfessoresScreenState extends ConsumerState<ProfessoresScreen> {
  var _busca = '';
  String? _escola;

  @override
  Widget build(BuildContext context) {
    final todos = ref.watch(professoresProvider);
    final escolas = ref.watch(escolasProvider);
    final b = _busca.toLowerCase();
    final lista = [
      for (final p in todos)
        if ((_escola == null || p.escolaId == _escola) &&
            (b.isEmpty ||
                p.nome.toLowerCase().contains(b) ||
                p.matriculaFuncional.toLowerCase().contains(b) ||
                p.formacao.toLowerCase().contains(b)))
          p,
    ]..sort((a, c) => a.nome.compareTo(c.nome));
    final largo = ehLargo(context);
    return PaginaGestao(
      titulo: 'Professores',
      subtitulo:
          '${todos.length} profissionais cadastrados · exemplos fictícios',
      acoes: const [
        BotaoCadastrar(
          rotulo: 'Cadastrar professor',
          rota: '/professores/novo',
        ),
      ],
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: largo ? 360 : double.infinity,
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Buscar por nome, matrícula ou formação',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _busca = v.trim()),
              ),
            ),
            SizedBox(
              width: largo ? 360 : double.infinity,
              child: DropdownButtonFormField<String?>(
                initialValue: _escola,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Unidade'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todas')),
                  for (final e in escolas)
                    DropdownMenuItem(
                      value: e.id,
                      child: Text(e.nome, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _escola = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum professor encontrado',
            texto: 'Mude a busca ou cadastre um profissional.',
          )
        else
          GradeGestao(
            key: ValueKey('$_escola|$_busca|${todos.length}'),
            larguraCard: 330,
            alturaCard: 176,
            children: [
              for (final p in lista)
                CartaoProfessor(
                  professor: p,
                  escola: escolaPorId(escolas, p.escolaId)?.nome ?? '',
                ),
            ],
          ),
      ],
    );
  }
}

class CartaoProfessor extends StatelessWidget {
  const CartaoProfessor({
    super.key,
    required this.professor,
    required this.escola,
  });
  final Professor professor;
  final String escola;

  @override
  Widget build(BuildContext context) {
    final p = professor;
    final text = Theme.of(context).textTheme;
    final cor = corDaFuncao(p.funcao);
    return CardGestao(
      onTap: () => context.go('/professores/${p.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarIniciais(p.iniciais, cor: cor, raio: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      escola,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: CorGestao.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            p.componente.isEmpty
                ? p.formacao
                : '${p.componente} · ${p.formacao}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: BarraProgresso(
                  valor: p.frequencia / 100,
                  cor: CorGestao.frequencia(p.frequencia),
                  altura: 6,
                  marca: .95,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Freq. ${fmtPct(p.frequencia, 0)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: CorGestao.frequencia(p.frequencia),
                ),
              ),
            ],
          ),
          const Spacer(),
          EtiquetasComVerMais(
            etiquetas: [
              if (p.documentosFaltando.isNotEmpty)
                (
                  '${p.documentosFaltando.length} doc. pendente'
                      '${p.documentosFaltando.length > 1 ? 's' : ''}',
                  CorGestao.warning,
                ),
              (p.funcao.rotulo, cor),
              (p.vinculo.rotulo, CorGestao.textSecondary),
              ('${p.cargaHoraria} h/semana', CorGestao.textSecondary),
              for (final e in p.etapas) (e.curto, CorGestao.textSecondary),
            ],
            titulo: p.nome,
          ),
        ],
      ),
    );
  }
}
