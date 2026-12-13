import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fate_report/widgets/fox.dart';
import 'package:fate_report/models/models.dart';
import 'package:fate_report/content/copy.dart';
import 'package:fate_report/services/input_draft.dart';
import 'package:fate_report/services/app_state.dart';

void main() {
  test('본인 정보와 수동 명식은 유지하고 상담 질문, 상대와 토글을 분리한다', () {
    final app = AppState();
    final user = app.user
      ..gender = 'female'
      ..birthDate = DateTime(1998, 5, 15)
      ..manualOverride = true
      ..dayPillar = '갑자';
    for (final c in AnalysisCategory.values) {
      final partner = app.partnerFor(c)..partnerName = c.name;
      app.selectCategory(c);
      app.userQuestion = c.name;
      InputDraft.save(
        user,
        partner,
        category: c,
        userQuestion: c.name,
        includePartnerInLove: c == AnalysisCategory.love,
      );
    }
    for (final c in AnalysisCategory.values) {
      final me = UserProfile();
      final p = PartnerProfile();
      expect(InputDraft.restoreInto(me, p, category: c), true);
      expect(me.birthDate, user.birthDate);
      expect(me.dayPillar, '갑자');
      expect(p.partnerName, c.name);
      app.selectCategory(c);
      expect(app.userQuestion, c.name);
      final extra = InputDraft.readUiExtras(category: c);
      expect(extra.userQuestion, c.name);
      expect(extra.includePartnerInLove, c == AnalysisCategory.love);
    }
  });
  test('비운 질문이 다른 상담에 남지 않는다', () {
    final app = AppState();
    for (final q in ['old', '']) {
      InputDraft.save(
        app.user,
        app.partner,
        category: AnalysisCategory.basic,
        userQuestion: q,
      );
    }
    expect(
      InputDraft.readUiExtras(category: AnalysisCategory.basic).userQuestion,
      '',
    );
  });
  testWidgets('동작 줄이기에서 첫 프레임에 정지하고 일반 동작도 종료한다', (t) async {
    await t.runAsync(loadFoxArt);
    for (final disabled in [true, false]) {
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: disabled),
          child: Center(child: FoxScene('cue-$disabled')),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(t.hasRunningAnimations, !disabled);
      await t.pump(const Duration(seconds: 2));
      expect(t.hasRunningAnimations, false);
    }
  });

  testWidgets('백여우를 누르면 한 번만 다시 움직이고 동작 줄이기는 유지한다', (t) async {
    await t.runAsync(loadFoxArt);
    for (final reduced in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: const Center(child: ReplayFox(FoxScene('replay'))),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byType(ReplayFox), warnIfMissed: !reduced);
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      expect(t.hasRunningAnimations, !reduced);
      await t.pump(const Duration(seconds: 2));
      expect(t.hasRunningAnimations, false);
    }
  });
}
