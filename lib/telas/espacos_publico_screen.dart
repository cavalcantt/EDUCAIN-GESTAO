import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart' show soDia;
import '../dados/espacos_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'espacos_calendario.dart';

/// Área pública dos espaços (itens 114 a 136): sem login, só dados
/// públicos; o pedido da comunidade só aparece com o agendamento
/// comunitário ligado.
class EspacosPublicoScreen extends ConsumerStatefulWidget {
  const EspacosPublicoScreen({super.key});

  @override
  ConsumerState<EspacosPublicoScreen> createState() => _PublicoState();
}

class _PublicoState extends ConsumerState<EspacosPublicoScreen> {
  String? _espaco;
  DateTimeRange? _periodo;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(espacosProvider);
    final ativos = [
      for (final x in e.espacos)
        if (x.ativo) x,
    ];
    final publicas = [
      for (final r in e.reservas)
        if (r.publica &&
            (r.status == StatusReserva.aprovada ||
                r.status == StatusReserva.concluida) &&
            (_espaco == null || r.espacoId == _espaco) &&
            (_periodo == null ||
                (!r.inicio.isBefore(_periodo!.start) &&
                    !r.inicio.isAfter(
                      _periodo!.end.add(const Duration(days: 1)),
                    ))))
          r,
    ];
    final proximos = [
      for (final r in publicas)
        if (r.inicio.isAfter(DateTime.now())) r,
    ]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return Scaffold(
      appBar: AppBar(title: const Text('Espaços da Educação — Guararapes')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Todos os espaços'),
                    selected: _espaco == null,
                    onSelected: (_) => setState(() => _espaco = null),
                  ),
                  for (final x in ativos)
                    ChoiceChip(
                      label: Text(x.nome),
                      selected: _espaco == x.id,
                      onSelected: (_) => setState(() => _espaco = x.id),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final r = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2025),
                        lastDate: DateTime(2030),
                      );
                      setState(() => _periodo = r);
                    },
                    icon: const Icon(Icons.date_range_rounded, size: 18),
                    label: Text(
                      _periodo == null
                          ? 'Período'
                          : '${fmtData(_periodo!.start)} a ${fmtData(_periodo!.end)}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CalendarioEspacos(
                reservas: publicas,
                estado: e,
                espacoId: _espaco,
              ),
              const TituloSecao('Próximos eventos públicos'),
              if (proximos.isEmpty)
                const Text('Nenhum evento público agendado.'),
              for (final r in proximos.take(10))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.event_rounded,
                    color: CorGestao.primary,
                  ),
                  title: Text(r.titulo),
                  subtitle: Text(
                    '${fmtData(r.inicio)} ${hora(r.inicio)}–${hora(r.fim)} · ${e.espacos.firstWhere((x) => x.id == r.espacoId).nome}',
                  ),
                ),
              const TituloSecao('Espaços'),
              for (final x in ativos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CardGestao(
                    titulo: x.nome,
                    subtitulo:
                        '${x.localizacao} · até ${x.capacidade} pessoas · ${x.abre}–${x.fecha}',
                    icone: Icons.meeting_room_outlined,
                    child: Text(
                      '${x.descricao}${x.recursos.isEmpty ? '' : '\nRecursos: ${x.recursos.join(', ')}'}',
                    ),
                  ),
                ),
              const TituloSecao('Termo de uso'),
              CardGestao(child: Text(e.config.termo)),
              if (e.config.comunitario) ...[
                const TituloSecao('Pedir um espaço (comunidade)'),
                const _PedidoComunitario(),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _PedidoComunitario extends ConsumerStatefulWidget {
  const _PedidoComunitario();

  @override
  ConsumerState<_PedidoComunitario> createState() => _PedidoState();
}

class _PedidoState extends ConsumerState<_PedidoComunitario> {
  final _c = {
    for (final k in ['nome', 'cpf', 'telefone', 'email', 'titulo', 'motivo'])
      k: TextEditingController(),
  };
  String? _espaco;
  var _dia = soDia(DateTime.now().add(const Duration(days: 7)));
  var _ini = const TimeOfDay(hour: 9, minute: 0);
  var _fim = const TimeOfDay(hour: 11, minute: 0);
  var _participantes = 20;
  var _aceite = false;
  String? _msg;
  var _ok = false;

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(espacosProvider);
    final ativos = [
      for (final x in e.espacos)
        if (x.ativo) x,
    ];
    final esp = _espaco ?? ativos.first.id;
    Widget campo(String k, String r, {double w = 280}) => SizedBox(
      width: w,
      child: TextField(
        controller: _c[k],
        decoration: InputDecoration(labelText: r),
      ),
    );
    DateTime em(TimeOfDay t) =>
        DateTime(_dia.year, _dia.month, _dia.day, t.hour, t.minute);
    final ocupado = [
      for (final r in e.reservas)
        if (r.espacoId == esp &&
            soDia(r.inicio) == _dia &&
            r.status == StatusReserva.aprovada)
          '${hora(r.inicio)}–${hora(r.fim)}',
    ];
    if (_ok) {
      return const CardGestao(
        icone: Icons.check_circle_rounded,
        corIcone: CorGestao.success,
        titulo: 'Pedido enviado',
        child: Text(
          'O pedido fica pendente até o Departamento analisar. A resposta chega no e-mail e no telefone informados.',
        ),
      );
    }
    return CardGestao(
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          campo('nome', 'Nome completo *', w: 380),
          campo('cpf', 'CPF *', w: 180),
          campo('telefone', 'Telefone com DDD *', w: 200),
          campo('email', 'E-mail *', w: 300),
          SizedBox(
            width: 380,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: esp,
              decoration: const InputDecoration(labelText: 'Espaço'),
              items: [
                for (final x in ativos)
                  DropdownMenuItem(
                    value: x.id,
                    child: Text(x.nome, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _espaco = v),
            ),
          ),
          campo('titulo', 'Evento *', w: 380),
          campo('motivo', 'Finalidade', w: 380),
          OutlinedButton(
            onPressed: () async {
              final x = await showDatePicker(
                context: context,
                initialDate: _dia,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (x != null) setState(() => _dia = x);
            },
            child: Text('Data: ${fmtData(_dia)}'),
          ),
          OutlinedButton(
            onPressed: () async {
              final x = await showTimePicker(
                context: context,
                initialTime: _ini,
              );
              if (x != null) setState(() => _ini = x);
            },
            child: Text('Início: ${hora(em(_ini))}'),
          ),
          OutlinedButton(
            onPressed: () async {
              final x = await showTimePicker(
                context: context,
                initialTime: _fim,
              );
              if (x != null) setState(() => _fim = x);
            },
            child: Text('Fim: ${hora(em(_fim))}'),
          ),
          Text(
            ocupado.isEmpty
                ? 'Livre nesse dia.'
                : 'Ocupado: ${ocupado.join(', ')}',
            style: const TextStyle(color: CorGestao.textSecondary),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Participantes '),
              IconButton(
                onPressed: _participantes > 1
                    ? () => setState(() => _participantes--)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Text('$_participantes'),
              IconButton(
                onPressed: () => setState(() => _participantes++),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _aceite,
            onChanged: (v) => setState(() => _aceite = v ?? false),
            title: const Text('Li e aceito o termo de uso'),
          ),
          if (_msg != null)
            Text(
              _msg!,
              style: const TextStyle(
                color: CorGestao.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          FilledButton.icon(
            onPressed: () {
              String v(String k) => _c[k]!.text.trim();
              final erro =
                  validarSolicitante(
                    nome: v('nome'),
                    cpf: v('cpf'),
                    telefone: v('telefone'),
                    email: v('email'),
                  ) ??
                  (v('titulo').isEmpty ? 'Informe o evento' : null) ??
                  (_aceite ? null : 'É preciso aceitar o termo de uso');
              if (erro != null) {
                setState(() => _msg = erro);
                return;
              }
              final erros = ref
                  .read(espacosProvider.notifier)
                  .solicitar(
                    Reserva(
                      id: '',
                      espacoId: esp,
                      titulo: v('titulo'),
                      motivo: v('motivo'),
                      inicio: em(_ini),
                      fim: em(_fim),
                      participantes: _participantes,
                      solicitante: v('nome'),
                      comunidade: true,
                      cpf: v('cpf').replaceAll(RegExp(r'\D'), ''),
                      telefone: v('telefone'),
                      email: v('email'),
                    ),
                  );
              setState(() {
                _msg = erros.isEmpty ? null : erros.first;
                _ok = erros.isEmpty;
              });
            },
            icon: const Icon(Icons.send_rounded),
            label: const Text('Enviar pedido'),
          ),
        ],
      ),
    );
  }
}
