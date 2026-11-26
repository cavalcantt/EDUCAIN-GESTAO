import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'cores_gestao.dart';
import 'formato.dart';
import 'navegacao.dart';

/// Largura a partir da qual o layout vira "desktop" (menu lateral fixo).
const larguraDesktop = 900.0;

bool ehLargo(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= larguraDesktop;

/// O aparelho pediu menos animação (acessibilidade): mostra tudo parado.
bool semMovimento(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Entrada em cascata: o [indice]-ésimo item aparece um pouco depois do
/// anterior, subindo e surgindo.
class Entrada extends StatelessWidget {
  const Entrada({super.key, this.indice = 0, required this.child});
  final int indice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (semMovimento(context)) return child;
    return child
        .animate(delay: (45 * indice.clamp(0, 12)).ms)
        .fadeIn(duration: 320.ms, curve: Curves.easeOutCubic)
        .slideY(
          begin: .06,
          end: 0,
          duration: 380.ms,
          curve: Curves.easeOutCubic,
        );
  }
}

/// Página padrão (como a do Quati Pro): título, ações e conteúdo rolando.
/// No celular as ações descem pra baixo do título (não espremem o nome).
class PaginaGestao extends StatelessWidget {
  const PaginaGestao({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.acoes = const [],
    this.cabecalho,
    required this.children,
    this.voltar = false,
    this.larguraMax = 1480,
  });

  final String titulo;
  final String? subtitulo;
  final List<Widget> acoes;

  /// Substitui o título padrão (ex.: faixa com gradiente).
  final Widget? cabecalho;
  final List<Widget> children;
  final bool voltar;
  final double larguraMax;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final largo = ehLargo(context);
    final botaoVoltar = voltar
        ? Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: 'Voltar',
              onPressed: () => voltarTela(context),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          )
        : null;
    final titulos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            fontSize: largo ? 22 : 19,
          ),
        ),
        if (subtitulo != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitulo!,
              style: text.bodyMedium?.copyWith(color: CorGestao.textSecondary),
            ),
          ),
      ],
    );
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: larguraMax),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                largo ? 28 : 14,
                largo ? 22 : 12,
                largo ? 28 : 14,
                32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (cabecalho != null)
                    Entrada(child: cabecalho!)
                  else if (largo)
                    Entrada(
                      child: Row(
                        children: [
                          ?botaoVoltar,
                          Expanded(child: titulos),
                          for (final a in acoes)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: a,
                            ),
                        ],
                      ),
                    )
                  else
                    Entrada(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              ?botaoVoltar,
                              Expanded(child: titulos),
                            ],
                          ),
                          if (acoes.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(spacing: 8, runSpacing: 8, children: acoes),
                          ],
                        ],
                      ),
                    ),
                  SizedBox(height: largo ? 18 : 12),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa de destaque com gradiente (topo dos painéis).
class CabecalhoGradiente extends StatelessWidget {
  const CabecalhoGradiente({
    super.key,
    required this.titulo,
    this.sobrelinha,
    this.subtitulo,
    this.icone = Icons.account_balance_rounded,
    this.chips = const [],
    this.acoes = const [],
    this.voltar = false,
  });

