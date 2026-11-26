import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../mascaras.dart' show cpfValido;
import 'estado_gestao.dart';
import 'modelos_gestao.dart';

// Prontuário do aluno (TR do PE 056/2026, itens 451 a 494): o que vai além
// da ficha básica — contatos, família extensa, foto, documentos digitais,
// uniforme, dispensas, acesso dos pais ao portal e consistência dos dados.

/// Como o aluno chega à escola. "Passe escolar" e "frota própria" são as
/// duas categorias que o edital pede nas estatísticas (item 494).
enum TipoTransporte {
  nenhum('Não utiliza transporte escolar'),
  passe('Passe escolar (transporte público)'),
  frota('Frota própria do município'),
  terceirizado('Transporte terceirizado pelo município');

  const TipoTransporte(this.rotulo);
  final String rotulo;
}

/// Categorias de veículo do programa Caminho da Escola (FNDE).
enum VeiculoTransporte {
  van('Van/Kombi'),
  micro('Micro-ônibus'),
  onibus('Ônibus'),
  bicicleta('Bicicleta'),
  tracao('Tração animal'),
  outro('Outro veículo rodoviário'),
  embarcacao('Embarcação');

  const VeiculoTransporte(this.rotulo);
  final String rotulo;
}

enum MobilidadeReduzida {
  nao('Não possui'),
  cadeirante('Usa cadeira de rodas'),
  apoio('Usa muleta, bengala ou andador'),
  temporaria('Mobilidade reduzida temporária'),
  outra('Outra');

  const MobilidadeReduzida(this.rotulo);
  final String rotulo;
}

enum AcessoInternet {
  nenhum('Sem acesso'),
  limitada('Limitada'),
  movel('Só pelos dados móveis do celular'),
  bandaLarga('Banda larga em casa');

  const AcessoInternet(this.rotulo);
  final String rotulo;
}

/// Certidão de nascimento: o modelo novo (a partir de 2010) tem a
/// matrícula de 32 dígitos; o antigo, livro, folha e termo (item 468).
class Certidao {
  const Certidao({
    this.modeloNovo = true,
    this.matricula = '',
    this.municipio = '',
    this.uf = 'SP',
    this.emissao,
    this.livro = '',
    this.folha = '',
    this.termo = '',
    this.comarca = '',
    this.distrito = '',
  });
  final bool modeloNovo;
  final String matricula;
  final String municipio;
  final String uf;
  final DateTime? emissao;
  final String livro;
  final String folha;
  final String termo;
  final String comarca;
  final String distrito;

  bool get completa => modeloNovo
      ? matriculaCertidaoValida(matricula) && municipio.isNotEmpty
      : livro.isNotEmpty && folha.isNotEmpty && termo.isNotEmpty;
}

class ContatoExtra {
  const ContatoExtra({
    required this.id,
    required this.nome,
    this.parentesco = '',
    this.telefone = '',
    this.email = '',
    this.whatsapp = false,
  });
  final String id;
  final String nome;
  final String parentesco;
  final String telefone;
  final String email;
  final bool whatsapp;
}

class MembroFamilia {
  const MembroFamilia({
    required this.id,
    required this.nome,
    required this.parentesco,
    this.telefone = '',
    this.guardaLegal = false,
    this.observacao = '',
  });
  final String id;
  final String nome;
  final String parentesco;
  final String telefone;
  final bool guardaLegal;
  final String observacao;
}

class AnexoProntuario {
  const AnexoProntuario({
    required this.id,
    required this.nome,
    required this.tamanho,
    required this.enviadoEm,
    required this.enviadoPor,
    this.bytes,
  });
  final String id;
  final String nome;
  final int tamanho;
  final DateTime enviadoEm;
  final String enviadoPor;
  final Uint8List? bytes;
}

class ItemUniforme {
  const ItemUniforme({
    required this.id,
    required this.ano,
    required this.peca,
    required this.tamanho,
    required this.quantidade,
    required this.entregueEm,
  });
  final String id;
  final int ano;
  final String peca;
  final String tamanho;
  final int quantidade;
  final DateTime entregueEm;
}

