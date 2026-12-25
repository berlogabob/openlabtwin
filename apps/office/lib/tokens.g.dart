// Written by scripts/design_tokens.py from design/tokens/tokens.json: do not edit here.
import 'package:material_ui/material_ui.dart';

const double kSpace4 = 4;
const double kSpace8 = 8;
const double kSpace12 = 12;
const double kSpace16 = 16;
const double kSpace24 = 24;
const double kSpace32 = 32;
const double kRadiusExtraSmall = 4;
const double kRadiusSmall = 8;
const double kRadiusMedium = 12;
const double kRadiusLarge = 16;
const double kRadiusExtraLarge = 28;
const double kElevation0 = 0;
const double kElevation1 = 1;
const double kElevation2 = 3;
const double kElevation3 = 6;
const double kElevation4 = 8;
const double kElevation5 = 12;
const double kIconInline = 16;
const double kIconDense = 18;
const double kIconSmall = 20;
const double kIcon = 24;
const double kIconLarge = 48;
const double kMinTapTarget = 48;

const lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF26261F),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE0DDD2),
  onPrimaryContainer: Color(0xFF1C1C15),
  secondary: Color(0xFF5F5F4E),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE5E4CD),
  onSecondaryContainer: Color(0xFF474838),
  tertiary: Color(0xFF705C2E),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFCDFA6),
  onTertiaryContainer: Color(0xFF574419),
  error: Color(0xFFBA1A1A),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF93000A),
  surface: Color(0xFFFDF9F5),
  onSurface: Color(0xFF1C1C1A),
  onSurfaceVariant: Color(0xFF48473F),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF7F3EF),
  surfaceContainer: Color(0xFFF1EDEA),
  surfaceContainerHigh: Color(0xFFEBE7E4),
  surfaceContainerHighest: Color(0xFFE5E2DE),
  outline: Color(0xFF78776E),
  outlineVariant: Color(0xFFC9C7BC),
  inverseSurface: Color(0xFF31302E),
  onInverseSurface: Color(0xFFF4F0ED),
  inversePrimary: Color(0xFFD7D4CA),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
);

const darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFEBE8DD),
  onPrimary: Color(0xFF1C1C15),
  primaryContainer: Color(0xFF48473F),
  onPrimaryContainer: Color(0xFFEBE8DD),
  secondary: Color(0xFFC9C8B2),
  onSecondary: Color(0xFF313122),
  secondaryContainer: Color(0xFF474838),
  onSecondaryContainer: Color(0xFFE5E4CD),
  tertiary: Color(0xFFDFC38C),
  onTertiary: Color(0xFF3E2E04),
  tertiaryContainer: Color(0xFF574419),
  onTertiaryContainer: Color(0xFFFCDFA6),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF141312),
  onSurface: Color(0xFFE5E2DE),
  onSurfaceVariant: Color(0xFFC9C7BC),
  surfaceContainerLowest: Color(0xFF0E0E0D),
  surfaceContainerLow: Color(0xFF1C1C1A),
  surfaceContainer: Color(0xFF20201E),
  surfaceContainerHigh: Color(0xFF2B2A28),
  surfaceContainerHighest: Color(0xFF353533),
  outline: Color(0xFF929188),
  outlineVariant: Color(0xFF48473F),
  inverseSurface: Color(0xFFE5E2DE),
  onInverseSurface: Color(0xFF31302E),
  inversePrimary: Color(0xFF48473F),
  scrim: Color(0xFF000000),
  shadow: Color(0xFF000000),
);

