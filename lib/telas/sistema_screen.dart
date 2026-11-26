import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../cores_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/frequencia_gestao.dart';
import '../dados/indicacoes_gestao.dart'
    show coordenadasEscolas, coordenadasRuas;
import '../dados/modelos_gestao.dart';
import '../dados/rotas_gestao.dart';
import '../dados/sistema_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/pdf_relatorio.dart' show latin1;
import '../formato.dart';
import '../widgets_gestao.dart';
import 'almoxarifado_screen.dart' show exportarTabela;
import 'mapa_espera_screen.dart' show mostrarTilesProvider;
import 'prontuario_screen.dart' show orgaoEducacao;

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _dh(DateTime d) =>
    '${fmtData(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

/// Carteirinhas com QR Code e código de barras (16).
Future<void> carteirinhasPdf(
  String titulo,
  List<(String nome, String linha2, String codigo)> pessoas,
) async {
  final doc = pw.Document(title: latin1(titulo), author: 'EducaIN');
  pw.Widget t(String s, {double tam = 8, bool negrito = false}) => pw.Text(
    latin1(s),
    maxLines: 2,
    style: pw.TextStyle(
      fontSize: tam,
      fontWeight: negrito ? pw.FontWeight.bold : null,
    ),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => [
        pw.Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (nome, l2, cod) in pessoas)
              pw.Container(
                width: 255,
                height: 150,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey600),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    t(orgaoEducacao, tam: 6.5),
                    pw.SizedBox(height: 4),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          width: 46,
                          height: 56,
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey400),
                          ),
                          alignment: pw.Alignment.center,
                          child: t('FOTO', tam: 6),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              t(nome, tam: 9, negrito: true),
                              t(l2),
                              t('Código $cod'),
                            ],
                          ),
                        ),
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: cod,
                          width: 56,
                          height: 56,
                        ),
                      ],
                    ),
                    pw.Spacer(),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.code128(),
                      data: cod,
                      height: 26,
                      drawText: false,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
  baixarArquivo(
    await doc.save(),
    '${titulo.toLowerCase().replaceAll(RegExp(r'\W+'), '-')}.pdf',
    'application/pdf',
  );
}

class SistemaScreen extends ConsumerWidget {
  const SistemaScreen({super.key, this.aba});
  final String? aba;

  static const abas = [
    ('acessos', 'Auditoria de acessos', Icons.login_rounded),
    ('usuarios', 'Fotos dos usuários', Icons.account_circle_outlined),
    ('carteirinhas', 'Carteirinhas e leitor', Icons.qr_code_2_rounded),
    ('mapa', 'Mapa da rede', Icons.map_outlined),
    ('email', 'E-mail aos usuários', Icons.forward_to_inbox_rounded),
    ('documentos', 'Documentos emitidos', Icons.verified_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    return PaginaGestao(
      titulo: 'Sistema',
      subtitulo:
          'Acessos, identificação, leitores de código, mapa e comunicação',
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
                    onSelected: (_) => context.replace('/sistema?aba=${x.$1}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (abas[atual].$1) {
          'usuarios' => const _Fotos(),
          'carteirinhas' => const _Carteirinhas(),
          'mapa' => const _Mapa(),
          'email' => const _Email(),
          'documentos' => const _Documentos(),
          _ => const _Acessos(),
        },
        const SizedBox(height: 32),
      ],
    );
  }
}

class _Acessos extends ConsumerWidget {
  const _Acessos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(sistemaProvider).logons.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Cada logon bem-sucedido fica registrado com data, hora e usuário.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum logon registrado nesta sessão',
            icone: Icons.login_rounded,
          ),
        for (final x in l)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.login_rounded),
            title: Text('${x.nome} · ${x.perfil}'),
            subtitle: Text('${_dh(x.em)} · ${x.email}'),
          ),
      ],
    );
  }
}

