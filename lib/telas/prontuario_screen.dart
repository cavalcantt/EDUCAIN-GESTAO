import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/indicacoes_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/prontuario_gestao.dart';
import '../dados/rotas_gestao.dart';
import '../exportar/baixar.dart';
import '../exportar/navegador.dart';
import '../exportar/pdf_documento.dart';
import '../formato.dart';
import '../widgets_gestao.dart';
import 'mapa_espera_screen.dart' show mostrarTilesProvider;

const orgaoEducacao =
    'Prefeitura Municipal de Guararapes — Departamento Municipal de Educação';

/// Componentes curriculares da BNCC (pra dispensa de disciplina).
const componentesBncc = [
  'Língua Portuguesa',
  'Matemática',
  'Ciências',
  'História',
  'Geografia',
  'Arte',
  'Educação Física',
  'Língua Inglesa',
  'Ensino Religioso',
];

/// Escolhe arquivos do aparelho (trocável nos testes).
final escolherArquivosProntuarioProvider =
    Provider<Future<List<(String, Uint8List)>> Function()>(
      (ref) => () async {
        final fs = await FilePicker.pickFiles(
          dialogTitle: 'Documentos do aluno',
          type: FileType.custom,
          allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        );
        return [for (final f in fs) (f.name, await f.readAsBytes())];
      },
    );

/// Foto pela câmera/webcam ou da galeria (trocável nos testes).
final escolherFotoProvider =
    Provider<Future<Uint8List?> Function({required bool camera})>(
      (ref) => ({required bool camera}) async {
        // no navegador do computador o seletor não abre a webcam: usa
        // getUserMedia direto
        if (camera && kIsWeb) return fotoWebcam();
        final f = await ImagePicker().pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          preferredCameraDevice: CameraDevice.front,
          maxWidth: 800,
        );
        return f?.readAsBytes();
      },
    );

void _avisar(BuildContext context, String t) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t)));

String _id(String p) => '$p-${DateTime.now().microsecondsSinceEpoch}';

class ProntuarioScreen extends ConsumerWidget {
  const ProntuarioScreen({super.key, required this.alunoId, this.aba});
  final String alunoId;
  final String? aba;

