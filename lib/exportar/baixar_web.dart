import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Baixa o arquivo no navegador (pasta de downloads).
void baixarArquivo(Uint8List bytes, String nome, String tipo) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo));
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = nome
    ..click();
  web.URL.revokeObjectURL(url);
}

/// Abre o arquivo numa aba nova (o visualizador de PDF do navegador
/// imprime).
void abrirArquivo(Uint8List bytes, String tipo) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo));
  web.window.open(web.URL.createObjectURL(blob), '_blank');
}
