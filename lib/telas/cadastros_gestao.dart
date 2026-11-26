import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cores_gestao.dart';
import '../dados/estado_gestao.dart';
import '../dados/modelos_gestao.dart';
import '../dados/prontuario_gestao.dart';
import '../dados/unidade_gestao.dart' as unidade;
import '../mascaras.dart';
import '../navegacao.dart';
import '../widgets_gestao.dart';

// ── peças de formulário ─────────────────────────────────────────────────

String? _obrigatorio(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Preencha este campo' : null;

/// Data no passado (nascimento, admissão). Com [futuro], aceita qualquer
/// data (vencimento).
String? _data(String? v, {bool futuro = false, bool opcional = false}) {
  if (v == null || v.trim().isEmpty) {
    return opcional ? null : 'Preencha este campo';
  }
  final data = lerData(v);
  if (data == null) return 'Data inválida (dd/mm/aaaa)';
  if (!futuro && data.isAfter(DateTime.now())) return 'Data no futuro';
  return null;
}

String? _cpf(String? v) => v == null || v.trim().isEmpty
    ? null
    : cpfValido(v)
    ? null
    : 'CPF inválido';

String? _validaTelefone(String? v, {bool opcional = true}) {
  final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return opcional ? null : 'Preencha este campo';
  return d.length < 10 ? 'Telefone com DDD' : null;
}

String? _validaCep(String? v) {
  final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
  return d.isEmpty || d.length == 8 ? null : 'O CEP tem 8 números';
}

String? _validaEmail(String? v) =>
    v == null || v.trim().isEmpty || RegExp(r'^\S+@\S+\.\S+$').hasMatch(v)
    ? null
    : 'E-mail inválido';

/// Chips de múltipla escolha que ocupam a linha toda.
class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.rotulo,
    required this.opcoes,
    required this.nome,
    required this.marcados,
    required this.alterar,
  });
  final String rotulo;
  final List<T> opcoes;
  final String Function(T) nome;
  final Set<T> marcados;
  final void Function(T, bool) alterar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(rotulo, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in opcoes)
            FilterChip(
              label: Text(nome(o)),
              selected: marcados.contains(o),
              onSelected: (v) => alterar(o, v),
            ),
        ],
      ),
    ],
  );
}

/// Bloco do formulário (cartão com título).
class _Secao extends StatelessWidget {
  const _Secao(this.titulo, this.icone, this.campos);
  final String titulo;
  final IconData icone;
  final List<Widget> campos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: CardGestao(
      titulo: titulo,
      icone: icone,
      child: LayoutBuilder(
        builder: (context, c) {
          // 2 campos por linha no computador, 1 no celular
          final dois = c.maxWidth >= 560;
          final largura = dois ? (c.maxWidth - 12) / 2 : c.maxWidth;
          return Wrap(
            spacing: 12,
            runSpacing: 14,
            children: [
              for (final w in campos)
                SizedBox(width: w is _Largo ? c.maxWidth : largura, child: w),
            ],
          );
        },
      ),
    ),
  );
}

/// Campo que ocupa a linha inteira.
class _Largo extends StatelessWidget {
  const _Largo(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// Barra de baixo com Cancelar / Salvar.
class _Acoes extends StatelessWidget {
  const _Acoes({required this.salvar, required this.rotulo});
  final VoidCallback salvar;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.end,
    spacing: 8,
    runSpacing: 8,
    children: [
      TextButton(
        onPressed: () => voltarTela(context),
        child: const Text('Cancelar'),
      ),
      FilledButton.icon(
        onPressed: salvar,
        icon: const Icon(Icons.check_rounded, size: 18),
        label: Text(rotulo),
      ),
    ],
  );
}

void _avisar(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));

// ── escola ──────────────────────────────────────────────────────────────

class CadastroEscolaScreen extends ConsumerStatefulWidget {
  const CadastroEscolaScreen({super.key, this.escolaId});
  final String? escolaId;

  @override
  ConsumerState<CadastroEscolaScreen> createState() =>
      _CadastroEscolaScreenState();
}

class _CadastroEscolaScreenState extends ConsumerState<CadastroEscolaScreen> {
  final _form = GlobalKey<FormState>();
  late final EscolaMunicipal? _original = widget.escolaId == null
      ? null
      : escolaPorId(ref.read(escolasProvider), widget.escolaId!);
  late final _nome = TextEditingController(text: _original?.nome);
  late final _inep = TextEditingController(text: _original?.codigoInep);
  late final _diretor = TextEditingController(text: _original?.diretor);
  late final _bairro = TextEditingController(text: _original?.bairro);
  late final _endereco = TextEditingController(text: _original?.endereco);
  late final _latitude = TextEditingController(
    text: _original?.latitude?.toString(),
  );
  late final _longitude = TextEditingController(
    text: _original?.longitude?.toString(),
  );
  late final _capacidade = TextEditingController(
    text: _original?.capacidade.toString(),
  );
  late final _turmas = TextEditingController(
    text: _original?.qtdTurmas.toString(),
  );
  late final _telefoneEscola = TextEditingController(text: _original?.telefone);
  late final _emailEscola = TextEditingController(text: _original?.email);
  late final _cnpj = TextEditingController(text: _original?.cnpj);
  late final _cepEscola = TextEditingController(text: _original?.cep);
  late final _vice = TextEditingController(text: _original?.viceDiretor);
  late final _coordenador = TextEditingController(text: _original?.coordenador);
  late final _secretario = TextEditingController(
    text: _original?.secretarioEscolar,
  );
  late final _ato = TextEditingController(text: _original?.atoCriacao);
  late var _localizacao =
      _original?.localizacaoDiferenciada ?? LocalizacaoDiferenciada.nenhuma;
  late final _turnos = {...?_original?.turnos};
  late var _tipo = _original?.tipo ?? TipoUnidade.emeb;
  late var _rural = _original?.zonaRural ?? false;
  late final _infra = {...?_original?.infraestrutura};
  late final _matriculas = {
    for (final e in Etapa.values)
      e: TextEditingController(
        text: (_original?.matriculasPorEtapa[e] ?? 0) == 0
            ? ''
            : '${_original!.matriculasPorEtapa[e]}',
      ),
  };