  static const abas = [
    ('ficha', 'Ficha complementar', Icons.badge_outlined),
    ('contatos', 'Contatos', Icons.call_outlined),
    ('familia', 'Família extensa', Icons.family_restroom_rounded),
    ('foto', 'Foto', Icons.photo_camera_outlined),
    ('declaracoes', 'Declarações', Icons.description_outlined),
    ('documentos', 'Documentos escolares', Icons.fact_check_outlined),
    ('digital', 'Prontuário digital', Icons.folder_open_rounded),
    ('uniforme', 'Uniforme', Icons.checkroom_rounded),
    ('dispensas', 'Dispensa de disciplina', Icons.do_not_disturb_on_outlined),
    ('adicionais', 'Informações adicionais', Icons.devices_other_rounded),
    ('portal', 'Portal dos pais', Icons.key_rounded),
    ('complementares', 'Atendimentos complementares', Icons.add_task_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = alunoPorId(ref.watch(alunosProvider), alunoId);
    if (a == null) {
      return const PaginaGestao(
        titulo: 'Aluno não encontrado',
        voltar: true,
        children: [VazioGestao(titulo: 'Não achamos esse aluno')],
      );
    }
    final atual = abas.indexWhere((x) => x.$1 == aba).clamp(0, abas.length - 1);
    final escola = escolaPorId(ref.watch(escolasProvider), a.escolaId);
    final corpo = switch (abas[atual].$1) {
      'contatos' => _Contatos(a: a),
      'familia' => _Familia(a: a),
      'foto' => _Foto(a: a),
      'declaracoes' => _Declaracoes(a: a, escola: escola?.nome ?? ''),
      'documentos' => _Documentos(a: a),
      'digital' => _Digital(a: a),
      'uniforme' => _Uniforme(a: a),
      'dispensas' => _Dispensas(a: a),
      'adicionais' => _Adicionais(a: a),
      'portal' => _Portal(a: a),
      'complementares' => _Complementares(a: a),
      _ => _Ficha(a: a),
    };
    return PaginaGestao(
      titulo: 'Prontuário',
      subtitulo: '${a.nome} · ${escola?.nome ?? ''}',
      voltar: true,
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
                    onSelected: (_) => context.replace(
                      '/alunos/${a.id}/prontuario?aba=${x.$1}',
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        corpo,
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Atalho: lê e grava o prontuário do aluno.
mixin _Pront on ConsumerWidget {
  AlunoEscolar get a;
  ProntuarioAluno p(WidgetRef ref) => ref.watch(prontuarioProvider(a.id));
  void mudar(WidgetRef ref, ProntuarioAluno Function(ProntuarioAluno) f) =>
      ref.read(prontuariosProvider.notifier).mudar(a.id, f);
}

/// Campo que grava ao digitar.
class _Campo extends StatelessWidget {
  const _Campo(
    this.rotulo,
    this.valor,
    this.salvar, {
    this.largura = 280,
    this.dica,
    this.teclado,
    this.linhas = 1,
  });
  final String rotulo;
  final String valor;
  final ValueChanged<String> salvar;
  final double largura;
  final String? dica;
  final TextInputType? teclado;
  final int linhas;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: largura,
    child: TextFormField(
      initialValue: valor,
      keyboardType: teclado,
      minLines: linhas,
      maxLines: linhas == 1 ? 1 : linhas + 3,
      decoration: InputDecoration(labelText: rotulo, hintText: dica),
      onChanged: salvar,
    ),
  );
}

class _Grade extends StatelessWidget {
  const _Grade(this.titulo, this.campos, {this.subtitulo});
  final String titulo;
  final String? subtitulo;
  final List<Widget> campos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: CardGestao(
      titulo: titulo,
      subtitulo: subtitulo,
      child: Wrap(spacing: 12, runSpacing: 12, children: campos),
    ),
  );
}

DateTime? _data(String s) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(s.trim());
  return m == null
      ? null
      : DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
}

// ── ficha complementar (item 451) ────────────────────────────────────────

class _Ficha extends ConsumerWidget with _Pront {
  const _Ficha({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    final u = ref.watch(usuarioGestaoProvider);
    final sigiloso = ref.watch(sigilososProvider).contains(a.id);
    final c = p.certidao;
    final outros = [
      for (final x in ref.watch(alunosProvider))
        if (x.id != a.id) x,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grade('Registros', [
          SizedBox(
            width: 280,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'RA (SED)'),
              child: Text(
                a.ra.isEmpty
                    ? 'Sem RA — preencher pela certidão'
                    : '${a.ra}-${p.raDigito.isEmpty ? '?' : p.raDigito}/${p.raUf}',
              ),
            ),
          ),
          _Campo(
            'Dígito do RA',
            p.raDigito,
            (v) => mudar(ref, (x) => x.copiar(raDigito: v)),
            largura: 120,
          ),
          _Campo(
            'UF do RA',
            p.raUf,
            (v) => mudar(ref, (x) => x.copiar(raUf: v.toUpperCase())),
            largura: 100,
          ),
          _Campo(
            'Código INEP do aluno',
            p.codigoInep,
            (v) => mudar(ref, (x) => x.copiar(codigoInep: soDigitos(v))),
            dica: '12 dígitos',
            teclado: TextInputType.number,
          ),
          _Campo(
            'Dígito do RG',
            p.rgDigito,
            (v) => mudar(ref, (x) => x.copiar(rgDigito: v)),
            largura: 120,
          ),
          _Campo(
            'UF do RG',
            p.rgUf,
            (v) => mudar(ref, (x) => x.copiar(rgUf: v.toUpperCase())),
            largura: 100,
          ),
          _Campo(
            'Órgão emissor',
            p.rgOrgao,
            (v) => mudar(ref, (x) => x.copiar(rgOrgao: v)),
            largura: 150,
          ),
          _Campo(
            'Emissão do RG',
            p.rgEmissao == null ? '' : fmtData(p.rgEmissao!),
            (v) {
              final d = _data(v);
              if (d != null) mudar(ref, (x) => x.copiar(rgEmissao: d));
            },
            dica: 'dd/mm/aaaa',
            largura: 170,
          ),
        ]),
        _Grade(
          'Certidão de nascimento',
          subtitulo: 'Modelo novo (desde 2010) ou antigo',
          [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('A partir de 2010')),
                ButtonSegment(value: false, label: Text('Anterior a 2010')),
              ],
              selected: {c.modeloNovo},
              onSelectionChanged: (s) => mudar(
                ref,
                (x) => x.copiar(certidao: _cert(c, modeloNovo: s.first)),
              ),
            ),
            if (c.modeloNovo)
              _Campo(
                'Matrícula (32 dígitos)',
                c.matricula,
                (v) => mudar(
                  ref,
                  (x) => x.copiar(certidao: _cert(c, matricula: soDigitos(v))),
                ),
                largura: 420,
                teclado: TextInputType.number,
              )
            else ...[
              _Campo(
                'Livro',
                c.livro,
                (v) =>
                    mudar(ref, (x) => x.copiar(certidao: _cert(c, livro: v))),
                largura: 120,
              ),
              _Campo(
                'Folha',
                c.folha,
                (v) =>
                    mudar(ref, (x) => x.copiar(certidao: _cert(c, folha: v))),
                largura: 120,
              ),
              _Campo(
                'Número (termo)',
                c.termo,
                (v) =>
                    mudar(ref, (x) => x.copiar(certidao: _cert(c, termo: v))),
                largura: 160,
              ),
              _Campo(
                'Comarca/UF',
                c.comarca,
                (v) =>
                    mudar(ref, (x) => x.copiar(certidao: _cert(c, comarca: v))),
              ),
              _Campo(
                'Distrito',
                c.distrito,
                (v) => mudar(
                  ref,
                  (x) => x.copiar(certidao: _cert(c, distrito: v)),
                ),
              ),
            ],
            _Campo(
              'Município de nascimento',
              c.municipio,
              (v) =>
                  mudar(ref, (x) => x.copiar(certidao: _cert(c, municipio: v))),
            ),
            _Campo(
              'UF',
              c.uf,
              (v) => mudar(
                ref,
                (x) => x.copiar(certidao: _cert(c, uf: v.toUpperCase())),
              ),
              largura: 100,
            ),
            _Campo(
              'Data de emissão',
              c.emissao == null ? '' : fmtData(c.emissao!),
              (v) {
                final d = _data(v);
                if (d != null) {
                  mudar(ref, (x) => x.copiar(certidao: _cert(c, emissao: d)));
                }
              },
              dica: 'dd/mm/aaaa',
              largura: 170,
            ),
            if (c.modeloNovo &&
                c.matricula.isNotEmpty &&
                !matriculaCertidaoValida(c.matricula))
              const EtiquetaGestao(
                'Matrícula precisa ter 32 dígitos',
                cor: CorGestao.danger,
              ),
          ],
        ),
        _Grade('Transporte e necessidades especiais', [
          SizedBox(
            width: 340,
            child: DropdownButtonFormField<TipoTransporte>(
              initialValue: p.transporte,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Transporte escolar',
              ),
              items: [
                for (final t in TipoTransporte.values)
                  DropdownMenuItem(value: t, child: Text(t.rotulo)),
              ],
              onChanged: (v) => mudar(
                ref,
                (x) => x.copiar(
                  transporte: v,
                  limparVeiculo: v == TipoTransporte.nenhum,
                ),
              ),
            ),
          ),
          if (p.transporte != TipoTransporte.nenhum)
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<VeiculoTransporte>(
                initialValue: p.veiculo,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Veículo'),
                items: [
                  for (final v in VeiculoTransporte.values)
                    DropdownMenuItem(value: v, child: Text(v.rotulo)),
                ],
                onChanged: (v) => mudar(ref, (x) => x.copiar(veiculo: v)),
              ),
            ),
          SizedBox(
            width: 300,
            child: DropdownButtonFormField<MobilidadeReduzida>(
              initialValue: p.mobilidade,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Mobilidade reduzida',
              ),
              items: [
                for (final m in MobilidadeReduzida.values)
                  DropdownMenuItem(value: m, child: Text(m.rotulo)),
              ],
              onChanged: (v) => mudar(ref, (x) => x.copiar(mobilidade: v)),
            ),
          ),
          SizedBox(
            width: 280,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Necessita de cuidador'),
              value: p.necessitaCuidador,
              onChanged: (v) =>
                  mudar(ref, (x) => x.copiar(necessitaCuidador: v)),
            ),
          ),
          if (a.deficiencias.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in a.deficiencias)
                  EtiquetaGestao(d.rotulo, cor: CorGestao.roxo),
              ],
            ),
        ]),
        _Grade('Endereço complementar', [
          _Campo(
            'Complemento',
            p.complemento,
            (v) => mudar(ref, (x) => x.copiar(complemento: v)),
          ),
          _Campo(
            'Cidade',
            p.cidade,
            (v) => mudar(ref, (x) => x.copiar(cidade: v)),
          ),
          _Campo(
            'UF',
            p.uf,
            (v) => mudar(ref, (x) => x.copiar(uf: v.toUpperCase())),
            largura: 100,
          ),
          EtiquetaGestao(
            p.temGeolocalizacao
                ? 'Geolocalização confirmada'
                : 'Sem geolocalização',
            cor: p.temGeolocalizacao ? CorGestao.success : CorGestao.warning,
            icone: Icons.place_rounded,
          ),
          _Campo('Latitude', p.latitude == null ? '' : '${p.latitude}', (v) {
            final d = double.tryParse(v.replaceAll(',', '.'));
            if (d != null) mudar(ref, (x) => x.copiar(latitude: d));
          }, largura: 160),
          _Campo('Longitude', p.longitude == null ? '' : '${p.longitude}', (v) {
            final d = double.tryParse(v.replaceAll(',', '.'));
            if (d != null) mudar(ref, (x) => x.copiar(longitude: d));
          }, largura: 160),
          OutlinedButton.icon(
            onPressed: () {
              final c = coordenadasRuas[a.endereco.split(',').first.trim()];
              if (c == null) {
                _avisar(context, 'Rua sem coordenada no mapa: informe à mão');
                return;
              }
              mudar(ref, (x) => x.copiar(latitude: c.$1, longitude: c.$2));
            },
            icon: const Icon(Icons.my_location_rounded, size: 18),
            label: const Text('Usar o centro da rua'),
          ),
          FilledButton.tonalIcon(
            onPressed: () => _trajeto(context, ref, a, p),
            icon: const Icon(Icons.directions_rounded, size: 18),
            label: const Text('Trajeto até a escola'),
          ),
        ]),
        _Grade('Situação socioeconômica', [
          _Campo(
            'CPF do responsável (Bolsa Escola)',
            p.bolsaCpfResponsavel,
            (v) => mudar(ref, (x) => x.copiar(bolsaCpfResponsavel: v)),
          ),
          _Campo(
            'Responsável (Bolsa Escola)',
            p.bolsaNomeResponsavel,
            (v) => mudar(ref, (x) => x.copiar(bolsaNomeResponsavel: v)),
          ),
          _Campo(
            'Solicitado em',
            p.bolsaSolicitadaEm == null ? '' : fmtData(p.bolsaSolicitadaEm!),
            (v) {
              final d = _data(v);
              if (d != null) mudar(ref, (x) => x.copiar(bolsaSolicitadaEm: d));
            },
            dica: 'dd/mm/aaaa',
            largura: 170,
          ),
          _Campo(
            'Adultos na casa',
            '${p.adultosNaCasa ?? ''}',
            (v) => mudar(ref, (x) => x.copiar(adultosNaCasa: int.tryParse(v))),
            largura: 150,
            teclado: TextInputType.number,
          ),
          _Campo(
            'Crianças na casa',
            '${p.criancasNaCasa ?? ''}',
            (v) => mudar(ref, (x) => x.copiar(criancasNaCasa: int.tryParse(v))),
            largura: 150,
            teclado: TextInputType.number,
          ),
          _Campo(
            'Renda familiar (R\$)',
            p.rendaFamiliar == null ? '' : p.rendaFamiliar!.toStringAsFixed(0),
            (v) => mudar(
              ref,
              (x) => x.copiar(
                rendaFamiliar: double.tryParse(v.replaceAll(',', '.')),
              ),
            ),
            largura: 180,
            teclado: TextInputType.number,
          ),
          _Campo(
            'Mora na cidade desde',
            '${p.moraNaCidadeDesde ?? ''}',
            (v) =>
                mudar(ref, (x) => x.copiar(moraNaCidadeDesde: int.tryParse(v))),
            largura: 170,
            teclado: TextInputType.number,
          ),
        ]),
        _Grade('Irmãos na rede', [
          for (final id in p.irmaos)
            if (alunoPorId(outros, id) case final i?)
              InputChip(
                label: Text(i.nome),
                onPressed: () => context.push('/alunos/${i.id}'),
                onDeleted: () => mudar(
                  ref,
                  (x) => x.copiar(irmaos: {...x.irmaos}..remove(id)),
                ),
              ),
          SizedBox(
            width: 320,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Vincular irmão'),
              items: [
                for (final o in outros)
                  if (!p.irmaos.contains(o.id))
                    DropdownMenuItem(
                      value: o.id,
                      child: Text(o.nome, overflow: TextOverflow.ellipsis),
                    ),
              ],
              onChanged: (v) {
                if (v == null) return;
                // vínculo nos dois sentidos
                mudar(ref, (x) => x.copiar(irmaos: {...x.irmaos, v}));
                ref
                    .read(prontuariosProvider.notifier)
                    .mudar(v, (x) => x.copiar(irmaos: {...x.irmaos, a.id}));
              },
            ),
          ),
        ]),
        if (u.secretarioEducacao)
          CardGestao(
            titulo: 'Dados sigilosos',
            subtitulo:
                'Só a administração da Secretaria marca. O aluno some das '
                'buscas e só aparece para a própria escola.',
            icone: Icons.lock_rounded,
            corIcone: CorGestao.danger,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Aluno com dados sigilosos'),
              value: sigiloso,
              onChanged: (v) =>
                  ref.read(sigilososProvider.notifier).marcar(a.id, v),
            ),
          )
        else if (sigiloso)
          const EtiquetaGestao(
            'Aluno com dados sigilosos',
            cor: CorGestao.danger,
            icone: Icons.lock_rounded,
          ),
      ],
    );
  }

  Certidao _cert(
    Certidao c, {
    bool? modeloNovo,
    String? matricula,
    String? municipio,
    String? uf,
    DateTime? emissao,
    String? livro,
    String? folha,
    String? termo,
    String? comarca,
    String? distrito,
  }) => Certidao(
    modeloNovo: modeloNovo ?? c.modeloNovo,
    matricula: matricula ?? c.matricula,
    municipio: municipio ?? c.municipio,
    uf: uf ?? c.uf,
    emissao: emissao ?? c.emissao,
    livro: livro ?? c.livro,
    folha: folha ?? c.folha,
    termo: termo ?? c.termo,
    comarca: comarca ?? c.comarca,
    distrito: distrito ?? c.distrito,
  );
}

