/// Arabic counted-noun phrases: one and two keep the singular/dual form,
/// 3–10 take the plural of paucity, and 11+ take the singular accusative
/// (التمييز). Zero keeps the plain singular used by the existing labels
/// («0 دقيقة»). Digits stay as they are elsewhere in the app; the dual
/// carries its number in the word itself, so no digit is printed for two.
String arabicCount(
  int count, {
  required String one,
  required String two,
  required String few,
  required String many,
}) => switch (count) {
  0 => '0 $one',
  1 => '1 $one',
  2 => two,
  >= 3 && <= 10 => '$count $few',
  _ => '$count $many',
};

String arabicSeconds(int count) => arabicCount(
  count,
  one: 'ثانية',
  two: 'ثانيتان',
  few: 'ثوانٍ',
  many: 'ثانيةً',
);

String arabicMinutes(int count) => arabicCount(
  count,
  one: 'دقيقة',
  two: 'دقيقتان',
  few: 'دقائق',
  many: 'دقيقةً',
);

String arabicHours(int count) =>
    arabicCount(count, one: 'ساعة', two: 'ساعتان', few: 'ساعات', many: 'ساعةً');

String arabicDays(int count) =>
    arabicCount(count, one: 'يوم', two: 'يومان', few: 'أيام', many: 'يومًا');
