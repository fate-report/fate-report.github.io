// 웹: 탭을 닫으면 지워지는 sessionStorage 사용. 저장소를 쓸 수 없는 환경에서는 조용히 무시한다.
import 'package:web/web.dart' as web;

void writeDraftImpl(String key, String value) {
  try {
    web.window.sessionStorage.setItem(key, value);
  } catch (_) {}
}

String? readDraftImpl(String key) {
  try {
    return web.window.sessionStorage.getItem(key);
  } catch (_) {
    return null;
  }
}
