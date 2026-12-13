import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:fate_report/widgets/fox.dart';

void main() {
  test('꼬리의 관절은 차례로 움직이고 모든 자세가 원화로 돌아온다', () {
    final peaks = <int>[];
    for (final joint in [0, 1, 2]) {
      double peak = 0;
      int tick = 0;
      for (int i = 0; i < 180; i++) {
        final angle = Plume.at(i / 180, joint).abs();
        if (angle > peak) {
          peak = angle;
          tick = i;
        }
      }
      expect(peak, greaterThan(.08));
      peaks.add(tick);
    }
    expect(peaks[0], lessThan(peaks[1]));
    expect(peaks[1], lessThan(peaks[2]));
    for (final a in FoxAction.values) {
      final rest = FoxPose.sample(a, 3, 1);
      expect(rest.values, everyElement(closeTo(0, 1e-6)));
      final start = FoxPose.sample(a, 0, .31);
      final next = FoxPose.sample(FoxAction.time, 1, 0, from: start);
      expect(next.values, start.values);
    }
  });
  test('시선과 눈 감김은 별개이며 질문을 들은 뒤에는 눈을 뜬다', () {
    expect(FoxPose.sample(FoxAction.pillar, 0, .15).look, isNegative);
    expect(FoxPose.sample(FoxAction.pillar, 3, .15).look, isPositive);
    expect(FoxPose.sample(FoxAction.listen, 2, .42).blink, 1);
    expect(FoxPose.sample(FoxAction.listen, 2, .75).blink, 0);
  });
  test('양쪽 귀가 따로 움직이고 시선과 꼬리 끝은 서로 다른 시점에 도달한다', () {
    for (final action in FoxAction.values) {
      final poses = List.generate(
        189,
        (i) => FoxPose.sample(action, 3, i / 188),
      );
      int peak(double Function(FoxPose) get) {
        int index = 0;
        for (int i = 1; i < poses.length; i++) {
          if (get(poses[i]).abs() > get(poses[index]).abs()) index = i;
        }
        return index;
      }

      final near = peak((p) => p.ear);
      final far = peak((p) => p.farEar);
      expect(far - near, greaterThan(5), reason: action.name);
      expect(peak((p) => p.tip), greaterThan(peak((p) => p.root)));
      expect(poses[near].ear, greaterThan(.05));
      expect(poses[far].farEar, greaterThan(.04));
      for (final pose in poses) {
        expect(pose.blink, inInclusiveRange(0, 1));
        expect(pose.values.every((n) => n.isFinite), isTrue);
      }
    }
  });
  testWidgets('빠른 명식 변경과 동작 줄이기 전환에서 그리기가 끝난다', (t) async {
    await t.runAsync(loadFoxArt);
    for (int i = 0; i < 9; i++) {
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: i == 8),
          child: Center(
            child: FoxScene('p-$i', gaze: i % 4, action: FoxAction.pillar),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 79));
      expect(t.takeException(), isNull);
    }
    expect(t.hasRunningAnimations, isFalse);
  });
}