/// Colours with a meaning of their own, beside Material's roles: our red (brand), what a card is (lesson, booking, event) and how
/// something is doing (success, warning; an error is `ColorScheme.error`).
class LabColors {
  const LabColors._({
    required this.brand,
    required this.onBrand,
    required this.brandContainer,
    required this.onBrandContainer,
    required this.lesson,
    required this.onLesson,
    required this.lessonContainer,
    required this.onLessonContainer,
    required this.booking,
    required this.onBooking,
    required this.bookingContainer,
    required this.onBookingContainer,
    required this.event,
    required this.onEvent,
    required this.eventContainer,
    required this.onEventContainer,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  final Color brand, onBrand, brandContainer, onBrandContainer, lesson, onLesson, lessonContainer, onLessonContainer, booking, onBooking, bookingContainer, onBookingContainer, event, onEvent, eventContainer, onEventContainer, success, onSuccess, successContainer, onSuccessContainer, warning, onWarning, warningContainer, onWarningContainer;

  static const light = LabColors._(
    brand: Color(0xFFB4271F),
    onBrand: Color(0xFFFFFFFF),
    brandContainer: Color(0xFFFFDAD5),
    onBrandContainer: Color(0xFF6F362F),
    lesson: Color(0xFFB4271F),
    onLesson: Color(0xFFFFFFFF),
    lessonContainer: Color(0xFFFFDAD5),
    onLessonContainer: Color(0xFF6F362F),
    booking: Color(0xFF1E5CB3),
    onBooking: Color(0xFFFFFFFF),
    bookingContainer: Color(0xFFD7E2FF),
    onBookingContainer: Color(0xFF2F4671),
    event: Color(0xFF006E2C),
    onEvent: Color(0xFFFFFFFF),
    eventContainer: Color(0xFFBEEFBE),
    onEventContainer: Color(0xFF25502C),
    success: Color(0xFF1B6D24),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFC2EEB9),
    onSuccessContainer: Color(0xFF2A4F28),
    warning: Color(0xFF8A5100),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFFDCBD),
    onWarningContainer: Color(0xFF663D0B),
  );

  static const dark = LabColors._(
    brand: Color(0xFFFFB4AA),
    onBrand: Color(0xFF690003),
    brandContainer: Color(0xFF6F362F),
    onBrandContainer: Color(0xFFFFDAD5),
    lesson: Color(0xFFFFB4AA),
    onLesson: Color(0xFF690003),
    lessonContainer: Color(0xFF6F362F),
    onLessonContainer: Color(0xFFFFDAD5),
    booking: Color(0xFFACC7FF),
    onBooking: Color(0xFF002F67),
    bookingContainer: Color(0xFF2F4671),
    onBookingContainer: Color(0xFFD7E2FF),
    event: Color(0xFF58E076),
    onEvent: Color(0xFF003913),
    eventContainer: Color(0xFF25502C),
    onEventContainer: Color(0xFFBEEFBE),
    success: Color(0xFF88D982),
    onSuccess: Color(0xFF003909),
    successContainer: Color(0xFF2A4F28),
    onSuccessContainer: Color(0xFFC2EEB9),
    warning: Color(0xFFFFB86E),
    onWarning: Color(0xFF492900),
    warningContainer: Color(0xFF663D0B),
    onWarningContainer: Color(0xFFFFDCBD),
  );

  static LabColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;
}

const labTextTheme = TextTheme(
  displayLarge: TextStyle(fontSize: 57, fontWeight: FontWeight.w400, height: 1.12, letterSpacing: -0.25),
  displayMedium: TextStyle(fontSize: 45, fontWeight: FontWeight.w400, height: 1.16, letterSpacing: 0),
  displaySmall: TextStyle(fontSize: 36, fontWeight: FontWeight.w400, height: 1.22, letterSpacing: 0),
  headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w400, height: 1.25, letterSpacing: 0),
  headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w400, height: 1.29, letterSpacing: 0),
  headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w400, height: 1.33, letterSpacing: 0),
  titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w400, height: 1.27, letterSpacing: 0),
  titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.5, letterSpacing: 0.15),
  titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.43, letterSpacing: 0.1),
  bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 1.5, letterSpacing: 0.5),
  bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, height: 1.43, letterSpacing: 0.25),
  bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, height: 1.33, letterSpacing: 0.4),
  labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.43, letterSpacing: 0.1),
  labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.33, letterSpacing: 0.5),
  labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, height: 1.45, letterSpacing: 0.5),
);