// ── contatos (item 482) ──────────────────────────────────────────────────

class _Contatos extends ConsumerWidget with _Pront {
  const _Contatos({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grade('Telefones e e-mails', [
          _Campo(
            'Celular para SMS',
            p.sms,
            (v) => mudar(ref, (x) => x.copiar(sms: v)),
            dica: '(18) 99999-9999',
            teclado: TextInputType.phone,
          ),
          _Campo(
            'Telefone fixo',
            p.telefoneFixo,
            (v) => mudar(ref, (x) => x.copiar(telefoneFixo: v)),
            dica: '(18) 3606-0000',
            teclado: TextInputType.phone,
          ),
          _Campo(
            'Celular',
            p.celular,
            (v) => mudar(ref, (x) => x.copiar(celular: v)),
            teclado: TextInputType.phone,
          ),
          _Campo(
            'Telefone para recado',
            p.recado,
            (v) => mudar(ref, (x) => x.copiar(recado: v)),
          ),
          _Campo(
            'E-mail Google',
            p.emailGoogle,
            (v) => mudar(ref, (x) => x.copiar(emailGoogle: v)),
            teclado: TextInputType.emailAddress,
          ),
          _Campo(
            'E-mail Microsoft',
            p.emailMicrosoft,
            (v) => mudar(ref, (x) => x.copiar(emailMicrosoft: v)),
            teclado: TextInputType.emailAddress,
          ),
          _Campo(
            'E-mail alternativo',
            p.emailAlternativo,
            (v) => mudar(ref, (x) => x.copiar(emailAlternativo: v)),
            teclado: TextInputType.emailAddress,
          ),
          _Campo(
            'Observações',
            p.observacoesContato,
            (v) => mudar(ref, (x) => x.copiar(observacoesContato: v)),
            largura: 580,
            linhas: 2,
          ),
        ]),
        CardGestao(
          titulo: 'Mais contatos (${p.maisContatos.length})',
          acao: TextButton.icon(
            onPressed: () => _contato(context, ref, null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Adicionar'),
          ),
          child: p.maisContatos.isEmpty
              ? const Text(
                  'Nenhum contato extra.',
                  style: TextStyle(color: CorGestao.textSecondary),
                )
              : Column(
                  children: [
                    for (final c in p.maisContatos)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          c.whatsapp
                              ? Icons.chat_rounded
                              : Icons.person_rounded,
                          color: c.whatsapp ? CorGestao.success : null,
                        ),
                        title: Text(
                          '${c.nome}${c.parentesco.isEmpty ? '' : ' · ${c.parentesco}'}',
                        ),
                        subtitle: Text(
                          [
                            c.telefone,
                            c.email,
                          ].where((x) => x.isNotEmpty).join(' · '),
                        ),
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: 'Editar',
                              onPressed: () => _contato(context, ref, c),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Excluir',
                              onPressed: () => mudar(
                                ref,
                                (x) => x.copiar(
                                  maisContatos: [
                                    for (final y in x.maisContatos)
                                      if (y.id != c.id) y,
                                  ],
                                ),
                              ),
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _contato(
    BuildContext context,
    WidgetRef ref,
    ContatoExtra? c,
  ) async {
    final nome = TextEditingController(text: c?.nome);
    final par = TextEditingController(text: c?.parentesco);
    final tel = TextEditingController(text: c?.telefone);
    final mail = TextEditingController(text: c?.email);
    var zap = c?.whatsapp ?? false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(c == null ? 'Novo contato' : 'Editar contato'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: par,
                  decoration: const InputDecoration(labelText: 'Parentesco'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tel,
                  decoration: const InputDecoration(labelText: 'Telefone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: mail,
                  decoration: const InputDecoration(labelText: 'E-mail'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tem WhatsApp'),
                  value: zap,
                  onChanged: (v) => set(() => zap = v),
                ),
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
                if (nome.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final novo = ContatoExtra(
      id: c?.id ?? _id('ct'),
      nome: nome.text.trim(),
      parentesco: par.text.trim(),
      telefone: tel.text.trim(),
      email: mail.text.trim(),
      whatsapp: zap,
    );
    mudar(
      ref,
      (x) => x.copiar(
        maisContatos: c == null
            ? [...x.maisContatos, novo]
            : [for (final y in x.maisContatos) y.id == c.id ? novo : y],
      ),
    );
  }
}

// ── família extensa (item 486) ───────────────────────────────────────────

class _Familia extends ConsumerWidget with _Pront {
  const _Familia({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    return CardGestao(
      titulo: 'Família extensa',
      subtitulo:
          'Outros familiares além do responsável principal (${a.responsavelNome})',
      acao: TextButton.icon(
        onPressed: () => _membro(context, ref),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Incluir'),
      ),
      child: p.familiaExtensa.isEmpty
          ? const Text(
              'Ninguém cadastrado.',
              style: TextStyle(color: CorGestao.textSecondary),
            )
          : Column(
              children: [
                for (final m in p.familiaExtensa)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarIniciais(
                      m.nome.split(' ').first[0],
                      raio: 18,
                    ),
                    title: Text('${m.nome} · ${m.parentesco}'),
                    subtitle: Text(
                      [
                        if (m.telefone.isNotEmpty) m.telefone,
                        if (m.guardaLegal) 'Tem guarda legal',
                        if (m.observacao.isNotEmpty) m.observacao,
                      ].join(' · '),
                    ),
                    trailing: IconButton(
                      tooltip: 'Excluir',
                      onPressed: () => mudar(
                        ref,
                        (x) => x.copiar(
                          familiaExtensa: [
                            for (final y in x.familiaExtensa)
                              if (y.id != m.id) y,
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _membro(BuildContext context, WidgetRef ref) async {
    final nome = TextEditingController();
    final par = TextEditingController();
    final tel = TextEditingController();
    final obs = TextEditingController();
    var guarda = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Familiar'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: par,
                  decoration: const InputDecoration(labelText: 'Parentesco *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tel,
                  decoration: const InputDecoration(labelText: 'Contato'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: obs,
                  decoration: const InputDecoration(labelText: 'Observação'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tem a guarda legal'),
                  value: guarda,
                  onChanged: (v) => set(() => guarda = v),
                ),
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
                if (nome.text.trim().isNotEmpty && par.text.trim().isNotEmpty) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Incluir'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    mudar(
      ref,
      (x) => x.copiar(
        familiaExtensa: [
          ...x.familiaExtensa,
          MembroFamilia(
            id: _id('fx'),
            nome: nome.text.trim(),
            parentesco: par.text.trim(),
            telefone: tel.text.trim(),
            guardaLegal: guarda,
            observacao: obs.text.trim(),
          ),
        ],
      ),
    );
  }
}

// ── foto (item 483) ──────────────────────────────────────────────────────

class _Foto extends ConsumerWidget with _Pront {
  const _Foto({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    Future<void> pegar(bool camera) async {
      final b = await ref.read(escolherFotoProvider)(camera: camera);
      if (b == null) return;
      mudar(ref, (x) => x.copiar(foto: b, fotoGiro: 0));
      if (context.mounted) _avisar(context, 'Foto salva');
    }

    return CardGestao(
      titulo: 'Foto do aluno',
      subtitulo: 'Usada na carteirinha, no diário e na identificação na saída',
      child: Wrap(
        spacing: 20,
        runSpacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            width: 180,
            height: 220,
            decoration: BoxDecoration(
              color: CorGestao.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            child: p.foto == null
                ? Center(child: AvatarIniciais(a.iniciais, raio: 44))
                : RotatedBox(
                    quarterTurns: p.fotoGiro,
                    child: Image.memory(p.foto!, fit: BoxFit.cover),
                  ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FilledButton.icon(
                onPressed: () => pegar(false),
                icon: const Icon(Icons.upload_rounded),
                label: const Text('Escolher do computador'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => pegar(true),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Tirar foto (câmera/webcam)'),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.outlined(
                    tooltip: 'Girar para a esquerda',
                    onPressed: p.foto == null
                        ? null
                        : () => mudar(
                            ref,
                            (x) => x.copiar(fotoGiro: (x.fotoGiro + 3) % 4),
                          ),
                    icon: const Icon(Icons.rotate_left_rounded),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Girar para a direita',
                    onPressed: p.foto == null
                        ? null
                        : () => mudar(
                            ref,
                            (x) => x.copiar(fotoGiro: (x.fotoGiro + 1) % 4),
                          ),
                    icon: const Icon(Icons.rotate_right_rounded),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Excluir foto',
                    onPressed: p.foto == null
                        ? null
                        : () => mudar(ref, (x) => x.copiar(apagarFoto: true)),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
              if (!a.autorizaImagem) ...[
                const SizedBox(height: 10),
                const SizedBox(
                  width: 320,
                  child: Text(
                    'Sem autorização de uso de imagem: a foto fica só no '
                    'prontuário, não aparece em publicações (LGPD, art. 14).',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: CorGestao.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ── declarações (item 484) ───────────────────────────────────────────────

class _Declaracoes extends ConsumerWidget with _Pront {
  const _Declaracoes({required this.a, required this.escola});
  @override
  final AlunoEscolar a;
  final String escola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    final hoje = DateTime.now();
    Future<void> pdf(
      String titulo, {
      String texto = '',
      List<(String, String)> campos = const [],
      List<String> assinaturas = const ['Direção da unidade'],
    }) async {
      final b = await gerarPdfDocumento(
        orgao: orgaoEducacao,
        unidade: escola,
        titulo: titulo,
        texto: texto,
        campos: campos,
        assinaturas: assinaturas,
        emitidoEm: hoje,
      );
      baixarArquivo(
        b,
        '${titulo.toLowerCase().replaceAll(' ', '-')}-${a.id}.pdf',
        'application/pdf',
      );
    }

    final ficha = [
      ('Nome', a.nome),
      if (a.nomeSocial.isNotEmpty) ('Nome social', a.nomeSocial),
      ('Data de nascimento', a.dataNascimento),
      ('Sexo', a.sexo),
      ('Cor/raça', a.corRaca),
      ('RA', a.ra.isEmpty ? '' : '${a.ra}-${p.raDigito}/${p.raUf}'),
      ('Matrícula (RM)', a.matricula),
      ('CPF', a.cpf),
      ('Cartão SUS', a.cartaoSus),
      ('Mãe', a.nomeMae),
      ('Pai', a.nomePai),
      ('Responsável', '${a.responsavelNome} · ${a.responsavelContato}'),
      (
        'Endereço',
        [
          a.enderecoCompleto,
          p.complemento,
        ].where((x) => x.isNotEmpty).join(' · '),
      ),
      ('Transporte', p.transporte.rotulo),
    ];
    final tamanhos = {
      for (final u in p.uniformes.where((u) => u.ano == hoje.year))
        u.peca: u.tamanho,
    };

    Widget botao(String rotulo, IconData icone, VoidCallback onTap) => SizedBox(
      width: 280,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.all(14),
        ),
        onPressed: onTap,
        icon: Icon(icone),
        label: Text(rotulo),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grade('Declarações', [
          botao(
            'Atestado de matrícula',
            Icons.verified_rounded,
            () => pdf(
              'Atestado de matrícula',
              texto:
                  'Atestamos, para os devidos fins, que ${a.nome}, nascido(a) em ${a.dataNascimento}, '
                  'está regularmente matriculado(a) nesta unidade escolar no ano letivo de ${hoje.year}, '
                  'sob o registro de matrícula ${a.matricula}.',
            ),
          ),
          botao(
            'Declaração de escolaridade',
            Icons.school_rounded,
            () => context.push('/relatorios/declaracao?aluno=${a.id}'),
          ),
          botao(
            'Declaração de escolaridade (sem endereço)',
            Icons.location_off_outlined,
            () => pdf(
              'Declaração de escolaridade',
              texto:
                  'Declaramos que ${a.nome}, RA ${a.ra.isEmpty ? '—' : a.ra}, é aluno(a) desta unidade '
                  'escolar no ano letivo de ${hoje.year}.',
            ),
          ),
          botao(
            'Declaração para o próximo ano',
            Icons.event_repeat_rounded,
            () => pdf(
              'Declaração de vaga para o próximo ano letivo',
              texto:
                  'Declaramos que ${a.nome} tem vaga assegurada na rede municipal de ensino para o ano '
                  'letivo de ${hoje.year + 1}, condicionada à rematrícula no período definido pelo Departamento '
                  'Municipal de Educação.',
            ),
          ),
          botao(
            'Declaração de conclusão',
            Icons.workspace_premium_outlined,
            () => context.push('/relatorios/certificado?aluno=${a.id}'),
          ),
          botao(
            'Transferência',
            Icons.swap_horiz_rounded,
            () => context.push('/relatorios/transferencia?aluno=${a.id}'),
          ),
          botao(
            'Declaração de transporte',
            Icons.directions_bus_rounded,
            () => pdf(
              'Declaração de transporte escolar',
              texto:
                  'Declaramos que ${a.nome}, aluno(a) desta unidade, utiliza: ${p.transporte.rotulo}'
                  '${p.veiculo == null ? '' : ' (${p.veiculo!.rotulo})'}.',
            ),
          ),
        ]),
        _Grade('Fichas cadastrais', [
          botao(
            'Ficha cadastral completa',
            Icons.badge_rounded,
            () => pdf(
              'Ficha cadastral do aluno',
              campos: ficha,
              assinaturas: const ['Secretaria escolar', 'Responsável'],
            ),
          ),
          botao(
            'Ficha resumida',
            Icons.short_text_rounded,
            () => pdf(
              'Ficha cadastral resumida',
              campos: ficha.take(7).toList(),
              assinaturas: const ['Secretaria escolar'],
            ),
          ),
        ]),
        _Grade('Uniforme', [
          botao(
            'Comprovante de entrega',
            Icons.receipt_long_rounded,
            () => pdf(
              'Comprovante de entrega de uniforme',
              texto:
                  'Recebi os itens do uniforme escolar de ${a.nome} listados abaixo.',
              campos: [
                for (final u in p.uniformes.where((u) => u.ano == hoje.year))
                  (
                    u.peca,
                    '${u.quantidade} un. · tamanho ${u.tamanho} · ${fmtData(u.entregueEm)}',
                  ),
              ],
              assinaturas: const ['Responsável', 'Unidade escolar'],
            ),
          ),
          botao(
            'Comprovante em branco',
            Icons.receipt_outlined,
            () => pdf(
              'Comprovante de entrega de uniforme',
              texto: 'Aluno(a): ${a.nome}',
              campos: [for (final peca in pecasUniforme) (peca, '')],
              assinaturas: const ['Responsável', 'Unidade escolar'],
            ),
          ),
          botao(
            'Bilhete: tamanho do uniforme',
            Icons.straighten_rounded,
            () => pdf(
              'Bilhete — tamanho do uniforme',
              texto:
                  'Senhores responsáveis, informem o tamanho do uniforme de ${a.nome} e devolvam este '
                  'bilhete à escola.',
              campos: [
                for (final peca in pecasUniforme) (peca, tamanhos[peca] ?? ''),
              ],
              assinaturas: const ['Responsável'],
            ),
          ),
        ]),
      ],
    );
  }
}

// ── documentos escolares (item 488) ──────────────────────────────────────

class _Documentos extends ConsumerWidget {
  const _Documentos({required this.a});
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mats = [
      for (final m in ref.watch(matriculasProvider))
        if (m.alunoId == a.id) m,
    ]..sort((x, y) => y.anoLetivo.compareTo(x.anoLetivo));
    if (mats.isEmpty) {
      return const VazioGestao(
        titulo: 'Sem matrícula registrada',
        texto: 'Os documentos ficam ligados à matrícula.',
      );
    }
    final m = mats.first;
    final falta = m.faltando(comLaudo: a.deficiencias.isNotEmpty).toSet();
    return CardGestao(
      titulo: 'Documentos da matrícula ${m.numero} (${m.anoLetivo})',
      subtitulo: falta.isEmpty
          ? 'Tudo entregue'
          : '${falta.length} pendente(s)',
      child: Column(
        children: [
          for (final d in DocumentoMatricula.values)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(d.rotulo),
              subtitle: falta.contains(d)
                  ? const Text(
                      'Pendente',
                      style: TextStyle(color: CorGestao.danger),
                    )
                  : null,
              value: m.documentos.contains(d),
              onChanged: (v) => ref
                  .read(matriculasRedeProvider.notifier)
                  .conferirDocumentos(
                    m.id,
                    v == true
                        ? {...m.documentos, d}
                        : {
                            for (final x in m.documentos)
                              if (x != d) x,
                          },
                  ),
            ),
        ],
      ),
    );
  }
}

// ── prontuário digital (item 490) ────────────────────────────────────────

class _Digital extends ConsumerWidget with _Pront {
  const _Digital({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    final u = ref.watch(usuarioGestaoProvider);
    Future<void> salvar(List<(String, Uint8List)> arquivos) async {
      if (arquivos.isEmpty) return;
      mudar(
        ref,
        (x) => x.copiar(
          anexos: [
            ...x.anexos,
            for (final (nome, bytes) in arquivos)
              AnexoProntuario(
                id: _id('ax'),
                nome: nome,
                tamanho: bytes.length,
                bytes: bytes,
                enviadoEm: DateTime.now(),
                enviadoPor: u.nome,
              ),
          ],
        ),
      );
      if (context.mounted) {
        _avisar(
          context,
          arquivos.length == 1
              ? 'Documento enviado'
              : '${arquivos.length} documentos enviados',
        );
      }
    }

    Future<void> enviar() async =>
        salvar(await ref.read(escolherArquivosProntuarioProvider)());

    return CardGestao(
      titulo: 'Prontuário digital',
      subtitulo: 'PDF ou foto dos documentos do aluno',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ZonaSoltar(
            aoSoltar: salvar,
            child: InkWell(
              onTap: enviar,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: CorGestao.primary, width: 1.5),
                  color: CorGestao.primarySoft,
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.cloud_upload_rounded,
                      size: 36,
                      color: CorGestao.primary,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Arraste os arquivos para cá ou clique para escolher',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'PDF, JPG ou PNG',
                      style: TextStyle(color: CorGestao.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (p.anexos.isEmpty)
            const Text(
              'Nenhum documento digital.',
              style: TextStyle(color: CorGestao.textSecondary),
            )
          else
            for (final x in p.anexos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  x.nome.toLowerCase().endsWith('.pdf')
                      ? Icons.picture_as_pdf_rounded
                      : Icons.image_rounded,
                  color: CorGestao.primary,
                ),
                title: Text(x.nome),
                subtitle: Text(
                  '${(x.tamanho / 1024).ceil()} KB · ${x.enviadoPor} · ${fmtData(x.enviadoEm)}',
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Visualizar',
                      onPressed: x.bytes == null
                          ? null
                          : () => baixarArquivo(
                              x.bytes!,
                              x.nome,
                              x.nome.toLowerCase().endsWith('.pdf')
                                  ? 'application/pdf'
                                  : 'image/jpeg',
                            ),
                      icon: const Icon(Icons.visibility_outlined),
                    ),
                    IconButton(
                      tooltip: 'Excluir',
                      onPressed: () => mudar(
                        ref,
                        (y) => y.copiar(
                          anexos: [
                            for (final z in y.anexos)
                              if (z.id != x.id) z,
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

// ── uniforme (item 487) ──────────────────────────────────────────────────

class _Uniforme extends ConsumerWidget with _Pront {
  const _Uniforme({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    final anos = {for (final u in p.uniformes) u.ano}.toList()
      ..sort((x, y) => y.compareTo(x));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grade('Entrega do ano', [
          FilledButton.icon(
            onPressed: () => _entregar(context, ref),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Registrar entrega'),
          ),
          _Campo(
            'Número do calçado',
            p.calcado,
            (v) => mudar(ref, (x) => x.copiar(calcado: v)),
            largura: 180,
          ),
          SizedBox(
            width: 320,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Uniforme não informado'),
              value: p.uniformeNaoInformado,
              onChanged: (v) =>
                  mudar(ref, (x) => x.copiar(uniformeNaoInformado: v)),
            ),
          ),
          if (p.uniformeNaoInformado)
            _Campo(
              'Justificativa',
              p.justificativaUniforme,
              (v) => mudar(ref, (x) => x.copiar(justificativaUniforme: v)),
              largura: 580,
            ),
        ]),
        CardGestao(
          titulo: 'Histórico de uniformes',
          child: anos.isEmpty
              ? const Text(
                  'Nenhuma entrega registrada.',
                  style: TextStyle(color: CorGestao.textSecondary),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final ano in anos) ...[
                      Text(
                        '$ano',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      for (final u in p.uniformes.where((u) => u.ano == ano))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('${u.peca} · tamanho ${u.tamanho}'),
                          subtitle: Text(
                            '${u.quantidade} un. · entregue em ${fmtData(u.entregueEm)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Excluir',
                            onPressed: () => mudar(
                              ref,
                              (x) => x.copiar(
                                uniformes: [
                                  for (final y in x.uniformes)
                                    if (y.id != u.id) y,
                                ],
                              ),
                            ),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _entregar(BuildContext context, WidgetRef ref) async {
    var peca = pecasUniforme.first;
    var tamanho = '10';
    var qtd = 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Entrega de uniforme'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: peca,
                  decoration: const InputDecoration(labelText: 'Peça'),
                  items: [
                    for (final x in pecasUniforme)
                      DropdownMenuItem(value: x, child: Text(x)),
                  ],
                  onChanged: (v) => set(() => peca = v ?? peca),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: tamanho,
                  decoration: const InputDecoration(labelText: 'Tamanho'),
                  items: [
                    for (final x in tamanhosUniforme)
                      DropdownMenuItem(value: x, child: Text(x)),
                  ],
                  onChanged: (v) => set(() => tamanho = v ?? tamanho),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(child: Text('Quantidade')),
                    IconButton(
                      onPressed: qtd > 1 ? () => set(() => qtd--) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text(
                      '$qtd',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: () => set(() => qtd++),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final hoje = DateTime.now();
    mudar(
      ref,
      (x) => x.copiar(
        uniformeNaoInformado: false,
        uniformes: [
          ...x.uniformes,
          ItemUniforme(
            id: _id('un'),
            ano: hoje.year,
            peca: peca,
            tamanho: tamanho,
            quantidade: qtd,
            entregueEm: hoje,
          ),
        ],
      ),
    );
  }
}

// ── dispensa de disciplina (item 489) ────────────────────────────────────

class _Dispensas extends ConsumerWidget with _Pront {
  const _Dispensas({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    return CardGestao(
      titulo: 'Dispensas de disciplina',
      acao: TextButton.icon(
        onPressed: () => _nova(context, ref),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Nova dispensa'),
      ),
      child: p.dispensas.isEmpty
          ? const Text(
              'Nenhuma dispensa.',
              style: TextStyle(color: CorGestao.textSecondary),
            )
          : Column(
              children: [
                for (final d in p.dispensas)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.do_not_disturb_on_outlined,
                      color: CorGestao.warning,
                    ),
                    title: Text('${d.disciplina} — ${d.motivo}'),
                    subtitle: Text(
                      '${d.outrosMotivos.isEmpty ? '' : '${d.outrosMotivos} · '}registrada em ${fmtData(d.registradaEm)}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Excluir',
                      onPressed: () => mudar(
                        ref,
                        (x) => x.copiar(
                          dispensas: [
                            for (final y in x.dispensas)
                              if (y.id != d.id) y,
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    var disciplina = 'Educação Física';
    var motivo = motivosDispensa.first;
    final outros = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Dispensa de disciplina'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: disciplina,
                  decoration: const InputDecoration(labelText: 'Disciplina'),
                  items: [
                    for (final x in componentesBncc)
                      DropdownMenuItem(value: x, child: Text(x)),
                  ],
                  onChanged: (v) => set(() => disciplina = v ?? disciplina),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: motivo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Motivo'),
                  items: [
                    for (final x in motivosDispensa)
                      DropdownMenuItem(
                        value: x,
                        child: Text(x, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => motivo = v ?? motivo),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: outros,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Outros motivos / detalhes',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar dispensa'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    mudar(
      ref,
      (x) => x.copiar(
        dispensas: [
          ...x.dispensas,
          DispensaDisciplina(
            id: _id('dp'),
            disciplina: disciplina,
            motivo: motivo,
            outrosMotivos: outros.text.trim(),
            registradaEm: DateTime.now(),
          ),
        ],
      ),
    );
  }
}

// ── informações adicionais (item 491) ────────────────────────────────────

class _Adicionais extends ConsumerWidget with _Pront {
  const _Adicionais({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    return CardGestao(
      titulo: 'Acesso a recursos tecnológicos',
      subtitulo: 'Ajuda a Secretaria a planejar o apoio à educação digital',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Internet', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in AcessoInternet.values)
                ChoiceChip(
                  label: Text(i.rotulo),
                  selected: p.internet == i,
                  onSelected: (_) => mudar(ref, (x) => x.copiar(internet: i)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Dispositivos',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('Celular'),
                selected: p.temCelular,
                onSelected: (v) => mudar(ref, (x) => x.copiar(temCelular: v)),
              ),
              FilterChip(
                label: const Text('Computador'),
                selected: p.temComputador,
                onSelected: (v) =>
                    mudar(ref, (x) => x.copiar(temComputador: v)),
              ),
              FilterChip(
                label: const Text('Tablet'),
                selected: p.temTablet,
                onSelected: (v) => mudar(ref, (x) => x.copiar(temTablet: v)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── portal dos pais (item 485) ───────────────────────────────────────────

class _Portal extends ConsumerWidget with _Pront {
  const _Portal({required this.a});
  @override
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = this.p(ref);
    final temAcesso = p.portalUsuario.isNotEmpty;
    return CardGestao(
      titulo: 'Acesso do responsável ao app da família',
      icone: Icons.key_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (temAcesso) ...[
            Text('Usuário: ${p.portalUsuario}'),
            Text('E-mail: ${p.portalEmail}'),
            Text(
              p.portalUltimoAcesso == null
                  ? 'Nunca entrou'
                  : 'Último acesso: ${fmtData(p.portalUltimoAcesso!)}',
              style: const TextStyle(color: CorGestao.textSecondary),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Zerar acesso?'),
                    content: const Text(
                      'O responsável vai precisar se cadastrar de novo no app da família.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Zerar acesso'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  mudar(ref, (x) => x.copiar(zerarPortal: true));
                  if (context.mounted) _avisar(context, 'Acesso zerado');
                }
              },
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Zerar acesso'),
            ),
          ] else ...[
            const Text(
              'O responsável ainda não criou o acesso. O cadastro no app da família só é '
              'liberado para quem tem aluno matriculado.',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                final usuario = soDigitos(a.responsavelCpf).isNotEmpty
                    ? soDigitos(a.responsavelCpf)
                    : a.responsavelNome
                          .toLowerCase()
                          .split(' ')
                          .take(2)
                          .join('.');
                mudar(
                  ref,
                  (x) => x.copiar(
                    portalUsuario: usuario,
                    portalEmail: a.responsavelEmail,
                  ),
                );
                _avisar(context, 'Acesso liberado para ${a.responsavelNome}');
              },
              icon: const Icon(Icons.person_add_alt_rounded),
              label: const Text('Liberar acesso do responsável'),
            ),
          ],
        ],
      ),
    );
  }
}

// ── atendimentos complementares (item 478) ───────────────────────────────

class _Complementares extends ConsumerWidget {
  const _Complementares({required this.a});
  final AlunoEscolar a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = [
      for (final m in ref.watch(complementaresProvider))
        if (m.alunoId == a.id) m,
    ];
    final turma = turmaPorId(ref.watch(turmasRedeProvider), a.turmaId);
    return CardGestao(
      titulo: 'AEE, recuperação e atividades complementares',
      subtitulo: turma == null
          ? null
          : 'Turma regular: ${turma.nome} (${turma.turno}) — o complementar é em outro turno',
      acao: TextButton.icon(
        onPressed: () => _nova(context, ref),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Matricular'),
      ),
      child: lista.isEmpty
          ? const Text(
              'Nenhum atendimento complementar.',
              style: TextStyle(color: CorGestao.textSecondary),
            )
          : Column(
              children: [
                for (final m in lista)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.add_task_rounded,
                      color: CorGestao.roxo,
                    ),
                    title: Text(m.tipo.rotulo),
                    subtitle: Text(
                      '${m.turno} · ${m.descricao} · ${m.anoLetivo}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Cancelar',
                      onPressed: () => ref
                          .read(complementaresProvider.notifier)
                          .cancelar(m.id),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _nova(BuildContext context, WidgetRef ref) async {
    var tipo = TipoComplementar.aee;
    var turno = 'Tarde';
    final desc = TextEditingController();
    String? erro;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Matrícula complementar'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<TipoComplementar>(
                  initialValue: tipo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final t in TipoComplementar.values)
                      DropdownMenuItem(
                        value: t,
                        child: Text(t.rotulo, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => tipo = v ?? tipo),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: turno,
                  decoration: const InputDecoration(labelText: 'Turno'),
                  items: [
                    for (final t in const ['Manhã', 'Tarde', 'Noite'])
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (v) => set(() => turno = v ?? turno),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Onde e quando'),
                ),
                if (erro != null) ...[
                  const SizedBox(height: 8),
                  Text(erro!, style: const TextStyle(color: CorGestao.danger)),
                ],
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
                final r = ref
                    .read(complementaresProvider.notifier)
                    .matricular(
                      MatriculaComplementar(
                        id: _id('mc'),
                        alunoId: a.id,
                        tipo: tipo,
                        turno: turno,
                        descricao: desc.text.trim(),
                        anoLetivo: ref.read(hojeGestaoProvider).year,
                      ),
                    );
                if (r == null) {
                  Navigator.pop(ctx);
                } else {
                  set(() => erro = r);
                }
              },
              child: const Text('Matricular'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recebe arquivos arrastados para a página enquanto a área está na tela
/// (item 490); aceita só PDF, JPG e PNG.
class _ZonaSoltar extends StatefulWidget {
  const _ZonaSoltar({required this.aoSoltar, required this.child});
  final Future<void> Function(List<(String, Uint8List)>) aoSoltar;
  final Widget child;

  @override
  State<_ZonaSoltar> createState() => _ZonaSoltarState();
}

class _ZonaSoltarState extends State<_ZonaSoltar> {
  late final void Function() _parar;

  @override
  void initState() {
    super.initState();
    _parar = ouvirArquivosSoltos(
      (fs) => widget.aoSoltar([
        for (final f in fs)
          if (RegExp(
            r'\.(pdf|jpe?g|png)$',
            caseSensitive: false,
          ).hasMatch(f.$1))
            f,
      ]),
    );
  }

  @override
  void dispose() {
    _parar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Trajeto do aluno até a escola no mapa, a pé ou de veículo (item 451).
Future<void> _trajeto(
  BuildContext context,
  WidgetRef ref,
  AlunoEscolar a,
  ProntuarioAluno p,
) async {
  final casa = coordenadaDoAluno(a, p);
  final escola = coordenadasEscolas[a.escolaId];
  if (casa == null || escola == null) {
    _avisar(context, 'Sem coordenada do aluno ou da escola');
    return;
  }
  var modo = ModoRota.pe;
  Rota? rota;
  var pedido = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        Future<void> tracar() async {
          set(() => rota = null);
          final r = await ref.read(buscarRotaProvider)(casa, escola, modo);
          if (ctx.mounted) set(() => rota = r);
        }

        if (!pedido) {
          pedido = true;
          tracar();
        }
        return AlertDialog(
          title: Text('Trajeto de ${a.nome}'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<ModoRota>(
                  segments: [
                    for (final m in ModoRota.values)
                      ButtonSegment(value: m, label: Text(m.rotulo)),
                  ],
                  selected: {modo},
                  onSelectionChanged: (v) {
                    modo = v.first;
                    tracar();
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 320,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(casa.$1, casa.$2),
                      initialZoom: 14,
                    ),
                    children: [
                      if (ref.read(mostrarTilesProvider))
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'app.educain.gestao',
                        ),
                      if (rota != null)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: [
                                for (final (la, lo) in rota!.pontos)
                                  LatLng(la, lo),
                              ],
                              strokeWidth: 4,
                              color: CorGestao.primary,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(casa.$1, casa.$2),
                            child: const Icon(
                              Icons.home_rounded,
                              color: CorGestao.laranja,
                            ),
                          ),
                          Marker(
                            point: LatLng(escola.$1, escola.$2),
                            child: const Icon(
                              Icons.school_rounded,
                              color: CorGestao.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  rota == null
                      ? 'Calculando a rota...'
                      : '${modo.rotulo}: ${fmtDec(rota!.km, 2)} km · cerca de ${rota!.minutos.round()} min${rota!.estimada ? ' (estimativa pela linha reta)' : ''}',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    ),
  );
}
