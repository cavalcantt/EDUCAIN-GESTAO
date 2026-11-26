import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

// Recursos do navegador que o Flutter não traz prontos: webcam no
// computador (getUserMedia) e arquivos arrastados para a página.

/// Abre a webcam numa camada sobre a página e devolve o JPEG capturado
/// (nulo se o usuário cancelar ou negar a câmera).
Future<Uint8List?> fotoWebcam() async {
  final web.MediaStream stream;
  try {
    stream = await web.window.navigator.mediaDevices
        .getUserMedia(
          web.MediaStreamConstraints(video: true.toJS, audio: false.toJS),
        )
        .toDart;
  } catch (_) {
    return null;
  }
  final pronto = Completer<Uint8List?>();
  final fundo = web.HTMLDivElement()
    ..setAttribute(
      'style',
      'position:fixed;inset:0;z-index:99999;background:rgba(15,23,42,.85);'
          'display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px',
    );
  final video = web.HTMLVideoElement()
    ..autoplay = true
    ..muted = true
    ..setAttribute('playsinline', '')
    ..setAttribute(
      'style',
      'max-width:90vw;max-height:70vh;border-radius:16px;background:#000',
    );
  video.srcObject = stream;
  web.HTMLButtonElement botao(
    String texto,
    String cor,
  ) => web.HTMLButtonElement()
    ..textContent = texto
    ..setAttribute(
      'style',
      'font:600 16px sans-serif;padding:12px 24px;border:0;border-radius:12px;'
          'cursor:pointer;color:#fff;background:$cor',
    );
  final capturar = botao('Capturar foto', '#2563eb');
  final cancelar = botao('Cancelar', '#475569');
  final barra = web.HTMLDivElement()
    ..setAttribute('style', 'display:flex;gap:12px');
  barra
    ..append(capturar)
    ..append(cancelar);
  fundo
    ..append(video)
    ..append(barra);
  web.document.body!.append(fundo);

  void fechar(Uint8List? r) {
    for (final t in stream.getTracks().toDart) {
      t.stop();
    }
    fundo.remove();
    if (!pronto.isCompleted) pronto.complete(r);
  }

  cancelar.onclick = ((web.MouseEvent _) => fechar(null)).toJS;
  capturar.onclick = ((web.MouseEvent _) {
    final w = video.videoWidth, h = video.videoHeight;
    if (w == 0 || h == 0) return;
    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    (canvas.getContext('2d')! as web.CanvasRenderingContext2D).drawImage(
      video,
      0,
      0,
    );
    canvas.toBlob(
      ((web.Blob? b) {
        if (b == null) return fechar(null);
        b.arrayBuffer().toDart.then((buf) => fechar(buf.toDart.asUint8List()));
      }).toJS,
      'image/jpeg',
      .9.toJS,
    );
  }).toJS;
  return pronto.future;
}

/// Recebe arquivos soltos sobre a página enquanto ativo; devolve a função
/// que desliga a escuta.
void Function() ouvirArquivosSoltos(
  void Function(List<(String, Uint8List)>) aoSoltar,
) {
  final sobre = ((web.DragEvent e) => e.preventDefault()).toJS;
  final soltar = ((web.DragEvent e) {
    e.preventDefault();
    final fs = e.dataTransfer?.files;
    if (fs == null || fs.length == 0) return;
    Future.wait([
      for (var i = 0; i < fs.length; i++)
        fs
            .item(i)!
            .arrayBuffer()
            .toDart
            .then((b) => (fs.item(i)!.name, b.toDart.asUint8List())),
    ]).then(aoSoltar);
  }).toJS;
  web.document.addEventListener('dragover', sobre);
  web.document.addEventListener('drop', soltar);
  return () {
    web.document.removeEventListener('dragover', sobre);
    web.document.removeEventListener('drop', soltar);
  };
}
