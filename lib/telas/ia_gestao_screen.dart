import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../widgets_gestao.dart';

enum _Autor { voce, ia }

class _Msg {
  const _Msg(this.autor, this.texto);
  final _Autor autor;
  final String texto;
}

/// Copiloto IA da Secretaria. NESTA PRÉVIA as respostas são modelos prontos
/// (não há modelo de IA ligado nem leitura dos dados reais da rede).
class IaGestaoScreen extends ConsumerStatefulWidget {
  const IaGestaoScreen({super.key});

  @override
  ConsumerState<IaGestaoScreen> createState() => _IaGestaoScreenState();
}

class _IaGestaoScreenState extends ConsumerState<IaGestaoScreen> {
  final _campo = TextEditingController();
  final _rolagem = ScrollController();
  final _historico = <_Msg>[
    const _Msg(
      _Autor.ia,
      'Olá! Eu sou o **Copiloto da Secretaria**.\n\n'
      'Posso ajudar a montar:\n'
      '• **Busca ativa:** plano de ação para alunos abaixo de 75% de '
      'frequência;\n'
      '• **Educacenso:** checklist das pendências antes do envio;\n'
      '• **Comunicados:** circulares para as direções e as famílias;\n'
      '• **Relatórios:** quais usar para Câmara, conselhos e FNDE.\n\n'
      'Nesta prévia as respostas são **modelos prontos**, ainda sem IA '
      'ligada aos dados da rede.',
    ),
  ];
  var _pensando = false;

  static const _sugestoes = [
    'Plano de busca ativa para os alunos em risco',
    'Checklist do Educacenso',
    'Circular de fechamento do bimestre',
    'Quais relatórios mandar para o conselho do FUNDEB?',
  ];

