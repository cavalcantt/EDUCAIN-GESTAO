import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../formato.dart';
import '../graficos_gestao.dart';
import '../widgets_gestao.dart';
import 'cadastros_gestao.dart';

enum _Filtro {
  todas('Todas'),
  alerta('Pedem atenção'),
  creches('Creches'),
  emeb('EMEBs'),
  fundamental('Com fundamental');

  const _Filtro(this.rotulo);
  final String rotulo;
}

class EscolasScreen extends ConsumerStatefulWidget {
  const EscolasScreen({super.key});

  @override
  ConsumerState<EscolasScreen> createState() => _EscolasScreenState();
}

class _EscolasScreenState extends ConsumerState<EscolasScreen> {
  var _filtro = _Filtro.todas;
  var _busca = '';

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final m = ref.watch(metricasRedeProvider);
    final b = _busca.toLowerCase();
    final lista = [
      for (final e in escolas)
        if ((b.isEmpty ||
                e.nome.toLowerCase().contains(b) ||
                e.bairro.toLowerCase().contains(b)) &&
            switch (_filtro) {
              _Filtro.todas => true,
              _Filtro.alerta => alertasDaEscola(e).isNotEmpty,
              _Filtro.creches => e.tipo == TipoUnidade.creche,
              _Filtro.emeb => e.tipo == TipoUnidade.emeb,
              _Filtro.fundamental => e.atendeFundamental,
            })
          e,
    ];
    return PaginaGestao(
      titulo: 'Escolas e creches',
      subtitulo:
          '${escolas.length} unidades · ${fmtInt(m.matriculas)} matrículas '
          '($fonteMatriculas)',
      acoes: [
        const BotaoCadastrar(
          rotulo: 'Cadastrar unidade',
          rota: '/escolas/nova',
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/relatorios/matriculas'),
          icon: const Icon(Icons.table_view_rounded, size: 18),
          label: const Text('Mapa de matrículas'),
        ),
      ],
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Buscar por nome ou bairro',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => setState(() => _busca = v.trim()),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in _Filtro.values)
              ChoiceChip(
                label: Text(f.rotulo),
                selected: _filtro == f,
                onSelected: (_) => setState(() => _filtro = f),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (lista.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma unidade encontrada',
            texto: 'Tente outro nome, bairro ou filtro.',
          )
        else
          GradeGestao(
            // a lista muda com a busca: recomeça a cascata
            key: ValueKey('$_filtro|$_busca'),
            larguraCard: 330,
            alturaCard: CartaoEscola.altura,
            children: [for (final e in lista) CartaoEscola(escola: e)],
          ),
        const AvisoExemplo(avisoExemplo),
      ],
    );
  }
}

/// Cartão da unidade, sempre do mesmo tamanho: etiqueta do tipo, nome,
/// números e alertas (o que não cabe vai pro "ver mais").
class CartaoEscola extends StatelessWidget {
  const CartaoEscola({super.key, required this.escola});
  final EscolaMunicipal escola;

  static const altura = 236.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = escola;
    final alertas = alertasDaEscola(e);
    final cor = corDoTipo(e.tipo);
    return CardGestao(
      onTap: () => context.go('/escolas/${e.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EtiquetaGestao(
                      e.tipo.rotulo,
                      cor: cor,
                      icone: e.tipo == TipoUnidade.creche
                          ? Icons.child_care_rounded
                          : Icons.school_rounded,
                    ),
                    const SizedBox(height: 8),
                    // sempre 2 linhas de espaço: os cards ficam alinhados
                    SizedBox(
                      height: 40,
                      child: Text(
                        e.nomeCurto,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                    Text(
                      '${e.bairro} · ${e.endereco}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: CorGestao.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              e.indicadoresPendentes
                  ? const AnelProgresso(
                      valor: 0,
                      texto: '—',
                      legenda: 'freq.',
                      cor: CorGestao.textSecondary,
                      tamanho: 60,
                    )
                  : AnelProgresso(
                      valor: e.frequenciaMedia / 100,
                      texto: fmtPct(e.frequenciaMedia, 0),
                      legenda: 'freq.',
                      cor: CorGestao.frequencia(e.frequenciaMedia),
                      tamanho: 60,
                    ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Numero(fmtInt(e.qtdAlunos), 'matrículas'),
              _Numero('${e.qtdTurmas}', 'turmas'),
              _Numero('${e.alunosPorTurma}', 'por turma'),
              if (e.idebAnosIniciais != null)
                _Numero(fmtDec(e.idebAnosIniciais!), 'IDEB AI')
              else
                _Numero('${e.alunosAee}', 'AEE'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Ocupação ${fmtPct(e.ocupacao * 100, 0)}',
                style: text.labelSmall?.copyWith(
                  color: CorGestao.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BarraProgresso(
                  valor: e.ocupacao,
                  cor: e.ocupacao > .97 ? CorGestao.warning : CorGestao.primary,
                  altura: 6,
                ),
              ),
            ],
          ),
          const Spacer(),
          if (e.indicadoresPendentes)
            const EtiquetaGestao(
              'Indicadores aparecem com os primeiros lançamentos',
              cor: CorGestao.textSecondary,
              icone: Icons.hourglass_empty_rounded,
            )
          else if (alertas.isEmpty)
            const EtiquetaGestao(
              'Sem alertas',
              cor: CorGestao.success,
              icone: Icons.check_circle_rounded,
            )
          else
            EtiquetasComVerMais(
              titulo: 'Pontos de atenção — ${e.nome}',
              icone: Icons.error_outline_rounded,
              etiquetas: [for (final a in alertas) (a, CorGestao.danger)],
            ),
        ],
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero(this.valor, this.rotulo);
  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          valor,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          rotulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: CorGestao.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