  final String titulo;
  final String? sobrelinha;
  final String? subtitulo;
  final IconData icone;
  final List<String> chips;
  final List<Widget> acoes;
  final bool voltar;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final largo = ehLargo(context);
    return Container(
      decoration: BoxDecoration(
        gradient: CorGestao.gradiente,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: CorGestao.primary.withValues(alpha: .25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // círculos de fundo (decoração)
          Positioned(
            right: -40,
            top: -60,
            child: _Bolha(tamanho: 220, opacidade: .10),
          ),
          Positioned(
            right: 120,
            bottom: -80,
            child: _Bolha(tamanho: 160, opacidade: .07),
          ),
          Padding(
            padding: EdgeInsets.all(largo ? 24 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (voltar) ...[
                      IconButton(
                        tooltip: 'Voltar',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: .18),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => voltarTela(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 12),
                    ] else if (largo) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icone, color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 16),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (sobrelinha != null)
                            Text(
                              sobrelinha!.toUpperCase(),
                              style: text.labelSmall?.copyWith(
                                color: Colors.white.withValues(alpha: .8),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            titulo,
                            style: text.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: largo ? 24 : 19,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (subtitulo != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitulo!,
                              style: text.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: .88),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (chips.isNotEmpty || acoes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final c in chips)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .25),
                            ),
                          ),
                          child: Text(
                            c,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ...acoes,
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bolha extends StatelessWidget {
  const _Bolha({required this.tamanho, required this.opacidade});
  final double tamanho;
  final double opacidade;

  @override
  Widget build(BuildContext context) {
    final bolha = Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacidade),
      ),
    );
    if (semMovimento(context)) return bolha;
    // cresce uma vez ao abrir (sem loop: não fica gastando bateria)
    return bolha
        .animate()
        .scaleXY(begin: .6, end: 1, duration: 900.ms, curve: Curves.easeOutBack)
        .fadeIn(duration: 600.ms);
  }
}

/// Botão claro pra usar em cima do gradiente.
class BotaoNoGradiente extends StatelessWidget {
  const BotaoNoGradiente({
    super.key,
    required this.rotulo,
    required this.icone,
    required this.onPressed,
  });
  final String rotulo;
  final IconData icone;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: CorGestao.primary,
    ),
    onPressed: onPressed,
    icon: Icon(icone, size: 18),
    label: Text(rotulo),
  );
}

/// Card branco com borda fina e sombra suave; com [onTap], sobe um pouco ao
/// passar o mouse (micro-interação do Quati Pro).
class CardGestao extends StatefulWidget {
  const CardGestao({
    super.key,
    this.titulo,
    this.subtitulo,
    this.icone,
    this.corIcone,
    this.acao,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final String? titulo;
  final String? subtitulo;
  final IconData? icone;
  final Color? corIcone;
  final Widget? acao;
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  State<CardGestao> createState() => _CardGestaoState();
}

class _CardGestaoState extends State<CardGestao> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ativo = _hover && widget.onTap != null;
    final cor = widget.corIcone ?? CorGestao.primary;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, ativo ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: CorGestao.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: ativo ? const Color(0xFFCFCCC3) : CorGestao.border,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1C1B18)
                  .withValues(alpha: ativo ? .08 : .03),
              blurRadius: ativo ? 22 : 10,
              offset: Offset(0, ativo ? 10 : 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: widget.padding,
              // sem título, o conteúdo recebe a altura do card direto (em
              // grade de altura fixa dá pra usar Spacer)
              child: widget.titulo == null
                  ? widget.child
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.titulo != null) ...[
                          Row(
                            children: [
                              if (widget.icone != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: cor.withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    widget.icone,
                                    size: 18,
                                    color: cor,
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.titulo!,
                                      style: text.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (widget.subtitulo != null)
                                      Text(
                                        widget.subtitulo!,
                                        style: text.bodySmall?.copyWith(
                                          color: CorGestao.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              ?widget.acao,
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],
                        widget.child,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grade responsiva: cabem quantos cards de [larguraCard] couberem.
class GradeGestao extends StatelessWidget {
  const GradeGestao({
    super.key,
    required this.children,
    this.larguraCard = 320,
    this.espaco = 12,
    this.maxColunas = 6,
    this.cascata = true,
    this.alturaCard,
  });

  final List<Widget> children;
  final double larguraCard;

  /// Todos os cards com a mesma altura (o que não couber vai pro "ver mais").
  final double? alturaCard;
  final double espaco;
  final int maxColunas;

  /// Cada card entra um pouco depois do anterior.
  final bool cascata;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final n = ((c.maxWidth + espaco) / (larguraCard + espaco)).floor().clamp(
        1,
        maxColunas,
      );
      final largura = (c.maxWidth - espaco * (n - 1)) / n;
      return Wrap(
        spacing: espaco,
        runSpacing: espaco,
        children: [
          for (final (i, w) in children.indexed)
            SizedBox(
              width: largura,
              height: alturaCard,
              child: cascata ? Entrada(indice: i, child: w) : w,
            ),
        ],
      );
    },
  );
}

/// Título de seção com ação opcional à direita.
class TituloSecao extends StatelessWidget {
  const TituloSecao(this.titulo, {super.key, this.subtitulo, this.acao});
  final String titulo;
  final String? subtitulo;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (subtitulo != null)
                  Text(
                    subtitulo!,
                    style: text.bodySmall?.copyWith(
                      color: CorGestao.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          ?acao,
        ],
      ),
    );
  }
}

/// Número que conta até o valor quando aparece.
class NumeroAnimado extends StatelessWidget {
  const NumeroAnimado(
    this.valor, {
    super.key,
    this.formato = fmtInt,
    this.estilo,
  });

  final double valor;
  final String Function(double) formato;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    if (semMovimento(context)) return Text(formato(valor), style: estilo);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(formato(v), style: estilo),
    );
  }
}