class DispensaDisciplina {
  const DispensaDisciplina({
    required this.id,
    required this.disciplina,
    required this.motivo,
    this.outrosMotivos = '',
    required this.registradaEm,
  });
  final String id;
  final String disciplina;
  final String motivo;
  final String outrosMotivos;
  final DateTime registradaEm;
}

const pecasUniforme = [
  'Camiseta manga curta',
  'Camiseta manga longa',
  'Bermuda',
  'Calça',
  'Agasalho (jaqueta)',
  'Meia',
  'Tênis',
];

const tamanhosUniforme = [
  '2',
  '4',
  '6',
  '8',
  '10',
  '12',
  '14',
  '16',
  'P',
  'M',
  'G',
  'GG',
];

const motivosDispensa = [
  'Atestado médico (Educação Física)',
  'Aluno trabalhador (Lei 10.793/2003)',
  'Gestante ou com prole',
  'Prestação de serviço militar',
  'Convicção religiosa (Ensino Religioso facultativo)',
  'Outro',
];

class ProntuarioAluno {
  const ProntuarioAluno({
    required this.alunoId,
    this.raDigito = '',
    this.raUf = 'SP',
    this.codigoInep = '',
    this.rgDigito = '',
    this.rgUf = 'SP',
    this.rgOrgao = 'SSP',
    this.rgEmissao,
    this.certidao = const Certidao(),
    this.transporte = TipoTransporte.nenhum,
    this.veiculo,
    this.necessitaCuidador = false,
    this.mobilidade = MobilidadeReduzida.nao,
    this.complemento = '',
    this.cidade = 'Guararapes',
    this.uf = 'SP',
    this.latitude,
    this.longitude,
    this.telefoneFixo = '',
    this.celular = '',
    this.sms = '',
    this.recado = '',
    this.emailGoogle = '',
    this.emailMicrosoft = '',
    this.emailAlternativo = '',
    this.observacoesContato = '',
    this.maisContatos = const [],
    this.familiaExtensa = const [],
    this.irmaos = const {},
    this.bolsaCpfResponsavel = '',
    this.bolsaNomeResponsavel = '',
    this.bolsaSolicitadaEm,
    this.adultosNaCasa,
    this.criancasNaCasa,
    this.rendaFamiliar,
    this.moraNaCidadeDesde,
    this.foto,
    this.fotoGiro = 0,
    this.anexos = const [],
    this.uniformes = const [],
    this.uniformeNaoInformado = false,
    this.justificativaUniforme = '',
    this.calcado = '',
    this.dispensas = const [],
    this.internet = AcessoInternet.nenhum,
    this.temCelular = false,
    this.temComputador = false,
    this.temTablet = false,
    this.portalUsuario = '',
    this.portalEmail = '',
    this.portalUltimoAcesso,
  });

  final String alunoId;
  final String raDigito;
  final String raUf;

  /// Código do aluno no Censo Escolar (12 dígitos).
  final String codigoInep;
  final String rgDigito;
  final String rgUf;
  final String rgOrgao;
  final DateTime? rgEmissao;
  final Certidao certidao;
  final TipoTransporte transporte;
  final VeiculoTransporte? veiculo;
  final bool necessitaCuidador;
  final MobilidadeReduzida mobilidade;
  final String complemento;
  final String cidade;
  final String uf;
  final double? latitude;
  final double? longitude;
  final String telefoneFixo;
  final String celular;
  final String sms;
  final String recado;
  final String emailGoogle;
  final String emailMicrosoft;
  final String emailAlternativo;
  final String observacoesContato;
  final List<ContatoExtra> maisContatos;
  final List<MembroFamilia> familiaExtensa;

  /// Ids de irmãos matriculados na rede.
  final Set<String> irmaos;
  final String bolsaCpfResponsavel;
  final String bolsaNomeResponsavel;
  final DateTime? bolsaSolicitadaEm;
  final int? adultosNaCasa;
  final int? criancasNaCasa;
  final double? rendaFamiliar;
  final int? moraNaCidadeDesde;
  final Uint8List? foto;