  @override
  void dispose() {
    for (final c in [
      _nome,
      _inep,
      _diretor,
      _bairro,
      _endereco,
      _latitude,
      _longitude,
      _capacidade,
      _turmas,
      _telefoneEscola,
      _emailEscola,
      _cnpj,
      _cepEscola,
      _vice,
      _coordenador,
      _secretario,
      _ato,
      ..._matriculas.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final matriculas = {
      for (final MapEntry(:key, :value) in _matriculas.entries)
        if ((int.tryParse(value.text) ?? 0) > 0) key: int.parse(value.text),
    };
    if (matriculas.isEmpty) {
      _avisar(context, 'Informe as matrículas de pelo menos uma etapa.');
      return;
    }
    final n = ref.read(escolasRedeProvider.notifier);
    final base =
        _original ??
        EscolaMunicipal(
          id: n.novoId('esc'),
          nome: '',
          tipo: _tipo,
          codigoInep: '',
          diretor: '',
          bairro: '',
          endereco: '',
          matriculasPorEtapa: matriculas,
          capacidade: 0,
          qtdTurmas: 0,
          frequenciaMensal: List.filled(9, 0),
          professores: 0,
          professoresNecessarios: 0,
          alunosAee: 0,
          alunosBolsaFamilia: 0,
          presencaInformada: 0,
          refeicoesDia: 0,
          alunosTransportados: 0,
          saldoPdde: 0,
          censoConferido: 0,
          indicadoresPendentes: true,
        );
    final escola = base.copiarCadastro(
      nome: _nome.text.trim(),
      tipo: _tipo,
      codigoInep: _inep.text.trim(),
      diretor: _diretor.text.trim(),
      bairro: _bairro.text.trim(),
      endereco: _endereco.text.trim(),
      latitude: double.tryParse(_latitude.text.trim().replaceAll(',', '.')),
      longitude: double.tryParse(_longitude.text.trim().replaceAll(',', '.')),
      limparCoordenadas:
          _latitude.text.trim().isEmpty && _longitude.text.trim().isEmpty,
      matriculasPorEtapa: matriculas,
      capacidade: int.parse(_capacidade.text),
      qtdTurmas: int.parse(_turmas.text),
      telefone: _telefoneEscola.text.trim(),
      email: _emailEscola.text.trim(),
      zonaRural: _rural,
      infraestrutura: {..._infra},
      cnpj: _cnpj.text.trim(),
      cep: _cepEscola.text.trim(),
      viceDiretor: _vice.text.trim(),
      coordenador: _coordenador.text.trim(),
      secretarioEscolar: _secretario.text.trim(),
      turnos: {..._turnos},
      atoCriacao: _ato.text.trim(),
      localizacaoDiferenciada: _localizacao,
    );
    n.salvar(escola);
    _avisar(
      context,
      _original == null ? 'Unidade cadastrada' : 'Cadastro atualizado',
    );
    irSubstituindo(context, '/escolas/${escola.id}');
  }

  @override
  Widget build(BuildContext context) {
    final numero = [FilteringTextInputFormatter.digitsOnly];
    return PaginaGestao(
      titulo: _original == null ? 'Nova unidade' : 'Editar unidade',
      subtitulo: _original?.nome ?? 'Escola ou creche da rede municipal',
      voltar: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Secao('Identificação', Icons.apartment_rounded, [
                _Largo(
                  SegmentedButton<TipoUnidade>(
                    segments: const [
                      ButtonSegment(
                        value: TipoUnidade.emeb,
                        label: Text('EMEB'),
                        icon: Icon(Icons.school_rounded),
                      ),
                      ButtonSegment(
                        value: TipoUnidade.creche,
                        label: Text('Creche'),
                        icon: Icon(Icons.child_care_rounded),
                      ),
                    ],
                    selected: {_tipo},
                    onSelectionChanged: (s) => setState(() => _tipo = s.first),
                  ),
                ),
                _Largo(
                  TextFormField(
                    controller: _nome,
                    validator: _obrigatorio,
                    decoration: const InputDecoration(
                      labelText: 'Nome da unidade *',
                      hintText: 'Ex.: EMEB Prof.ª Maria da Silva',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _inep,
                  keyboardType: TextInputType.number,
                  inputFormatters: numero,
                  validator: (v) => v != null && v.isNotEmpty && v.length != 8
                      ? 'O código INEP tem 8 números'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Código INEP',
                    helperText: 'Consta no Catálogo de Escolas do Inep',
                  ),
                ),
                TextFormField(
                  controller: _cnpj,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.cnpj],
                  validator: (v) =>
                      v == null || v.trim().isEmpty || cnpjValido(v)
                      ? null
                      : 'CNPJ inválido',
                  decoration: const InputDecoration(
                    labelText: 'CNPJ da APM / Caixa Escolar',
                    helperText: 'Unidade executora que recebe o PDDE',
                  ),
                ),
                TextFormField(
                  controller: _ato,
                  decoration: const InputDecoration(
                    labelText: 'Ato de criação',
                    hintText: 'Ex.: Decreto nº 1.234/1998',
                  ),
                ),
                DropdownButtonFormField<LocalizacaoDiferenciada>(
                  initialValue: _localizacao,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Localização diferenciada',
                  ),
                  items: [
                    for (final l in LocalizacaoDiferenciada.values)
                      DropdownMenuItem(value: l, child: Text(l.rotulo)),
                  ],
                  onChanged: (v) =>
                      setState(() => _localizacao = v ?? _localizacao),
                ),
              ]),
              _Secao('Equipe gestora', Icons.groups_2_rounded, [
                TextFormField(
                  controller: _diretor,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Direção'),
                ),
                TextFormField(
                  controller: _vice,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Vice-direção'),
                ),
                TextFormField(
                  controller: _coordenador,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Coordenação pedagógica',
                  ),
                ),
                TextFormField(
                  controller: _secretario,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Secretário(a) escolar',
                  ),
                ),
              ]),
              _Secao('Endereço', Icons.place_rounded, [
                _Largo(
                  const Text(
                    'Para posicionar a unidade no app da família, informe as coordenadas conferidas no local. Deixe ambos os campos vazios se ainda não foram confirmadas.',
                  ),
                ),
                TextFormField(
                  controller: _latitude,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Latitude confirmada',
                  ),
                  validator: (v) {
                    if ((v ?? '').trim().isEmpty &&
                        _longitude.text.trim().isEmpty) {
                      return null;
                    }
                    final n = double.tryParse(
                      (v ?? '').trim().replaceAll(',', '.'),
                    );
                    return n == null ||
                            !n.isFinite ||
                            n < -21.564 ||
                            n > -20.985
                        ? 'Informe a latitude em Guararapes'
                        : null;
                  },
                ),
                TextFormField(
                  controller: _longitude,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Longitude confirmada',
                  ),
                  validator: (v) {
                    if ((v ?? '').trim().isEmpty &&
                        _latitude.text.trim().isEmpty) {
                      return null;
                    }
                    final n = double.tryParse(
                      (v ?? '').trim().replaceAll(',', '.'),
                    );
                    return n == null ||
                            !n.isFinite ||
                            n < -50.874 ||
                            n > -50.544
                        ? 'Informe a longitude em Guararapes'
                        : null;
                  },
                ),
                _Largo(
                  TextFormField(
                    controller: _endereco,
                    validator: _obrigatorio,
                    decoration: const InputDecoration(
                      labelText: 'Rua e número *',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _bairro,
                  validator: _obrigatorio,
                  decoration: const InputDecoration(labelText: 'Bairro *'),
                ),
                CampoCep(
                  controller: _cepEscola,
                  validator: _validaCep,
                  preencher: (e) {
                    _endereco.text = '${e.logradouro}, ';
                    _bairro.text = e.bairro;
                  },
                ),
                const TextField(
                  enabled: false,
                  decoration: InputDecoration(
                    labelText: 'Município',
                    hintText: 'Guararapes / SP',
                  ),
                ),
                TextFormField(
                  controller: _telefoneEscola,
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [MascaraNumerica.telefone],
                  validator: _validaTelefone,
                  decoration: const InputDecoration(
                    labelText: 'Telefone',
                    hintText: '(18) 3606-0000',
                  ),
                ),
                TextFormField(
                  controller: _emailEscola,
                  keyboardType: TextInputType.emailAddress,
                  validator: _validaEmail,
                  decoration: const InputDecoration(labelText: 'E-mail'),
                ),
                _Largo(
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Unidade na zona rural'),
                    subtitle: const Text(
                      'Informado no Censo; conta no transporte escolar',
                    ),
                    value: _rural,
                    onChanged: (v) => setState(() => _rural = v),
                  ),
                ),
              ]),
              _Secao('Infraestrutura', Icons.foundation_rounded, [
                _Largo(
                  _Chips<ItemInfra>(
                    rotulo: 'Marque o que a unidade tem (itens do Censo)',
                    opcoes: ItemInfra.values,
                    nome: (i) => i.nome,
                    marcados: _infra,
                    alterar: (i, v) =>
                        setState(() => v ? _infra.add(i) : _infra.remove(i)),
                  ),
                ),
              ]),
              _Secao('Atendimento', Icons.groups_rounded, [
                TextFormField(
                  controller: _capacidade,
                  keyboardType: TextInputType.number,
                  inputFormatters: numero,
                  validator: _obrigatorio,
                  decoration: const InputDecoration(
                    labelText: 'Capacidade (vagas) *',
                  ),
                ),
                TextFormField(
                  controller: _turmas,
                  keyboardType: TextInputType.number,
                  inputFormatters: numero,
                  validator: _obrigatorio,
                  decoration: const InputDecoration(labelText: 'Turmas *'),
                ),
                _Largo(
                  _Chips<String>(
                    rotulo: 'Turnos de funcionamento',
                    opcoes: turnosEscolares,
                    nome: (t) => t,
                    marcados: _turnos,
                    alterar: (t, v) =>
                        setState(() => v ? _turnos.add(t) : _turnos.remove(t)),
                  ),
                ),
                const _Largo(
                  Text(
                    'Matrículas por etapa (deixe em branco as que a unidade '
                    'não atende)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final e in Etapa.values)
                  TextFormField(
                    controller: _matriculas[e],
                    keyboardType: TextInputType.number,
                    inputFormatters: numero,
                    decoration: InputDecoration(labelText: e.nome),
                  ),
              ]),
              _Acoes(
                salvar: _salvar,
                rotulo: _original == null ? 'Cadastrar unidade' : 'Salvar',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── aluno ───────────────────────────────────────────────────────────────

class CadastroAlunoScreen extends ConsumerStatefulWidget {
  const CadastroAlunoScreen({super.key, this.alunoId, this.escolaId});
  final String? alunoId;
  final String? escolaId;

  @override
  ConsumerState<CadastroAlunoScreen> createState() =>
      _CadastroAlunoScreenState();
}

const _nacionalidades = [
  'Brasileira',
  'Brasileira nascida no exterior ou naturalizada',
  'Estrangeira',
];

const _parentescos = [
  'Mãe',
  'Pai',
  'Avó ou avô',
  'Tia ou tio',
  'Irmã ou irmão',
  'Tutor(a) legal',
  'Outro',
];

class _CadastroAlunoScreenState extends ConsumerState<CadastroAlunoScreen> {
  final _form = GlobalKey<FormState>();

  /// Aluno que já tem cadastro na rede com o mesmo CPF, RA, ou nome e
  /// nascimento (item 471).
  AlunoEscolar? _jaCadastrado() {
    final cpf = _cpfAluno.text.replaceAll(RegExp(r'\D'), '');
    final ra = _ra.text.trim();
    final nome = _nome.text.trim().toLowerCase();
    final nasc = _nascimento.text.trim();
    for (final a in ref.read(alunosProvider)) {
      if ((cpf.length == 11 && a.cpf.replaceAll(RegExp(r'\D'), '') == cpf) ||
          (ra.length >= 6 && a.ra == ra) ||
          (nome.length > 5 &&
              nasc.length == 10 &&
              a.nome.toLowerCase() == nome &&
              a.dataNascimento == nasc)) {
        return a;
      }
    }
    return null;
  }

  late final AlunoEscolar? _original = widget.alunoId == null
      ? null
      : alunoPorId(ref.read(alunosProvider), widget.alunoId!);
  late final _nome = TextEditingController(text: _original?.nome);
  late final _nomeSocial = TextEditingController(text: _original?.nomeSocial);
  late final _nascimento = TextEditingController(
    text: _original?.dataNascimento,
  );
  late final _naturalidade = TextEditingController(
    text: _original?.naturalidade,
  );
  late final _cpfAluno = TextEditingController(text: _original?.cpf);
  late final _rg = TextEditingController(text: _original?.rg);
  late final _certidao = TextEditingController(
    text: _original?.certidaoNascimento,
  );
  late final _cns = TextEditingController(text: _original?.cartaoSus);
  late final _ra = TextEditingController(text: _original?.ra);
  late final _mae = TextEditingController(text: _original?.nomeMae);
  late final _pai = TextEditingController(text: _original?.nomePai);
  late final _responsavel = TextEditingController(
    text: _original?.responsavelNome,
  );
  late final _cpfResponsavel = TextEditingController(
    text: _original?.responsavelCpf,
  );
  late final _contato = TextEditingController(
    text: _original?.responsavelContato,
  );
  late final _emailResponsavel = TextEditingController(
    text: _original?.responsavelEmail,
  );
  late final _emergencia = TextEditingController(
    text: _original?.contatoEmergencia,
  );
  late final _autorizados = TextEditingController(
    text: _original?.autorizadosBuscar,
  );
  late final _enderecoAluno = TextEditingController(text: _original?.endereco);
  late final _bairroAluno = TextEditingController(text: _original?.bairro);
  late final _cepAluno = TextEditingController(text: _original?.cep);
  late final _restricao = TextEditingController(
    text: _original?.restricaoAlimentar,
  );
  late final _medicamentos = TextEditingController(
    text: _original?.medicamentos,
  );
  late final _aee = TextEditingController(text: _original?.descricaoAee);
  late final _nis = TextEditingController(text: _original?.nis);
  final _origem = TextEditingController();
  late String _sexo = _original?.sexo ?? '';
  late String _cor = _original?.corRaca ?? coresRacas.first;
  late String _nacionalidade = _original?.nacionalidade ?? _nacionalidades[0];
  late String _parentesco = _original?.responsavelParentesco ?? '';
  late bool _rural = _original?.zonaRural ?? false;
  late bool _transporte = _original?.usaTransporte ?? false;
  // tipo de transporte e tamanho do uniforme pedidos na matrícula (467)
  late TipoTransporte _tipoTransporte = _original == null
      ? TipoTransporte.nenhum
      : ref.read(prontuarioProvider(_original.id)).transporte;
  String? _tamanhoUniforme;
  late bool _vacinacao = _original?.vacinacaoEmDia ?? true;
  late bool _imagem = _original?.autorizaImagem ?? false;
  late bool _temAee = _original?.temAee ?? false;
  late bool _laudo = _original?.temLaudo ?? false;
  late final _deficiencias = {...?_original?.deficiencias};
  late bool _bolsa = _original?.bolsaFamilia ?? false;
  late String? _escola =
      _original?.escolaId ??
      widget.escolaId ??
      ref.read(escolasProvider).first.id;
  late String _turma = _original?.turmaId ?? '';
  var _tipo = TipoMatricula.nova;
  final _documentos = <DocumentoMatricula>{};

  @override
  void dispose() {
    for (final c in [
      _nome,
      _nomeSocial,
      _nascimento,
      _naturalidade,
      _cpfAluno,
      _rg,
      _certidao,
      _cns,
      _ra,
      _mae,
      _pai,
      _responsavel,
      _cpfResponsavel,
      _contato,
      _emailResponsavel,
      _emergencia,
      _autorizados,
      _enderecoAluno,
      _bairroAluno,
      _cepAluno,
      _restricao,
      _medicamentos,
      _aee,
      _nis,
      _origem,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final n = ref.read(alunosRedeProvider.notifier);
    final matriculas = ref.read(matriculasRedeProvider.notifier);
    final o = _original;
    String t(TextEditingController c) => c.text.trim();
    final aluno = AlunoEscolar(
      id: o?.id ?? n.novoId('al'),
      matricula: o?.matricula ?? matriculas.novoNumero(),
      nome: t(_nome),
      escolaId: o?.escolaId ?? _escola!,
      turmaId: o?.turmaId ?? _turma,
      dataNascimento: t(_nascimento),
      responsavelNome: t(_responsavel),
      responsavelContato: t(_contato),
      frequenciaPercent: o?.frequenciaPercent ?? 100,
      situacao: o?.situacao == SituacaoAluno.riscoEvasao
          ? SituacaoAluno.riscoEvasao
          : _temAee
          ? SituacaoAluno.aee
          : SituacaoAluno.regular,
      faltasConsecutivas: o?.faltasConsecutivas ?? 0,
      notasPorDisciplina: o?.notasPorDisciplina ?? const {},
      temAee: _temAee,
      descricaoAee: _temAee ? t(_aee) : null,
      bolsaFamilia: _bolsa,
      sexo: _sexo,
      corRaca: _cor,
      cpf: t(_cpfAluno),
      nis: _bolsa ? t(_nis) : '',
      endereco: t(_enderecoAluno),
      usaTransporte: _transporte,
      restricaoAlimentar: t(_restricao),
      autorizadosBuscar: t(_autorizados),
      nomeSocial: t(_nomeSocial),
      nacionalidade: _nacionalidade,
      naturalidade: t(_naturalidade),
      rg: t(_rg),
      certidaoNascimento: t(_certidao),
      cartaoSus: t(_cns),
      ra: t(_ra),
      nomeMae: t(_mae),
      nomePai: t(_pai),
      responsavelParentesco: _parentesco,
      responsavelCpf: t(_cpfResponsavel),
      responsavelEmail: t(_emailResponsavel),
      contatoEmergencia: t(_emergencia),
      cep: t(_cepAluno),
      bairro: t(_bairroAluno),
      zonaRural: _rural,
      deficiencias: _temAee ? {..._deficiencias} : const {},
      temLaudo: _temAee && _laudo,
      medicamentos: t(_medicamentos),
      vacinacaoEmDia: _vacinacao,
      autorizaImagem: _imagem,
    );
    n.salvar(aluno);
    ref
        .read(prontuariosProvider.notifier)
        .mudar(aluno.id, (x) => x.copiar(transporte: _tipoTransporte));
    if (_tamanhoUniforme != null) {
      ref
          .read(unidade.unidadeProvider.notifier)
          .uniforme(
            unidade.UniformeAluno(
              alunoId: aluno.id,
              ano: ref.read(hojeGestaoProvider).year,
              tamanhos: {
                for (final p in unidade.pecasUniforme)
                  if (p != 'Tênis') p: _tamanhoUniforme!,
              },
            ),
          );
    }
    if (o == null) {
      matriculas.matricular(
        aluno: aluno,
        tipo: _tipo,
        documentos: {..._documentos},
        origem: _tipo == TipoMatricula.transferenciaExterna ? t(_origem) : '',
      );
    }
    _avisar(
      context,
      o == null
          ? 'Aluno matriculado (nº ${aluno.matricula})'
          : 'Cadastro atualizado',
    );
    irSubstituindo(context, '/alunos/${aluno.id}');
  }

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final matriculas = ref.watch(matriculasProvider);
    final turmas = [
      for (final t in ref.watch(turmasProvider))
        if (t.escolaId == _escola) t,
    ];
    if (_turma.isNotEmpty && turmas.every((t) => t.id != _turma)) _turma = '';
    final o = _original;
    final novo = o == null;
    final atual = novo ? null : matriculaAtivaDe(matriculas, o.id);
    return PaginaGestao(
      titulo: novo ? 'Nova matrícula' : 'Editar aluno',
      subtitulo: novo
          ? 'O número de matrícula é gerado ao salvar'
          : 'Matrícula ${o.matricula}',
      voltar: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (novo)
                ListenableBuilder(
                  listenable: Listenable.merge([
                    _nome,
                    _nascimento,
                    _cpfAluno,
                    _ra,
                  ]),
                  builder: (context, _) =>
                      _JaCadastrado(existente: _jaCadastrado()),
                ),
              _Secao('Aluno', Icons.person_rounded, [
                _Largo(
                  TextFormField(
                    controller: _nome,
                    validator: _obrigatorio,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nome completo *',
                      helperText: 'Como está na certidão de nascimento',
                    ),
                  ),
                ),
                _Largo(
                  TextFormField(
                    controller: _nomeSocial,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nome social',
                      helperText: 'Se o aluno ou a família pedir',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _nascimento,
                  validator: _data,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.data],
                  decoration: const InputDecoration(
                    labelText: 'Data de nascimento *',
                    hintText: 'dd/mm/aaaa',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _sexo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Sexo'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Não informado')),
                    DropdownMenuItem(
                      value: 'Feminino',
                      child: Text('Feminino'),
                    ),
                    DropdownMenuItem(
                      value: 'Masculino',
                      child: Text('Masculino'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _sexo = v ?? ''),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _cor,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cor/raça (autodeclarada)',
                  ),
                  items: [
                    for (final c in coresRacas)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _cor = v ?? _cor),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _nacionalidade,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Nacionalidade'),
                  items: [
                    for (final n in _nacionalidades)
                      DropdownMenuItem(
                        value: n,
                        child: Text(n, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) =>
                      setState(() => _nacionalidade = v ?? _nacionalidade),
                ),
                TextFormField(
                  controller: _naturalidade,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Naturalidade',
                    hintText: 'Ex.: Guararapes/SP',
                  ),
                ),
              ]),
              _Secao('Documentos do aluno', Icons.badge_rounded, [
                TextFormField(
                  controller: _cpfAluno,
                  validator: _cpf,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.cpf],
                  decoration: const InputDecoration(
                    labelText: 'CPF',
                    helperText: 'O Censo pede CPF ou certidão',
                  ),
                ),
                TextFormField(
                  controller: _rg,
                  decoration: const InputDecoration(labelText: 'RG'),
                ),
                _Largo(
                  TextFormField(
                    controller: _certidao,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [MascaraNumerica.certidao],
                    validator: (v) {
                      final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      return d.isEmpty || d.length == 32
                          ? null
                          : 'A matrícula da certidão tem 32 números';
                    },
                    decoration: const InputDecoration(
                      labelText: 'Certidão de nascimento (matrícula)',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _cns,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.cns],
                  validator: (v) {
                    final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    return d.isEmpty || d.length == 15
                        ? null
                        : 'O Cartão SUS tem 15 números';
                  },
                  decoration: const InputDecoration(labelText: 'Cartão SUS'),
                ),
                TextFormField(
                  controller: _ra,
                  decoration: const InputDecoration(
                    labelText: 'RA (Registro do Aluno)',
                    helperText: 'Gerado na Secretaria Escolar Digital',
                  ),
                ),
              ]),
              _Secao('Filiação e responsável', Icons.family_restroom_rounded, [
                TextFormField(
                  controller: _mae,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nome da mãe'),
                ),
                TextFormField(
                  controller: _pai,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nome do pai'),
                ),
                TextFormField(
                  controller: _responsavel,
                  validator: _obrigatorio,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome do responsável *',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _parentesco,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Parentesco'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Não informado'),
                    ),
                    for (final p in _parentescos)
                      DropdownMenuItem(value: p, child: Text(p)),
                  ],
                  onChanged: (v) => setState(() => _parentesco = v ?? ''),
                ),
                TextFormField(
                  controller: _cpfResponsavel,
                  validator: _cpf,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.cpf],
                  decoration: const InputDecoration(
                    labelText: 'CPF do responsável',
                  ),
                ),
                TextFormField(
                  controller: _contato,
                  validator: (v) => _validaTelefone(v, opcional: false),
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [MascaraNumerica.telefone],
                  decoration: const InputDecoration(
                    labelText: 'Telefone *',
                    hintText: '(18) 99999-9999',
                  ),
                ),
                TextFormField(
                  controller: _emailResponsavel,
                  keyboardType: TextInputType.emailAddress,
                  validator: _validaEmail,
                  decoration: const InputDecoration(
                    labelText: 'E-mail do responsável',
                  ),
                ),
                TextFormField(
                  controller: _emergencia,
                  decoration: const InputDecoration(
                    labelText: 'Contato de emergência',
                    hintText: 'Nome e telefone',
                  ),
                ),
                _Largo(
                  TextFormField(
                    controller: _autorizados,
                    decoration: const InputDecoration(
                      labelText: 'Autorizados a buscar',
                      hintText: 'Ex.: Maria (mãe), João (avô)',
                    ),
                  ),
                ),
              ]),
              _Secao('Endereço', Icons.place_rounded, [
                _Largo(
                  TextFormField(
                    controller: _enderecoAluno,
                    decoration: const InputDecoration(
                      labelText: 'Rua e número',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _bairroAluno,
                  decoration: const InputDecoration(labelText: 'Bairro'),
                ),
                CampoCep(
                  controller: _cepAluno,
                  validator: _validaCep,
                  preencher: (e) {
                    _enderecoAluno.text = '${e.logradouro}, ';
                    _bairroAluno.text = e.bairro;
                  },
                ),
                _Largo(
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mora na zona rural'),
                    value: _rural,
                    onChanged: (v) => setState(() => _rural = v),
                  ),
                ),
              ]),
              if (novo)
                _Secao('Matrícula e enturmação', Icons.class_rounded, [
                  DropdownButtonFormField<TipoMatricula>(
                    initialValue: _tipo,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ingresso'),
                    items: [
                      for (final t in const [
                        TipoMatricula.nova,
                        TipoMatricula.transferenciaExterna,
                      ])
                        DropdownMenuItem(value: t, child: Text(t.rotulo)),
                    ],
                    onChanged: (v) => setState(() => _tipo = v ?? _tipo),
                  ),
                  if (_tipo == TipoMatricula.transferenciaExterna)
                    TextFormField(
                      controller: _origem,
                      validator: _obrigatorio,
                      decoration: const InputDecoration(
                        labelText: 'Escola de origem *',
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  DropdownButtonFormField<String>(
                    initialValue: _escola,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Unidade *'),
                    items: [
                      for (final e in escolas)
                        DropdownMenuItem(
                          value: e.id,
                          child: Text(e.nome, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: escolas.length == 1
                        ? null
                        : (v) => setState(() {
                            _escola = v;
                            _turma = '';
                          }),
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_escola),
                    initialValue: _turma,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Turma'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Enturmar depois'),
                      ),
                      for (final t in turmas)
                        DropdownMenuItem(
                          value: t.id,
                          child: Text(
                            '${t.nome} · ${t.turno} · '
                            '${_vagas(t, matriculas)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _turma = v ?? ''),
                  ),
                  _Largo(
                    _Chips<DocumentoMatricula>(
                      rotulo: 'Documentos entregues na matrícula',
                      opcoes: DocumentoMatricula.values,
                      nome: (d) => d.rotulo,
                      marcados: _documentos,
                      alterar: (d, v) => setState(
                        () => v ? _documentos.add(d) : _documentos.remove(d),
                      ),
                    ),
                  ),
                ])
              else
                _Secao('Matrícula', Icons.class_rounded, [
                  _Largo(
                    Text(
                      atual == null
                          ? 'Sem matrícula ativa nesta unidade.'
                          : 'Matrícula ${atual.numero} · ${atual.tipo.rotulo}. '
                                'Pra trocar de turma, transferir ou encerrar, '
                                'use a tela de matrículas.',
                    ),
                  ),
                  _Largo(
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/matriculas'),
                        icon: const Icon(Icons.assignment_ind_rounded),
                        label: const Text('Abrir matrículas'),
                      ),
                    ),
                  ),
                ]),
              _Secao('Saúde', Icons.health_and_safety_rounded, [
                _Largo(
                  TextFormField(
                    controller: _restricao,
                    decoration: const InputDecoration(
                      labelText: 'Restrição alimentar',
                      hintText: 'Alergia, intolerância ou dieta especial',
                      helperText: 'A nutricionista do PNAE adapta o cardápio',
                    ),
                  ),
                ),
                _Largo(
                  TextFormField(
                    controller: _medicamentos,
                    decoration: const InputDecoration(
                      labelText: 'Medicamentos de uso contínuo',
                      hintText: 'Nome, dose e horário (se for na escola)',
                    ),
                  ),
                ),
                _Largo(
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Carteira de vacinação em dia'),
                    subtitle: const Text('Lei estadual 17.252/2020 (SP)'),
                    value: _vacinacao,
                    onChanged: (v) => setState(() => _vacinacao = v),
                  ),
                ),
              ]),
              _Secao(
                'Programas e atendimento',
                Icons.volunteer_activism_rounded,
                [
                  _Largo(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Beneficiário do Bolsa Família'),
                      subtitle: const Text(
                        'Entra no acompanhamento de frequência do Sistema '
                        'Presença',
                      ),
                      value: _bolsa,
                      onChanged: (v) => setState(() => _bolsa = v),
                    ),
                  ),
                  if (_bolsa)
                    _Largo(
                      TextFormField(
                        controller: _nis,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [MascaraNumerica.nis],
                        validator: (v) =>
                            (v ?? '').replaceAll(RegExp(r'\D'), '').length != 11
                            ? 'O NIS tem 11 números'
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'NIS do aluno *',
                          helperText:
                              'Sem o NIS a frequência não entra no Sistema '
                              'Presença',
                        ),
                      ),
                    ),
                  _Largo(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Usa o transporte escolar'),
                      subtitle: const Text('Entra na conta do PNATE'),
                      value: _transporte,
                      onChanged: (v) => setState(() => _transporte = v),
                    ),
                  ),
                  _Largo(
                    DropdownButtonFormField<TipoTransporte>(
                      isExpanded: true,
                      initialValue: _tipoTransporte,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de transporte público',
                      ),
                      items: [
                        for (final t in TipoTransporte.values)
                          DropdownMenuItem(value: t, child: Text(t.rotulo)),
                      ],
                      onChanged: (v) => setState(
                        () => _tipoTransporte = v ?? TipoTransporte.nenhum,
                      ),
                    ),
                  ),
                  _Largo(
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: _tamanhoUniforme,
                      decoration: const InputDecoration(
                        labelText: 'Tamanho do uniforme',
                      ),
                      items: [
                        const DropdownMenuItem(child: Text('Não informado')),
                        for (final t in unidade.tamanhosUniforme)
                          DropdownMenuItem(value: t, child: Text(t)),
                      ],
                      onChanged: (v) => setState(() => _tamanhoUniforme = v),
                    ),
                  ),
                  _Largo(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Autoriza o uso de imagem'),
                      subtitle: const Text(
                        'Fotos e vídeos em atividades da escola (LGPD)',
                      ),
                      value: _imagem,
                      onChanged: (v) => setState(() => _imagem = v),
                    ),
                  ),
                  _Largo(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Público da educação especial (AEE)'),
                      subtitle: const Text(
                        'Precisa ser informado no Educacenso',
                      ),
                      value: _temAee,
                      onChanged: (v) => setState(() => _temAee = v),
                    ),
                  ),
                  if (_temAee) ...[
                    _Largo(
                      _Chips<Deficiencia>(
                        rotulo: 'Deficiência, TEA ou altas habilidades',
                        opcoes: Deficiencia.values,
                        nome: (d) => d.rotulo,
                        marcados: _deficiencias,
                        alterar: (d, v) => setState(
                          () => v
                              ? _deficiencias.add(d)
                              : _deficiencias.remove(d),
                        ),
                      ),
                    ),
                    _Largo(
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tem laudo médico'),
                        subtitle: const Text(
                          'O atendimento não depende do laudo (Nota Técnica '
                          '04/2014 MEC)',
                        ),
                        value: _laudo,
                        onChanged: (v) => setState(() => _laudo = v),
                      ),
                    ),
                    _Largo(
                      TextFormField(
                        controller: _aee,
                        minLines: 2,
                        maxLines: 4,
                        validator: _obrigatorio,
                        decoration: const InputDecoration(
                          labelText: 'Atendimento previsto *',
                          hintText:
                              'Ex.: sala de recursos 2x por semana, mediação…',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              _Acoes(salvar: _salvar, rotulo: novo ? 'Matricular' : 'Salvar'),
            ],
          ),
        ),
      ],
    );
  }
}