/// KPI com ícone colorido, número que conta e detalhe.
class IndicadorGestao extends StatelessWidget {
  const IndicadorGestao({
    super.key,
    required this.rotulo,
    required this.valor,
    this.formato = fmtInt,
    this.detalhe,
    this.icone = Icons.insights_rounded,
    this.cor = CorGestao.primary,
    this.corValor,
    this.onTap,
  });

  final String rotulo;
  final double valor;
  final String Function(double) formato;
  final String? detalhe;
  final IconData icone;
  final Color cor;
  final Color? corValor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final selo = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icone, size: 18, color: cor),
    );
    final titulo = Text(
      rotulo,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: text.labelLarge?.copyWith(
        color: CorGestao.textSecondary,
        fontWeight: FontWeight.w700,
      ),
    );
    return CardGestao(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: LayoutBuilder(
        builder: (context, c) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // estreito (2 por linha no celular): ícone em cima do título
            if (c.maxWidth < 190) ...[
              selo,
              const SizedBox(height: 8),
              titulo,
            ] else
              Row(
                children: [
                  selo,
                  const SizedBox(width: 10),
                  Expanded(child: titulo),
                  if (onTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: CorGestao.textSecondary,
                    ),
                ],
              ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: NumeroAnimado(
                valor,
                formato: formato,
                estilo: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: corValor ?? CorGestao.textPrimary,
                  letterSpacing: -0.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (detalhe != null) ...[
              const SizedBox(height: 2),
              Text(
                detalhe!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: CorGestao.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Etiqueta pequena colorida.
class EtiquetaGestao extends StatelessWidget {
  const EtiquetaGestao(
    this.texto, {
    super.key,
    this.cor = CorGestao.primary,
    this.icone,
  });
  final String texto;
  final Color cor;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icone != null) ...[
          Icon(icone, size: 13, color: cor),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: cor,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Aviso de que os números são de exemplo (pra ninguém tomar por oficial).
class AvisoExemplo extends StatelessWidget {
  const AvisoExemplo(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: CorGestao.accentSoft,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: CorGestao.accent.withValues(alpha: .35)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 18,
          color: Color(0xFF92400E),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF78350F)),
          ),
        ),
      ],
    ),
  );
}

/// Estado vazio / não encontrado.
class VazioGestao extends StatelessWidget {
  const VazioGestao({
    super.key,
    required this.titulo,
    this.texto,
    this.icone = Icons.search_off_rounded,
    this.acao,
  });
  final String titulo;
  final String? texto;
  final IconData icone;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: CorGestao.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icone, size: 30, color: CorGestao.primary),
          ),
          const SizedBox(height: 12),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (texto != null) ...[
            const SizedBox(height: 4),
            Text(
              texto!,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: CorGestao.textSecondary),
            ),
          ],
          if (acao != null) ...[const SizedBox(height: 14), acao!],
        ],
      ),
    );
  }
}

