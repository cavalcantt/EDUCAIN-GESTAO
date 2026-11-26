import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Requisitos tecnológicos gerais (TR do PE 056/2026, itens 11, 12, 16, 17
// e 20): auditoria de logon, foto do usuário, validação de documentos por
// QR Code e envio de mensagens/arquivos por e-mail aos usuários.
//
// Sem servidor, os registros valem para esta sessão do navegador; no ar,
// ficam no banco único do sistema (Supabase).

/// Endereço público usado nos QR Codes de validação.
const urlPublica = 'https://educain-guararapes.web.app';

class Logon {
  const Logon(this.em, this.email, this.nome, this.perfil);
  final DateTime em;
  final String email;
  final String nome;
  final String perfil;
}

class DocumentoEmitido {
  const DocumentoEmitido({
    required this.codigo,
    required this.titulo,
    required this.alvo,
    required this.emitidoEm,
    required this.emissor,
  });
  final String codigo;
  final String titulo;
  final String alvo;
  final DateTime emitidoEm;
  final String emissor;
}

class MensagemEmail {
  const MensagemEmail({
    required this.para,
    required this.assunto,
    required this.texto,
    required this.anexos,
    required this.em,
    required this.de,
  });
  final List<String> para;
  final String assunto;
  final String texto;
  final List<(String, Uint8List)> anexos;
  final DateTime em;
  final String de;
}

class EstadoSistema {
  const EstadoSistema({
    this.logons = const [],
    this.fotos = const {},
    this.documentos = const [],
    this.emails = const [],
  });
  final List<Logon> logons;

  /// e-mail do usuário → foto (12).
  final Map<String, Uint8List> fotos;
  final List<DocumentoEmitido> documentos;
  final List<MensagemEmail> emails;

  EstadoSistema copiar({
    List<Logon>? logons,
    Map<String, Uint8List>? fotos,
    List<DocumentoEmitido>? documentos,
    List<MensagemEmail>? emails,
  }) => EstadoSistema(
    logons: logons ?? this.logons,
    fotos: fotos ?? this.fotos,
    documentos: documentos ?? this.documentos,
    emails: emails ?? this.emails,
  );
}

/// Código curto de validação (hash do conteúdo e do instante).
String codigoValidacao(String titulo, String alvo, DateTime em) => sha256
    .convert(utf8.encode('$titulo|$alvo|${em.microsecondsSinceEpoch}'))
    .toString()
    .substring(0, 12)
    .toUpperCase();

class SistemaNotifier extends Notifier<EstadoSistema> {
  @override
  EstadoSistema build() => const EstadoSistema();

  /// Logon bem-sucedido (11).
  void logon(String email, String nome, String perfil) => state = state.copiar(
    logons: [...state.logons, Logon(DateTime.now(), email, nome, perfil)],
  );

  void foto(String email, Uint8List bytes) =>
      state = state.copiar(fotos: {...state.fotos, email: bytes});

  /// Registra um documento emitido e devolve o código do QR (17).
  String emitir(String titulo, String alvo, String emissor) {
    final em = DateTime.now();
    final c = codigoValidacao(titulo, alvo, em);
    state = state.copiar(
      documentos: [
        ...state.documentos,
        DocumentoEmitido(
          codigo: c,
          titulo: titulo,
          alvo: alvo,
          emitidoEm: em,
          emissor: emissor,
        ),
      ],
    );
    return c;
  }

  DocumentoEmitido? validar(String codigo) => state.documentos
      .where((d) => d.codigo == codigo.trim().toUpperCase())
      .firstOrNull;

  /// Mensagem com anexos para usuários cadastrados (20).
  String? enviarEmail(
    List<String> para,
    String assunto,
    String texto,
    List<(String, Uint8List)> anexos,
    String de,
  ) {
    final validos = [
      for (final p in para)
        if (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(p)) p,
    ];
    if (validos.isEmpty) return 'Escolha ao menos um destinatário';
    if (assunto.trim().isEmpty) return 'Informe o assunto';
    state = state.copiar(
      emails: [
        ...state.emails,
        MensagemEmail(
          para: validos,
          assunto: assunto.trim(),
          texto: texto,
          anexos: anexos,
          em: DateTime.now(),
          de: de,
        ),
      ],
    );
    return null;
  }
}

final sistemaProvider = NotifierProvider<SistemaNotifier, EstadoSistema>(
  SistemaNotifier.new,
);
