import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/sed_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

String _h(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

/// Integração SED (1495 a 1537): console dos serviços NCA, configuração e
/// registro das chamadas.
class SedScreen extends ConsumerStatefulWidget {
  const SedScreen({super.key});

  @override
  ConsumerState<SedScreen> createState() => _SedScreenState();
}

class _SedScreenState extends ConsumerState<SedScreen> {
  String _codigo = servicosSed.first.codigo;
  final _params = <String, TextEditingController>{};
  ChamadaSed? _ultima;
  bool _rodando = false;

  TextEditingController _c(String k) => _params.putIfAbsent(
    k,
    () => TextEditingController(
      text: switch (k) {
        'escola' => 'esc-01',
        'ano' => '${DateTime.now().year}',
        'ra' => '2026.0142',
        'turma' => 't-01-5a',
        _ => '',
      },
    ),
  );

  @override
  void dispose() {
    for (final c in _params.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(sedProvider);
    final s = servicosSed.firstWhere((x) => x.codigo == _codigo);
    final simulado = e.config.modo == ModoSed.simulado;
    return PaginaGestao(
      titulo: 'Integração SED',
      subtitulo: 'Secretaria Escolar Digital (SEDUC-SP) — serviços do Cadastro de Alunos (NCA)',
      children: [
        CardGestao(
          icone: simulado ? Icons.science_outlined : Icons.cloud_done_outlined,
          corIcone: simulado ? CorGestao.warning : CorGestao.success,
          titulo: simulado
              ? 'Modo simulado'
              : 'Modo SED (produção/homologação)',
          subtitulo: simulado
              ? 'Responde com os dados desta rede no formato JSON e não grava nada na SED. Para chamar a SED de verdade, configure as credenciais de integração da rede.'
              : 'Chamadas reais para ${e.config.baseUrl.isEmpty ? '(endereço não configurado)' : e.config.baseUrl}',
          acao: TextButton.icon(
            onPressed: () => _configurar(context),
            icon: const Icon(Icons.settings_outlined, size: 18),
            label: const Text('Configurar'),
          ),
          child: const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            final largo = c.maxWidth >= 900;
            final lista = CardGestao(
              titulo: 'Serviços (${servicosSed.length})',
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                height: largo ? 560 : 260,
                child: ListView(
                  children: [
                    for (final x in servicosSed)
                      ListTile(
                        dense: true,
                        selected: x.codigo == _codigo,
                        leading: Icon(
                          x.grava
                              ? Icons.edit_note_rounded
                              : Icons.search_rounded,
                          size: 20,
                        ),
                        title: Text(
                          '${x.codigo} · ${x.nome}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'item ${x.item}${x.grava ? ' · grava' : ''}',
                        ),
                        onTap: () => setState(() {
                          _codigo = x.codigo;
                          _ultima = null;
                        }),
                      ),
                  ],
                ),
              ),
            );
            final console = CardGestao(
              titulo: '${s.codigo} — ${s.nome}',
              subtitulo: s.grava
                  ? 'Operação que altera dados na SED${simulado ? ' (no simulado, só valida e mostra o que seria enviado)' : ''}'
                  : 'Consulta',
              icone: Icons.terminal_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final p in s.parametros)
                    TextField(
                      controller: _c(p),
                      decoration: InputDecoration(labelText: p),
                    ),
                  if (s.parametros.isEmpty)
                    const Text(
                      'Sem parâmetros.',
                      style: TextStyle(color: CorGestao.textSecondary),
                    ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: _rodando
                          ? null
                          : () async {
                              setState(() => _rodando = true);
                              final r = await ref
                                  .read(sedProvider.notifier)
                                  .chamar(s.codigo, {
                                    for (final p in s.parametros)
                                      p: _c(p).text.trim(),
                                  });
                              if (mounted) {
                                setState(() {
                                  _ultima = r;
                                  _rodando = false;
                                });
                              }
                            },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(_rodando ? 'Chamando…' : 'Executar'),
                    ),
                  ),
                  if (_ultima != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        EtiquetaGestao(
                          'HTTP ${_ultima!.status == 0 ? '—' : _ultima!.status}',
                          cor: _ultima!.status == 200
                              ? CorGestao.success
                              : CorGestao.danger,
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Copiar resposta',
                          onPressed: () => Clipboard.setData(
                            ClipboardData(text: _ultima!.resposta),
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 320),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: CorGestao.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: CorGestao.border),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          _ultima!.resposta,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
            return largo
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 380, child: lista),
                      const SizedBox(width: 12),
                      Expanded(child: console),
                    ],
                  )
                : Column(
                    children: [lista, const SizedBox(height: 12), console],
                  );
          },
        ),
        TituloSecao('Registro de chamadas (${e.chamadas.length})'),
        for (final ch in e.chamadas.reversed.take(30))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              ch.status == 200
                  ? Icons.check_circle_outline
                  : Icons.error_outline,
              color: ch.status == 200 ? CorGestao.success : CorGestao.danger,
            ),
            title: Text(
              '${ch.codigo} · ${ch.modo == ModoSed.simulado ? 'simulado' : 'SED'} · HTTP ${ch.status}',
            ),
            subtitle: Text(
              '${_h(ch.em)} · ${ch.usuario} · ${ch.parametros.entries.map((p) => '${p.key}=${p.value}').join(', ')}',
            ),
          ),
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _configurar(BuildContext context) async {
    final c = ref.read(sedProvider).config;
    var modo = c.modo;
    final url = TextEditingController(text: c.baseUrl),
        usuario = TextEditingController(text: c.usuario),
        senha = TextEditingController(text: c.senha);
    final caminhos = {
      for (final k in ['login', ...servicosSed.map((s) => s.codigo)])
        k: TextEditingController(text: c.caminhos[k] ?? ''),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Configuração da integração SED'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<ModoSed>(
                    segments: const [
                      ButtonSegment(
                        value: ModoSed.simulado,
                        label: Text('Simulado'),
                      ),
                      ButtonSegment(value: ModoSed.sed, label: Text('SED')),
                    ],
                    selected: {modo},
                    onSelectionChanged: (v) => set(() => modo = v.first),
                  ),
                  TextField(
                    controller: url,
                    decoration: const InputDecoration(
                      labelText: 'Endereço base da API (fornecido pela SEDUC)',
                    ),
                  ),
                  TextField(
                    controller: usuario,
                    decoration: const InputDecoration(
                      labelText: 'Usuário de integração',
                    ),
                  ),
                  TextField(
                    controller: senha,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Senha'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Caminhos de cada serviço, conforme a documentação da SEDUC:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  for (final MapEntry(key: k, value: t) in caminhos.entries)
                    TextField(
                      controller: t,
                      decoration: InputDecoration(
                        labelText: k == 'login' ? 'Login (token)' : k,
                        isDense: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    ref
        .read(sedProvider.notifier)
        .configurar(
          ConfigSed(
            modo: modo,
            baseUrl: url.text.trim(),
            usuario: usuario.text.trim(),
            senha: senha.text,
            caminhos: {
              for (final e in caminhos.entries)
                if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
            },
          ),
        );
  }
}
