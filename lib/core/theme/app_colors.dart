import 'package:flutter/material.dart';

/// Soft fintech palette inspired by modern cash-flow apps.
class AppColors {
  AppColors._();

  static const Color teal = Color(0xFF1DB489);
  static const Color tealDark = Color(0xFF0F9F76);
  static const Color tealSoft = Color(0xFFE8F8F3);
  static const Color coral = Color(0xFFF07167);
  static const Color coralSoft = Color(0xFFFFEDEA);
  static const Color pink = Color(0xFFFF6B9D);
  static const Color pinkSoft = Color(0xFFFFE8F1);
  static const Color blue = Color(0xFF5B8DEF);
  static const Color blueSoft = Color(0xFFE8F0FF);
  static const Color orange = Color(0xFFFF9F43);
  static const Color orangeSoft = Color(0xFFFFF1E0);
  static const Color purple = Color(0xFF8B7CF6);
  static const Color purpleSoft = Color(0xFFF0EDFF);
  static const Color yellow = Color(0xFFF5C542);
  static const Color yellowSoft = Color(0xFFFFF8E1);

  static const Color navy = Color(0xFF101828);
  static const Color navyMid = Color(0xFF1A2332);
  static const Color navyLight = Color(0xFF2A3648);
  static const Color charcoal = Color(0xFF111827);
  static const Color slate = Color(0xFF6B7280);
  static const Color mist = Color(0xFFF3F4F6);
  static const Color ice = Color(0xFFF3F0F8);
  static const Color lavender = Color(0xFFEDE7F6);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF1A2332);
  static const Color surfaceDark = Color(0xFF0E1520);

  // Back-compat aliases — chrome accents follow purple Home theme.
  static const Color indigo = purple;
  static const Color indigoSoft = Color(0xFFA99BFA);
  static const Color emerald = teal;
  static const Color emeraldSoft = Color(0xFF4FD1A5);
  static const Color cyan = purple;
  static const Color cyanBright = Color(0xFFA99BFA);
  static const Color lime = Color(0xFF84CC16);
  static const Color amber = orange;
  static const Color violet = purple;
  static const Color fuchsia = pink;
  static const Color sky = blue;
  static const Color rose = coral;
  static const Color softGreen = tealSoft;
  static const Color softRose = coralSoft;
  static const Color softAmber = orangeSoft;
  static const Color softViolet = purpleSoft;

  static const LinearGradient hero = LinearGradient(
    colors: [Color(0xFF7C5CFC), Color(0xFF8B7CF6), Color(0xFF5B8DEF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroWarm = LinearGradient(
    colors: [Color(0xFF8B7CF6), Color(0xFF5B8DEF), Color(0xFFFF9F43)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient income = LinearGradient(
    colors: [Color(0xFF0F9F76), Color(0xFF1DB489)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient expense = LinearGradient(
    colors: [Color(0xFFE85A50), Color(0xFFF07167)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accent = LinearGradient(
    colors: [Color(0xFF8B7CF6), Color(0xFF5B8DEF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient savings = LinearGradient(
    colors: [Color(0xFF7C5CFC), Color(0xFF5B8DEF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient debt = LinearGradient(
    colors: [Color(0xFFF07167), Color(0xFFFF9F43)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient pageWash = LinearGradient(
    colors: [
      Color(0xFFF7F0FF),
      Color(0xFFFFF0F5),
      Color(0xFFEEF7FF),
      Color(0xFFF3F0F8),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient walletPurple = LinearGradient(
    colors: [Color(0xFF7C5CFC), Color(0xFF5B8DEF), Color(0xFF4C6EF5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient walletOrange = LinearGradient(
    colors: [Color(0xFFFF9F43), Color(0xFFFF6B6B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient walletTeal = LinearGradient(
    colors: [Color(0xFF1DB489), Color(0xFF0F9F76)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient walletPink = LinearGradient(
    colors: [Color(0xFFFF6B9D), Color(0xFF8B7CF6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<LinearGradient> walletBanners = const [
    walletPurple,
    walletOrange,
    walletTeal,
    walletPink,
  ];

  static List<Color> chartPalette = const [
    purple,
    blue,
    orange,
    teal,
    pink,
    coral,
    yellow,
  ];
}
