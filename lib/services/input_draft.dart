// 입력 중인 생년월일 정보를 새로고침해도 잃지 않도록 브라우저 탭 저장소(sessionStorage)에 임시 보관한다.
// 탭을 닫으면 지워지며, 서버로 보내지 않는다. 계산 결과(간지)는 저장하지 않는다.
import 'dart:convert';

import '../models/models.dart';
import 'input_draft_stub.dart'
    if (dart.library.js_interop) 'input_draft_web.dart';

class InputDraft {
  static const _key = 'fate_report_input_draft_v1';

  static void save(UserProfile u, PartnerProfile p) {
    final data = {
      'user': {
        'userName': u.userName,
        'gender': u.gender,
        'birthDate': u.birthDate?.toIso8601String(),
        'calendarType': u.calendarType,
        'birthTime': u.birthTime,
        'birthTimeUnknown': u.birthTimeUnknown,
        'birthPlace': u.birthPlace,
        'applyLocalTime': u.applyLocalTime,
      },
      'partner': {
        'partnerName': p.partnerName,
        'partnerGender': p.partnerGender,
        'partnerBirthDate': p.partnerBirthDate?.toIso8601String(),
        'partnerCalendarType': p.partnerCalendarType,
        'partnerBirthTime': p.partnerBirthTime,
        'partnerBirthTimeUnknown': p.partnerBirthTimeUnknown,
        'partnerBirthPlace': p.partnerBirthPlace,
        'partnerApplyLocalTime': p.partnerApplyLocalTime,
        'relationStatus': p.relationStatus,
      },
    };
    writeDraftImpl(_key, jsonEncode(data));
  }

  /// 저장된 입력이 있으면 [u], [p]에 채워 넣고 true를 돌려준다.
  static bool restoreInto(UserProfile u, PartnerProfile p) {
    final raw = readDraftImpl(_key);
    if (raw == null || raw.isEmpty) return false;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final du = (data['user'] as Map?)?.cast<String, dynamic>() ?? const {};
      final dp = (data['partner'] as Map?)?.cast<String, dynamic>() ?? const {};
      DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;

      u.userName = du['userName'] as String? ?? u.userName;
      u.gender = du['gender'] as String? ?? u.gender;
      u.birthDate = date(du['birthDate']) ?? u.birthDate;
      u.calendarType = du['calendarType'] as String? ?? u.calendarType;
      u.birthTime = du['birthTime'] as String?;
      u.birthTimeUnknown = du['birthTimeUnknown'] as bool? ?? u.birthTimeUnknown;
      u.birthPlace = du['birthPlace'] as String?;
      u.applyLocalTime = du['applyLocalTime'] as bool? ?? u.applyLocalTime;

      p.partnerName = dp['partnerName'] as String? ?? p.partnerName;
      p.partnerGender = dp['partnerGender'] as String? ?? p.partnerGender;
      p.partnerBirthDate = date(dp['partnerBirthDate']) ?? p.partnerBirthDate;
      p.partnerCalendarType =
          dp['partnerCalendarType'] as String? ?? p.partnerCalendarType;
      p.partnerBirthTime = dp['partnerBirthTime'] as String?;
      p.partnerBirthTimeUnknown =
          dp['partnerBirthTimeUnknown'] as bool? ?? p.partnerBirthTimeUnknown;
      p.partnerBirthPlace = dp['partnerBirthPlace'] as String?;
      p.partnerApplyLocalTime =
          dp['partnerApplyLocalTime'] as bool? ?? p.partnerApplyLocalTime;
      p.relationStatus = dp['relationStatus'] as String? ?? p.relationStatus;
      return true;
    } catch (_) {
      return false;
    }
  }
}
