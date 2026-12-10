
// lib/config/app_theme.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

/// ============================================================
/// 🐻 BEARCORD — LIQUID AERO THEME
/// ============================================================
///
/// Основная идея:
/// • Liquid Glass / Aero
/// • Чёрный полупрозрачный интерфейс
/// • BearCord Yellow как акцент
/// • Мягкие границы и большие скругления
/// • Подготовлено для Glassmorphism widgets
///
/// Важно:
/// Сам blur создаётся через BackdropFilter в reusable widgets.
/// ThemeData здесь отвечает за цвета, типографику и компоненты.
/// ============================================================

class AppTheme {
// ============================================================
// 🐻 BEARCORD COLORS
// ============================================================

/// Colors follow the currently selected palette, including legacy widgets.
static bool get isLight => const {'light', 'apple', 'melissa'}.contains(themeNotifier.value);
static bool get _isLight => isLight;
static Map<String, int> get _activePalette => _palettes[themeNotifier.value] ?? _palettes['dark']!;
static Color get primary => Color(_activePalette['accent']!);
static Color get background => Color(_activePalette['bg']!);
static Color get surface => Color(_activePalette['surface']!);
static Color get surfaceLight => Color.lerp(surface, _isLight ? Colors.black : Colors.white, _isLight ? .035 : .09)!;
static Color get surfaceBright => Color.lerp(surface, _isLight ? Colors.black : Colors.white, _isLight ? .07 : .15)!;
static Color get textPrimary => _isLight ? Color(0xFF171717) : Color(0xFFF7F7F7);
static Color get textSecondary => _isLight ? Color(0xFF55565A) : Color(0xFFAAAAAA);
static Color get textMuted => _isLight ? Color(0xFF77787D) : Color(0xFF929292);
static Color get glassBorder => _isLight ? Color(0x2264758B) : Color(0x1FFFFFFF);
static Color get glassBorderStrong => _isLight ? Color(0x3364758B) : Color(0x33FFFFFF);
static Color get divider => _isLight ? Color(0x1F475569) : Color(0x26FFFFFF);

/// Online.
static const Color online = Color(0xFF4ADE80);

/// Offline.
static const Color offline = Color(0xFF666666);

/// Ошибка.
static const Color error = Color(0xFFFF4D5A);

/// Успех.
static const Color success = Color(0xFF4ADE80);

/// Информация.
static const Color info = Color(0xFF60A5FA);

// ============================================================
// 🫧 GLASS COLORS
// ============================================================

/// Основное стекло.
static Color get glass => Colors.white.withValues(alpha: _isLight ? 0.62 : 0.055);

/// Более яркое стекло.
static Color get glassLight => Colors.white.withValues(alpha: _isLight ? 0.78 : 0.085);

/// Стекло для активных элементов.
static Color get glassActive => primary.withValues(alpha: 0.12);

/// Очень лёгкая белая подсветка.
static Color get glassHighlight =>
Colors.white.withValues(alpha: _isLight ? 0.92 : 0.12);

// ============================================================
// 🌑 THEME
// ============================================================

static final ValueNotifier<String> themeNotifier = ValueNotifier<String>('dark');

static ThemeData get darkTheme => forName('dark');

static const Map<String, Map<String, int>> _palettes = {
  'dark': {'bg': 0xFF0D0B05, 'surface': 0xFF151515, 'accent': 0xFFFFD000},
  'light': {'bg': 0xFFF4F4F5, 'surface': 0xFFFFFFFF, 'accent': 0xFFF5B301},
  'contrast': {'bg': 0xFF000000, 'surface': 0xFF0A0A0A, 'accent': 0xFFFFEE00},
  'midnight': {'bg': 0xFF0A0E1A, 'surface': 0xFF0F1422, 'accent': 0xFF6EA8FF},
  'forest': {'bg': 0xFF0A1410, 'surface': 0xFF0F1C17, 'accent': 0xFF4ADE80},
  'rose': {'bg': 0xFF140A10, 'surface': 0xFF1C0F17, 'accent': 0xFFF472B6},
  'mars': {'bg': 0xFF1A1110, 'surface': 0xFF2A1A17, 'accent': 0xFFC1442E},
  'lava': {'bg': 0xFF100A0A, 'surface': 0xFF241616, 'accent': 0xFFF97316},
  'neon': {'bg': 0xFF0A0A0F, 'surface': 0xFF1A1A28, 'accent': 0xFFA3E635},
  'violet': {'bg': 0xFF120C1E, 'surface': 0xFF1E1630, 'accent': 0xFFA855F7},
  'mint': {'bg': 0xFF08120F, 'surface': 0xFF0F1E19, 'accent': 0xFF2DD4BF},
  'ocean': {'bg': 0xFF0A1218, 'surface': 0xFF0F1C24, 'accent': 0xFF38BDF8},
  'dune': {'bg': 0xFF14100A, 'surface': 0xFF1E1810, 'accent': 0xFFF59E0B},
  'coffee': {'bg': 0xFF12100C, 'surface': 0xFF1C1812, 'accent': 0xFFD97706},
  'amour': {'bg': 0xFF0F0709, 'surface': 0xFF1A0E12, 'accent': 0xFFDC2626},
  'space': {'bg': 0xFF0B0D1A, 'surface': 0xFF131729, 'accent': 0xFF818CF8},
  'sunset': {'bg': 0xFF140B10, 'surface': 0xFF1F1219, 'accent': 0xFFFB923C},
  'steel': {'bg': 0xFF0C1014, 'surface': 0xFF131A20, 'accent': 0xFF94A3B8},
  'apple': {'bg': 0xFFF2F3F5, 'surface': 0xFFFFFFFF, 'accent': 0xFF23A55A},
  'melissa': {'bg': 0xFFF0F7F4, 'surface': 0xFFFFFFFF, 'accent': 0xFF14B8A6},
};

static ThemeData forName(String name) {
final palette = _palettes[name] ?? _palettes['dark']!;
final bg = Color(palette['bg']!);
final surfaceColor = Color(palette['surface']!);
final accent = Color(palette['accent']!);
final isLight = name == 'light' || name == 'apple' || name == 'melissa';
final onSurface = isLight ? Color(0xFF171717) : textPrimary;
final muted = isLight ? Color(0xFF626262) : textSecondary;
final panelFill = isLight
    ? Color(0xFFF8F8F9)
    : Colors.white.withValues(alpha: .055);
final outline = isLight
    ? Color(0xFFD8D8DC)
    : Colors.white.withValues(alpha: .12);
return ThemeData(
useMaterial3: true,
brightness: isLight ? Brightness.light : Brightness.dark,

// ----------------------------------------------------------
// COLOR SCHEME
// ----------------------------------------------------------

colorScheme: ColorScheme.fromSeed(
seedColor: accent,
brightness: isLight ? Brightness.light : Brightness.dark,
surface: surfaceColor,
surfaceContainer: isLight ? Color(0xFFF0F1F3) : Color(0xFF1B1B1B),
surfaceContainerHighest: isLight ? Color(0xFFE7E8EB) : Color(0xFF252525),
onSurface: onSurface,
onSurfaceVariant: muted,
outline: outline,
outlineVariant: outline,
),

primaryColor: accent,
scaffoldBackgroundColor: bg,

// ----------------------------------------------------------
// APP BAR
// ----------------------------------------------------------

appBarTheme: AppBarTheme(
backgroundColor: Colors.transparent,
surfaceTintColor: Colors.transparent,
foregroundColor: isLight ? Color(0xFF18181B) : textPrimary,
elevation: 0,
scrolledUnderElevation: 0,
centerTitle: false,

titleTextStyle: TextStyle(
color: isLight ? Color(0xFF18181B) : textPrimary,
fontSize: 20,
fontWeight: FontWeight.w700,
letterSpacing: -0.3,
),

iconTheme: IconThemeData(
color: isLight ? Color(0xFF18181B) : textPrimary,
size: 22,
),
),

// ----------------------------------------------------------
// CARDS
// ----------------------------------------------------------

cardTheme: CardThemeData(
color: panelFill,
surfaceTintColor: Colors.transparent,
elevation: 0,

margin: EdgeInsets.zero,

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(22),

side: BorderSide(
color: outline,
width: 1,
),
),
),

// ----------------------------------------------------------
// ELEVATED BUTTON
// ----------------------------------------------------------

elevatedButtonTheme: ElevatedButtonThemeData(
style: ElevatedButton.styleFrom(
backgroundColor: accent,
foregroundColor: isLight ? Colors.white : Colors.black,

elevation: 0,
shadowColor: Colors.transparent,

minimumSize: Size(0, 50),

padding: EdgeInsets.symmetric(
horizontal: 22,
vertical: 14,
),

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(16),
),

textStyle: TextStyle(
fontSize: 15,
fontWeight: FontWeight.w700,
),
),
),

// ----------------------------------------------------------
// OUTLINED BUTTON
// ----------------------------------------------------------

outlinedButtonTheme: OutlinedButtonThemeData(
style: OutlinedButton.styleFrom(
foregroundColor: onSurface,

minimumSize: Size(0, 48),

padding: EdgeInsets.symmetric(
horizontal: 20,
vertical: 13,
),

side: BorderSide(
color: glassBorderStrong,
width: 1,
),

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(16),
),

textStyle: TextStyle(
fontSize: 15,
fontWeight: FontWeight.w600,
),
),
),

