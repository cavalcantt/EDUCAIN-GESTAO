import 'dart:typed_data';

/// Fora do navegador não há webcam pela página.
Future<Uint8List?> fotoWebcam() async => null;

/// Fora do navegador não há arquivos arrastados.
void Function() ouvirArquivosSoltos(
  void Function(List<(String, Uint8List)>) aoSoltar,
) => () {};
