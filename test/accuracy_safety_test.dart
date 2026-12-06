import 'package:flutter_test/flutter_test.dart';
import 'package:fate_report/manseryeok/saju_calculator.dart';
import 'package:fate_report/models/models.dart';
import 'package:fate_report/services/input_draft.dart';

void main() {
  test('성별은 미리 선택되어 있지 않다', () {
    expect(UserProfile().gender, isEmpty);
    expect(PartnerProfile().partnerGender, isEmpty);
  });

  test('출생지를 고르지 않으면 서울 기준 보정 안내가 나온다', () {
    final noPlace = SajuCalculator.calculate(
        year: 1990, month: 5, day: 10, hour: 14, minute: 0);
    expect(noPlace.boundaryWarnings.any((w) => w.contains('서울 기준')), isTrue);

    final withPlace = SajuCalculator.calculate(
        year: 1990, month: 5, day: 10, hour: 14, minute: 0, placeName: '부산');
    expect(withPlace.boundaryWarnings.any((w) => w.contains('서울 기준')), isFalse);
  });

  test('입력 임시 저장과 복원', () {
    final u = UserProfile()
      ..userName = '테스트'
      ..gender = 'male'
      ..birthDate = DateTime(1990, 5, 10)
      ..calendarType = 'lunar'
      ..birthTime = '14:30'
      ..birthPlace = '부산';
    final p = PartnerProfile()
      ..partnerGender = 'female'
      ..partnerBirthDate = DateTime(1992, 3, 1)
      ..relationStatus = '썸·호감';
    InputDraft.save(u, p);

    final u2 = UserProfile();
    final p2 = PartnerProfile();
    expect(InputDraft.restoreInto(u2, p2), isTrue);
    expect(u2.userName, '테스트');
    expect(u2.gender, 'male');
    expect(u2.birthDate, DateTime(1990, 5, 10));
    expect(u2.calendarType, 'lunar');
    expect(u2.birthTime, '14:30');
    expect(u2.birthPlace, '부산');
    expect(p2.partnerGender, 'female');
    expect(p2.partnerBirthDate, DateTime(1992, 3, 1));
    expect(p2.relationStatus, '썸·호감');
  });
}
