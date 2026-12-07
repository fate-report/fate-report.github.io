/// 한국 서머타임(일광절약시간, DST) 보정.
/// 해당 기간에 태어난 경우 시계가 1시간 앞당겨져 있었으므로 1시간을 뺀다.
///
/// 기간 출처 (2026-12-07 대조):
/// - IANA 시간대 데이터베이스 `asia` 파일의 Rule ROK
///   (1955~1960년 종료일은 국가기록원 관보 스캔, 1948년 시작·1988년 시작 시각은 당시 신문으로 확인된 값)
/// - 한국어 위키백과 「한국 표준시」 일광 절약 시간제 실시 시기 표
/// 두 자료 모두 1948~1951년, 1955~1960년, 1987~1988년만 시행으로 적고 있다.
/// (예전 목록에 있던 1954년은 두 자료 어디에도 없어서 뺐다.)
///
/// start는 시계를 앞당긴 순간의 표준시 시각, end는 되돌린 순간의 서머타임 시각이다.
/// - 1948~1960년: 시작일 0시에 1시간 앞당김(0시대가 없음), 종료일 전날 24시에 되돌림(23시대가 두 번).
/// - 1987~1988년: 시작일 2시에 3시로 앞당김(2시대가 없음), 종료일 3시에 2시로 되돌림(2시대가 두 번).
/// 서머타임 시계로 적힌 시각은 [start + 1시간, end) 범위다.
/// 시작 직후 1시간(없던 시각)이 기록에 있다면 아직 시계를 바꾸기 전, 곧 표준시 기록으로 본다.
library;

class DstPeriod {
  final DateTime start;
  final DateTime end;
  const DstPeriod(this.start, this.end);

  /// 서머타임 시계가 실제로 가리킨 첫 시각 (시작 시각 + 1시간)
  DateTime get firstDstClock => start.add(const Duration(hours: 1));
}

/// 한국에서 서머타임이 시행된 기간들.
final List<DstPeriod> koreanDstPeriods = [
  // 1948~1951년
  DstPeriod(DateTime(1948, 6, 1), DateTime(1948, 9, 13)),
  DstPeriod(DateTime(1949, 4, 3), DateTime(1949, 9, 11)),
  DstPeriod(DateTime(1950, 4, 1), DateTime(1950, 9, 10)),
  DstPeriod(DateTime(1951, 5, 6), DateTime(1951, 9, 9)),
  // 1955~1960년 (이때 표준시는 UTC+8:30, 서머타임 중에는 UTC+9:30)
  DstPeriod(DateTime(1955, 5, 5), DateTime(1955, 9, 9)),
  DstPeriod(DateTime(1956, 5, 20), DateTime(1956, 9, 30)),
  DstPeriod(DateTime(1957, 5, 5), DateTime(1957, 9, 22)),
  DstPeriod(DateTime(1958, 5, 4), DateTime(1958, 9, 21)),
  DstPeriod(DateTime(1959, 5, 3), DateTime(1959, 9, 20)),
  DstPeriod(DateTime(1960, 5, 1), DateTime(1960, 9, 18)),
  // 1987~1988년 (서울올림픽 대비) — 새벽 2시 시작, 새벽 3시 종료
  DstPeriod(DateTime(1987, 5, 10, 2), DateTime(1987, 10, 11, 3)),
  DstPeriod(DateTime(1988, 5, 8, 2), DateTime(1988, 10, 9, 3)),
];

/// 해당 일시(그때 시계 시각)가 서머타임 시계 시각이면 true.
/// 시작 직후 없던 1시간은 표준시 기록으로 보므로 false.
bool isDst(DateTime dt) {
  for (final p in koreanDstPeriods) {
    if (!dt.isBefore(p.firstDstClock) && dt.isBefore(p.end)) return true;
  }
  return false;
}

/// 서머타임 보정: 기간이면 1시간을 뺀 시각 반환
DateTime applyDstCorrection(DateTime dt) {
  if (isDst(dt)) {
    return dt.subtract(const Duration(hours: 1));
  }
  return dt;
}

/// 서머타임이 시작·끝나는 날의 애매한 시간이면 안내 문장을 돌려준다.
/// - 시작 직후 1시간: 시계가 건너뛰어 실제로는 없던 시각 (기록이 표준시로 적혔을 수 있음)
/// - 끝나기 직전 1시간: 같은 시각이 두 번 있었음 (서머타임인지 표준시인지 기록만으로 알 수 없음)
String? dstTransitionNote(DateTime dt) {
  for (final p in koreanDstPeriods) {
    if (!dt.isBefore(p.start) && dt.isBefore(p.firstDstClock)) {
      return '[서머타임 시작 시각] ${p.start.year}년 ${p.start.month}월 ${p.start.day}일 이 시간대는 시계를 한 시간 앞당기면서 건너뛰어 실제로는 없던 시각이에요. 시계를 바꾸기 전 표준시 기록으로 보고 계산했어요. 기록이 다르면 시주(경우에 따라 일주)가 달라질 수 있어요.';
    }
    final repeatStart = p.end.subtract(const Duration(hours: 1));
    if (!dt.isBefore(repeatStart) && dt.isBefore(p.end)) {
      return '[서머타임 종료 시각] 이 시간대는 서머타임이 끝나면서 같은 시각이 두 번 있었어요. 서머타임으로 계산했지만, 두 번째(표준시) 시각에 태어났다면 시주(경우에 따라 일주)가 달라질 수 있어요.';
    }
  }
  return null;
}