// ----------------------------------------------------------
// TEXT BUTTON
// ----------------------------------------------------------

textButtonTheme: TextButtonThemeData(
style: TextButton.styleFrom(
foregroundColor: accent,

padding: EdgeInsets.symmetric(
horizontal: 14,
vertical: 10,
),

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14),
),

textStyle: TextStyle(
fontSize: 14,
fontWeight: FontWeight.w600,
),
),
),

// ----------------------------------------------------------
// INPUT FIELDS
// ----------------------------------------------------------

inputDecorationTheme: InputDecorationTheme(
filled: true,

fillColor: panelFill,

contentPadding: EdgeInsets.symmetric(
horizontal: 18,
vertical: 16,
),

hintStyle: TextStyle(
color: muted,
fontSize: 15,
),

labelStyle: TextStyle(
color: muted,
fontSize: 14,
),

floatingLabelStyle: TextStyle(
color: accent,
fontWeight: FontWeight.w600,
),

prefixIconColor: muted,
suffixIconColor: muted,

border: OutlineInputBorder(
borderRadius: BorderRadius.circular(17),

borderSide: BorderSide(
color: outline,
width: 1,
),
),

enabledBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(17),

borderSide: BorderSide(
color: outline,
width: 1,
),
),

focusedBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(17),

borderSide: BorderSide(
color: accent,
width: 1.5,
),
),

errorBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(17),

borderSide: BorderSide(
color: error,
width: 1,
),
),

focusedErrorBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(17),

borderSide: BorderSide(
color: error,
width: 1.5,
),
),
),

// ----------------------------------------------------------
// DIALOGS, MENUS AND COMMON SURFACES
// ----------------------------------------------------------

textSelectionTheme: TextSelectionThemeData(cursorColor: accent, selectionColor: accent.withValues(alpha: .25), selectionHandleColor: accent),

// ----------------------------------------------------------
// TEXT
// ----------------------------------------------------------

textTheme: TextTheme(
displayLarge: TextStyle(
fontSize: 34,
fontWeight: FontWeight.w800,
letterSpacing: -1.0,
),

displayMedium: TextStyle(
fontSize: 30,
fontWeight: FontWeight.w800,
letterSpacing: -0.8,
),

displaySmall: TextStyle(
fontSize: 26,
fontWeight: FontWeight.w700,
letterSpacing: -0.5,
),

headlineLarge: TextStyle(
fontSize: 24,
fontWeight: FontWeight.w700,
letterSpacing: -0.4,
),

headlineMedium: TextStyle(
fontSize: 21,
fontWeight: FontWeight.w700,
letterSpacing: -0.2,
),

headlineSmall: TextStyle(
fontSize: 18,
fontWeight: FontWeight.w700,
),

titleLarge: TextStyle(
fontSize: 18,
fontWeight: FontWeight.w700,
),

titleMedium: TextStyle(
fontSize: 16,
fontWeight: FontWeight.w600,
),

titleSmall: TextStyle(
fontSize: 14,
fontWeight: FontWeight.w600,
),

bodyLarge: TextStyle(
fontSize: 16,
fontWeight: FontWeight.w400,
),

bodyMedium: TextStyle(
fontSize: 14,
fontWeight: FontWeight.w400,
),

bodySmall: TextStyle(
fontSize: 12,
fontWeight: FontWeight.w400,
color: muted,
),

labelLarge: TextStyle(
fontSize: 14,
fontWeight: FontWeight.w700,
),

labelMedium: TextStyle(
fontSize: 12,
fontWeight: FontWeight.w600,
),

labelSmall: TextStyle(
fontSize: 11,
fontWeight: FontWeight.w600,
),
).apply(bodyColor: onSurface, displayColor: onSurface),

// ----------------------------------------------------------
// DIVIDERS
// ----------------------------------------------------------

dividerTheme: DividerThemeData(
color: outline,
thickness: 1,
space: 1,
),