  /// Quartos de volta (0 a 3) aplicados à foto.
  final int fotoGiro;
  final List<AnexoProntuario> anexos;
  final List<ItemUniforme> uniformes;
  final bool uniformeNaoInformado;
  final String justificativaUniforme;
  final String calcado;
  final List<DispensaDisciplina> dispensas;
  final AcessoInternet internet;
  final bool temCelular;
  final bool temComputador;
  final bool temTablet;
  final String portalUsuario;
  final String portalEmail;
  final DateTime? portalUltimoAcesso;

  bool get temGeolocalizacao => latitude != null && longitude != null;

  ProntuarioAluno copiar({
    String? raDigito,
    String? raUf,
    String? codigoInep,
    String? rgDigito,
    String? rgUf,
    String? rgOrgao,
    DateTime? rgEmissao,
    Certidao? certidao,
    TipoTransporte? transporte,
    VeiculoTransporte? veiculo,
    bool limparVeiculo = false,
    double? latitude,
    double? longitude,
    bool? necessitaCuidador,
    MobilidadeReduzida? mobilidade,
    String? complemento,
    String? cidade,
    String? uf,
    String? telefoneFixo,
    String? celular,
    String? sms,
    String? recado,
    String? emailGoogle,
    String? emailMicrosoft,
    String? emailAlternativo,
    String? observacoesContato,
    List<ContatoExtra>? maisContatos,
    List<MembroFamilia>? familiaExtensa,
    Set<String>? irmaos,
    String? bolsaCpfResponsavel,
    String? bolsaNomeResponsavel,
    DateTime? bolsaSolicitadaEm,
    int? adultosNaCasa,
    int? criancasNaCasa,
    double? rendaFamiliar,
    int? moraNaCidadeDesde,
    Uint8List? foto,
    bool apagarFoto = false,
    int? fotoGiro,
    List<AnexoProntuario>? anexos,
    List<ItemUniforme>? uniformes,
    bool? uniformeNaoInformado,
    String? justificativaUniforme,
    String? calcado,
    List<DispensaDisciplina>? dispensas,
    AcessoInternet? internet,
    bool? temCelular,
    bool? temComputador,
    bool? temTablet,
    String? portalUsuario,
    String? portalEmail,
    DateTime? portalUltimoAcesso,
    bool zerarPortal = false,
  }) => ProntuarioAluno(
    alunoId: alunoId,
    raDigito: raDigito ?? this.raDigito,
    raUf: raUf ?? this.raUf,
    codigoInep: codigoInep ?? this.codigoInep,
    rgDigito: rgDigito ?? this.rgDigito,
    rgUf: rgUf ?? this.rgUf,
    rgOrgao: rgOrgao ?? this.rgOrgao,
    rgEmissao: rgEmissao ?? this.rgEmissao,
    certidao: certidao ?? this.certidao,
    transporte: transporte ?? this.transporte,
    veiculo: limparVeiculo ? null : veiculo ?? this.veiculo,
    necessitaCuidador: necessitaCuidador ?? this.necessitaCuidador,
    mobilidade: mobilidade ?? this.mobilidade,
    complemento: complemento ?? this.complemento,
    cidade: cidade ?? this.cidade,
    uf: uf ?? this.uf,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    telefoneFixo: telefoneFixo ?? this.telefoneFixo,
    celular: celular ?? this.celular,
    sms: sms ?? this.sms,
    recado: recado ?? this.recado,
    emailGoogle: emailGoogle ?? this.emailGoogle,
    emailMicrosoft: emailMicrosoft ?? this.emailMicrosoft,
    emailAlternativo: emailAlternativo ?? this.emailAlternativo,
    observacoesContato: observacoesContato ?? this.observacoesContato,
    maisContatos: maisContatos ?? this.maisContatos,
    familiaExtensa: familiaExtensa ?? this.familiaExtensa,
    irmaos: irmaos ?? this.irmaos,
    bolsaCpfResponsavel: bolsaCpfResponsavel ?? this.bolsaCpfResponsavel,
    bolsaNomeResponsavel: bolsaNomeResponsavel ?? this.bolsaNomeResponsavel,
    bolsaSolicitadaEm: bolsaSolicitadaEm ?? this.bolsaSolicitadaEm,
    adultosNaCasa: adultosNaCasa ?? this.adultosNaCasa,
    criancasNaCasa: criancasNaCasa ?? this.criancasNaCasa,
    rendaFamiliar: rendaFamiliar ?? this.rendaFamiliar,
    moraNaCidadeDesde: moraNaCidadeDesde ?? this.moraNaCidadeDesde,
    foto: apagarFoto ? null : foto ?? this.foto,
    fotoGiro: apagarFoto ? 0 : fotoGiro ?? this.fotoGiro,
    anexos: anexos ?? this.anexos,
    uniformes: uniformes ?? this.uniformes,
    uniformeNaoInformado: uniformeNaoInformado ?? this.uniformeNaoInformado,
    justificativaUniforme: justificativaUniforme ?? this.justificativaUniforme,
    calcado: calcado ?? this.calcado,
    dispensas: dispensas ?? this.dispensas,
    internet: internet ?? this.internet,
    temCelular: temCelular ?? this.temCelular,
    temComputador: temComputador ?? this.temComputador,
    temTablet: temTablet ?? this.temTablet,
    portalUsuario: zerarPortal ? '' : portalUsuario ?? this.portalUsuario,
    portalEmail: zerarPortal ? '' : portalEmail ?? this.portalEmail,
    portalUltimoAcesso: zerarPortal
        ? null
        : portalUltimoAcesso ?? this.portalUltimoAcesso,
  );
}

