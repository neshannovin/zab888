import 'dart:math';
import 'package:flutter/material.dart';
import '../core/store.dart';
import 'cosmos_bodies.dart';

// =====================================================================
//  Shavix 4 – «کیهان من» (My Cosmos)
//  Data + astronomy helpers for the realistic galaxy theme:
//   • 26 real celestial bodies (planets, moons, stars, nebulae, a galaxy,
//     a black hole and exoplanets) with real facts and a render «look»
//   • the 12 signs, mapped 1:1 to the 12 Persian solar months
//     (فروردین = حمل … اسفند = حوت) with ruling planet, guardian star,
//     element, decan companion and a constellation figure
//   • Jalali <-> Gregorian conversion, real Moon phase, age on other
//     planets, «your birth-light star», and the persisted user state
// =====================================================================

enum BodyKind { star, planet, dwarf, moon, nebula, galaxy, blackHole, exoplanet }

/// How a body is drawn by cosmos_render.dart.
class BodyLook {
  /// texture generator: cratered, gas, ice, earth, venus, mars, lava, io,
  /// europa, titan, pluto, sun, star, none
  final String tex;
  final List<Color> palette;
  final Color atmosphere;
  final double atmo; // 0..1 strength of the atmospheric rim
  final double spin; // texture turns per ~minute (radians / second)
  final double tilt; // axial tilt shown on screen (radians)
  final bool rings;
  final List<Color> ringColors;
  final bool clouds;
  final Color glow; // star / special glow colour
  final int seed;
  const BodyLook({
    this.tex = 'cratered',
    this.palette = const [Color(0xFF8A8A8A), Color(0xFF5A5A5A), Color(0xFF3A3A3A)],
    this.atmosphere = const Color(0x00000000),
    this.atmo = 0,
    this.spin = 0.03,
    this.tilt = 0,
    this.rings = false,
    this.ringColors = const [Color(0xFFD9C7A0), Color(0xFFA88F68), Color(0xFF7A6448)],
    this.clouds = false,
    this.glow = const Color(0xFFFFFFFF),
    this.seed = 1,
  });
}

class Fact {
  final String label, value;
  const Fact(this.label, this.value);
}

class CosmoWord {
  final String en, fa;
  const CosmoWord(this.en, this.fa);
}

class Body {
  final String id, fa, en, subtitleFa, emoji;
  final BodyKind kind;
  final BodyLook look;
  final List<Fact> facts;
  final List<String> wondersFa; // «آیا می‌دانستی؟»
  final String mythFa; // the story behind the name
  final List<CosmoWord> words; // English words of this world
  final String mottoEn, mottoFa; // an English line to learn
  final double gravity; // in g (0 = not meaningful)
  final double yearInEarthYears; // 0 = not meaningful
  final double orbitAu; // distance from the Sun (orrery), 0 = not in orrery
  const Body({
    required this.id,
    required this.fa,
    required this.en,
    required this.subtitleFa,
    required this.emoji,
    required this.kind,
    required this.look,
    required this.facts,
    required this.wondersFa,
    required this.mythFa,
    required this.words,
    required this.mottoEn,
    required this.mottoFa,
    this.gravity = 0,
    this.yearInEarthYears = 0,
    this.orbitAu = 0,
  });

  bool get isSphere => kind == BodyKind.planet || kind == BodyKind.dwarf || kind == BodyKind.moon || kind == BodyKind.exoplanet;
  bool get isLuminous => kind == BodyKind.star || kind == BodyKind.nebula || kind == BodyKind.galaxy || kind == BodyKind.blackHole;

  /// UI accent that matches the body.
  Color get accent {
    if (isLuminous) return look.glow;
    if (look.atmo > 0.3) return look.atmosphere.withAlpha(255);
    return look.palette[min(1, look.palette.length - 1)];
  }

  String get kindFa => const {
        BodyKind.star: 'ستاره',
        BodyKind.planet: 'سیاره',
        BodyKind.dwarf: 'سیاره کوتوله',
        BodyKind.moon: 'قمر',
        BodyKind.nebula: 'سحابی',
        BodyKind.galaxy: 'کهکشان',
        BodyKind.blackHole: 'سیاهچاله',
        BodyKind.exoplanet: 'سیاره فراخورشیدی',
      }[kind]!;
}

