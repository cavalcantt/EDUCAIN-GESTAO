import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/relatorios_gestao.dart';
import '../widgets_gestao.dart';

/// Busca única (Ctrl + K): alunos, unidades, professores, relatórios e
/// ações, num lugar só.
Future<void> abrirBuscaGlobal(BuildContext context) => showDialog<void>(
  context: context,
  barrierColor: Colors.black38,
  builder: (_) => const _BuscaGlobal(),
);

class _Resultado {
  const _Resultado(this.titulo, this.detalhe, this.icone, this.cor, this.rota);
  final String titulo;
  final String detalhe;
  final IconData icone;
  final Color cor;
  final String rota;
}

/// Sem acento e minúsculo: "José" acha "jose".
String _normal(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const pra = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : pra[i]);
  }
  return b.toString();
}

const _acoes = [
  _Resultado(
    'Matricular aluno',
    'Ação',
    Icons.person_add_alt_1_rounded,
    CorGestao.primary,
    '/alunos/novo',
  ),
  _Resultado(
    'Cadastrar unidade',
    'Ação',
    Icons.add_business_rounded,
    CorGestao.primary,
    '/escolas/nova',
  ),
  _Resultado(
    'Cadastrar professor',
    'Ação',
    Icons.badge_rounded,
    CorGestao.primary,
    '/professores/novo',
  ),
  _Resultado(
    'Lançar conta a pagar ou a receber',
    'Ação',
    Icons.receipt_long_rounded,
    CorGestao.success,
    '/financeiro/nova',
  ),
  _Resultado(
    'Nova solicitação à Secretaria',
    'Ação · serviço, manutenção ou compra',
    Icons.add_task_rounded,
    CorGestao.laranja,
    '/solicitacoes/nova',
  ),
  _Resultado(
    'Emitir documento escolar',
    'Ação',
    Icons.description_rounded,
    CorGestao.roxo,
    '/documentos',
  ),
];

class _BuscaGlobal extends ConsumerStatefulWidget {
  const _BuscaGlobal();

  @override
  ConsumerState<_BuscaGlobal> createState() => _BuscaGlobalState();
}

class _BuscaGlobalState extends ConsumerState<_BuscaGlobal> {
  var _q = '';

  List<_Resultado> _buscar() {
    final q = _normal(_q.trim());
    final daRede = ref.read(escopoEscolaProvider) == null;
    // a secretaria escolar não cadastra unidade nem mexe no financeiro
    final acoes = [
      for (final a in _acoes)
        if (daRede ||
            !(a.rota.startsWith('/financeiro') || a.rota == '/escolas/nova'))
          a,
    ];
    if (q.isEmpty) return acoes;
    bool tem(String s) => _normal(s).contains(q);
    final escolas = ref.read(escolasProvider);
    return [
      for (final a in ref.read(alunosProvider))
        if (tem(a.nome) || a.matricula.contains(q) || tem(a.cpf))
          _Resultado(
            a.nome,
            'Aluno · ${a.matricula} · '
                '${escolaPorId(escolas, a.escolaId)?.nomeCurto ?? ''}',
            Icons.person_rounded,
            CorGestao.primary,
            '/alunos/${a.id}',
          ),
      for (final e in escolas)
        if (tem(e.nome) || tem(e.bairro) || e.codigoInep.contains(q))
          _Resultado(
            e.nome,
            'Unidade · ${e.bairro}',
            Icons.apartment_rounded,
            CorGestao.ciano,
            '/escolas/${e.id}',
          ),
      for (final p in ref.read(professoresProvider))
        if (tem(p.nome) || tem(p.matriculaFuncional) || tem(p.componente))
          _Resultado(
            p.nome,
            'Professor · ${p.funcao.rotulo} · '
                '${escolaPorId(escolas, p.escolaId)?.nomeCurto ?? ''}',
            Icons.badge_rounded,
            CorGestao.roxo,
            '/professores/${p.id}',
          ),
      for (final r in relatoriosPara(daRede: daRede))
        if (tem(r.titulo) || tem(r.fonte))
          _Resultado(
            r.titulo,
            'Relatório · ${r.fonte}',
            r.icone,
            CorGestao.success,
            '/relatorios/${r.id}',
          ),
      if (daRede)
        for (final c in ref.read(contasProvider))
          if (tem(c.descricao) || tem(c.favorecido) || tem(c.documento))
            _Resultado(
              c.descricao,
              'Conta ${c.tipo.rotulo.toLowerCase()} · ${c.favorecido}',
              Icons.receipt_long_rounded,
              CorGestao.laranja,
              '/financeiro?aba=${c.tipo.name}',
            ),
      for (final a in acoes)
        if (tem(a.titulo)) a,
    ];
  }

  void _ir(_Resultado r) {
    Navigator.of(context).pop();
    context.go(r.rota);
  }

  @override
  Widget build(BuildContext context) {
    final res = _buscar();
    final celular = !ehLargo(context);
    return Dialog(
      alignment: celular ? Alignment.topCenter : const Alignment(0, -.6),
      insetPadding: EdgeInsets.symmetric(
        horizontal: celular ? 12 : 40,
        vertical: celular ? 24 : 40,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText:
                      'Aluno, CPF, matrícula, escola, professor, relatório…',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _q = v),
                onSubmitted: (_) {
                  if (res.isNotEmpty) _ir(res.first);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text(
                _q.trim().isEmpty
                    ? 'AÇÕES RÁPIDAS'
                    : '${res.length} resultado${res.length == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .8,
                  color: CorGestao.textSecondary,
                ),
              ),
            ),
            Flexible(
              child: res.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Nada encontrado. Tente o nome, a matrícula ou o CPF.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: CorGestao.textSecondary),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 8),
                      itemCount: res.length.clamp(0, 40),
                      itemBuilder: (_, i) {
                        final r = res[i];
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 17,
                            backgroundColor: r.cor.withValues(alpha: .12),
                            child: Icon(r.icone, size: 18, color: r.cor),
                          ),
                          title: Text(
                            r.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            r.detalhe,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _ir(r),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