// ── validações oficiais ─────────────────────────────────────────────────

String soDigitos(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Cartão Nacional de Saúde (regra do DATASUS: definitivo começa com 1 ou
/// 2; provisório com 7, 8 ou 9; soma ponderada múltipla de 11).
bool cnsValido(String cns) {
  final d = soDigitos(cns);
  if (d.length != 15 || !'12789'.contains(d[0])) return false;
  var s = 0;
  for (var i = 0; i < 15; i++) {
    s += int.parse(d[i]) * (15 - i);
  }
  return s % 11 == 0;
}

/// NIS/PIS (pesos 3 2 9 8 7 6 5 4 3 2, da Caixa).
bool nisValido(String nis) {
  final d = soDigitos(nis);
  if (d.length != 11) return false;
  const pesos = [3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  var s = 0;
  for (var i = 0; i < 10; i++) {
    s += int.parse(d[i]) * pesos[i];
  }
  final r = 11 - s % 11;
  return (r >= 10 ? 0 : r) == int.parse(d[10]);
}

/// Matrícula da certidão do modelo novo (Provimento CNJ 63/2017): 32
/// dígitos, com o ano do registro nas posições 11 a 14. Os dois dígitos
/// verificadores (31 e 32) não são conferidos: o algoritmo não está no
/// texto público do provimento.
bool matriculaCertidaoValida(String m) {
  final d = soDigitos(m);
  if (d.length != 32) return false;
  final ano = int.parse(d.substring(10, 14));
  return ano >= 1900 && ano <= DateTime.now().year;
}

// ── CEP (ViaCEP) ─────────────────────────────────────────────────────────

class EnderecoCep {
  const EnderecoCep({
    required this.cep,
    required this.logradouro,
    required this.bairro,
    required this.cidade,
    required this.uf,
  });
  final String cep;
  final String logradouro;
  final String bairro;
  final String cidade;
  final String uf;
}

/// Busca o endereço pelo CEP no ViaCEP (item 905). Nulo se não achar ou
/// sem internet.
Future<EnderecoCep?> buscarCepViaCep(String cep) async {
  final d = soDigitos(cep);
  if (d.length != 8) return null;
  try {
    final r = await http
        .get(Uri.parse('https://viacep.com.br/ws/$d/json/'))
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    if (j['erro'] != null) return null;
    return EnderecoCep(
      cep: j['cep'] as String? ?? cep,
      logradouro: j['logradouro'] as String? ?? '',
      bairro: j['bairro'] as String? ?? '',
      cidade: j['localidade'] as String? ?? '',
      uf: j['uf'] as String? ?? '',
    );
  } catch (_) {
    return null;
  }
}

/// Trocável nos testes (sem rede).
final buscarCepProvider = Provider<Future<EnderecoCep?> Function(String)>(
  (ref) => buscarCepViaCep,
);

// ── exemplos ─────────────────────────────────────────────────────────────

/// Dados fictícios. Telefones com o DDD 18 de Guararapes; e-mails no
/// domínio reservado de exemplo; RA no formato da SED (número + dígito +
/// UF); código INEP do aluno com 12 dígitos.
Map<String, ProntuarioAluno> prontuariosDemo() => {
  'al-1': ProntuarioAluno(
    alunoId: 'al-1',
    raDigito: '4',
    codigoInep: '163842017745',
    rgDigito: 'X',
    rgEmissao: DateTime(2022, 3, 15),
    complemento: 'Casa 2',
    telefoneFixo: '(18) 3606-4412',
    celular: '(18) 99714-2208',
    sms: '(18) 99714-2208',
    recado: 'Avó Lourdes — (18) 99603-1187',
    emailGoogle: 'tereza.silveira@example.com',
    observacoesContato: 'Mãe trabalha em turno; preferir mensagem.',
    maisContatos: const [
      ContatoExtra(
        id: 'ct-1',
        nome: 'Lourdes Aparecida Silveira',
        parentesco: 'Avó',
        telefone: '(18) 99603-1187',
        whatsapp: true,
      ),
    ],
    familiaExtensa: const [
      MembroFamilia(
        id: 'fx-1',
        nome: 'Lourdes Aparecida Silveira',
        parentesco: 'Avó materna',
        telefone: '(18) 99603-1187',
        observacao: 'Busca o aluno às quartas-feiras.',
      ),
    ],
    adultosNaCasa: 2,
    criancasNaCasa: 2,
    moraNaCidadeDesde: 2015,
    internet: AcessoInternet.bandaLarga,
    temCelular: true,
    temComputador: true,
    uniformes: [
      ItemUniforme(
        id: 'un-1',
        ano: 2026,
        peca: 'Camiseta manga curta',
        tamanho: '12',
        quantidade: 2,
        entregueEm: DateTime(2026, 2, 9),
      ),
      ItemUniforme(
        id: 'un-2',
        ano: 2025,
        peca: 'Camiseta manga curta',
        tamanho: '10',
        quantidade: 2,
        entregueEm: DateTime(2025, 2, 14),
      ),
    ],
    calcado: '35',
    portalUsuario: 'tereza.silveira',
    portalEmail: 'tereza.silveira@example.com',
    portalUltimoAcesso: DateTime(2026, 10, 27, 19, 42),
  ),
  'al-2': ProntuarioAluno(
    alunoId: 'al-2',
    raDigito: '7',
    transporte: TipoTransporte.frota,
    veiculo: VeiculoTransporte.micro,
    celular: '(18) 99821-6634',
    sms: '(18) 99821-6634',
    bolsaCpfResponsavel: '',
    bolsaNomeResponsavel: 'Maria das Graças Lima',
    bolsaSolicitadaEm: DateTime(2024, 3, 4),
    adultosNaCasa: 1,
    criancasNaCasa: 3,
    rendaFamiliar: 1412,
    moraNaCidadeDesde: 2019,
    internet: AcessoInternet.movel,
    temCelular: true,
    dispensas: [
      DispensaDisciplina(
        id: 'dp-1',
        disciplina: 'Educação Física',
        motivo: 'Atestado médico (Educação Física)',
        outrosMotivos: 'Pós-operatório, até 30/11/2026.',
        registradaEm: DateTime(2026, 9, 22),
      ),
    ],
  ),
  'al-7': ProntuarioAluno(
    alunoId: 'al-7',
    transporte: TipoTransporte.passe,
    uniformeNaoInformado: true,
    justificativaUniforme:
        'Responsável não compareceu na entrega de fevereiro.',
    internet: AcessoInternet.limitada,
    temCelular: true,
  ),
};

// ── estado ───────────────────────────────────────────────────────────────

class ProntuariosNotifier extends Notifier<Map<String, ProntuarioAluno>> {
  @override
  Map<String, ProntuarioAluno> build() => prontuariosDemo();

  ProntuarioAluno de(String alunoId) =>
      state[alunoId] ?? ProntuarioAluno(alunoId: alunoId);

  void salvar(ProntuarioAluno p) => state = {...state, p.alunoId: p};

  void mudar(String alunoId, ProntuarioAluno Function(ProntuarioAluno) f) =>
      salvar(f(de(alunoId)));
}

final prontuariosProvider =
    NotifierProvider<ProntuariosNotifier, Map<String, ProntuarioAluno>>(
      ProntuariosNotifier.new,
    );

final prontuarioProvider = Provider.family<ProntuarioAluno, String>(
  (ref, id) =>
      ref.watch(prontuariosProvider)[id] ?? ProntuarioAluno(alunoId: id),
);

// ── consistência dos dados (itens 493 e 494) ─────────────────────────────

/// Um campo conferido: rótulo e se está faltando/inválido para o aluno.
class CampoConsistencia {
  const CampoConsistencia(this.rotulo, this.problema);
  final String rotulo;
  final bool Function(AlunoEscolar a, ProntuarioAluno p) problema;
}

final camposConsistencia = <CampoConsistencia>[
  CampoConsistencia(
    'Raça/Cor',
    (a, _) => a.corRaca == 'Não declarada' || a.corRaca.isEmpty,
  ),
  CampoConsistencia('Nacionalidade', (a, _) => a.nacionalidade.trim().isEmpty),
  CampoConsistencia(
    'Cidade/UF de nascimento',
    (a, _) => a.naturalidade.trim().isEmpty,
  ),
  CampoConsistencia('Cartão SUS', (a, _) => !cnsValido(a.cartaoSus)),
  CampoConsistencia('CPF', (a, _) => !cpfValido(a.cpf)),
  CampoConsistencia(
    'Certidão de nascimento',
    (a, p) =>
        !(p.certidao.completa || matriculaCertidaoValida(a.certidaoNascimento)),
  ),
  CampoConsistencia('NIS', (a, _) => a.bolsaFamilia && !nisValido(a.nis)),
  CampoConsistencia('RG', (a, _) => a.rg.trim().isEmpty),
  CampoConsistencia(
    'UF do RG',
    (a, p) => a.rg.trim().isNotEmpty && p.rgUf.isEmpty,
  ),
];

/// Estatísticas de completude (item 494): rótulo → quem entra.
final estatisticasConsistencia =
    <(String, bool Function(AlunoEscolar a, ProntuarioAluno p))>[
      ('Sem geolocalização', (a, p) => !p.temGeolocalizacao),
      ('Educação especial', (a, _) => a.deficiencias.isNotEmpty || a.temAee),
      ('Bolsa Família', (a, _) => a.bolsaFamilia),
      ('Passe escolar', (a, p) => p.transporte == TipoTransporte.passe),
      (
        'Frota própria / terceirizado',
        (a, p) =>
            p.transporte == TipoTransporte.frota ||
            p.transporte == TipoTransporte.terceirizado ||
            (a.usaTransporte && p.transporte == TipoTransporte.nenhum),
      ),
    ];

/// Pra unir o aluno ao prontuário nas telas de consistência.
final alunosComProntuarioProvider =
    Provider<List<(AlunoEscolar, ProntuarioAluno)>>((ref) {
      final p = ref.watch(prontuariosProvider);
      return [
        for (final a in ref.watch(alunosProvider))
          (a, p[a.id] ?? ProntuarioAluno(alunoId: a.id)),
      ];
    });