class Sign {
  final int index;
  final String id, fa, oldFa, en, symbol, monthFa, element, ruler, starId, starFa, starEn;
  final double starLy;
  final List<String> traitsFa;
  final String learnFa;
  final List<Offset> stars; // constellation figure in a 0..1 box
  final List<List<int>> lines;
  const Sign(this.index, this.id, this.fa, this.oldFa, this.en, this.symbol, this.monthFa, this.element, this.ruler, this.starId, this.starFa, this.starEn, this.starLy, this.traitsFa,
      this.learnFa, this.stars, this.lines);
}

// ------------------------------------------------------------------ Cosmos
class Cosmos {
  static const List<Body> bodies = kBodies;
  static final Map<String, Body> byId = {for (final b in kBodies) b.id: b};
  static Body body(String id) => byId[id] ?? byId['earth']!;

  static const List<Sign> signs = kSigns;

  static const elementFa = {'fire': 'آتش 🔥', 'earth': 'خاک 🌿', 'air': 'باد 🌬️', 'water': 'آب 🌊'};
  static const elementColor = {'fire': Color(0xFFFF7A3D), 'earth': Color(0xFF7BC67B), 'air': Color(0xFF9FD8FF), 'water': Color(0xFF4F8DFF)};

  /// Stars whose light left them roughly when you were born (distance ≈ age).
  static const List<(String, String, double)> birthLightStars = [
    ('آلفا قنطورس', 'Alpha Centauri', 4.37),
    ('ستاره بارنارد', "Barnard's Star", 5.96),
    ('شعرای یمانی', 'Sirius', 8.6),
    ('اپسیلون نهر', 'Epsilon Eridani', 10.5),
    ('شعرای شامی', 'Procyon', 11.46),
    ('نسر طائر', 'Altair', 16.7),
    ('نسر واقع', 'Vega', 25.0),
    ('رأس‌التوأم المؤخر', 'Pollux', 33.8),
    ('سماک رامح', 'Arcturus', 36.7),
    ('ذنب‌الجدی', 'Deneb Algedi', 39.0),
    ('عیّوق', 'Capella', 42.9),
    ('کاستور', 'Castor', 51.0),
    ('کف‌الخضیب', 'Caph', 54.7),
    ('دبران', 'Aldebaran', 65.3),
    ('حمل', 'Hamal', 66.0),
    ('قلب‌الاسد', 'Regulus', 79.3),
    ('الیوث', 'Alioth', 82.6),
    ('القائد', 'Alkaid', 104.0),
  ];

  static (String, String, double) birthLightStar(double age) {
    var best = birthLightStars.first;
    for (final s in birthLightStars) {
      if ((s.$3 - age).abs() < (best.$3 - age).abs()) best = s;
    }
    return best;
  }

