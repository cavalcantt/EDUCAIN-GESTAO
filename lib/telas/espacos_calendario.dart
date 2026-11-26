import 'package:flutter/material.dart';

import '../cores_gestao.dart';
import '../dados/calendario_gestao.dart' show soDia;
import '../dados/espacos_gestao.dart';
import '../formato.dart';
import '../widgets_gestao.dart';

enum VisaoCalendario { mes, semana, dia, agenda }

String hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Color corReserva(Reserva r) => switch (r.status) {
  StatusReserva.pendente => CorGestao.warning,
  StatusReserva.aprovada => r.comunidade ? CorGestao.roxo : CorGestao.primary,
  StatusReserva.concluida => CorGestao.success,
  StatusReserva.rejeitada || StatusReserva.cancelada => CorGestao.textSecondary,
};

/// Calendário mensal, semanal, diário e agenda (item 100), com os dias
/// bloqueados ou feriados marcados (item 139).
class CalendarioEspacos extends StatefulWidget {
  const CalendarioEspacos({
    super.key,
    required this.reservas,
    required this.estado,
    this.espacoId,
    this.onTap,
  });
  final List<Reserva> reservas;
  final EstadoEspacos estado;
  final String? espacoId;
  final ValueChanged<Reserva>? onTap;

  @override
  State<CalendarioEspacos> createState() => _CalendarioEspacosState();
}

class _CalendarioEspacosState extends State<CalendarioEspacos> {
  var _visao = VisaoCalendario.mes;
  var _ref = soDia(DateTime.now());

  bool _indisponivel(DateTime d) =>
      widget.estado.feriados.any((f) => f.cai(d)) ||
      widget.estado.bloqueios.any(
        (b) =>
            (widget.espacoId == null || b.espacoId == widget.espacoId) &&
            !d.isBefore(soDia(b.inicio)) &&
            !d.isAfter(b.fim),
      );

  List<Reserva> _doDia(DateTime d) => [
    for (final r in widget.reservas)
      if (soDia(r.inicio) == soDia(d)) r,
  ]..sort((a, b) => a.inicio.compareTo(b.inicio));

  Widget _item(Reserva r) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    onTap: widget.onTap == null ? null : () => widget.onTap!(r),
    leading: Container(width: 6, height: 36, color: corReserva(r)),
    title: Text(r.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      '${fmtData(r.inicio)} ${hora(r.inicio)}–${hora(r.fim)} · '
      '${widget.estado.espacos.where((e) => e.id == r.espacoId).firstOrNull?.nome ?? ''} · ${r.status.rotulo}'
      '${r.comunidade ? ' · comunidade' : ''}',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final mesIni = DateTime(_ref.year, _ref.month);
    final semanaIni = _ref.subtract(Duration(days: _ref.weekday % 7));
    Widget corpo;
    switch (_visao) {
      case VisaoCalendario.mes:
        final vazios = mesIni.weekday % 7;
        final total = DateTime(_ref.year, _ref.month + 1, 0).day;
        corpo = GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.3,
          children: [
            for (final d in const ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
              Center(
                child: Text(
                  d,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            for (var i = 0; i < vazios; i++) const SizedBox(),
            for (var dia = 1; dia <= total; dia++)
              () {
                final d = DateTime(_ref.year, _ref.month, dia);
                final n = _doDia(d).length;
                final bloq = _indisponivel(d);
                return InkWell(
                  onTap: () => setState(() {
                    _ref = d;
                    _visao = VisaoCalendario.dia;
                  }),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: bloq
                          ? CorGestao.dangerSoft
                          : (n > 0 ? CorGestao.primarySoft : null),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dia',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: bloq ? CorGestao.danger : null,
                            ),
                          ),
                          if (n > 0)
                            Text(
                              '$n',
                              style: const TextStyle(
                                fontSize: 11,
                                color: CorGestao.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }(),
          ],
        );
      case VisaoCalendario.semana:
        corpo = Column(
          children: [
            for (var i = 0; i < 7; i++)
              () {
                final d = semanaIni.add(Duration(days: i));
                final rs = _doDia(d);
                return ExpansionTile(
                  initiallyExpanded: rs.isNotEmpty,
                  title: Text(
                    '${const ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'][d.weekday % 7]} ${fmtData(d)}'
                    '${_indisponivel(d) ? ' · indisponível' : ''}',
                  ),
                  subtitle: Text('${rs.length} reserva(s)'),
                  children: [for (final r in rs) _item(r)],
                );
              }(),
          ],
        );
      case VisaoCalendario.dia:
        final rs = _doDia(_ref);
        corpo = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_indisponivel(_ref))
              const EtiquetaGestao(
                'Dia indisponível (feriado ou bloqueio)',
                cor: CorGestao.danger,
              ),
            if (rs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Nenhuma reserva neste dia — horário livre.'),
              ),
            for (final r in rs) _item(r),
          ],
        );
      case VisaoCalendario.agenda:
        final proximas = [
          for (final r in widget.reservas)
            if (!r.fim.isBefore(_ref)) r,
        ]..sort((a, b) => a.inicio.compareTo(b.inicio));
        corpo = Column(
          children: [
            for (final r in proximas.take(30)) _item(r),
            if (proximas.isEmpty) const Text('Nada agendado.'),
          ],
        );
    }
    final titulo = switch (_visao) {
      VisaoCalendario.mes =>
        '${const ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'][_ref.month - 1]} ${_ref.year}',
      VisaoCalendario.semana => 'Semana de ${fmtData(semanaIni)}',
      VisaoCalendario.dia => fmtData(_ref),
      VisaoCalendario.agenda => 'A partir de ${fmtData(_ref)}',
    };
    void mover(int n) => setState(() {
      _ref = switch (_visao) {
        VisaoCalendario.mes => DateTime(_ref.year, _ref.month + n),
        VisaoCalendario.semana => _ref.add(Duration(days: 7 * n)),
        _ => _ref.add(Duration(days: n)),
      };
    });
    return CardGestao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<VisaoCalendario>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: VisaoCalendario.mes, label: Text('Mês')),
                  ButtonSegment(
                    value: VisaoCalendario.semana,
                    label: Text('Semana'),
                  ),
                  ButtonSegment(value: VisaoCalendario.dia, label: Text('Dia')),
                  ButtonSegment(
                    value: VisaoCalendario.agenda,
                    label: Text('Agenda'),
                  ),
                ],
                selected: {_visao},
                onSelectionChanged: (s) => setState(() => _visao = s.first),
              ),
              IconButton(
                tooltip: 'Anterior',
                onPressed: () => mover(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
              IconButton(
                tooltip: 'Próximo',
                onPressed: () => mover(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          corpo,
        ],
      ),
    );
  }
}