class _Fotos extends ConsumerWidget {
  const _Fotos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(usuarioGestaoProvider);
    final fotos = ref.watch(sistemaProvider).fotos;
    final usuarios = [
      (u.email, u.nome),
      if (u.email != emailSecretariaDemo)
        (emailSecretariaDemo, usuarioDemoGestao.nome),
      if (u.email != emailSupervisaoDemo)
        (emailSupervisaoDemo, usuarioSupervisaoDemo.nome),
      for (final p in ref.watch(professoresRedeProvider).take(6))
        (emailProfessorDemo(p.id), p.nome),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final (email, nome) in usuarios)
          SizedBox(
            width: 170,
            child: CardGestao(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: CorGestao.primarySoft,
                    backgroundImage: fotos[email] == null
                        ? null
                        : MemoryImage(fotos[email]!),
                    child: fotos[email] == null
                        ? Text(nome.isEmpty ? '?' : nome[0])
                        : null,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    nome,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final fs = await FilePicker.pickFiles(
                        type: FileType.image,
                        dialogTitle: 'Foto do usuário',
                      );
                      if (fs.isEmpty) return;
                      ref
                          .read(sistemaProvider.notifier)
                          .foto(email, await fs.first.readAsBytes());
                    },
                    child: const Text('Enviar foto'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Carteirinhas extends ConsumerStatefulWidget {
  const _Carteirinhas();

  @override
  ConsumerState<_Carteirinhas> createState() => _CarteirinhasState();
}

class _CarteirinhasState extends ConsumerState<_Carteirinhas> {
  String _escola = 'esc-01';
  String? _achado;

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasRedeProvider);
    final alunos = [
      for (final a in ref.watch(alunosRedeProvider))
        if (a.escolaId == _escola) a,
    ];
    final servidores = [
      for (final s in ref.watch(frequenciaProvider).servidores)
        if (s.escolaId == _escola) s,
    ];
    final turmas = ref.watch(turmasRedeProvider);
    final nomeEscola = escolaPorId(escolas, _escola)?.nome ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 300,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _escola,
                decoration: const InputDecoration(labelText: 'Unidade'),
                items: [
                  for (final x in escolas)
                    DropdownMenuItem(
                      value: x.id,
                      child: Text(x.nome, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _escola = v ?? _escola),
              ),
            ),
            FilledButton.icon(
              onPressed: alunos.isEmpty
                  ? null
                  : () => carteirinhasPdf(
                      'Carteirinhas de alunos — $nomeEscola',
                      [
                        for (final a in alunos)
                          (
                            a.nome,
                            '${turmas.where((t) => t.id == a.turmaId).firstOrNull?.nome ?? ''} · $nomeEscola',
                            a.ra.isEmpty ? a.matricula : a.ra,
                          ),
                      ],
                    ),
              icon: const Icon(Icons.badge_outlined, size: 18),
              label: Text('Alunos (${alunos.length})'),
            ),
            FilledButton.tonalIcon(
              onPressed: servidores.isEmpty
                  ? null
                  : () =>
                        carteirinhasPdf('Crachás de servidores — $nomeEscola', [
                          for (final s in servidores)
                            (s.nome, '${s.cargo} · $nomeEscola', s.matricula),
                        ]),
              icon: const Icon(Icons.badge_rounded, size: 18),
              label: Text('Servidores (${servidores.length})'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CardGestao(
          titulo: 'Leitor de código de barras ou QR',
          subtitulo: 'Leitores USB e de celular funcionam como teclado: leia a carteirinha aqui',
          icone: Icons.barcode_reader,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Código lido',
                  prefixIcon: Icon(Icons.qr_code_scanner_rounded),
                ),
                onSubmitted: (v) {
                  final c = v.trim();
                  final a = ref
                      .read(alunosRedeProvider)
                      .where((a) => a.matricula == c || a.ra == c)
                      .firstOrNull;
                  final s = ref
                      .read(frequenciaProvider)
                      .servidores
                      .where((s) => s.matricula == c)
                      .firstOrNull;
                  setState(
                    () => _achado = a != null
                        ? 'Aluno: ${a.nome}'
                        : s != null
                        ? 'Servidor: ${s.nome} (${s.cargo})'
                        : 'Código não encontrado',
                  );
                  if (a != null) context.go('/alunos/${a.id}');
                },
              ),
              if (_achado != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_achado!),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Mapa extends ConsumerStatefulWidget {
  const _Mapa();

  @override
  ConsumerState<_Mapa> createState() => _MapaState();
}

class _MapaState extends ConsumerState<_Mapa> {
  var _unidades = true;
  var _busca = '';
  String? _alunoId;
  var _modo = ModoRota.pe;
  Rota? _rota;
  var _carregando = false;

  Future<void> _tracar(AlunoEscolar a, (double, double) casa) async {
    final escola = coordenadasEscolas[a.escolaId];
    setState(() {
      _alunoId = a.id;
      _rota = null;
      _carregando = escola != null;
    });
    if (escola == null) return;
    final r = await ref.read(buscarRotaProvider)(casa, escola, _modo);
    if (mounted && _alunoId == a.id) {
      setState(() {
        _rota = r;
        _carregando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final escolasRede = ref.watch(escolasRedeProvider);
    final escolas = [
      for (final e in escolasRede)
        if (coordenadasEscolas.containsKey(e.id)) e,
    ];
    final todos = [
      for (final a in ref.watch(alunosRedeProvider))
        if (coordenadasRuas[a.endereco.split(',').first.trim()] case final c?)
          (a, c),
    ];
    final q = _busca.toLowerCase();
    final alunos = [
      for (final (a, c) in todos)
        if (q.isEmpty ||
            a.nome.toLowerCase().contains(q) ||
            a.endereco.toLowerCase().contains(q))
          (a, c),
    ];
    final sel = todos.where((x) => x.$1.id == _alunoId).firstOrNull;
    final proximas = sel == null
        ? const <(EscolaMunicipal, double)>[]
        : escolasMaisProximas(sel.$2, escolasRede);
    final maisProxima = proximas.firstOrNull?.$1.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar aluno, rua ou bairro',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _busca = v),
              ),
            ),
            FilterChip(
              label: const Text('Mostrar unidades'),
              selected: _unidades,
              onSelected: (v) => setState(() => _unidades = v),
            ),
            SegmentedButton<ModoRota>(
              segments: [
                for (final m in ModoRota.values)
                  ButtonSegment(value: m, label: Text(m.rotulo)),
              ],
              selected: {_modo},
              onSelectionChanged: (v) {
                setState(() => _modo = v.first);
                if (sel != null) _tracar(sel.$1, sel.$2);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${escolas.length} unidades com coordenada (OpenStreetMap) · ${alunos.length} alunos pela rua do endereço',
          style: const TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 480,
            child: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(-21.2556, -50.6450),
                initialZoom: 14,
              ),
              children: [
                if (ref.watch(mostrarTilesProvider))
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'app.educain.gestao',
                  ),
                if (_rota != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [
                          for (final (la, lo) in _rota!.pontos) LatLng(la, lo),
                        ],
                        strokeWidth: 4,
                        color: CorGestao.primary,
                        pattern: _rota!.estimada
                            ? StrokePattern.dashed(segments: const [8, 6])
                            : const StrokePattern.solid(),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    if (_unidades)
                      for (final e in escolas)
                        Marker(
                          point: LatLng(
                            coordenadasEscolas[e.id]!.$1,
                            coordenadasEscolas[e.id]!.$2,
                          ),
                          width: 36,
                          height: 36,
                          child: Tooltip(
                            message: e.nome,
                            child: Icon(
                              Icons.school_rounded,
                              color: e.id == maisProxima
                                  ? CorGestao.success
                                  : CorGestao.primary,
                              size: 32,
                            ),
                          ),
                        ),
                    for (final (i, (a, c)) in alunos.indexed)
                      Marker(
                        // pequeno deslocamento para alunos da mesma rua não se sobreporem
                        point: LatLng(
                          c.$1 + (i % 5) * .00018,
                          c.$2 + (i % 7) * .00018,
                        ),
                        width: 22,
                        height: 22,
                        child: Tooltip(
                          message:
                              '${a.nome} · ${a.sexo.isEmpty ? '—' : a.sexo}\n${a.endereco}',
                          child: GestureDetector(
                            onTap: () => _tracar(a, c),
                            child: Icon(
                              Icons.person_pin_circle_rounded,
                              color: a.id == _alunoId
                                  ? CorGestao.danger
                                  : CorGestao.laranja,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _Legenda(
              Icons.school_rounded,
              CorGestao.primary,
              'Unidade escolar',
            ),
            _Legenda(
              Icons.school_rounded,
              CorGestao.success,
              'Unidade mais próxima do aluno selecionado',
            ),
            _Legenda(
              Icons.person_pin_circle_rounded,
              CorGestao.laranja,
              'Aluno (centro da rua)',
            ),
            _Legenda(
              Icons.person_pin_circle_rounded,
              CorGestao.danger,
              'Aluno selecionado',
            ),
            _Legenda(
              Icons.timeline_rounded,
              CorGestao.primary,
              'Percurso até a escola (tracejado: estimativa)',
            ),
          ],
        ),
        if (sel != null) ...[
          const SizedBox(height: 10),
          CardGestao(
            titulo: sel.$1.nome,
            subtitulo:
                '${sel.$1.endereco} → ${escolaPorId(escolasRede, sel.$1.escolaId)?.nome ?? ''}',
            icone: Icons.directions_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_carregando)
                  const Text('Calculando a rota…')
                else if (_rota != null)
                  Text(
                    '${_modo.rotulo}: ${fmtDec(_rota!.km, 2)} km · cerca de ${_rota!.minutos.round()} min${_rota!.estimada ? ' (estimativa pela linha reta; roteador indisponível)' : ' (rota pelo OpenStreetMap)'}',
                  ),
                if (proximas.isNotEmpty)
                  Text(
                    'Unidade mais próxima da residência: ${proximas.first.$1.nome} (${fmtDec(proximas.first.$2, 2)} km em linha reta)',
                  ),
                const SizedBox(height: 6),
                OutlinedButton(
                  onPressed: () => exportarTabela(
                    'Escolas mais próximas — ${sel.$1.endereco}',
                    const ['Ordem', 'Unidade', 'Distância (km)'],
                    [
                      for (final (k, (e, d)) in proximas.indexed)
                        ['${k + 1}º', e.nome, fmtDec(d, 2)],
                    ],
                    excel: true,
                    unidade: 'Geolocalização',
                  ),
                  child: const Text('Escolas mais próximas (Excel)'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        const Text(
          'Toque num aluno para ver a rota até a escola. A posição do aluno é o centro da rua (ou a geolocalização do prontuário); o mapa não mostra o número da casa.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
      ],
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda(this.icone, this.cor, this.texto);
  final IconData icone;
  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icone, color: cor, size: 18),
      const SizedBox(width: 4),
      Flexible(child: Text(texto, style: const TextStyle(fontSize: 12))),
    ],
  );
}

class _Email extends ConsumerStatefulWidget {
  const _Email();

  @override
  ConsumerState<_Email> createState() => _EmailState();
}

class _EmailState extends ConsumerState<_Email> {
  final _grupos = <String>{};
  final _assunto = TextEditingController(), _texto = TextEditingController();
  final _anexos = <(String, Uint8List)>[];

  @override
  void dispose() {
    _assunto.dispose();
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasRedeProvider);
    final profs = ref.watch(professoresRedeProvider);
    final grupos = {
      'Secretarias escolares': [for (final e in escolas) emailEscolaDemo(e.id)],
      'Coordenações': [for (final e in escolas) emailCoordenacaoDemo(e.id)],
      'Professores': [
        for (final p in profs)
          if (p.email.isNotEmpty) p.email,
      ],
      'Supervisão': [emailSupervisaoDemo],
    };
    final enviados = ref.watch(sistemaProvider).emails.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardGestao(
          titulo: 'Nova mensagem',
          icone: Icons.edit_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final MapEntry(key: g, value: l) in grupos.entries)
                    FilterChip(
                      label: Text('$g (${l.length})'),
                      selected: _grupos.contains(g),
                      onSelected: (v) => setState(
                        () => v ? _grupos.add(g) : _grupos.remove(g),
                      ),
                    ),
                ],
              ),
              TextField(
                controller: _assunto,
                decoration: const InputDecoration(labelText: 'Assunto *'),
              ),
              TextField(
                controller: _texto,
                maxLines: 5,
                minLines: 2,
                decoration: const InputDecoration(labelText: 'Mensagem'),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, (n, _)) in _anexos.indexed)
                    InputChip(
                      label: Text(n),
                      onDeleted: () => setState(() => _anexos.removeAt(i)),
                    ),
                  TextButton.icon(
                    onPressed: () async {
                      final fs = await FilePicker.pickFiles(
                        dialogTitle: 'Anexo',
                      );
                      if (fs.isEmpty) return;
                      final b = await fs.first.readAsBytes();
                      setState(() => _anexos.add((fs.first.name, b)));
                    },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: const Text('Anexar'),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () {
                    final para = [for (final g in _grupos) ...grupos[g]!];
                    final r = ref.read(sistemaProvider.notifier).enviarEmail(
                      para,
                      _assunto.text,
                      _texto.text,
                      [..._anexos],
                      ref.read(usuarioGestaoProvider).nome,
                    );
                    _avisar(
                      context,
                      r ?? 'Mensagem enviada para ${para.length} endereço(s)',
                    );
                    if (r == null) {
                      setState(() {
                        _anexos.clear();
                        _grupos.clear();
                      });
                      _assunto.clear();
                      _texto.clear();
                    }
                  },
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Enviar'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'O disparo real usa o servidor de e-mail da Prefeitura; aqui fica a caixa de saída.',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
        for (final m in enviados)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mark_email_read_outlined),
            title: Text(m.assunto),
            subtitle: Text(
              '${_dh(m.em)} · ${m.para.length} destinatário(s) · ${m.anexos.length} anexo(s) · ${m.de}',
            ),
          ),
      ],
    );
  }
}

class _Documentos extends ConsumerWidget {
  const _Documentos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(sistemaProvider).documentos.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Todo PDF de documento ou relatório sai com QR Code de validação.',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/validar-documento'),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Página pública de validação'),
          ),
        ),
        if (l.isEmpty)
          const VazioGestao(
            titulo: 'Nenhum documento emitido nesta sessão',
            icone: Icons.verified_outlined,
          ),
        for (final d in l)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${d.codigo} · ${d.titulo}'),
            subtitle: Text(
              '${_dh(d.emitidoEm)} · ${d.emissor}${d.alvo.isEmpty ? '' : ' · ${d.alvo}'}',
            ),
          ),
      ],
    );
  }
}

