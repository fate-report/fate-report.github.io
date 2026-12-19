import 'package:flutter/material.dart';

/// 디자인 시스템 v3 - 한지 라이트(Hanji Light).
/// 한지 아이보리 바탕 + 먹색 잉크 + 깊은 황토 포인트 + 주홍 인감(命) 한 점.
/// 기존 토큰 이름은 유지하고 값만 바꿔 모든 화면이 한 번에 새 팔레트를 따른다.
/// 글자에 쓰이는 색(primary, ink70, mutedForeground, gold, goldInk, seal)은
/// 흰 카드·한지 바탕 모두에서 WCAG AA(4.5:1) 이상이다.
class AppColors {
  static const background = Color(0xFFF6F1E7);
  static const backgroundAlt = Color(0xFFEFE8DB);
  static const card = Color(0xFFFFFFFF);
  static const primary = Color(0xFF1D2533);
  static const primarySoft = Color(0xFF343D4E);
  static const accent = Color(0xFF2F3A4E);
  static const accentSoft = Color(0xFF6A7488);

  /// 깊은 황토 포인트 (진행 막대·아이콘·eyebrow 라벨). 글자로 써도 AA 대비 확보.
  static const gold = Color(0xFF84652C);
  static const goldInk = Color(0xFF84652C);

  /// 어두운 배경(먹색 버튼·인감) 위에서만 쓰는 밝은 금색.
  static const goldLight = Color(0xFFE4CF9A);

  /// 주홍 인감 포인트 (命 도장·대표 행동). 화면당 한두 곳에만 쓴다.
  static const seal = Color(0xFFB8432F);

  /// 카드·입력칸 테두리용 얇은 한지 결 선.
  static const line = Color(0xFFE6DFD2);

  static const muted = Color(0xFFEFE9DE);
  static const mutedForeground = Color(0xFF6B675E);
  static const ink70 = Color(0xD91D2533);

  static const signalGreen = Color(0xFF4E8F6A);
  static const signalYellow = Color(0xFFC99A2E);
  static const signalRed = Color(0xFFC0564B);
  static const signalGray = Color(0xFFA9A397);

  static const goodBg = Color(0xFFEAF2EC);
  static const riskBg = Color(0xFFF7EFE0);
  static const noticeBg = Color(0xFFEEEAE2);

  /// 오행 색 (목·화·토·금·수). 큰 한자에 써도 한지 바탕에서 3:1 이상 대비.
  static const elementColors = <String, Color>{
    '목': Color(0xFF3F7A57),
    '화': Color(0xFFB4503C),
    '토': Color(0xFF9A7426),
    '금': Color(0xFF5E6779),
    '수': Color(0xFF2F5F8A),
  };
}

class AppRadius {
  static const double card = 20.0;
  static const double chip = 14.0;
  static const double button = 16.0;
}

class AppGradients {
  /// 사진을 쓸 수 없을 때의 먹빛 대체 배경.
  static const night = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF141A26), Color(0xFF1D2533), Color(0xFF3A4458)],
  );

  /// 한지 바탕은 단색으로 둔다.
  static const page = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.background, AppColors.background],
  );

  /// 주홍 인감 버튼 (대표 행동 1개).
  static const gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFC4513B), Color(0xFFAA3C29)],
  );

  /// 먹색 기본 버튼.
  static const primaryBtn = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A3344), Color(0xFF1D2533)],
  );

  /// 황토 → 주홍으로 번지는 얇은 장식 선.
  static const hairline = LinearGradient(
    colors: [Color(0xFF84652C), Color(0xFFB8432F)],
  );
}

class AppShadows {
  static List<BoxShadow> get card => [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.05),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.03),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> get elevated => [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.18),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ];

  static List<BoxShadow> get gold => [
        BoxShadow(
          color: AppColors.seal.withValues(alpha: 0.26),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ];
}

class AppTheme {
  /// 웹 index.html의 CSS 서브셋(display=swap) + 시스템 한글 글꼴 폴백으로 첫 화면 지연 없이 즉시 렌더링
  static const String _sansFamily = 'Noto Sans KR';
  static const List<String> _sansFallback = [
    'Apple SD Gothic Neo',
    'Malgun Gothic',
    '맑은 고딕',
    'sans-serif',
  ];
  static const String _serifFamily = 'Noto Serif KR';
  static const List<String> _serifFallback = [
    'AppleMyungjo',
    'Batang',
    '바탕',
    'serif',
  ];

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    final textTheme = base.textTheme.apply(
      fontFamily: _sansFamily,
      fontFamilyFallback: _sansFallback,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.primary,
        secondary: AppColors.seal,
        surface: AppColors.card,
        surfaceTint: Colors.transparent,
      ),
      textTheme: textTheme,
      dividerColor: AppColors.line,
      // 팝업(출생시간·출생지역·명식 수정)의 기본 버튼도 먹색 팔레트를 따르게 한다.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: sans(weight: FontWeight.w700, color: Colors.white),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: sans(weight: FontWeight.w600, color: AppColors.primary),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: serif(
          size: 17,
          weight: FontWeight.w600,
          color: AppColors.primary,
          letterSpacing: 1,
        ),
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
    );
  }

  static TextStyle serif({
    double size = 20,
    FontWeight weight = FontWeight.w700,
    Color? color,
    Color? backgroundColor,
    double height = 1.4,
    double letterSpacing = 0,
  }) =>
      TextStyle(
        fontFamily: _serifFamily,
        fontFamilyFallback: _serifFallback,
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.primary,
        backgroundColor: backgroundColor,
        height: height,
        letterSpacing: letterSpacing,
      );

  static TextStyle sans({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    Color? color,
    Color? backgroundColor,
    double height = 1.6,
    double letterSpacing = 0,
  }) =>
      TextStyle(
        fontFamily: _sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.ink70,
        backgroundColor: backgroundColor,
        height: height,
        letterSpacing: letterSpacing,
      );
}
