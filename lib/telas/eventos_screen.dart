import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/eventos_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_relatorio.dart' show latin1;
import '../formato.dart';
import '../widgets_gestao.dart';
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _dh(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _periodo(Evento e) => e.inicio == e.fim
    ? fmtData(e.inicio)
    : '${fmtData(e.inicio)} a ${fmtData(e.fim)}';

/// Comprovante em PDF com QR Code (52, 53).
Future<void> comprovantePdf(
  Evento e,
  PessoaAutorizada a,
  InscricaoEvento i, {
  bool imprimir = false,
}) async {
  final doc = pw.Document(
    title: latin1('Comprovante — ${e.titulo}'),
    author: 'EducaIN',
  );
  pw.Widget t(String s, {double tam = 11, bool negrito = false}) => pw.Text(
    latin1(s),
    style: pw.TextStyle(
      fontSize: tam,
      fontWeight: negrito ? pw.FontWeight.bold : null,
    ),
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          t(orgaoEducacao, tam: 12, negrito: true),
          pw.SizedBox(height: 16),
          t('COMPROVANTE DE INSCRIÇÃO', tam: 16, negrito: true),
          t(e.titulo, tam: 13),
          t('${_periodo(e)}${e.local.isEmpty ? '' : ' · ${e.local}'}'),
          pw.SizedBox(height: 18),
          t('Nome: ${a.nome}'),
          t('Cargo: ${a.cargo}'),
          t('Local de trabalho: ${a.local}'),
          t('CPF: ${cpfMascarado(a.cpf)}'),
          t('Inscrição em ${_dh(i.em)}'),
          pw.SizedBox(height: 24),
          pw.Center(
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: i.hash,
              width: 180,
              height: 180,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Center(
            child: t('Apresente este QR Code na entrada do evento.', tam: 10),
          ),
        ],
      ),
    ),
  );
  final b = await doc.save();
  imprimir
      ? abrirArquivo(b, 'application/pdf')
      : baixarArquivo(b, 'comprovante-${e.id}.pdf', 'application/pdf');
}

/// Comprovante na tela (51, 52).
class CartaoComprovante extends StatelessWidget {
  const CartaoComprovante({
    super.key,
    required this.e,
    required this.a,
    required this.i,
    this.acoes = const [],
  });
  final Evento e;
  final PessoaAutorizada a;
  final InscricaoEvento i;
  final List<Widget> acoes;

  @override
  Widget build(BuildContext context) {
    return CardGestao(
      titulo: 'Comprovante de inscrição',
      subtitulo: e.titulo,
      icone: Icons.verified_rounded,
      corIcone: CorGestao.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${a.nome}\n${a.cargo} · ${a.local}\nCPF ${cpfMascarado(a.cpf)} · inscrição em ${_dh(i.em)}',
          ),
          const SizedBox(height: 10),
          Center(
            child: QrImageView(
              data: i.hash,
              size: 180,
              backgroundColor: Colors.white,
            ),
          ),
          const Center(
            child: Text(
              'Apresente o QR Code na entrada',
              style: TextStyle(color: CorGestao.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => comprovantePdf(e, a, i),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF'),
              ),
              OutlinedButton.icon(
                onPressed: () => comprovantePdf(e, a, i, imprimir: true),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Imprimir'),
              ),
              ...acoes,
            ],
          ),
        ],
      ),
    );
  }
}

/// Captcha numérico desenhado com rotação, cor e leve distorção (58).
class Captcha extends StatefulWidget {
  const Captcha({super.key, required this.aoValidar});
  final ValueChanged<bool> aoValidar;

  @override
  State<Captcha> createState() => _CaptchaState();
}

class _CaptchaState extends State<Captcha> {
  final _r = math.Random();
  late String _codigo = _novo();
  final _c = TextEditingController();

