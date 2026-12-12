// 웹에서 PNG 바이트를 Blob + ObjectURL로 만들어 브라우저 다운로드를 트리거한다 (2MB+ 대용량 base64 data URL 실패 방지).
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<void> savePngImpl(List<int> bytes, String fileName) async {
  final u8 = Uint8List.fromList(bytes);
  final blob = web.Blob(
    <JSAny>[u8.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final objectUrl = web.URL.createObjectURL(blob);
  try {
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = objectUrl
      ..download = fileName;
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
  } finally {
    // 브라우저가 다운로드 스트림을 잡을 시간을 준 뒤 ObjectURL 해제
    Future<void>.delayed(const Duration(seconds: 5), () {
      try {
        web.URL.revokeObjectURL(objectUrl);
      } catch (_) {}
    });
  }
}

void openUrlImpl(String url) {
  web.window.open(url, '_blank');
}
