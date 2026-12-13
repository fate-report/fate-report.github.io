import 'package:flutter/material.dart';

/// 디자인 시스템 v2 - 프리미엄 에디토리얼(캔바) 스타일.
/// 밝은 크림/아이보리 베이스 + 딥 네이비/플럼 + 절제된 금색.
class AppColors {
  static const background = Color(0xFFF8F6F0);
  static const backgroundAlt = Color(0xFFF5F0E8);
  static const card = Color(0xFFFFFFFF);
  static const primary = Color(0xFF14283F);
  static const primarySoft = Color(0xFF354963);
  static const accent = Color(0xFF453061);
  static const accentSoft = Color(0xFF6B5488);
  static const gold = Color(0xFFB88C4B);
  static const goldInk = Color(0xFF895D25);
  static const goldLight = Color(0xFFEFCB89);
  static const muted = Color(0xFFF5F2EB);
  static const mutedForeground = Color(0xFF635E53);
  static const ink70 = Color(0xB314283F);

  static const signalGreen = Color(0xFF5FA57E);
  static const signalYellow = Color(0xFFCFA23C);
  static const signalRed = Color(0xFFC97B75);
  static const signalGray = Color(0xFFB0AA9E);

  static const goodBg = Color(0xFFEDF4EE);
  static const riskBg = Color(0xFFF8F1E1);
  static const noticeBg = Color(0xFFF1EFEA);
}

class AppRadius {
  static const double card = 24.0;
  static const double chip = 14.0;
  static const double button = 18.0;
}

class AppGradients {
  static const night = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF14283F), Color(0xFF3A2C52), Color(0xFF6B5488)],
  );

  static const page = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFBF9F4), Color(0xFFF5F1E9)],
  );

  static const gold = LinearGradient(
    colors: [Color(0xFFD9BE72), Color(0xFFB88C4B)],
  );

  static const primaryBtn = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF243F59), Color(0xFF14283F)],
  );
}

class AppShadows {
  static List<BoxShadow> get card => [
    BoxShadow(
      color: const Color(0xFF14283F).withValues(alpha: 0.05),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
    BoxShadow(
      color: const Color(0xFF14283F).withValues(alpha: 0.03),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get elevated => [
    BoxShadow(
      color: const Color(0xFF453061).withValues(alpha: 0.12),
      blurRadius: 40,
      offset: const Offset(0, 18),
    ),
  ];

  static List<BoxShadow> get gold => [
    BoxShadow(
      color: const Color(0xFFB88C4B).withValues(alpha: 0.28),
      blurRadius: 20,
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
        secondary: AppColors.accent,
        surface: AppColors.card,
        surfaceTint: Colors.transparent,
      ),
      textTheme: textTheme,
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: sans(size: 14, weight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: sans(
          size: 14,
          color: AppColors.mutedForeground,
          weight: FontWeight.w500,
        ),
        floatingLabelStyle: sans(
          size: 15,
          color: AppColors.goldInk,
          weight: FontWeight.w600,
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.goldInk, width: 1.5),
        ),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: Color(0xffe0d7ca)),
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
  }) => TextStyle(
    fontFamily: _serifFamily,
    fontFamilyFallback: _serifFallback,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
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
  }) => TextStyle(
    fontFamily: _sansFamily,
    fontFamilyFallback: _sansFallback,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    color: color ?? AppColors.ink70,
    backgroundColor: backgroundColor,
    height: height,
    letterSpacing: letterSpacing,
  );
}