  String _novo() => List.generate(5, (_) => _r.nextInt(10)).join();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          width: 160,
          height: 52,
          decoration: BoxDecoration(
            color: CorGestao.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: CorGestao.border),
          ),
          child: CustomPaint(
            painter: _CaptchaPainter(_codigo, _codigo.hashCode),
          ),
        ),
        IconButton(
          tooltip: 'Outra imagem',
          onPressed: () => setState(() {
            _codigo = _novo();
            _c.clear();
            widget.aoValidar(false);
          }),
          icon: const Icon(Icons.refresh_rounded),
        ),
        SizedBox(
          width: 140,
          child: TextField(
            controller: _c,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Números da imagem'),
            onChanged: (v) => widget.aoValidar(v.trim() == _codigo),
          ),
        ),
      ],
    );
  }
}

class _CaptchaPainter extends CustomPainter {
  _CaptchaPainter(this.codigo, this.semente);
  final String codigo;
  final int semente;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(semente);
    final cores = [
      CorGestao.primary,
      CorGestao.danger,
      CorGestao.success,
      CorGestao.roxo,
      CorGestao.laranja,
    ];
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
        Paint()
          ..color = cores[r.nextInt(cores.length)].withValues(alpha: .35)
          ..strokeWidth = 1.2,
      );
    }
    for (final (i, ch) in codigo.split('').indexed) {
      final tp = TextPainter(
        text: TextSpan(
          text: ch,
          style: TextStyle(
            fontSize: 24 + r.nextDouble() * 6,
            fontWeight: FontWeight.w900,
            color: cores[r.nextInt(cores.length)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas
        ..save()
        ..translate(14.0 + i * 28, size.height / 2)
        ..rotate((r.nextDouble() - .5) * .8)
        ..transform(
          (Matrix4.identity()..setEntry(0, 1, (r.nextDouble() - .5) * .4))
              .storage,
        );
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CaptchaPainter old) => old.codigo != codigo;
}

// ── área pública (46 a 58) ───────────────────────────────────────────────

class EventosPublicoScreen extends ConsumerStatefulWidget {
  const EventosPublicoScreen({super.key});

  @override
  ConsumerState<EventosPublicoScreen> createState() => _EventosPublicoState();
}

class _EventosPublicoState extends ConsumerState<EventosPublicoScreen> {
  String? _evento;
  final _cpf = TextEditingController(),
      _nasc = TextEditingController(),
      _email = TextEditingController(),
      _tel = TextEditingController();
  InscricaoEvento? _feita;
  bool _jaExistia = false;
  bool _captcha = false;
  String? _erro;

  @override
  void dispose() {
    for (final c in [_cpf, _nasc, _email, _tel]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(eventosProvider);
    final agora = DateTime.now();
    final abertos = [
      for (final x in e.eventos)
        if (x.inscricoesAbertas(agora)) x,
    ];
    final ev = _evento == null ? null : e.evento(_evento!);
    final a = _feita == null
        ? null
        : e.autorizado(_feita!.eventoId, _feita!.cpf);
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Eventos da Educação',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                Text(
                  orgaoEducacao,
                  style: const TextStyle(color: CorGestao.textSecondary),
                ),
                const SizedBox(height: 16),
                if (ev == null) ...[
                  if (abertos.isEmpty)
                    const VazioGestao(
                      titulo: 'Nenhum evento com inscrições abertas',
                      icone: Icons.event_busy_rounded,
                    ),
                  for (final x in abertos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: CardGestao(
                        onTap: () => setState(() => _evento = x.id),
                        padding: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (x.banner != null)
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                                child: Image.memory(
                                  x.banner!,
                                  height: 150,
                                  fit: BoxFit.cover,
                                ),
                              )
                            else
                              Container(
                                height: 90,
                                decoration: const BoxDecoration(
                                  gradient: CorGestao.gradiente,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(16),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.event_rounded,
                                  color: Colors.white,
                                  size: 40,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    x.titulo,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(x.descricao),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${_periodo(x)} · inscrições até ${fmtData(x.inscricaoFim)} · ${x.vagas - e.ocupadas(x.id)} de ${x.vagas} vagas',
                                    style: const TextStyle(
                                      color: CorGestao.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ] else if (_feita != null && a != null)
                  CartaoComprovante(
                    e: ev,
                    a: a,
                    i: _feita!,
                    acoes: [
                      TextButton(
                        onPressed: () => setState(() {
                          _evento = null;
                          _feita = null;
                        }),
                        child: const Text('Voltar aos eventos'),
                      ),
                    ],
                  )
                else
                  CardGestao(
                    titulo: ev.titulo,
                    subtitulo:
                        '${_periodo(ev)} · ${ev.vagas - e.ocupadas(ev.id)} vagas',
                    icone: Icons.how_to_reg_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Só para as pessoas autorizadas pela Secretaria. Informe o CPF e a data de nascimento.',
                        ),
                        TextField(
                          controller: _cpf,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'CPF *'),
                        ),
                        TextField(
                          controller: _nasc,
                          decoration: const InputDecoration(
                            labelText: 'Data de nascimento (dd/mm/aaaa) *',
                          ),
                        ),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'E-mail *',
                          ),
                        ),
                        TextField(
                          controller: _tel,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Telefone com DDD *',
                          ),
                        ),
                        if (_erro != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _erro!,
                              style: const TextStyle(color: CorGestao.danger),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _inscrever,
                              child: const Text('Inscrever'),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _evento = null),
                              child: const Text('Voltar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (_feita != null && _jaExistia) ...[
                  const SizedBox(height: 12),
                  CardGestao(
                    titulo: 'Inscrição já existente',
                    subtitulo:
                        'Para receber o comprovante de novo no e-mail ${_feita!.email}, confirme os números.',
                    icone: Icons.mark_email_read_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Captcha(aoValidar: (v) => setState(() => _captcha = v)),
                        const SizedBox(height: 8),
                        FilledButton.tonal(
                          onPressed: () => _avisar(
                            context,
                            ref
                                    .read(eventosProvider.notifier)
                                    .reenviar(
                                      _feita!.id,
                                      captchaOk: _captcha,
                                    ) ??
                                'Comprovante reenviado para ${_feita!.email}',
                          ),
                          child: const Text('Reenviar por e-mail'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _inscrever() {
    final r = ref
        .read(eventosProvider.notifier)
        .inscrever(_evento!, _cpf.text, _nasc.text, _email.text, _tel.text);
    setState(() {
      _erro = r.erro;
      _feita = r.inscricao;
      _jaExistia = r.jaExistia;
    });
    if (r.inscricao != null && !r.jaExistia) {
      _avisar(
        context,
        'Inscrição feita — comprovante enviado para ${r.inscricao!.email}',
      );
    }
  }
}

// ── leitura de QR Code (59 a 63) ─────────────────────────────────────────

class LeitorPresenca extends ConsumerStatefulWidget {
  const LeitorPresenca({super.key, required this.operador});
  final String operador;

  @override
  ConsumerState<LeitorPresenca> createState() => _LeitorPresencaState();
}

class _LeitorPresencaState extends ConsumerState<LeitorPresenca> {
  bool _camera = false;
  String? _ultimo;
  (bool, String)? _resultado;
  final _manual = TextEditingController();

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  void _registrar(String hash) {
    if (hash == _ultimo) return;
    _ultimo = hash;
    final r = ref
        .read(eventosProvider.notifier)
        .presenca(hash, widget.operador);
    setState(
      () => _resultado = (
        r.erro == null,
        r.erro == null
            ? 'Presença registrada: ${r.nome}'
            : '${r.erro}${r.nome == null ? '' : ' (${r.nome})'}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CardGestao(
      titulo: 'Registro de presença',
      subtitulo:
          'Leitura do QR Code pela webcam ou pela câmera traseira do celular',
      icone: Icons.qr_code_scanner_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_camera)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => setState(() => _camera = true),
                icon: const Icon(Icons.photo_camera_rounded, size: 18),
                label: const Text('Abrir câmera'),
              ),
            )
          else
            SizedBox(
              height: 300,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: MobileScanner(
                  controller: MobileScannerController(
                    facing: CameraFacing.back,
                    formats: const [BarcodeFormat.qrCode],
                  ),
                  onDetect: (cap) {
                    final v = cap.barcodes.firstOrNull?.rawValue;
                    if (v != null) _registrar(v);
                  },
                ),
              ),
            ),
          if (_resultado != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: EtiquetaGestao(
                _resultado!.$2,
                cor: _resultado!.$1 ? CorGestao.success : CorGestao.danger,
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manual,
                  decoration: const InputDecoration(
                    labelText: 'Código do QR (leitor USB ou digitação)',
                  ),
                  onSubmitted: (v) {
                    _ultimo = null;
                    _registrar(v);
                  },
                ),
              ),
              IconButton(
                onPressed: () {
                  _ultimo = null;
                  _registrar(_manual.text);
                },
                icon: const Icon(Icons.check_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Acesso de quem só registra presença (45): funcionário + PIN.
class EventosPresencaScreen extends ConsumerStatefulWidget {
  const EventosPresencaScreen({super.key});

  @override
  ConsumerState<EventosPresencaScreen> createState() => _EventosPresencaState();
}

class _EventosPresencaState extends ConsumerState<EventosPresencaScreen> {
  OperadorEvento? _op;
  String? _sid;
  final _pin = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ops = ref.watch(eventosProvider).operadores;
    return Scaffold(
      backgroundColor: CorGestao.background,
      appBar: AppBar(title: const Text('Presença em eventos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_op == null)
            CardGestao(
              titulo: 'Entrar como operador de presença',
              icone: Icons.lock_person_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _sid,
                    decoration: const InputDecoration(labelText: 'Funcionário'),
                    items: [
                      for (final o in ops)
                        DropdownMenuItem(
                          value: o.servidorId,
                          child: Text(o.nome),
                        ),
                    ],
                    onChanged: (v) => setState(() => _sid = v),
                  ),
                  TextField(
                    controller: _pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'PIN'),
                  ),
                  if (_erro != null)
                    Text(
                      _erro!,
                      style: const TextStyle(color: CorGestao.danger),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () {
                      final o = _sid == null
                          ? null
                          : ref
                                .read(eventosProvider.notifier)
                                .entrarOperador(_sid!, _pin.text);
                      setState(() {
                        _op = o;
                        _erro = o == null
                            ? 'Funcionário ou PIN inválido'
                            : null;
                      });
                    },
                    child: const Text('Entrar'),
                  ),
                ],
              ),
            )
          else
            LeitorPresenca(operador: _op!.nome),
        ],
      ),
    );
  }
}

// ── área administrativa (30 a 45, 64) ────────────────────────────────────

class EventosScreen extends ConsumerStatefulWidget {
  const EventosScreen({super.key, this.aba});
  final String? aba;

  @override
  ConsumerState<EventosScreen> createState() => _EventosScreenState();
}

class _EventosScreenState extends ConsumerState<EventosScreen> {
  String? _evento;

  static const abas = [
    ('eventos', 'Eventos', Icons.event_rounded),
    ('autorizados', 'Pessoas autorizadas', Icons.verified_user_outlined),
    ('inscricoes', 'Inscrições', Icons.how_to_reg_outlined),
    ('presenca', 'Presença', Icons.qr_code_scanner_rounded),
    ('usuarios', 'Usuários do módulo', Icons.admin_panel_settings_outlined),
    ('emails', 'E-mails enviados', Icons.outgoing_mail),
    ('log', 'Registro', Icons.history_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioGestaoProvider);
    final e = ref.watch(eventosProvider);
    if (!u.daRede) {
      return const PaginaGestao(
        titulo: 'Eventos',
        children: [
          VazioGestao(
            titulo: 'Acesso restrito à Secretaria de Educação',
            icone: Icons.lock_outline_rounded,
          ),
        ],
      );
    }
    final atual = abas
        .indexWhere((x) => x.$1 == widget.aba)
        .clamp(0, abas.length - 1);
    final aba = abas[atual].$1;
    final ev = e.evento(_evento ?? '') ?? e.eventos.firstOrNull;
    return PaginaGestao(
      titulo: 'Eventos',
      subtitulo: 'Inscrições com QR Code e controle de presença',
      acoes: [
        OutlinedButton.icon(
          onPressed: () => context.go('/eventos-publico'),
          icon: const Icon(Icons.public_rounded, size: 18),
          label: const Text('Área pública'),
        ),
      ],
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (i, x) in abas.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(x.$3, size: 18),
                    label: Text(x.$2),
                    selected: i == atual,
                    onSelected: (_) => context.replace('/eventos?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (aba == 'autorizados' || aba == 'inscricoes' || aba == 'presenca')
          SizedBox(
            width: 420,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: ev?.id,
              decoration: const InputDecoration(labelText: 'Evento'),
              items: [
                for (final x in e.eventos)
                  DropdownMenuItem(
                    value: x.id,
                    child: Text(x.titulo, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _evento = v),
            ),
          ),
        const SizedBox(height: 12),
        if (ev == null &&
            aba != 'eventos' &&
            aba != 'usuarios' &&
            aba != 'emails' &&
            aba != 'log')
          const VazioGestao(
            titulo: 'Cadastre um evento',
            icone: Icons.event_rounded,
          )
        else
          switch (aba) {
            'autorizados' => _Autorizados(evento: ev!),
            'inscricoes' => _Inscricoes(evento: ev!),
            'presenca' => _Presenca(evento: ev!),
            'usuarios' => const _Usuarios(),
            'emails' => const _Emails(),
            'log' => const _Log(),
            _ => const _Eventos(),
          },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Eventos extends ConsumerWidget {
  const _Eventos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(eventosProvider);
    final n = ref.read(eventosProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _editar(context, ref, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Novo evento'),
          ),
        ),
        for (final x in e.eventos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: x.banner == null
                ? const Icon(Icons.event_rounded)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(
                      x.banner!,
                      width: 56,
                      height: 40,
                      fit: BoxFit.cover,
                    ),
                  ),
            title: Text(x.titulo),
            subtitle: Text(
              '${_periodo(x)} · inscrições ${fmtData(x.inscricaoInicio)}–${fmtData(x.inscricaoFim)} · ${e.ocupadas(x.id)}/${x.vagas} vagas',
            ),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Editar',
                  onPressed: () => _editar(context, ref, x),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Excluir',
                  onPressed: () => _avisar(
                    context,
                    n.excluirEvento(x.id) ?? 'Evento excluído',
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _editar(BuildContext context, WidgetRef ref, Evento? x) async {
    final hoje = DateTime.now();
    final tit = TextEditingController(text: x?.titulo),
        desc = TextEditingController(text: x?.descricao),
        vagas = TextEditingController(text: '${x?.vagas ?? 30}'),
        local = TextEditingController(text: x?.local);
    var ini = x?.inicio ?? hoje.add(const Duration(days: 15)),
        fim = x?.fim ?? hoje.add(const Duration(days: 15));
    var iIni = x?.inscricaoInicio ?? hoje,
        iFim = x?.inscricaoFim ?? hoje.add(const Duration(days: 10));
    var banner = x?.banner;
    String? erro;
    Future<DateTime?> data(BuildContext ctx, DateTime d) => showDatePicker(
      context: ctx,
      initialDate: d,
      firstDate: DateTime(hoje.year - 1),
      lastDate: DateTime(hoje.year + 2),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(x == null ? 'Novo evento' : 'Editar evento'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: tit,
                    decoration: const InputDecoration(labelText: 'Título *'),
                  ),
                  TextField(
                    controller: desc,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(labelText: 'Descrição *'),
                  ),
                  TextField(
                    controller: local,
                    decoration: const InputDecoration(labelText: 'Local'),
                  ),
                  TextField(
                    controller: vagas,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Limite de vagas *',
                    ),
                  ),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () async {
                          final d = await data(ctx, ini);
                          if (d != null) set(() => ini = d);
                        },
                        child: Text('Início ${fmtData(ini)}'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final d = await data(ctx, fim);
                          if (d != null) set(() => fim = d);
                        },
                        child: Text('Fim ${fmtData(fim)}'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final d = await data(ctx, iIni);
                          if (d != null) set(() => iIni = d);
                        },
                        child: Text('Inscrições de ${fmtData(iIni)}'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final d = await data(ctx, iFim);
                          if (d != null) set(() => iFim = d);
                        },
                        child: Text('até ${fmtData(iFim)}'),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final fs = await FilePicker.pickFiles(
                        type: FileType.image,
                        dialogTitle: 'Banner do evento',
                      );
                      if (fs.isEmpty) return;
                      final b = await fs.first.readAsBytes();
                      set(() => banner = b);
                    },
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(
                      banner == null
                          ? 'Enviar banner *'
                          : 'Banner enviado — trocar',
                    ),
                  ),
                  if (erro != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        erro!,
                        style: const TextStyle(color: CorGestao.danger),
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
              onPressed: () {
                final r = ref
                    .read(eventosProvider.notifier)
                    .salvarEvento(
                      Evento(
                        id: x?.id ?? 'novo',
                        titulo: tit.text,
                        descricao: desc.text,
                        inicio: ini,
                        fim: fim,
                        inscricaoInicio: iIni,
                        inscricaoFim: iFim,
                        vagas: int.tryParse(vagas.text) ?? 0,
                        banner: banner,
                        local: local.text.trim(),
                      ),
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Autorizados extends ConsumerWidget {
  const _Autorizados({required this.evento});
  final Evento evento;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(eventosProvider);
    final n = ref.read(eventosProvider.notifier);
    final l = [
      for (final a in e.autorizados)
        if (a.eventoId == evento.id) a,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _manual(context, ref),
              icon: const Icon(Icons.person_add_alt_rounded, size: 18),
              label: const Text('Adicionar'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final fs = await FilePicker.pickFiles(
                  dialogTitle: 'Planilha (CSV ou XLSX): nome, CPF, nascimento, cargo, local',
                );
                if (fs.isEmpty || !context.mounted) return;
                final b = await fs.first.readAsBytes();
                final linhas = fs.first.name.toLowerCase().endsWith('.xlsx')
                    ? lerXlsx(b)
                    : lerCsv(utf8.decode(b, allowMalformed: true));
                final r = n.importar(evento.id, linhas);
                if (!context.mounted) return;
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Importação'),
                    content: Text(
                      '${r.novos} incluída(s).\n${r.existentes.length} já existia(m) e não foi(ram) alterada(s)${r.existentes.isEmpty ? '' : ': ${r.existentes.join(', ')}'}.\n${r.invalidas.isEmpty ? '' : 'Ignoradas:\n${r.invalidas.join('\n')}'}',
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
              },
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Importar CSV/XLSX'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${l.length} pessoa(s) autorizada(s) · a importação só acrescenta',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        for (final a in l)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(a.nome),
            subtitle: Text(
              '${cpfMascarado(a.cpf)} · ${a.nascimento} · ${a.cargo} · ${a.local}${e.inscricaoAtiva(a.eventoId, a.cpf) != null ? ' · inscrito(a)' : ''}',
            ),
            trailing: IconButton(
              tooltip: 'Remover',
              onPressed: () => _avisar(
                context,
                n.removerAutorizado(a.eventoId, a.cpf) ?? 'Removido(a)',
              ),
              icon: const Icon(Icons.person_remove_outlined),
            ),
          ),
      ],
    );
  }

  Future<void> _manual(BuildContext context, WidgetRef ref) async {
    final c = {
      for (final k in [
        'Nome',
        'CPF',
        'Nascimento (dd/mm/aaaa)',
        'Cargo',
        'Local de trabalho',
      ])
        k: TextEditingController(),
    };
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Pessoa autorizada'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final MapEntry(key: k, value: t) in c.entries)
                  TextField(
                    controller: t,
                    decoration: InputDecoration(labelText: k),
                  ),
                if (erro != null)
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final v = [for (final t in c.values) t.text];
                final r = ref
                    .read(eventosProvider.notifier)
                    .autorizar(
                      PessoaAutorizada(
                        eventoId: evento.id,
                        nome: v[0],
                        cpf: v[1],
                        nascimento: v[2],
                        cargo: v[3],
                        local: v[4],
                      ),
                    );
                r == null ? Navigator.pop(ctx) : set(() => erro = r);
              },
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Inscricoes extends ConsumerWidget {
  const _Inscricoes({required this.evento});
  final Evento evento;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(eventosProvider);
    final l = [
      for (final i in e.inscricoes)
        if (i.eventoId == evento.id) i,
    ]..sort((a, b) => b.em.compareTo(a.em));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${e.ocupadas(evento.id)} de ${evento.vagas} vagas ocupadas',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhuma inscrição',
            icone: Icons.how_to_reg_outlined,
          ),
        for (final i in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              i.ativa ? Icons.check_circle_outline : Icons.block_rounded,
              color: i.ativa ? CorGestao.success : CorGestao.textSecondary,
            ),
            title: Text(
              e.autorizado(i.eventoId, i.cpf)?.nome ?? cpfMascarado(i.cpf),
            ),
            subtitle: Text(
              '${cpfMascarado(i.cpf)} · ${i.email} · ${i.telefone} · ${_dh(i.em)}${i.ativa ? '' : ' · CANCELADA'}',
            ),
            trailing: !i.ativa
                ? null
                : TextButton(
                    onPressed: () async {
                      final m = TextEditingController();
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Cancelar inscrição'),
                          content: TextField(
                            controller: m,
                            decoration: const InputDecoration(
                              labelText: 'Motivo *',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Voltar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Cancelar inscrição'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && context.mounted) {
                        _avisar(
                          context,
                          ref
                                  .read(eventosProvider.notifier)
                                  .cancelar(i.id, m.text) ??
                              'Inscrição cancelada',
                        );
                      }
                    },
                    child: const Text('Cancelar'),
                  ),
          ),
      ],
    );
  }
}

class _Presenca extends ConsumerStatefulWidget {
  const _Presenca({required this.evento});
  final Evento evento;

  @override
  ConsumerState<_Presenca> createState() => _PresencaState();
}

class _PresencaState extends ConsumerState<_Presenca> {
  late DateTime _dia = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(eventosProvider);
    final u = ref.watch(usuarioGestaoProvider);
    final dia = DateTime(_dia.year, _dia.month, _dia.day);
    final ins = [
      for (final i in e.inscricoes)
        if (i.eventoId == widget.evento.id && i.ativa) i,
    ];
    bool presente(InscricaoEvento i) =>
        e.presencas.any((p) => p.inscricaoId == i.id && p.dia == dia);
    final dias = [
      for (
        var d = widget.evento.inicio;
        !d.isAfter(widget.evento.fim);
        d = d.add(const Duration(days: 1))
      )
        d,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LeitorPresenca(operador: u.nome),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final d in dias)
              ChoiceChip(
                label: Text(fmtData(d)),
                selected: DateTime(d.year, d.month, d.day) == dia,
                onSelected: (_) => setState(() => _dia = d),
              ),
            OutlinedButton.icon(
              onPressed: () {
                final csv = StringBuffer(
                  'nome;cpf;cargo;local;situacao;hora\n',
                );
                for (final i in ins) {
                  final a = e.autorizado(i.eventoId, i.cpf);
                  final p = e.presencas
                      .where((p) => p.inscricaoId == i.id && p.dia == dia)
                      .firstOrNull;
                  csv.writeln(
                    '${a?.nome};${cpfMascarado(i.cpf)};${a?.cargo};${a?.local};${p == null ? 'pendente' : 'presente'};${p == null ? '' : _dh(p.em)}',
                  );
                }
                baixarArquivo(
                  utf8.encode('$csv'),
                  'presenca-${widget.evento.id}-${fmtData(dia).replaceAll('/', '-')}.csv',
                  'text/csv',
                );
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('CSV do dia'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${ins.where(presente).length} presente(s) · ${ins.where((i) => !presente(i)).length} pendente(s)',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final i in ins)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              presente(i)
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              color: presente(i) ? CorGestao.success : CorGestao.textSecondary,
            ),
            title: Text(e.autorizado(i.eventoId, i.cpf)?.nome ?? ''),
            subtitle: Text(presente(i) ? 'Presente' : 'Pendente'),
          ),
      ],
    );
  }
}

class _Usuarios extends ConsumerWidget {
  const _Usuarios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(eventosProvider);
    final servidores = ref.watch(frequenciaProvider).servidores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => _novo(context, ref, servidores),
              icon: const Icon(Icons.person_add_rounded, size: 18),
              label: const Text('Vincular funcionário'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/eventos-presenca'),
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: const Text('Tela do operador de presença'),
            ),
          ],
        ),
        for (final o in e.operadores)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.badge_outlined),
            title: Text(o.nome),
            subtitle: Text('${o.papel.rotulo} · PIN ****'),
          ),
      ],
    );
  }

  Future<void> _novo(
    BuildContext context,
    WidgetRef ref,
    List<Servidor> servidores,
  ) async {
    String? sid;
    var papel = PapelEvento.presenca;
    final pin = TextEditingController();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Usuário do módulo'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sid,
                  decoration: const InputDecoration(
                    labelText: 'Funcionário da SME',
                  ),
                  items: [
                    for (final s in servidores)
                      DropdownMenuItem(
                        value: s.id,
                        child: Text(s.nome, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => sid = v),
                ),
                DropdownButtonFormField<PapelEvento>(
                  isExpanded: true,
                  initialValue: papel,
                  decoration: const InputDecoration(labelText: 'Perfil'),
                  items: [
                    for (final p in PapelEvento.values)
                      DropdownMenuItem(value: p, child: Text(p.rotulo)),
                  ],
                  onChanged: (v) => set(() => papel = v ?? papel),
                ),
                TextField(
                  controller: pin,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'PIN (4 a 6 dígitos)',
                  ),
                ),
                if (erro != null)
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: sid == null
                  ? null
                  : () {
                      final r = ref
                          .read(eventosProvider.notifier)
                          .salvarOperador(
                            OperadorEvento(
                              servidorId: sid!,
                              nome: servidores
                                  .firstWhere((s) => s.id == sid)
                                  .nome,
                              papel: papel,
                              pin: pin.text.trim(),
                            ),
                          );
                      r == null ? Navigator.pop(ctx) : set(() => erro = r);
                    },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Emails extends ConsumerWidget {
  const _Emails();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(eventosProvider).emails.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'O envio real usa o servidor de e-mail da Prefeitura; aqui fica a mensagem gerada.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum e-mail gerado',
            icone: Icons.outgoing_mail,
          ),
        for (final m in l)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(m.assunto),
            subtitle: Text('${m.para} · ${_dh(m.em)}'),
            children: [
              Align(alignment: Alignment.centerLeft, child: Text(m.corpo)),
            ],
          ),
      ],
    );
  }
}

class _Log extends ConsumerWidget {
  const _Log();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(eventosProvider).log.reversed.toList();
    if (l.isEmpty) {
      return const VazioGestao(
        titulo: 'Nada registrado nesta sessão',
        icone: Icons.history_rounded,
      );
    }
    return Column(
      children: [
        for (final x in l)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(x.acao),
            subtitle: Text('${_dh(x.em)} · ${x.usuario}'),
          ),
      ],
    );
  }
}