/// "3 vagas", "lotada"…
String _vagas(TurmaEscolar t, List<Matricula> matriculas) {
  final livres = t.capacidade - ocupadasNaTurma(t, matriculas);
  return livres <= 0 ? 'lotada' : '$livres vaga${livres > 1 ? 's' : ''}';
}

// ── professor ───────────────────────────────────────────────────────────

class CadastroProfessorScreen extends ConsumerStatefulWidget {
  const CadastroProfessorScreen({super.key, this.professorId, this.escolaId});
  final String? professorId;
  final String? escolaId;

  @override
  ConsumerState<CadastroProfessorScreen> createState() =>
      _CadastroProfessorScreenState();
}

class _CadastroProfessorScreenState
    extends ConsumerState<CadastroProfessorScreen> {
  final _form = GlobalKey<FormState>();
  late final Professor? _original = widget.professorId == null
      ? null
      : ref
            .read(professoresProvider)
            .where((p) => p.id == widget.professorId)
            .firstOrNull;
  late final _nome = TextEditingController(text: _original?.nome);
  late final _matricula = TextEditingController(
    text: _original?.matriculaFuncional,
  );
  late final _formacao = TextEditingController(text: _original?.formacao);
  late final _componente = TextEditingController(text: _original?.componente);
  late final _carga = TextEditingController(
    text: _original?.cargaHoraria.toString() ?? '30',
  );
  late final _email = TextEditingController(text: _original?.email);
  late final _telefone = TextEditingController(text: _original?.telefone);
  late String? _escola =
      _original?.escolaId ??
      widget.escolaId ??
      ref.read(escolasProvider).first.id;
  late var _funcao = _original?.funcao ?? FuncaoProfessor.regente;
  late var _vinculo = _original?.vinculo ?? VinculoProfessor.efetivo;
  late final _etapas = {...?_original?.etapas};
  late final _cpfProf = TextEditingController(text: _original?.cpf);
  late final _admissao = TextEditingController(text: _original?.admissao);
  late final _pos = TextEditingController(text: _original?.posGraduacao);
  late final _cursos = TextEditingController(
    text: _original?.formacaoContinuada.join('; '),
  );
  late final _faltasJ = TextEditingController(
    text: '${_original?.faltasJustificadas ?? 0}',
  );
  late final _faltasI = TextEditingController(
    text: '${_original?.faltasInjustificadas ?? 0}',
  );
  late var _escolaridade = _original?.escolaridade ?? Escolaridade.graduacao;
  late final _documentos = {...?_original?.documentos};
  late final _nascimentoProf = TextEditingController(
    text: _original?.dataNascimento,
  );
  late final _rgProf = TextEditingController(text: _original?.rg);
  late final _maeProf = TextEditingController(text: _original?.nomeMae);
  late final _enderecoProf = TextEditingController(text: _original?.endereco);
  late final _cepProf = TextEditingController(text: _original?.cep);
  late final _pis = TextEditingController(text: _original?.pisPasep);
  late String _sexoProf = _original?.sexo ?? '';
  late String _corProf = _original?.corRaca ?? coresRacas.first;
  late final _turnosProf = {...?_original?.turnos};

  @override
  void dispose() {
    for (final c in [
      _nome,
      _matricula,
      _formacao,
      _componente,
      _carga,
      _email,
      _telefone,
      _cpfProf,
      _admissao,
      _pos,
      _cursos,
      _faltasJ,
      _faltasI,
      _nascimentoProf,
      _rgProf,
      _maeProf,
      _enderecoProf,
      _cepProf,
      _pis,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final n = ref.read(professoresRedeProvider.notifier);
    final p = Professor(
      id: _original?.id ?? n.novoId('prof'),
      nome: _nome.text.trim(),
      matriculaFuncional: _matricula.text.trim(),
      escolaId: _escola!,
      funcao: _funcao,
      vinculo: _vinculo,
      formacao: _formacao.text.trim(),
      cargaHoraria: int.parse(_carga.text),
      componente: _componente.text.trim(),
      etapas: [
        for (final e in Etapa.values)
          if (_etapas.contains(e)) e,
      ],
      email: _email.text.trim(),
      telefone: _telefone.text.trim(),
      cpf: _cpfProf.text.trim(),
      admissao: _admissao.text.trim(),
      escolaridade: _escolaridade,
      posGraduacao: _pos.text.trim(),
      formacaoContinuada: [
        for (final c in _cursos.text.split(';'))
          if (c.trim().isNotEmpty) c.trim(),
      ],
      faltasJustificadas: int.tryParse(_faltasJ.text) ?? 0,
      faltasInjustificadas: int.tryParse(_faltasI.text) ?? 0,
      documentos: {..._documentos},
      dataNascimento: _nascimentoProf.text.trim(),
      sexo: _sexoProf,
      corRaca: _corProf,
      rg: _rgProf.text.trim(),
      nomeMae: _maeProf.text.trim(),
      endereco: _enderecoProf.text.trim(),
      cep: _cepProf.text.trim(),
      pisPasep: _pis.text.trim(),
      turnos: {..._turnosProf},
    );
    n.salvar(p);
    _avisar(
      context,
      _original == null ? 'Professor cadastrado' : 'Cadastro atualizado',
    );
    irSubstituindo(context, '/professores/${p.id}');
  }

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    return PaginaGestao(
      titulo: _original == null ? 'Novo professor' : 'Editar professor',
      subtitulo: _original?.nome ?? 'Profissional do magistério da rede',
      voltar: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Secao('Profissional', Icons.badge_rounded, [
                _Largo(
                  TextFormField(
                    controller: _nome,
                    validator: _obrigatorio,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nome completo *',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _matricula,
                  validator: _obrigatorio,
                  decoration: const InputDecoration(
                    labelText: 'Matrícula funcional *',
                  ),
                ),
                TextFormField(
                  controller: _cpfProf,
                  validator: _cpf,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.cpf],
                  decoration: const InputDecoration(labelText: 'CPF'),
                ),
                TextFormField(
                  controller: _rgProf,
                  decoration: const InputDecoration(labelText: 'RG'),
                ),
                TextFormField(
                  controller: _nascimentoProf,
                  validator: (v) => _data(v, opcional: true),
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.data],
                  decoration: const InputDecoration(
                    labelText: 'Data de nascimento',
                    hintText: 'dd/mm/aaaa',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _sexoProf,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Sexo'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Não informado')),
                    DropdownMenuItem(
                      value: 'Feminino',
                      child: Text('Feminino'),
                    ),
                    DropdownMenuItem(
                      value: 'Masculino',
                      child: Text('Masculino'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _sexoProf = v ?? ''),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _corProf,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cor/raça (autodeclarada)',
                  ),
                  items: [
                    for (final c in coresRacas)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _corProf = v ?? _corProf),
                ),
                TextFormField(
                  controller: _maeProf,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome da mãe',
                    helperText: 'Filiação pedida no Educacenso',
                  ),
                ),
                TextFormField(
                  controller: _pis,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.nis],
                  decoration: const InputDecoration(labelText: 'PIS/PASEP'),
                ),
                _Largo(
                  TextFormField(
                    controller: _enderecoProf,
                    decoration: const InputDecoration(
                      labelText: 'Endereço',
                      hintText: 'Rua, número — bairro — cidade',
                    ),
                  ),
                ),
                CampoCep(
                  controller: _cepProf,
                  validator: _validaCep,
                  preencher: (e) =>
                      _enderecoProf.text = '${e.logradouro}, — ${e.bairro}',
                ),
                TextFormField(
                  controller: _admissao,
                  validator: (v) => _data(v, opcional: true),
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.data],
                  decoration: const InputDecoration(
                    labelText: 'Admissão na rede',
                    hintText: 'dd/mm/aaaa',
                  ),
                ),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  validator: _validaEmail,
                  decoration: const InputDecoration(labelText: 'E-mail'),
                ),
                TextFormField(
                  controller: _telefone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [MascaraNumerica.telefone],
                  validator: _validaTelefone,
                  decoration: const InputDecoration(labelText: 'Telefone'),
                ),
              ]),
              _Secao('Formação', Icons.school_rounded, [
                TextFormField(
                  controller: _formacao,
                  validator: _obrigatorio,
                  decoration: const InputDecoration(
                    labelText: 'Graduação *',
                    hintText: 'Ex.: Pedagogia',
                  ),
                ),
                DropdownButtonFormField<Escolaridade>(
                  initialValue: _escolaridade,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Maior titulação',
                  ),
                  items: [
                    for (final e in Escolaridade.values)
                      DropdownMenuItem(value: e, child: Text(e.rotulo)),
                  ],
                  onChanged: (v) =>
                      setState(() => _escolaridade = v ?? _escolaridade),
                ),
                _Largo(
                  TextFormField(
                    controller: _pos,
                    decoration: const InputDecoration(
                      labelText: 'Pós-graduação',
                      hintText: 'Ex.: Especialização em Educação Especial',
                    ),
                  ),
                ),
                _Largo(
                  TextFormField(
                    controller: _cursos,
                    decoration: const InputDecoration(
                      labelText: 'Formação continuada',
                      hintText: 'Separe os cursos com ponto e vírgula',
                    ),
                  ),
                ),
              ]),
              _Secao('Lotação', Icons.apartment_rounded, [
                _Largo(
                  DropdownButtonFormField<String>(
                    initialValue: _escola,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Unidade *'),
                    items: [
                      for (final e in escolas)
                        DropdownMenuItem(
                          value: e.id,
                          child: Text(e.nome, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _escola = v),
                  ),
                ),
                DropdownButtonFormField<FuncaoProfessor>(
                  initialValue: _funcao,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Função'),
                  items: [
                    for (final f in FuncaoProfessor.values)
                      DropdownMenuItem(value: f, child: Text(f.rotulo)),
                  ],
                  onChanged: (v) => setState(() => _funcao = v ?? _funcao),
                ),
                DropdownButtonFormField<VinculoProfessor>(
                  initialValue: _vinculo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Vínculo'),
                  items: [
                    for (final v in VinculoProfessor.values)
                      DropdownMenuItem(value: v, child: Text(v.rotulo)),
                  ],
                  onChanged: (v) => setState(() => _vinculo = v ?? _vinculo),
                ),
                TextFormField(
                  controller: _carga,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n == null || n < 1 || n > 60
                        ? 'Entre 1 e 60 horas'
                        : null;
                  },
                  decoration: const InputDecoration(
                    labelText: 'Carga horária semanal *',
                    suffixText: 'h',
                  ),
                ),
                if (_funcao == FuncaoProfessor.especialista)
                  TextFormField(
                    controller: _componente,
                    validator: _obrigatorio,
                    decoration: const InputDecoration(
                      labelText: 'Componente curricular *',
                      hintText: 'Ex.: Arte, Educação Física, Inglês',
                    ),
                  ),
                _Largo(
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Etapas:',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      for (final e in Etapa.values)
                        FilterChip(
                          label: Text(e.curto),
                          selected: _etapas.contains(e),
                          onSelected: (v) => setState(
                            () => v ? _etapas.add(e) : _etapas.remove(e),
                          ),
                        ),
                    ],
                  ),
                ),
                _Largo(
                  _Chips<String>(
                    rotulo: 'Turnos de trabalho',
                    opcoes: turnosEscolares,
                    nome: (t) => t,
                    marcados: _turnosProf,
                    alterar: (t, v) => setState(
                      () => v ? _turnosProf.add(t) : _turnosProf.remove(t),
                    ),
                  ),
                ),
              ]),
              _Secao('Frequência e documentação', Icons.fact_check_rounded, [
                TextFormField(
                  controller: _faltasJ,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Faltas justificadas no ano',
                    helperText: 'Atestado, licença, convocação',
                  ),
                ),
                TextFormField(
                  controller: _faltasI,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Faltas injustificadas no ano',
                  ),
                ),
                _Largo(
                  _Chips<DocumentoProfessor>(
                    rotulo: 'Documentos entregues à Secretaria',
                    opcoes: DocumentoProfessor.values,
                    nome: (d) => d.rotulo,
                    marcados: _documentos,
                    alterar: (d, v) => setState(
                      () => v ? _documentos.add(d) : _documentos.remove(d),
                    ),
                  ),
                ),
              ]),
              _Acoes(
                salvar: _salvar,
                rotulo: _original == null ? 'Cadastrar' : 'Salvar',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Atalho usado nas listas: botão "Cadastrar".
class BotaoCadastrar extends StatelessWidget {
  const BotaoCadastrar({super.key, required this.rotulo, required this.rota});
  final String rotulo;
  final String rota;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: () => context.go(rota),
    icon: const Icon(Icons.add_rounded, size: 18),
    label: Text(rotulo),
  );
}

