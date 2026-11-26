// Gráficos do EducaIN, desenhados à mão e animados: se desenham ao
// aparecer (e ficam parados se o aparelho pediu menos animação).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cores_gestao.dart';
import 'formato.dart';
import 'widgets_gestao.dart';

/// Progresso 0 → 1 ao aparecer.
class _Progresso extends StatelessWidget {
  const _Progresso({
    required this.builder,
    this.duracao = const Duration(milliseconds: 1100),
  });
  final Widget Function(BuildContext, double) builder;
  final Duration duracao;

  @override
  Widget build(BuildContext context) {
    if (semMovimento(context)) return builder(context, 1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duracao,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => builder(context, t),
    );
  }
}

/// Barra fina de progresso que enche ao aparecer.
class BarraProgresso extends StatelessWidget {
  const BarraProgresso({
    super.key,
    required this.valor,
    this.cor = CorGestao.primary,
    this.altura = 8,
    this.marca,
  });

  /// 0 a 1.
  final double valor;
  final Color cor;
  final double altura;

  /// Linha de referência (ex.: meta de 85%), 0 a 1.
  final double? marca;

  @override
  Widget build(BuildContext context) => _Progresso(
    builder: (context, t) => LayoutBuilder(
      builder: (context, c) => SizedBox(
        height: altura + (marca != null ? 4 : 0),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: altura,
              decoration: BoxDecoration(
                color: cor.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(altura),
              ),
            ),
            Container(
              height: altura,
              width: c.maxWidth * (valor.clamp(0, 1) * t),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [cor.withValues(alpha: .75), cor],
                ),
                borderRadius: BorderRadius.circular(altura),
              ),
            ),
            if (marca != null)
              Positioned(
                left: (c.maxWidth * marca!.clamp(0, 1)) - 1,
                child: Container(
                  width: 2,
                  height: altura + 4,
                  color: CorGestao.textPrimary.withValues(alpha: .5),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Anel de progresso com o valor no meio.
class AnelProgresso extends StatelessWidget {
  const AnelProgresso({
    super.key,
    required this.valor,
    required this.texto,
    this.cor = CorGestao.primary,
    this.tamanho = 56,
    this.espessura = 6,
    this.legenda,
  });

  /// 0 a 1.
  final double valor;
  final String texto;
  final Color cor;
  final double tamanho;
  final double espessura;
  final String? legenda;

  @override
  Widget build(BuildContext context) => _Progresso(
    builder: (context, t) => SizedBox(
      width: tamanho,
      height: tamanho,
      child: CustomPaint(
        painter: _PintorAnel(valor.clamp(0, 1) * t, cor, espessura),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                texto,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: tamanho * .22,
                  color: CorGestao.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (legenda != null)
                Text(
                  legenda!,
                  style: TextStyle(
                    fontSize: tamanho * .12,
                    color: CorGestao.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PintorAnel extends CustomPainter {
  _PintorAnel(this.valor, this.cor, this.espessura);
  final double valor;
  final Color cor;
  final double espessura;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(
      espessura / 2,
      espessura / 2,
      size.width - espessura,
      size.height - espessura,
    );
    final fundo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..color = cor.withValues(alpha: .13);
    canvas.drawArc(r, 0, math.pi * 2, false, fundo);
    final frente = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..strokeCap = StrokeCap.round
      ..color = cor;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * valor, false, frente);
  }

  @override
  bool shouldRepaint(_PintorAnel old) => old.valor != valor || old.cor != cor;
}

/// Fatia da rosca.
class Fatia {
  const Fatia(this.rotulo, this.valor, this.cor);
  final String rotulo;
  final double valor;
  final Color cor;
}

/// Rosca com legenda (ex.: aprovação / reprovação / abandono).
class Rosca extends StatelessWidget {
  const Rosca({
    super.key,
    required this.fatias,
    required this.centro,
    this.legendaCentro,
    this.tamanho = 150,
    this.formato,
  });

  final List<Fatia> fatias;
  final String centro;
  final String? legendaCentro;
  final double tamanho;
  final String Function(double)? formato;

  @override
  Widget build(BuildContext context) {
    final total = fatias.fold(0.0, (s, f) => s + f.valor);
    final fmt = formato ?? (v) => fmtPct(v);
    final legenda = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final f in fatias)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: f.cor,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    f.rotulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  fmt(f.valor),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    final grafico = _Progresso(
      duracao: const Duration(milliseconds: 1300),
      builder: (context, t) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: CustomPaint(
          painter: _PintorRosca(fatias, total, t),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centro,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: tamanho * .15,
                    letterSpacing: -0.5,
                  ),
                ),
                if (legendaCentro != null)
                  Text(
                    legendaCentro!,
                    style: TextStyle(
                      fontSize: tamanho * .075,
                      color: CorGestao.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Wrap(
      spacing: 20,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [grafico, legenda],
    );
  }
}

class _PintorRosca extends CustomPainter {
  _PintorRosca(this.fatias, this.total, this.t);
  final List<Fatia> fatias;
  final double total;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final espessura = size.width * .14;
    final r = Rect.fromLTWH(
      espessura / 2,
      espessura / 2,
      size.width - espessura,
      size.height - espessura,
    );
    var inicio = -math.pi / 2;
    // fatias pequenas ficam visíveis (mínimo de 2,5°)
    const vao = .035;
    for (final f in fatias) {
      final ang = math.max(f.valor / total * math.pi * 2 * t, .045);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = espessura
        ..strokeCap = StrokeCap.butt
        ..color = f.cor;
      canvas.drawArc(r, inicio + vao / 2, math.max(ang - vao, .01), false, p);
      inicio += ang;
    }
  }

  @override
  bool shouldRepaint(_PintorRosca old) => old.t != t;
}

/// Curva mês a mês com área preenchida, pontos e linha de meta.
class CurvaMensal extends StatelessWidget {
  const CurvaMensal({
    super.key,
    required this.valores,
    this.rotulos = mesesLetivos,
    this.cor = CorGestao.primary,
    this.meta,
    this.comparacao,
    this.altura = 180,
    this.minimo,
    this.maximo,
  });

  final List<double> valores;
  final List<String> rotulos;
  final Color cor;

  /// Linha tracejada de referência (ex.: 85%).
  final double? meta;

  /// Segunda série, mais clara (ex.: média da rede).
  final List<double>? comparacao;
  final double altura;
  final double? minimo;
  final double? maximo;

  @override
  Widget build(BuildContext context) => _Progresso(
    duracao: const Duration(milliseconds: 1400),
    builder: (context, t) => SizedBox(
      height: altura,
      child: CustomPaint(
        size: Size.infinite,
        painter: _PintorCurva(
          valores: valores,
          rotulos: rotulos,
          cor: cor,
          meta: meta,
          comparacao: comparacao,
          t: t,
          minimo: minimo,
          maximo: maximo,
        ),
      ),
    ),
  );
}

class _PintorCurva extends CustomPainter {
  _PintorCurva({
    required this.valores,
    required this.rotulos,
    required this.cor,
    required this.t,
    this.meta,
    this.comparacao,
    this.minimo,
    this.maximo,
  });

  final List<double> valores;
  final List<String> rotulos;
  final Color cor;
  final double t;
  final double? meta;
  final List<double>? comparacao;
  final double? minimo;
  final double? maximo;

  @override
  void paint(Canvas canvas, Size size) {
    if (valores.length < 2) return;
    const baixo = 22.0;
    const esquerda = 34.0;
    final todos = [...valores, ...?comparacao, ?meta];
    final mn = minimo ?? (todos.reduce(math.min) - 3).floorToDouble();
    final mx = maximo ?? (todos.reduce(math.max) + 2).ceilToDouble();
    final w = size.width - esquerda;
    final h = size.height - baixo;
    double x(int i) => esquerda + w * i / (valores.length - 1);
    double y(double v) => h - (v - mn) / (mx - mn) * h;

    final txt = TextPainter(textDirection: TextDirection.ltr);
    void escrever(String s, Offset o, {Color cor = CorGestao.textSecondary}) {
      txt.text = TextSpan(
        text: s,
        style: TextStyle(
          fontSize: 10.5,
          color: cor,
          fontWeight: FontWeight.w600,
        ),
      );
      txt.layout();
      txt.paint(canvas, o);
    }

    // grade horizontal com 3 marcas
    final grade = Paint()
      ..color = CorGestao.border
      ..strokeWidth = 1;
    for (var k = 0; k <= 2; k++) {
      final v = mn + (mx - mn) * k / 2;
      final yy = y(v);
      canvas.drawLine(Offset(esquerda, yy), Offset(size.width, yy), grade);
      escrever(fmtInt(v), Offset(0, yy - 7));
    }
    for (var i = 0; i < rotulos.length && i < valores.length; i++) {
      escrever(rotulos[i], Offset(x(i) - 9, h + 6));
    }

    // meta tracejada
    if (meta != null) {
      final yy = y(meta!);
      final p = Paint()
        ..color = CorGestao.danger.withValues(alpha: .55)
        ..strokeWidth = 1.4;
      for (var xx = esquerda; xx < size.width; xx += 9) {
        canvas.drawLine(
          Offset(xx, yy),
          Offset(math.min(xx + 5, size.width), yy),
          p,
        );
      }
      escrever(
        'meta ${fmtInt(meta!)}%',
        Offset(size.width - 58, yy - 15),
        cor: CorGestao.danger,
      );
    }

    Path curva(List<double> vs) {
      final p = Path()..moveTo(x(0), y(vs[0]));
      for (var i = 1; i < vs.length; i++) {
        final cx = (x(i - 1) + x(i)) / 2;
        p.cubicTo(cx, y(vs[i - 1]), cx, y(vs[i]), x(i), y(vs[i]));
      }
      return p;
    }

    // desenha da esquerda pra direita conforme t
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, esquerda + w * t + 4, size.height));
    if (comparacao != null && comparacao!.length == valores.length) {
      canvas.drawPath(
        curva(comparacao!),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = CorGestao.textSecondary.withValues(alpha: .35),
      );
    }
    final linha = curva(valores);
    final area = Path.from(linha)
      ..lineTo(x(valores.length - 1), h)
      ..lineTo(x(0), h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cor.withValues(alpha: .22), cor.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );
    canvas.drawPath(
      linha,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = cor,
    );
    for (var i = 0; i < valores.length; i++) {
      final c = Offset(x(i), y(valores[i]));
      canvas.drawCircle(c, 4, Paint()..color = Colors.white);
      canvas.drawCircle(
        c,
        4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = cor,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorCurva old) => old.t != t || old.valores != valores;
}

/// Uma barra horizontal com rótulo e valor.
class ItemBarra {
  const ItemBarra(
    this.rotulo,
    this.valor, {
    this.texto,
    this.cor = CorGestao.primary,
    this.marca,
    this.onTap,
  });
  final String rotulo;
  final double valor;
  final String? texto;
  final Color cor;

  /// Referência na mesma escala (ex.: meta).
  final double? marca;
  final VoidCallback? onTap;
}

/// Barras horizontais animadas, uma depois da outra.
class BarrasHorizontais extends StatelessWidget {
  const BarrasHorizontais({
    super.key,
    required this.itens,
    this.maximo,
    this.altura = 10,
  });

  final List<ItemBarra> itens;
  final double? maximo;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final double mx =
        maximo ??
        itens.fold<double>(
          0,
          (m, i) => math.max(m, math.max(i.valor, i.marca ?? 0.0)),
        );
    return Column(
      children: [
        for (final (n, i) in itens.indexed)
          Entrada(
            indice: n,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: i.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            i.rotulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          i.texto ?? fmtDec(i.valor),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: i.cor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    BarraProgresso(
                      valor: mx == 0 ? 0 : i.valor / mx,
                      cor: i.cor,
                      altura: altura,
                      marca: i.marca == null || mx == 0 ? null : i.marca! / mx,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Barras verticais lado a lado (ex.: matrículas por etapa).
class ColunasVerticais extends StatelessWidget {
  const ColunasVerticais({super.key, required this.itens, this.altura = 170});

  final List<ItemBarra> itens;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final mx = itens.fold(0.0, (m, i) => math.max(m, i.valor));
    return _Progresso(
      duracao: const Duration(milliseconds: 1200),
      builder: (context, t) => SizedBox(
        height: altura,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (n, i) in itens.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // número encolhe se a coluna for estreita (não quebra)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          i.texto ?? fmtInt(i.valor),
                          maxLines: 1,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // a barra ocupa só o que sobra: nunca estoura
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            // cada coluna começa um pouco depois da anterior
                            heightFactor: math.max(
                              .03,
                              (mx == 0 ? 0 : i.valor / mx) *
                                  ((t * (1 + itens.length * .15) - n * .15)
                                      .clamp(0.0, 1.0)),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [i.cor, i.cor.withValues(alpha: .65)],
                                ),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        i.rotulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: CorGestao.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Resultado contra meta (ex.: IDEB): duas barras e a diferença.
class ComparacaoMeta extends StatelessWidget {
  const ComparacaoMeta({
    super.key,
    required this.rotulo,
    required this.resultado,
    required this.meta,
    this.maximo = 10,
  });

  final String rotulo;
  final double resultado;
  final double meta;
  final double maximo;

  @override
  Widget build(BuildContext context) {
    final bateu = resultado >= meta;
    final cor = bateu ? CorGestao.success : CorGestao.warning;
    final dif = resultado - meta;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  rotulo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              EtiquetaGestao(
                bateu
                    ? 'Meta atingida (+${fmtDec(dif)})'
                    : 'Abaixo da meta (${fmtDec(dif)})',
                cor: cor,
                icone: bateu
                    ? Icons.check_circle_rounded
                    : Icons.trending_down_rounded,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(width: 70, child: Text('Resultado')),
              Expanded(
                child: BarraProgresso(
                  valor: resultado / maximo,
                  cor: cor,
                  altura: 12,
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  fmtDec(resultado),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontWeight: FontWeight.w900, color: cor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 70, child: Text('Meta')),
              Expanded(
                child: BarraProgresso(
                  valor: meta / maximo,
                  cor: CorGestao.textSecondary,
                  altura: 12,
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  fmtDec(meta),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
