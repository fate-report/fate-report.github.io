// 입력 중인 생년월일·질문·수동 확정 명식을 새로고침해도 잃지 않도록 브라우저 탭 저장소(sessionStorage)에 임시 보관한다.
// 탭을 닫으면 지워지며, 서버로 보내지 않는다.
import 'dart:convert';

import '../models/models.dart';
import '../content/copy.dart';
import 'input_draft_stub.dart'
    if (dart.library.js_interop) 'input_draft_web.dart';

class InputDraft {
  static const _key = 'fate_report_input_draft_v1';

  static void save(
    UserProfile u,
    PartnerProfile p, {
    AnalysisCategory? category,
    String? userQuestion,
    bool? includePartnerInLove,
  }) {
    final data = <String, dynamic>{
      'user': {
        'userName': u.userName,
        'gender': u.gender,
        'birthDate': u.birthDate?.toIso8601String(),
        'calendarType': u.calendarType,
        'birthTime': u.birthTime,
        'birthTimeUnknown': u.birthTimeUnknown,
        'birthPlace': u.birthPlace,
        'applyLocalTime': u.applyLocalTime,
        'manualOverride': u.manualOverride,
        if (u.manualOverride) ...{
          'yearPillar': u.yearPillar,
          'monthPillar': u.monthPillar,
          'dayPillar': u.dayPillar,
          'hourPillar': u.hourPillar,
          'dayMaster': u.dayMaster,
          'daeunSummary': u.daeunSummary,
          'boundaryWarnings': u.boundaryWarnings,
        },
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
        'partnerManualOverride': p.partnerManualOverride,
        if (p.partnerManualOverride) ...{
          'partnerYearPillar': p.partnerYearPillar,
          'partnerMonthPillar': p.partnerMonthPillar,
          'partnerDayPillar': p.partnerDayPillar,
          'partnerHourPillar': p.partnerHourPillar,
          'partnerDayMaster': p.partnerDayMaster,
          'partnerDaeunSummary': p.partnerDaeunSummary,
          'partnerBoundaryWarnings': p.partnerBoundaryWarnings,
        },
      },
      if (userQuestion != null) 'userQuestion': userQuestion,
      if (includePartnerInLove != null)
        'includePartnerInLove': includePartnerInLove,
    };
    if (category == null) {
      writeDraftImpl(_key, jsonEncode(data));
      return;
    }
    writeDraftImpl(_key, jsonEncode({'user': data.remove('user')}));
    writeDraftImpl('$_key.${category.name}', jsonEncode(data));
  }

  /// 저장된 입력이 있으면 [u], [p]에 채워 넣고 true를 돌려준다.
  static bool restoreInto(
    UserProfile u,
    PartnerProfile p, {
    AnalysisCategory? category,
    bool restoreUser = true,
  }) {
    final raw = readDraftImpl(_key);
    if (raw == null || raw.isEmpty) return false;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final du = (data['user'] as Map?)?.cast<String, dynamic>() ?? const {};
      if (category != null) {
        data['partner'] = _extras(category)['partner'];
      }
      final dp = (data['partner'] as Map?)?.cast<String, dynamic>() ?? const {};
      DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
      List<String> strList(Object? v) =>
          v is List ? v.map((e) => e.toString()).toList() : const [];

      if (restoreUser) {
        u.userName = du['userName'] as String? ?? u.userName;
        u.gender = du['gender'] as String? ?? u.gender;
        u.birthDate = date(du['birthDate']) ?? u.birthDate;
        u.calendarType = du['calendarType'] as String? ?? u.calendarType;
        u.birthTime = du['birthTime'] as String?;
        u.birthTimeUnknown =
            du['birthTimeUnknown'] as bool? ?? u.birthTimeUnknown;
        u.birthPlace = du['birthPlace'] as String?;
        u.applyLocalTime = du['applyLocalTime'] as bool? ?? u.applyLocalTime;
        final uManual = du['manualOverride'] as bool? ?? false;
        u.manualOverride = uManual;
        if (uManual) {
          u.yearPillar = du['yearPillar'] as String?;
          u.monthPillar = du['monthPillar'] as String?;
          u.dayPillar = du['dayPillar'] as String?;
          u.hourPillar = du['hourPillar'] as String?;
          u.dayMaster = du['dayMaster'] as String?;
          u.daeunSummary = du['daeunSummary'] as String? ?? '';
          u.boundaryWarnings = strList(du['boundaryWarnings']);
        }
      }
      if (dp.isEmpty) {
        return true;
      }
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
      final pManual = dp['partnerManualOverride'] as bool? ?? false;
      p.partnerManualOverride = pManual;
      if (pManual) {
        p.partnerYearPillar = dp['partnerYearPillar'] as String?;
        p.partnerMonthPillar = dp['partnerMonthPillar'] as String?;
        p.partnerDayPillar = dp['partnerDayPillar'] as String?;
        p.partnerHourPillar = dp['partnerHourPillar'] as String?;
        p.partnerDayMaster = dp['partnerDayMaster'] as String?;
        p.partnerDaeunSummary = dp['partnerDaeunSummary'] as String? ?? '';
        p.partnerBoundaryWarnings = strList(dp['partnerBoundaryWarnings']);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic> _extras(AnalysisCategory? category) {
    try {
      final raw = readDraftImpl(
        category == null ? _key : '$_key.${category.name}',
      );
      if (raw != null) {
        return jsonDecode(raw) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {};
  }

  static ({String userQuestion, bool? includePartnerInLove}) readUiExtras({
    AnalysisCategory? category,
  }) {
    try {
      final data = _extras(category);
      return (
        userQuestion: (data['userQuestion'] as String?) ?? '',
        includePartnerInLove: data['includePartnerInLove'] as bool?,
      );
    } catch (_) {
      return (userQuestion: '', includePartnerInLove: null);
    }
  }
}