  // ---------------------------------------------------------------- state
  static final ValueNotifier<String> current = ValueNotifier<String>('earth');
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);
  static DateTime? birth; // Gregorian date of birth
  static bool jalaliInput = true;
  static Set<String> visited = <String>{};
  static double weightKg = 0;
  static bool asked = false;

  static void load() {
    try {
      final p = Store.p;
      final b = p.getString('cosmos_birth');
      birth = b == null ? null : DateTime.tryParse(b);
      jalaliInput = p.getBool('cosmos_jalali') ?? true;
      visited = (p.getStringList('cosmos_visited') ?? const <String>[]).toSet();
      weightKg = p.getDouble('cosmos_weight') ?? 0;
      asked = p.getBool('cosmos_asked') ?? false;
      final c = p.getString('cosmos_current');
      final s = sign;
      current.value = (c != null && byId.containsKey(c)) ? c : (s == null ? 'earth' : s.ruler);
    } catch (_) {}
  }

  static Future<void> setAsked() async {
    asked = true;
    await Store.p.setBool('cosmos_asked', true);
  }

  static Future<void> setBirth(DateTime d, {bool jalali = true}) async {
    birth = DateTime(d.year, d.month, d.day);
    jalaliInput = jalali;
    await Store.p.setString('cosmos_birth', birth!.toIso8601String());
    await Store.p.setBool('cosmos_jalali', jalali);
    await setAsked();
    await select(signOf(birth!).ruler);
  }

  static Future<void> setWeight(double kg) async {
    weightKg = kg;
    await Store.p.setDouble('cosmos_weight', kg);
    changed.value++;
  }

  static Future<void> select(String id) async {
    if (!byId.containsKey(id)) return;
    current.value = id;
    visited.add(id);
    await Store.p.setString('cosmos_current', id);
    await Store.p.setStringList('cosmos_visited', visited.toList());
    changed.value++;
  }

  static Future<void> markVisited(String id) async {
    if (visited.add(id)) {
      await Store.p.setStringList('cosmos_visited', visited.toList());
      changed.value++;
    }
  }

  static Future<void> resetBirth() async {
    birth = null;
    await Store.p.remove('cosmos_birth');
    changed.value++;
  }

  static bool get hasBirth => birth != null;

  static Sign? get sign {
    final b = birth;
    if (b == null) return null;
    return signOf(b);
  }

  static Sign signOf(DateTime g) {
    final j = Jalali.fromGregorian(g.year, g.month, g.day);
    return kSigns[(j.month - 1).clamp(0, 11)];
  }

  /// decan 1..3 (days 1–10, 11–20, 21+ of the Persian month)
  static int decanOf(DateTime g) {
    final j = Jalali.fromGregorian(g.year, g.month, g.day);
    return j.day <= 10 ? 1 : (j.day <= 20 ? 2 : 3);
  }

  /// Companion world of the decan (classic «face» rule: decan 2 → ruler of
  /// the next sign of the same element, decan 3 → the one after that).
  static Body companionOf(DateTime g) {
    final s = signOf(g);
    final d = decanOf(g);
    final idx = (s.index + (d - 1) * 4) % 12;
    return body(kSigns[idx].ruler);
  }

  static Body get bodyNow => body(current.value);

  static bool get isBirthdayToday {
    final b = birth;
    if (b == null) return false;
    final n = DateTime.now();
    return n.month == b.month && n.day == b.day;
  }

  static double ageYears() {
    final b = birth;
    if (b == null) return 0;
    return max(0.0, DateTime.now().difference(b).inHours / 24 / 365.2425);
  }

  static int daysAlive() {
    final b = birth;
    if (b == null) return 0;
    return DateTime.now().difference(b).inDays;
  }

  /// Kilometres travelled around the Sun since birth (≈ 940 million km / year).
  static double kmAroundSun() => ageYears() * 9.4e8;

  /// Days until the next birthday (0 = today, -1 = unknown).
  static int daysToBirthday() {
    final b = birth;
    if (b == null) return -1;
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    var next = DateTime(n.year, b.month, b.day);
    if (next.isBefore(today)) next = DateTime(n.year + 1, b.month, b.day);
    return next.difference(today).inDays;
  }

  // ---------------------------------------------------------------- moon
  /// Real Moon phase 0..1 (0 = new, 0.5 = full) from a reference new moon.
  static double moonPhase([DateTime? at]) {
    final t = (at ?? DateTime.now()).toUtc();
    final ref = DateTime.utc(2000, 1, 6, 18, 14);
    const syn = 29.530588853;
    final days = t.difference(ref).inSeconds / 86400.0;
    var ph = (days % syn) / syn;
    if (ph < 0) ph += 1;
    return ph;
  }

  static String moonPhaseFa(double ph) {
    if (ph < 0.03 || ph > 0.97) return 'ماه نو';
    if (ph < 0.22) return 'هلال افزاینده';
    if (ph < 0.28) return 'تربیع اول';
    if (ph < 0.47) return 'کوژ افزاینده';
    if (ph < 0.53) return 'ماه کامل (بدر)';
    if (ph < 0.72) return 'کوژ کاهنده';
    if (ph < 0.78) return 'تربیع آخر';
    return 'هلال کاهنده';
  }

  static String moonPhaseEn(double ph) {
    if (ph < 0.03 || ph > 0.97) return 'New Moon';
    if (ph < 0.22) return 'Waxing Crescent';
    if (ph < 0.28) return 'First Quarter';
    if (ph < 0.47) return 'Waxing Gibbous';
    if (ph < 0.53) return 'Full Moon';
    if (ph < 0.72) return 'Waning Gibbous';
    if (ph < 0.78) return 'Last Quarter';
    return 'Waning Crescent';
  }

  /// A deterministic «word of the day» from a body.
  static CosmoWord wordOfDay(Body b) => b.words[(Store.today() + b.id.length) % b.words.length];

  // ---------------------------------------------------------------- format
  static String faNum(Object n) {
    const d = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    final sb = StringBuffer();
    for (final c in n.toString().split('')) {
      final i = c.codeUnitAt(0) - 48;
      if (i >= 0 && i <= 9) {
        sb.write(d[i]);
      } else if (c == '.') {
        sb.write('٫');
      } else if (c == ',') {
        sb.write('٬');
      } else {
        sb.write(c);
      }
    }
    return sb.toString();
  }

  static String faInt(num n) {
    final s = n.round().abs().toString();
    final out = StringBuffer();
    if (n < 0) out.write('-');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return faNum(out.toString());
  }

  static String faDec(double n, [int digits = 1]) => faNum(n.toStringAsFixed(digits));

  /// Big numbers in readable Persian (e.g. ۲۳٫۵ میلیارد).
  static String faBig(double n) {
    if (n >= 1e9) return '${faDec(n / 1e9)} میلیارد';
    if (n >= 1e6) return '${faDec(n / 1e6)} میلیون';
    return faInt(n);
  }
}

