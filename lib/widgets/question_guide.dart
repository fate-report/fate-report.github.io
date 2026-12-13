import 'dart:async';
import 'package:flutter/material.dart';
import 'moon.dart';
import 'fox.dart';
import '../theme/app_theme.dart';

// Local presentation cues only. Never change the question or model prompt.
enum Topic {
  blank('한 가지만 적어도 좋아요.\n비워 두면 전체 흐름을 볼게요.'),
  open('천천히 적어 주세요.\n여기서 듣고 있을게요.'),
  work('일에 관한 이야기군요.\n어떤 선택 앞에 계세요?'),
  money('돈에 관한 이야기군요.\n어떤 점이 마음에 걸려요?'),
  bond('두 분의 이야기군요.\n어떤 순간이 떠오르세요?'),
  timing('시기가 궁금하시군요.\n언제쯤을 생각하세요?'),
  ready('질문을 적어 두었어요.\n이대로 살펴볼까요?');

  const Topic(this.note);
  final String note;
  static Topic of(String text) {
    final q = text.trim();
    if (q.isEmpty) return blank;
    final matches = <Topic>[
      if (RegExp('직장|퇴사|이직|사업|진로|취업|커리어|일에서|직업|창업|승진').hasMatch(q)) work,
      if (RegExp('재물|저축|수입|지출|재정|돈을|돈이|돈 관리').hasMatch(q)) money,
      if (RegExp('연애|배우자|부부|결혼|남자친구|여자친구|연인|이별|재회').hasMatch(q)) bond,
    ];
    if (matches.length == 1) return matches.first;
    if (matches.isEmpty && RegExp('언제|내년|올해|시기|[0-9]{4}년').hasMatch(q)) {
      return timing;
    }
    return q.endsWith('?') || q.endsWith('？') ? ready : open;
  }
}

class QuestionGuide extends StatefulWidget {
  final TextEditingController controller;
  final bool compact;
  const QuestionGuide(this.controller, {super.key, this.compact = false});
  @override
  State<QuestionGuide> createState() => _QuestionGuideState();
}

class _QuestionGuideState extends State<QuestionGuide> {
  late Topic topic;
  Timer? wait;
  @override
  void initState() {
    super.initState();
    bind();
  }

  void bind() {
    topic = Topic.of(widget.controller.text);
    widget.controller.addListener(changed);
  }

  @override
  void didUpdateWidget(QuestionGuide old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      wait?.cancel();
      old.controller.removeListener(changed);
      bind();
    }
  }

  void changed() {
    wait?.cancel();
    final next = Topic.of(widget.controller.text);
    if (topic == next) return;
    wait = Timer(const Duration(milliseconds: 380), () {
      if (mounted) setState(() => topic = next);
    });
  }

  @override
  void dispose() {
    wait?.cancel();
    widget.controller.removeListener(changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resting = topic == Topic.blank || topic == Topic.open;
    if (widget.compact) {
      return Row(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: showFox,
            builder: (_, show, child) =>
                show ? child! : const SizedBox.shrink(),
            child: FoxScene(
              topic.name,
              size: 60,
              night: true,
              action: resting ? FoxAction.listen : FoxAction.consider,
              listening: resting,
              reading: !resting,
              gaze: topic.index % 4,
            ),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                topic.note.replaceAll('\n', ' '),
                style: AppTheme.sans(size: 12.5, color: AppColors.primarySoft),
              ),
            ),
          ),
        ],
      );
    }
    return GuideNote(
      topic.note,
      title: '어떤 이야기를\n나눠 볼까요?',
      action: resting ? FoxAction.listen : FoxAction.consider,
      listening: resting,
      reading: !resting,
      gaze: topic.index % 4,
      season: 2,
    );
  }
}