/// Cor da etiqueta da unidade (creche rosa, EMEB azul).
Color corDoTipo(TipoUnidade t) =>
    t == TipoUnidade.creche ? CorGestao.rosa : CorGestao.primary;

// ── conta a pagar / a receber ───────────────────────────────────────────

const categoriasConta = [
  'Alimentação escolar',
  'Transporte escolar',
  'Manutenção das unidades',
  'Material pedagógico',
  'Remuneração dos profissionais',
  'Repasse federal',
  'Convênio',
  'Outros',
];

const fontesRecurso = [
  'FUNDEB',
  'PNAE',
  'PNAE + recursos próprios',
  'PNATE',
  'PNATE + recursos próprios',
  'PDDE',
  'Salário-educação',
  'Recursos próprios (MDE)',
  'Recursos estaduais',
];

class CadastroContaScreen extends ConsumerStatefulWidget {
  const CadastroContaScreen({super.key, this.tipo = TipoConta.pagar});
  final TipoConta tipo;

  @override
  ConsumerState<CadastroContaScreen> createState() =>
      _CadastroContaScreenState();
}

class _CadastroContaScreenState extends ConsumerState<CadastroContaScreen> {
  final _form = GlobalKey<FormState>();
  late var _tipo = widget.tipo;
  final _descricao = TextEditingController();
  final _favorecido = TextEditingController();
  final _valor = TextEditingController();
  final _vencimento = TextEditingController();
  final _documento = TextEditingController();
  String _categoria = categoriasConta.first;
  String _fonte = fontesRecurso.first;
  String _escola = '';

