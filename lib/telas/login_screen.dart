import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_gestao.dart';
import '../cores_gestao.dart';
import '../dados/demo_gestao.dart';
import '../dados/estado_gestao.dart';
import '../widgets_gestao.dart';

/// Entrada: a Secretaria de Educação vê a rede toda; a secretaria escolar
/// cai direto no perfil da própria unidade.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  String? _erro;
  var _ocultar = true;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  void _entrar() {
    final erro = ref
        .read(sessaoProvider.notifier)
        .entrar(_email.text, _senha.text);
    setState(() => _erro = erro);
  }

  void _preencher(String email) => setState(() {
    _email.text = email;
    _senha.text = senhaDemo;
    _erro = null;
  });

  @override
  Widget build(BuildContext context) {
    final escolas = ref.watch(escolasRedeProvider);
    final text = Theme.of(context).textTheme;
    final formulario = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MarcaEducain(),
        const SizedBox(height: 28),
        Text(
          'Entrar',
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        const Text(
          'Secretaria de Educação ou secretaria escolar',
          style: TextStyle(color: CorGestao.textSecondary),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'E-mail',
            prefixIcon: Icon(Icons.alternate_email_rounded),
          ),
          onSubmitted: (_) => _entrar(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _senha,
          obscureText: _ocultar,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Senha',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip: _ocultar ? 'Mostrar senha' : 'Ocultar senha',
              onPressed: () => setState(() => _ocultar = !_ocultar),
              icon: Icon(
                _ocultar
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          onSubmitted: (_) => _entrar(),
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
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _entrar,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          child: const Text('Entrar'),
        ),
        const SizedBox(height: 28),
        const Text(
          'ACESSO DE DEMONSTRAÇÃO',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: CorGestao.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          onTap: () => _preencher(emailSecretariaDemo),
          titulo: 'Secretaria de Educação',
          subtitulo: 'Vê todas as unidades da rede',
          icone: Icons.account_balance_rounded,
          child: const Text(
            emailSecretariaDemo,
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          onTap: () => _preencher(emailSupervisaoDemo),
          titulo: 'Supervisão escolar',
          subtitulo: 'Acompanha a rede e ratifica o que as escolas enviam',
          icone: Icons.verified_user_rounded,
          corIcone: CorGestao.roxo,
          child: const Text(
            emailSupervisaoDemo,
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          onTap: () => _preencher('sup1@educain.app'),
          titulo: 'Supervisor(a) de ensino',
          subtitulo: 'Checklists e termos de visita das escolas vinculadas',
          icone: Icons.supervisor_account_rounded,
          corIcone: CorGestao.ciano,
          child: const Text(
            'sup1@educain.app',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          onTap: () => _preencher('coord01@educain.app'),
          titulo: 'Coordenação pedagógica',
          subtitulo: 'Acompanha e valida o diário da unidade',
          icone: Icons.fact_check_rounded,
          corIcone: CorGestao.laranja,
          child: const Text(
            'coord01@educain.app',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          onTap: () => _preencher('prof01@educain.app'),
          titulo: 'Professor(a)',
          subtitulo: 'Diário de classe das próprias turmas',
          icone: Icons.menu_book_rounded,
          corIcone: CorGestao.success,
          child: const Text(
            'prof01@educain.app',
            style: TextStyle(color: CorGestao.textSecondary),
          ),
        ),
        const SizedBox(height: 8),
        CardGestao(
          titulo: 'Secretaria escolar',
          subtitulo: 'Vê só a própria unidade',
          icone: Icons.school_rounded,
          corIcone: CorGestao.ciano,
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            hint: const Text('Escolha a unidade'),
            decoration: const InputDecoration(labelText: 'Unidade'),
            items: [
              for (final e in escolas)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(e.nome, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) {
              if (id != null) _preencher(emailEscolaDemo(id));
            },
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Senha de todas as contas de demonstração: $senhaDemo',
          style: TextStyle(fontSize: 12, color: CorGestao.textSecondary),
        ),
      ],
    );

    return Scaffold(
      body: Row(
        children: [
          if (ehLargo(context))
            const Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: CorGestao.gradiente),
                child: Padding(
                  padding: EdgeInsets.all(48),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A rede municipal num lugar só',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Matrículas, alunos, professores, Educacenso e '
                        'prestação de contas de cada escola e da rede.',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: AutofillGroup(child: formulario),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
