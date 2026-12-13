import 'package:flutter/foundation.dart';

import '../content/copy.dart';
import '../models/models.dart';

/// 앱 전역 상태 (선택 카테고리, 입력 중인 프로필 등).
class AppState extends ChangeNotifier {
  AnalysisCategory _selectedCategory = AnalysisCategory.basic;
  AnalysisCategory get selectedCategory => _selectedCategory;

  final UserProfile user = UserProfile();
  final PartnerProfile partner = PartnerProfile();
  final _questions = <AnalysisCategory, String>{};
  final _lovePartner = PartnerProfile();
  PartnerProfile partnerFor(AnalysisCategory c) => c == AnalysisCategory.love
      ? _lovePartner
      : c == AnalysisCategory.compatibility
      ? partner
      : PartnerProfile();
  String? questionFor(AnalysisCategory c) => _questions[c];
  void setQuestion(AnalysisCategory c, String text) {
    _questions[c] = text;
  }

  String get userQuestion => questionFor(selectedCategory) ?? '';
  set userQuestion(String text) => setQuestion(selectedCategory, text);

  void selectCategory(AnalysisCategory c) {
    _selectedCategory = c;
    notifyListeners();
  }
}
