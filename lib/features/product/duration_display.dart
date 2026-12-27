import '../../core/arabic_count.dart';

/// Standalone passage-length copy only. Never use for source coordinates,
/// transport time, validation, accounting or persistence.
String passageLengthLabel(int ms) => ms < 60000
    ? arabicSeconds(ms ~/ 1000)
    : arabicMinutes((ms + 30000) ~/ 60000);

/// Listening labels retain V20's completed-minute policy. Split once, after
/// rounding, without changing credited time, goal attainment or stored values.
int listeningMinutes(int ms) => ms <= 0 ? 0 : ms ~/ 60000;
String listeningDuration(int ms) {
  final minutes = listeningMinutes(ms);
  if (ms > 0 && minutes == 0) return 'أقل من دقيقة';
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  return hours == 0
      ? arabicMinutes(minutes)
      : remainder == 0
      ? arabicHours(hours)
      : '${arabicHours(hours)} و${arabicMinutes(remainder)}';
}

String listeningEquivalence(int ms) =>
    '${listeningDuration(ms)}\n${arabicMinutes(listeningMinutes(ms))}';