dividerColor: outline,

// ----------------------------------------------------------
// ICONS
// ----------------------------------------------------------

iconTheme: IconThemeData(
color: isLight ? Color(0xFF25252A) : textPrimary,
size: 22,
),

// ----------------------------------------------------------
// LIST TILES
// ----------------------------------------------------------

listTileTheme: ListTileThemeData(
contentPadding: EdgeInsets.symmetric(
horizontal: 16,
vertical: 4,
),

minVerticalPadding: 8,

iconColor: isLight ? Color(0xFF62626B) : textSecondary,
textColor: isLight ? Color(0xFF18181B) : textPrimary,

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.all(
Radius.circular(18),
),
),
),

// ----------------------------------------------------------
// DIALOGS
// ----------------------------------------------------------

dialogTheme: DialogThemeData(
backgroundColor: surfaceColor.withValues(alpha: 0.96),
surfaceTintColor: Colors.transparent,

elevation: 0,

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(26),

side: BorderSide(
color: glassBorderStrong,
width: 1,
),
),

titleTextStyle: TextStyle(
color: isLight ? Color(0xFF18181B) : textPrimary,
fontSize: 20,
fontWeight: FontWeight.w700,
),

contentTextStyle: TextStyle(
color: isLight ? Color(0xFF52525B) : textSecondary,
fontSize: 14,
height: 1.4,
),
),

popupMenuTheme: PopupMenuThemeData(
  color: surfaceColor,
  surfaceTintColor: Colors.transparent,
  elevation: 12,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
    side: BorderSide(color: glassBorderStrong),
  ),
  textStyle: TextStyle(color: isLight ? Color(0xFF18181B) : textPrimary, fontSize: 14),
),

// ----------------------------------------------------------
// BOTTOM SHEETS
// ----------------------------------------------------------

bottomSheetTheme: BottomSheetThemeData(
backgroundColor: surfaceColor.withValues(alpha: 0.96),
surfaceTintColor: Colors.transparent,

elevation: 0,

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.vertical(
top: Radius.circular(28),
),
),

showDragHandle: true,

dragHandleColor: Colors.white24,
),

// ----------------------------------------------------------
// SNACKBARS
// ----------------------------------------------------------

snackBarTheme: SnackBarThemeData(
backgroundColor: surfaceColor,

elevation: 0,

behavior: SnackBarBehavior.floating,

shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(16),

side: BorderSide(
color: outline,
),
),

contentTextStyle: TextStyle(
color: isLight ? Color(0xFF18181B) : textPrimary,
fontSize: 14,
fontWeight: FontWeight.w500,
),
),

// ----------------------------------------------------------
// SWITCH
// ----------------------------------------------------------

switchTheme: SwitchThemeData(
thumbColor: WidgetStateProperty.resolveWith(
(states) {
if (states.contains(WidgetState.selected)) {
return Colors.black;
}

return textSecondary;
},
),

trackColor: WidgetStateProperty.resolveWith(
(states) {
if (states.contains(WidgetState.selected)) {
return primary;
}

return surfaceBright;
},
),

trackOutlineColor: WidgetStateProperty.all(
glassBorderStrong,
),
),

// ----------------------------------------------------------
// CHECKBOX
// ----------------------------------------------------------

checkboxTheme: CheckboxThemeData(
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(6),
),

side: BorderSide(
color: textSecondary,
width: 1.5,
),

fillColor: WidgetStateProperty.resolveWith(
(states) {
if (states.contains(WidgetState.selected)) {
return primary;
}

return Colors.transparent;
},
),

checkColor: WidgetStateProperty.all(
Colors.black,
),
),

// ----------------------------------------------------------
// PROGRESS INDICATOR
// ----------------------------------------------------------

progressIndicatorTheme: ProgressIndicatorThemeData(
color: accent,
linearTrackColor: surfaceLight,
circularTrackColor: surfaceLight,
),

// ----------------------------------------------------------
// SCROLLBAR
// ----------------------------------------------------------

scrollbarTheme: ScrollbarThemeData(
thumbColor: WidgetStateProperty.all(
primary.withValues(alpha: 0.65),
),

trackColor: WidgetStateProperty.all(
Colors.white.withValues(alpha: 0.03),
),

thickness: WidgetStateProperty.all(4),

radius: Radius.circular(10),

minThumbLength: 40,
),

// ----------------------------------------------------------
// PAGE TRANSITIONS
// ----------------------------------------------------------

