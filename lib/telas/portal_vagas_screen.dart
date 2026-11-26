import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/vagas_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

/// Portal público da lista de espera: inscrição sem cadastro prévio,
/// consulta da situação e lista com só o número de inscrição (itens 530,
/// 533, 542 e 543). Abre sem login.
class PortalVagasScreen extends ConsumerStatefulWidget {
  const PortalVagasScreen({super.key, this.interno = false});

  /// Aberto pela central (servidor inscrevendo no balcão): já validada.
  final bool interno;

  @override
  ConsumerState<PortalVagasScreen> createState() => _PortalState();
}

class _PortalState extends ConsumerState<PortalVagasScreen> {
  var _aba = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Lista de espera — Guararapes'),
      leading: Navigator.of(context).canPop()
          ? IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
            )
          : null,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('Inscrever'),
                  icon: Icon(Icons.edit_note_rounded),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Consultar'),
                  icon: Icon(Icons.search_rounded),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text('Lista pública'),
                  icon: Icon(Icons.format_list_numbered_rounded),
                ),
              ],
              selected: {_aba},
              onSelectionChanged: (s) => setState(() => _aba = s.first),
            ),
            const SizedBox(height: 16),
            switch (_aba) {
              1 => const _Consulta(),
              2 => const _ListaPublica(),
              _ => _Inscrever(interno: widget.interno),
            },
          ],
        ),
      ),
    ),
  );
}

class _Inscrever extends ConsumerStatefulWidget {
  const _Inscrever({required this.interno});
  final bool interno;

  @override
  ConsumerState<_Inscrever> createState() => _InscreverState();
}

class _InscreverState extends ConsumerState<_Inscrever> {
  final _c = {
    for (final k in [
      'nome',
      'nascimento',
      'mae',
      'pai',
      'ra',
      'cep',
      'logradouro',
      'numero',
      'complemento',
      'bairro',
      'telefone',
      'observacao',
    ])
      k: TextEditingController(),
  };
  var _sexo = 'Feminino';
  var _periodo = 'Integral';
  final _escolas = <String>[];
  final _criterios = <String>{};
  final _docs = <(String, Uint8List?)>[];
  String? _erro;
  String? _protocolo;

  DateTime? get _nasc {
    final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$')
        .firstMatch(_c['nascimento']!.text.trim());
    return m == null
        ? null
        : DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  }

