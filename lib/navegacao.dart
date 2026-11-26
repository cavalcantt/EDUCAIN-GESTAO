import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Caminho que o usuário fez, tela por tela. O "voltar" usa isto pra
/// retornar à tela que chamou (e não à tela "pai" da rota: o histórico
/// aberto pela ficha do aluno volta pra ficha, não pra Relatórios).
class HistoricoNavegacao {
  HistoricoNavegacao._();

  static final _porRoteador = Expando<HistoricoNavegacao>();

  /// Começa a acompanhar o [roteador].
  static void acompanhar(GoRouter roteador) {
    final h = _porRoteador[roteador] = HistoricoNavegacao._();
    void registrar() =>
        h._registrar(roteador.routerDelegate.currentConfiguration.uri);
    roteador.routerDelegate.addListener(registrar);
  }

  static HistoricoNavegacao? de(GoRouter roteador) => _porRoteador[roteador];

  final _pilha = <String>[];
  var _substituir = false;

  void _registrar(Uri uri) {
    final local = uri.toString();
    if (uri.path == '/entrar') {
      // saiu ou ainda não entrou: o caminho recomeça
      _pilha.clear();
      return;
    }
    if (_substituir) {
      _substituir = false;
      if (_pilha.isNotEmpty) _pilha.removeLast();
      if (_pilha.isEmpty || _pilha.last != local) _pilha.add(local);
      return;
    }
    if (_pilha.isNotEmpty && _pilha.last == local) return;
    if (_pilha.length >= 2 && _pilha[_pilha.length - 2] == local) {
      // voltar do navegador (ou ir de novo à tela anterior): desempilha
      _pilha.removeLast();
      return;
    }
    _pilha.add(local);
    if (_pilha.length > 60) _pilha.removeAt(0);
  }

  /// Tela anterior, se houver.
  String? get anterior => _pilha.length < 2 ? null : _pilha[_pilha.length - 2];
}

/// Volta pra tela que chamou; sem histórico (link aberto direto), sobe um
/// nível na rota.
void voltarTela(BuildContext context) {
  final roteador = GoRouter.maybeOf(context);
  final h = roteador == null ? null : HistoricoNavegacao.de(roteador);
  final anterior = h?.anterior;
  if (roteador == null || h == null || anterior == null) {
    Navigator.of(context).maybePop();
    return;
  }
  h._pilha.removeLast();
  roteador.go(anterior);
}

/// Vai pra [local] tirando a tela atual do histórico: depois de salvar um
/// cadastro, o "voltar" da ficha não reabre o formulário.
void irSubstituindo(BuildContext context, String local) {
  final roteador = GoRouter.of(context);
  HistoricoNavegacao.de(roteador)?._substituir = true;
  roteador.go(local);
}