// ------------------------------------------------------------------ Jalali
class Jalali {
  final int year, month, day;
  const Jalali(this.year, this.month, this.day);

  static const monthNames = ['فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', 'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'];
  static const gMonthNames = ['ژانویه', 'فوریه', 'مارس', 'آوریل', 'مه', 'ژوئن', 'ژوئیه', 'اوت', 'سپتامبر', 'اکتبر', 'نوامبر', 'دسامبر'];

  static Jalali fromGregorian(int gy, int gm, int gd) {
    const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    final gy2 = gm > 2 ? gy + 1 : gy;
    var days = 355666 + (365 * gy) + ((gy2 + 3) ~/ 4) - ((gy2 + 99) ~/ 100) + ((gy2 + 399) ~/ 400) + gd + gdm[gm - 1];
    var jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    int jm, jd;
    if (days < 186) {
      jm = 1 + (days ~/ 31);
      jd = 1 + (days % 31);
    } else {
      jm = 7 + ((days - 186) ~/ 30);
      jd = 1 + ((days - 186) % 30);
    }
    return Jalali(jy, jm, jd);
  }

  DateTime toGregorian() {
    final jy = year + 1595;
    var days = -355668 + (365 * jy) + ((jy ~/ 33) * 8) + (((jy % 33) + 3) ~/ 4) + day + (month < 7 ? (month - 1) * 31 : ((month - 7) * 30) + 186);
    var gy = 400 * (days ~/ 146097);
    days %= 146097;
    if (days > 36524) {
      days -= 1;
      gy += 100 * (days ~/ 36524);
      days %= 36524;
      if (days >= 365) days++;
    }
    gy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      gy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    var gd = days + 1;
    final leap = (gy % 4 == 0 && gy % 100 != 0) || (gy % 400 == 0);
    final sal = [0, 31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    var gm = 0;
    while (gm < 13 && gd > sal[gm]) {
      gd -= sal[gm];
      gm++;
    }
    return DateTime(gy, gm, gd);
  }

  static int monthLength(int jy, int jm) {
    if (jm <= 6) return 31;
    if (jm <= 11) return 30;
    final g = Jalali(jy, 12, 30).toGregorian();
    final back = fromGregorian(g.year, g.month, g.day);
    return (back.month == 12 && back.day == 30) ? 30 : 29;
  }

  String get fa => '${Cosmos.faNum(day)} ${monthNames[month - 1]} ${Cosmos.faNum(year)}';
}