/// Avatar com as iniciais.
class AvatarIniciais extends StatelessWidget {
  const AvatarIniciais(
    this.iniciais, {
    super.key,
    this.cor = CorGestao.primary,
    this.raio = 20,
  });
  final String iniciais;
  final Color cor;
  final double raio;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: raio,
    backgroundColor: cor.withValues(alpha: .12),
    child: Text(
      iniciais,
      style: TextStyle(
        color: cor,
        fontWeight: FontWeight.w900,
        fontSize: raio * .7,
      ),
    ),
  );
}

/// Etiquetas numa linha só: as que cabem aparecem e o resto vira "+N"
/// (toque abre a lista completa). Mantém os cards do mesmo tamanho.
class EtiquetasComVerMais extends StatelessWidget {
  const EtiquetasComVerMais({
    super.key,
    required this.etiquetas,
    required this.titulo,
    this.icone,
  });

  final List<(String, Color)> etiquetas;

  /// Título da folha que abre no "ver mais".
  final String titulo;
  final IconData? icone;

  static double _largura(String t, {bool comIcone = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return tp.width + 16 + (comIcone ? 17 : 0);
  }

  void _verTudo(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (folha) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: Theme.of(folha).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (t, c) in etiquetas)
                  EtiquetaGestao(t, cor: c, icone: icone),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (etiquetas.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        const vao = 6.0;
        final mais = _largura('+${etiquetas.length} ver mais');
        var usado = 0.0;
        var cabem = 0;
        for (final (i, (t, _)) in etiquetas.indexed) {
          final w = _largura(t, comIcone: icone != null);
          final sobra = i == etiquetas.length - 1 ? 0 : mais + vao;
          if (usado + w + sobra > c.maxWidth) break;
          usado += w + vao;
          cabem++;
        }
        final resto = etiquetas.length - cabem;
        return SizedBox(
          height: 24,
          child: Row(
            children: [
              for (final (t, cor) in etiquetas.take(cabem == 0 ? 1 : cabem))
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: vao),
                    child: EtiquetaGestao(t, cor: cor, icone: icone),
                  ),
                ),
              if (resto > (cabem == 0 ? 1 : 0))
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _verTudo(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: CorGestao.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '+${resto - (cabem == 0 ? 1 : 0)} ver mais',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: CorGestao.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Lista longa que mostra só os primeiros [limite] itens e um "Ver mais"
/// pra abrir o resto (e "Ver menos" pra fechar).
class ListaComVerMais extends StatefulWidget {
  const ListaComVerMais({
    super.key,
    required this.children,
    this.limite = 5,
    this.separador,
  });

  final List<Widget> children;
  final int limite;

  /// Vai entre os itens (ex.: um Divider).
  final Widget? separador;

  @override
  State<ListaComVerMais> createState() => _ListaComVerMaisState();
}

class _ListaComVerMaisState extends State<ListaComVerMais> {
  var _aberta = false;

  @override
  Widget build(BuildContext context) {
    final todos = widget.children;
    final sobra = todos.length - widget.limite;
    final visiveis = _aberta || sobra <= 0
        ? todos
        : todos.take(widget.limite).toList();
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, w) in visiveis.indexed) ...[
            if (i > 0 && widget.separador != null) widget.separador!,
            w,
          ],
          if (sobra > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _aberta = !_aberta),
                icon: Icon(
                  _aberta
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 20,
                ),
                label: Text(_aberta ? 'Ver menos' : 'Ver mais ($sobra)'),
              ),
            ),
        ],
      ),
    );
  }
}