  @override
  void dispose() {
    for (final c in [
      _descricao,
      _favorecido,
      _valor,
      _vencimento,
      _documento,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final n = ref.read(contasRedeProvider.notifier);
    n.salvar(
      ContaFinanceira(
        id: n.novoId(_tipo == TipoConta.pagar ? 'cp' : 'cr'),
        tipo: _tipo,
        descricao: _descricao.text.trim(),
        favorecido: _favorecido.text.trim(),
        categoria: _categoria,
        fonte: _fonte,
        valor: lerReais(_valor.text)!,
        vencimento: lerData(_vencimento.text)!,
        documento: _documento.text.trim(),
        escolaId: _escola.isEmpty ? null : _escola,
      ),
    );
    _avisar(context, 'Conta lançada');
    irSubstituindo(context, '/financeiro?aba=${_tipo.name}');
  }

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasProvider);
    final pagar = _tipo == TipoConta.pagar;
    return PaginaGestao(
      titulo: 'Nova conta',
      subtitulo: 'Lançamento de despesa ou de receita da educação',
      voltar: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Secao('Lançamento', Icons.receipt_long_rounded, [
                _Largo(
                  SegmentedButton<TipoConta>(
                    segments: const [
                      ButtonSegment(
                        value: TipoConta.pagar,
                        label: Text('A pagar'),
                        icon: Icon(Icons.north_east_rounded),
                      ),
                      ButtonSegment(
                        value: TipoConta.receber,
                        label: Text('A receber'),
                        icon: Icon(Icons.south_west_rounded),
                      ),
                    ],
                    selected: {_tipo},
                    onSelectionChanged: (s) => setState(() => _tipo = s.first),
                  ),
                ),
                _Largo(
                  TextFormField(
                    controller: _descricao,
                    validator: _obrigatorio,
                    decoration: InputDecoration(
                      labelText: 'Descrição *',
                      hintText: pagar
                          ? 'Ex.: Gêneros alimentícios de novembro'
                          : 'Ex.: PNAE — 9ª parcela',
                    ),
                  ),
                ),
                TextFormField(
                  controller: _favorecido,
                  validator: _obrigatorio,
                  decoration: InputDecoration(
                    labelText: pagar ? 'Fornecedor *' : 'Quem repassa *',
                  ),
                ),
                TextFormField(
                  controller: _documento,
                  decoration: const InputDecoration(
                    labelText: 'Documento',
                    hintText: 'NF, empenho, contrato ou ofício',
                  ),
                ),
                TextFormField(
                  controller: _valor,
                  validator: (v) =>
                      (lerReais(v ?? '') ?? 0) <= 0 ? 'Informe o valor' : null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Valor *',
                    prefixText: 'R\$ ',
                  ),
                ),
                TextFormField(
                  controller: _vencimento,
                  validator: (v) => _data(v, futuro: true),
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MascaraNumerica.data],
                  decoration: InputDecoration(
                    labelText: pagar ? 'Vencimento *' : 'Previsão *',
                    hintText: 'dd/mm/aaaa',
                  ),
                ),
              ]),
              _Secao('Classificação', Icons.category_rounded, [
                DropdownButtonFormField<String>(
                  initialValue: _categoria,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  items: [
                    for (final c in categoriasConta)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _categoria = v!),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _fonte,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Fonte do recurso',
                  ),
                  items: [
                    for (final f in fontesRecurso)
                      DropdownMenuItem(value: f, child: Text(f)),
                  ],
                  onChanged: (v) => setState(() => _fonte = v!),
                ),
                _Largo(
                  DropdownButtonFormField<String>(
                    initialValue: _escola,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Unidade (se for de uma escola só)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Rede toda'),
                      ),
                      for (final e in escolas)
                        DropdownMenuItem(
                          value: e.id,
                          child: Text(e.nome, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _escola = v ?? ''),
                  ),
                ),
              ]),
              _Acoes(salvar: _salvar, rotulo: 'Lançar conta'),
            ],
          ),
        ),
      ],
    );
  }
}