  @override
  void dispose() {
    _campo.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  void _enviar(String texto) {
    final t = texto.trim();
    if (t.isEmpty || _pensando) return;
    setState(() {
      _historico.add(_Msg(_Autor.voce, t));
      _pensando = true;
      _campo.clear();
    });
    _descer();
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() {
        _pensando = false;
        _historico.add(_Msg(_Autor.ia, _responder(t)));
      });
      _descer();
    });
  }

  void _descer() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_rolagem.hasClients) {
      _rolagem.animateTo(
        _rolagem.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  });

  String _responder(String pergunta) {
    final p = pergunta.toLowerCase();
    final censo = ref
        .read(itensCensoProvider)
        .where((c) => !c.concluido && c.quantidadeRegistros > 0);
    final escolas = ref.read(escolasProvider);
    if (p.contains('evas') || p.contains('busca') || p.contains('frequ')) {
      return '**Plano de busca ativa (rede municipal)**\n\n'
          '1. **Escola:** ligar para a família a partir do 3º dia seguido de '
          'falta sem justificativa e registrar o motivo.\n'
          '2. **Visita:** sem retorno em 3 dias, visita da equipe da escola '
          'ou da assistência social.\n'
          '3. **Rede de proteção:** faltas persistindo, comunicar o Conselho '
          'Tutelar (ECA, art. 56).\n'
          '4. **Bolsa Família:** registrar o motivo da baixa frequência no '
          'Sistema Presença.\n'
          '5. **Retorno:** plano de recomposição das aprendizagens para o '
          'aluno não voltar em desvantagem.\n\n'
          'O relatório **Busca ativa escolar** lista os alunos e os contatos.';
    }
    if (p.contains('censo') || p.contains('inep')) {
      final linhas = [
        for (final c in censo)
          '• **${c.titulo}:** ${c.quantidadeRegistros} registro(s) — '
              '${escolaPorId(escolas, c.escolaId)?.nome ?? ''}',
      ].join('\n');
      return '**Checklist do Educacenso**\n\n$linhas\n\n'
          'Confira também se os alunos com laudo estão marcados como '
          'educação especial: isso entra no cálculo do FUNDEB.';
    }
    if (p.contains('circular') ||
        p.contains('fechamento') ||
        p.contains('comunicado')) {
      return '**Minuta de circular**\n\n'
          '**Para:** direções e coordenações das unidades municipais\n'
          '**Assunto:** fechamento do 4º bimestre e conselho de classe\n\n'
          'Prezadas equipes,\n\n'
          'O prazo para lançar frequência e notas no diário de classe '
          'termina em 15/12. Pedimos atenção especial aos alunos com '
          'frequência abaixo de 75%, que devem entrar na pauta do conselho '
          'de classe e da busca ativa.\n\n'
          'Atenciosamente,\n**Secretaria Municipal de Educação**';
    }
    if (p.contains('fundeb') || p.contains('conselho') || p.contains('siope')) {
      return '**Para o conselho do FUNDEB (CACS)**\n\n'
          '• **Execução orçamentária (FUNDEB/MDE):** orçado e liquidado por '
          'categoria — base do relatório bimestral do SIOPE;\n'
          '• **Lotação de professores:** remuneração é a maior despesa do '
          'fundo;\n'
          '• **Mapa de matrículas** e **Educação especial (AEE):** a '
          'distribuição do FUNDEB usa as matrículas do Censo.\n\n'
          'Todos estão em **Relatórios**, com cópia em CSV.';
    }
    return 'Entendi: **"$pergunta"**.\n\n'
        'Nesta prévia eu respondo com modelos prontos para busca ativa, '
        'Educacenso, comunicados e relatórios para conselhos. Tente uma das '
        'sugestões abaixo.';
  }

  @override
  Widget build(BuildContext context) {
    final largo = ehLargo(context);
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(largo ? 28 : 14, 16, 14, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: CorGestao.gradiente,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Copiloto da Secretaria',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const Text(
                              'Prévia: respostas modelo',
                              style: TextStyle(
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
                Expanded(
                  child: ListView.builder(
                    controller: _rolagem,
                    padding: EdgeInsets.fromLTRB(largo ? 28 : 14, 8, 14, 12),
                    itemCount: _historico.length + (_pensando ? 1 : 0),
                    itemBuilder: (context, i) => i == _historico.length
                        ? const _Digitando()
                        : Entrada(child: _Balao(msg: _historico[i])),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      for (final s in _sugestoes)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: const Icon(
                              Icons.bolt_rounded,
                              size: 16,
                              color: CorGestao.primary,
                            ),
                            label: Text(s),
                            onPressed: () => _enviar(s),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _campo,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _enviar,
                          decoration: const InputDecoration(
                            hintText: 'Pergunte ao Copiloto',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Enviar',
                        onPressed: () => _enviar(_campo.text),
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Texto com **negrito** (o mesmo marcador das respostas).
List<TextSpan> textoComNegrito(String texto) {
  final partes = texto.split('**');
  return [
    for (final (i, p) in partes.indexed)
      TextSpan(
        text: p,
        style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null,
      ),
  ];
}

class _Balao extends StatelessWidget {
  const _Balao({required this.msg});
  final _Msg msg;

  @override
  Widget build(BuildContext context) {
    final voce = msg.autor == _Autor.voce;
    return Align(
      alignment: voce ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: voce ? CorGestao.primary : CorGestao.surface,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(voce ? 16 : 4),
              bottomRight: Radius.circular(voce ? 4 : 16),
            ),
            border: voce ? null : Border.all(color: CorGestao.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText.rich(
                TextSpan(
                  style: TextStyle(
                    color: voce ? Colors.white : CorGestao.textPrimary,
                    height: 1.45,
                    fontSize: 14,
                  ),
                  children: textoComNegrito(msg.texto),
                ),
              ),
              if (!voce)
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Copiar',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: msg.texto.replaceAll('**', '')),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Digitando extends StatelessWidget {
  const _Digitando();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );
}