pageTransitionsTheme: PageTransitionsTheme(
builders: {
TargetPlatform.android:
FadeForwardsPageTransitionsBuilder(),
TargetPlatform.iOS:
CupertinoPageTransitionsBuilder(),
TargetPlatform.macOS:
CupertinoPageTransitionsBuilder(),
},
),
);
}

// ============================================================
// 🫧 GLASS DECORATIONS
// ============================================================

/// Основная glass-панель.
static BoxDecoration get glassDecoration {
return BoxDecoration(
color: glass,

borderRadius: BorderRadius.circular(22),

border: Border.all(
color: glassBorderStrong,
width: 1,
),
);
}

/// Активная glass-панель BearCord.
static BoxDecoration get glassActiveDecoration {
return BoxDecoration(
color: glassActive,

borderRadius: BorderRadius.circular(22),

border: Border.all(
color: primary.withValues(alpha: 0.25),
width: 1,
),
);
}

/// Светлая glass-панель.
static BoxDecoration get glassLightDecoration {
return BoxDecoration(
color: glassLight,

borderRadius: BorderRadius.circular(22),

border: Border.all(
color: glassHighlight,
width: 1,
),
);
}

// ============================================================
// 💬 MESSAGE BUBBLES
// ============================================================

/// Сообщение текущего пользователя.
static BoxDecoration get messageBubbleMy {
return BoxDecoration(
color: primary.withValues(alpha: 0.13),

border: Border.all(
color: primary.withValues(alpha: 0.22),
width: 1,
),

borderRadius: BorderRadius.only(
topLeft: Radius.circular(20),
topRight: Radius.circular(20),
bottomLeft: Radius.circular(20),
bottomRight: Radius.circular(6),
),
);
}

/// Сообщение другого пользователя.
static BoxDecoration get messageBubbleOther {
return BoxDecoration(
color: Colors.white.withValues(alpha: 0.055),

border: Border.all(
color: Colors.white.withValues(alpha: 0.09),
width: 1,
),

borderRadius: BorderRadius.only(
topLeft: Radius.circular(20),
topRight: Radius.circular(20),
bottomLeft: Radius.circular(6),
bottomRight: Radius.circular(20),
),
);
}

// ============================================================
// ✏️ CHAT INPUT
// ============================================================

static BoxDecoration get inputField {
return BoxDecoration(
color: Colors.white.withValues(alpha: 0.065),

borderRadius: BorderRadius.circular(26),

border: Border.all(
color: Colors.white.withValues(alpha: 0.11),
width: 1,
),
);
}

// ============================================================
// 🃏 CARDS
// ============================================================

static BoxDecoration get cardDecoration {
return BoxDecoration(
color: glass,

borderRadius: BorderRadius.circular(22),

border: Border.all(
color: glassBorderStrong,
width: 1,
),
);
}

// ============================================================
// 👤 AVATAR
// ============================================================

static Decoration get avatarDecoration {
return BoxDecoration(
shape: BoxShape.circle,

border: Border.all(
color: primary.withValues(alpha: 0.35),
width: 2,
),
);
}

// ============================================================
// 🟢 ONLINE AVATAR
// ============================================================

static Decoration get onlineAvatarDecoration {
return BoxDecoration(
shape: BoxShape.circle,

border: Border.all(
color: online.withValues(alpha: 0.8),
width: 2,
),

boxShadow: [
BoxShadow(
color: online.withValues(alpha: 0.22),
blurRadius: 10,
spreadRadius: 1,
),
],
);
}

// ============================================================
// 🟡 PRIMARY GLOW
// ============================================================

static List<BoxShadow> get primaryGlow {
return [
BoxShadow(
color: primary.withValues(alpha: 0.18),
blurRadius: 22,
spreadRadius: 1,
),
];
}

// ============================================================
// 🌫️ GLASS SHADOW
// ============================================================

static List<BoxShadow> get glassShadow {
return [
BoxShadow(
color: Colors.black.withValues(alpha: 0.28),
blurRadius: 28,
offset: Offset(0, 10),
),
];
}

// ============================================================
// 🫧 GLASS BLUR
// ============================================================

/// Стандартный blur для glass-компонентов.
static ImageFilter get glassBlur {
return ImageFilter.blur(
sigmaX: 18,
sigmaY: 18,
);
}

/// Более сильный blur для крупных панелей.
static ImageFilter get strongGlassBlur {
return ImageFilter.blur(
sigmaX: 28,
sigmaY: 28,
);
}
}