  @override
  Widget build(BuildContext context) {
    if (_protocolo != null) {
      return CardGestao(
        icone: Icons.check_circle_rounded,
        corIcone: CorGestao.success,
        titulo: 'Inscrição recebida',
        subtitulo: widget.interno
            ? 'Já validada pela central'
            : 'A central de vagas vai validar os dados',
        child: Text(
          'Guarde o número da inscrição: $_protocolo\nCom ele você consulta a situação e a posição na fila.',
          style: const TextStyle(fontSize: 16),
        ),
      );
    }
    final n = ref.read(listaEsperaProvider.notifier);
    final nasc = _nasc;
    final serie = nasc == null ? null : n.serieDaIdade(nasc);
    final ano = ref.watch(hojeGestaoProvider).year;
    // só as unidades que têm turma da série (item 543)
    final atendem = {
      for (final t in ref.watch(turmasRedeProvider))
        if (serie != null &&
            t.anoLetivo == ano &&
            (t.serie == serie || t.seriesMulti.contains(serie)))
          t.escolaId,
    };
    final escolas = [
      for (final e in ref.watch(escolasRedeProvider))
        if (atendem.contains(e.id)) e,
    ];
    Widget campo(String k, String r, {double w = 250, TextInputType? t}) =>
        SizedBox(
          width: w,
          child: TextField(
            controller: _c[k],
            keyboardType: t,
            decoration: InputDecoration(labelText: r),
            onChanged: (_) => setState(() {}),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Dados da criança',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              campo('nome', 'Nome completo *', w: 420),
              campo('nascimento', 'Nascimento * (dd/mm/aaaa)', w: 220),
              SizedBox(
                width: 160,
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _sexo,
                  decoration: const InputDecoration(labelText: 'Sexo'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Feminino',
                      child: Text('Feminino'),
                    ),
                    DropdownMenuItem(
                      value: 'Masculino',
                      child: Text('Masculino'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _sexo = v ?? _sexo),
                ),
              ),
              campo('ra', 'RA (se tiver)', w: 180),
              campo('mae', 'Nome da mãe *', w: 330),
              campo('pai', 'Nome do pai', w: 330),
              if (serie != null)
                EtiquetaGestao(
                  'Série pela idade: $serie',
                  cor: CorGestao.primary,
                  icone: Icons.cake_rounded,
                )
              else if (nasc != null)
                const EtiquetaGestao(
                  'Idade fora das séries com lista de espera',
                  cor: CorGestao.danger,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Endereço e contato',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              campo('cep', 'CEP', w: 140),
              campo('logradouro', 'Rua *', w: 330),
              campo('numero', 'Número', w: 110),
              campo('complemento', 'Complemento', w: 180),
              campo('bairro', 'Bairro', w: 250),
              campo(
                'telefone',
                'Telefone com DDD *',
                w: 200,
                t: TextInputType.phone,
              ),
              campo('observacao', 'Observação', w: 540),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Unidades desejadas (em ordem de preferência)',
          subtitulo: serie == null
              ? 'Informe a data de nascimento primeiro'
              : 'Só aparecem as que atendem $serie',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Integral', label: Text('Integral')),
                  ButtonSegment(value: 'Parcial', label: Text('Parcial')),
                ],
                selected: {_periodo},
                onSelectionChanged: (s) => setState(() => _periodo = s.first),
              ),
              const SizedBox(height: 8),
              for (final e in escolas)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.nome),
                  subtitle: Text(
                    _escolas.contains(e.id)
                        ? '${_escolas.indexOf(e.id) + 1}ª opção · ${e.bairro}'
                        : e.bairro,
                  ),
                  value: _escolas.contains(e.id),
                  onChanged: (v) => setState(
                    () =>
                        v == true ? _escolas.add(e.id) : _escolas.remove(e.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardGestao(
          titulo: 'Situações que dão prioridade ou pontos',
          subtitulo: 'Anexe o comprovante de cada uma',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final c in ref.watch(criteriosVagaProvider))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(c.nome),
                  value: _criterios.contains(c.id),
                  onChanged: (v) => setState(
                    () => v == true
                        ? _criterios.add(c.id)
                        : _criterios.remove(c.id),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () async {
                  final fs = await FilePicker.pickFiles(
                    dialogTitle: 'Comprovantes',
                  );
                  for (final f in fs) {
                    _docs.add((f.name, await f.readAsBytes()));
                  }
                  setState(() {});
                },
                icon: const Icon(Icons.attach_file_rounded),
                label: Text(
                  _docs.isEmpty
                      ? 'Anexar documentos'
                      : '${_docs.length} documento(s) anexado(s)',
                ),
              ),
            ],
          ),
        ),
        if (_erro != null) ...[
          const SizedBox(height: 10),
          Text(
            _erro!,
            style: const TextStyle(
              color: CorGestao.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () {
            String v(String k) => _c[k]!.text.trim();
            if (v('nome').isEmpty ||
                nasc == null ||
                serie == null ||
                v('mae').isEmpty ||
                v('logradouro').isEmpty ||
                v('telefone').isEmpty) {
              setState(
                () => _erro =
                    'Preencha os campos com * e uma data de nascimento válida',
              );
              return;
            }
            final protocolo = n.novoProtocolo();
            final erro = n.inscrever(
              InscricaoEspera(
                id: 'le-${DateTime.now().microsecondsSinceEpoch}',
                protocolo: protocolo,
                ra: v('ra'),
                nome: v('nome'),
                sexo: _sexo,
                nascimento: nasc,
                mae: v('mae'),
                pai: v('pai'),
                serie: serie,
                periodo: _periodo,
                cep: v('cep'),
                logradouro: v('logradouro'),
                numero: v('numero'),
                complemento: v('complemento'),
                bairro: v('bairro'),
                telefone: v('telefone'),
                observacao: v('observacao'),
                solicitadaEm: DateTime.now(),
                escolhas: [
                  for (final e in _escolas) EscolhaEscola(escolaId: e),
                ],
                criterios: _criterios,
                pelaFamilia: !widget.interno,
                validada: widget.interno,
                documentos: _docs,
              ),
            );
            setState(() {
              _erro = erro;
              if (erro == null) _protocolo = protocolo;
            });
          },
          icon: const Icon(Icons.send_rounded),
          label: const Text('Enviar inscrição'),
        ),
      ],
    );
  }
}

