// 웹이 아닌 환경(테스트 등)에서는 메모리에만 보관한다.
final Map<String, String> _memory = {};

void writeDraftImpl(String key, String value) => _memory[key] = value;

String? readDraftImpl(String key) => _memory[key];