/// Validação pública do documento pelo QR Code (17).
class ValidarDocumentoScreen extends ConsumerStatefulWidget {
  const ValidarDocumentoScreen({super.key, this.codigo});
  final String? codigo;

  @override
  ConsumerState<ValidarDocumentoScreen> createState() => _ValidarState();
}

class _ValidarState extends ConsumerState<ValidarDocumentoScreen> {
  late final _c = TextEditingController(text: widget.codigo);
  late String? _busca = widget.codigo;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = _busca == null
        ? null
        : ref.watch(sistemaProvider.notifier).validar(_busca!);
    return Scaffold(
      backgroundColor: CorGestao.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Validação de documento',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                Text(
                  orgaoEducacao,
                  style: const TextStyle(color: CorGestao.textSecondary),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _c,
                  decoration: const InputDecoration(
                    labelText: 'Código de validação',
                  ),
                  onSubmitted: (v) => setState(() => _busca = v),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: () => setState(() => _busca = _c.text),
                    child: const Text('Validar'),
                  ),
                ),
                const SizedBox(height: 16),
                if (_busca != null)
                  d == null
                      ? const CardGestao(
                          titulo: 'Documento não encontrado',
                          icone: Icons.gpp_bad_outlined,
                          corIcone: CorGestao.danger,
                          child: Text(
                            'Confira o código. Documentos emitidos fora deste ambiente precisam do banco de dados da rede.',
                          ),
                        )
                      : CardGestao(
                          titulo: 'Documento autêntico',
                          icone: Icons.verified_rounded,
                          corIcone: CorGestao.success,
                          child: Text(
                            '${d.titulo}${d.alvo.isEmpty ? '' : '\n${d.alvo}'}\nEmitido em ${_dh(d.emitidoEm)} por ${d.emissor}\nCódigo ${d.codigo}',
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