/// CEP que completa o endereço pelo ViaCEP ao chegar nos 8 dígitos (item
/// 905 do TR), ou pelo botão da lupa.
class CampoCep extends ConsumerStatefulWidget {
  const CampoCep({
    super.key,
    required this.controller,
    required this.preencher,
    this.validator,
  });
  final TextEditingController controller;
  final ValueChanged<EnderecoCep> preencher;
  final FormFieldValidator<String>? validator;

  @override
  ConsumerState<CampoCep> createState() => _CampoCepState();
}

class _CampoCepState extends ConsumerState<CampoCep> {
  var _buscando = false;
  String? _aviso;
  String _ultimo = '';

  Future<void> _buscar() async {
    final cep = soDigitos(widget.controller.text);
    if (cep.length != 8 || _buscando) return;
    _ultimo = cep;
    setState(() {
      _buscando = true;
      _aviso = null;
    });
    final e = await ref.read(buscarCepProvider)(cep);
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _aviso = e == null
          ? 'CEP não encontrado — preencha o endereço à mão'
          : '${e.cidade}/${e.uf}';
    });
    if (e != null) widget.preencher(e);
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    keyboardType: TextInputType.number,
    inputFormatters: const [MascaraNumerica.cep],
    validator: widget.validator,
    onChanged: (v) {
      final d = soDigitos(v);
      if (d.length == 8 && d != _ultimo) _buscar();
    },
    decoration: InputDecoration(
      labelText: 'CEP',
      hintText: '16700-000',
      helperText: _aviso,
      suffixIcon: _buscando
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : IconButton(
              tooltip: 'Buscar endereço pelo CEP',
              onPressed: _buscar,
              icon: const Icon(Icons.search_rounded),
            ),
    ),
  );
}

/// Aviso de cadastro já existente, com atalho pra abrir os dados (item 471).
class _JaCadastrado extends ConsumerWidget {
  const _JaCadastrado({required this.existente});
  final AlunoEscolar? existente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = existente;
    if (a == null) return const SizedBox.shrink();
    final escola = escolaPorId(ref.watch(escolasRedeProvider), a.escolaId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardGestao(
        icone: Icons.person_search_rounded,
        corIcone: CorGestao.warning,
        titulo: 'Este aluno já tem cadastro na rede',
        subtitulo:
            '${a.nome} · nasc. ${a.dataNascimento} · ${escola?.nome ?? ''}',
        acao: FilledButton.tonal(
          onPressed: () => context.go('/alunos/${a.id}/editar'),
          child: const Text('Carregar dados'),
        ),
        child: const Text(
          'Use o cadastro existente pra não duplicar o aluno. A matrícula '
          'nova é feita a partir dele.',
        ),
      ),
    );
  }
}
