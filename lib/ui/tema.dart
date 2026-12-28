import 'package:flutter/material.dart';

import '../art/boneco.dart';

export '../art/boneco.dart' show tinta;

const amarelo = Color(0xFFFFC928);
const amareloFundo = Color(0xFFF2B310);
const vermelho = Color(0xFFD9342B);
const azul = Color(0xFF2559C7);
const verde = Color(0xFF1F7F45);

ThemeData temaDoJogo() {
  const forma = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
    side: BorderSide(color: tinta, width: 2.5),
  );
  const letra = TextStyle(fontFamily: 'Condensada', fontWeight: FontWeight.w700, fontSize: 19);
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Condensada',
    scaffoldBackgroundColor: amarelo,
    colorScheme: ColorScheme.fromSeed(seedColor: azul, primary: azul, error: vermelho, surface: Colors.white, onSurface: tinta),
    textTheme: const TextTheme(
      displaySmall: TextStyle(fontSize: 46, height: 0.95, fontWeight: FontWeight.w700, letterSpacing: -0.8),
      headlineSmall: TextStyle(fontSize: 25, height: 1.1, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 19, height: 1.15, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 18, height: 1.3),
      bodyMedium: TextStyle(fontSize: 16, height: 1.3),
      labelLarge: letra,
    ).apply(bodyColor: tinta, displayColor: tinta),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: azul,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFE9DDB4),
        disabledForegroundColor: const Color(0xFF6B6048),
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: forma,
        textStyle: letra,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: tinta,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: forma,
        side: const BorderSide(color: tinta, width: 2.5),
        textStyle: letra,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: tinta, minimumSize: const Size(48, 46), textStyle: letra.copyWith(fontSize: 17)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: tinta, width: 2.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: tinta, width: 2.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: azul, width: 3)),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, constraints: BoxConstraints(maxWidth: 560)),
  );
}