class _Consulta extends ConsumerStatefulWidget {
  const _Consulta();

  @override
  ConsumerState<_Consulta> createState() => _ConsultaState();
}

class _ConsultaState extends ConsumerState<_Consulta> {
  var _protocolo = '';

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(listaEsperaProvider);
    final crit = ref.watch(criteriosVagaProvider);
    final escolas = ref.watch(escolasRedeProvider);
    final i = lista.where((x) => x.protocolo == _protocolo.trim()).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (v) => setState(() => _protocolo = v),
          decoration: const InputDecoration(
            labelText: 'Número da inscrição',
            prefixIcon: Icon(Icons.confirmation_number_outlined),
          ),
        ),
        const SizedBox(height: 12),
        if (_protocolo.trim().length >= 6 && i == null)
          const Text('Inscrição não encontrada.'),
        if (i != null)
          CardGestao(
            titulo: 'Inscrição ${i.protocolo} · ${i.serie}',
            subtitulo: i.validada
                ? i.situacao.rotulo
                : 'Aguardando validação da central de vagas',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in i.escolhas)
                  () {
                    final f = fila(lista, e.escolaId, i.serie, crit);
                    final pos = f.indexWhere((x) => x.id == i.id);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        escolaPorId(escolas, e.escolaId)?.nome ?? e.escolaId,
                      ),
                      subtitle: Text(
                        e.situacao == SituacaoEspera.chamado
                            ? 'Chamado! Procure a escola até ${e.prazo == null ? '' : fmtData(e.prazo!)}'
                            : pos >= 0
                            ? '${pos + 1}º na fila de ${f.length}'
                            : e.situacao.rotulo,
                      ),
                    );
                  }(),
              ],
            ),
          ),
      ],
    );
  }
}

class _ListaPublica extends ConsumerStatefulWidget {
  const _ListaPublica();

  @override
  ConsumerState<_ListaPublica> createState() => _ListaPublicaState();
}

class _ListaPublicaState extends ConsumerState<_ListaPublica> {
  String? _escola;
  String? _serie;

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(listaEsperaProvider);
    final crit = ref.watch(criteriosVagaProvider);
    final usadas = {
      for (final i in lista)
        for (final e in i.escolhas) e.escolaId,
    };
    final escolas = [
      for (final e in ref.watch(escolasRedeProvider))
        if (usadas.contains(e.id)) e,
    ];
    final escola = _escola ?? (escolas.isEmpty ? null : escolas.first.id);
    final series = {
      for (final i in lista)
        if (i.escolhas.any((e) => e.escolaId == escola)) i.serie,
    }.toList()..sort();
    final serie = series.contains(_serie)
        ? _serie
        : (series.isEmpty ? null : series.first);
    final f = escola == null || serie == null
        ? <InscricaoEspera>[]
        : fila(lista, escola, serie, crit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: escola,
          decoration: const InputDecoration(labelText: 'Unidade'),
          items: [
            for (final e in escolas)
              DropdownMenuItem(
                value: e.id,
                child: Text(e.nome, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() {
            _escola = v;
            _serie = null;
          }),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final s in series)
              ChoiceChip(
                label: Text(s),
                selected: s == serie,
                onSelected: (_) => setState(() => _serie = s),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Por privacidade (LGPD), a lista mostra só o número de inscrição.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        for (final (pos, i) in f.indexed)
          ListTile(
            leading: CircleAvatar(child: Text('${pos + 1}º')),
            title: Text('Inscrição ${i.protocolo}'),
            subtitle: Text(
              'Aguardando vaga · desde ${fmtData(i.solicitadaEm)}',
            ),
          ),
        if (f.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Ninguém aguardando.'),
          ),
      ],
    );
  }
}
