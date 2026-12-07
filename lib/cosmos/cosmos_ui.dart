import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/voice.dart';
import '../ui/common.dart';
import 'cosmos_data.dart';
import 'cosmos_render.dart';

// =====================================================================
//  «کیهان من» – Shavix 4
//   CosmosPage      birth gate (Jalali / Gregorian wheels with a live sign
//                   preview) → warp jump → your cosmic identity: ruling
//                   world, sign, element, decan companion, guardian star,
//                   «birth-light» star, days alive, km flown around the
//                   Sun, age & weight on every world, tonight's real Moon,
//                   English motto + words of your world (with voice)
//   CosmosExplorer  living orrery of the solar system + catalogue of
//                   stars, moons, nebulae, a galaxy, a black hole and
//                   exoplanets; cosmic passport with stamps
//   BodyPage        immersive 3-D world: drag to spin (with inertia),
//                   pinch / double-tap to zoom, facts, wonders, myth,
//                   words, «make this my galaxy»
//   CosmosHomeCard  the daily card on the home screen
// =====================================================================

const _ink = Color(0xFFF1F0FF);
const _soft = Color(0xFFB9B8D8);
const _glassBg = Color(0xC70A0C1C);

Route<T> warpRoute<T>(Widget page, {Color tint = const Color(0xFFBFD8FF)}) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 1150),
      reverseTransitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (context, a, __, child) => AnimatedBuilder(
        animation: a,
        child: child,
        builder: (context, child) {
          final v = a.value;
          final rev = a.status == AnimationStatus.reverse;
          final op = rev ? v : ((v - 0.62) / 0.38).clamp(0.0, 1.0);
          return Stack(fit: StackFit.expand, children: [
            Opacity(opacity: op, child: Transform.scale(scale: 0.9 + 0.1 * op, child: child)),
            if (!rev && v < 1) IgnorePointer(child: CustomPaint(painter: WarpPainter(v, tint: tint))),
          ]);
        },
      ),
    );

void openBody(BuildContext context, Body b) {
  HapticFeedback.lightImpact();
  Navigator.of(context).push(warpRoute(BodyPage(body: b), tint: b.accent));
}

class _Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  const _Glass({required this.child, this.padding = const EdgeInsets.all(16), this.accent});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: padding,
        decoration: BoxDecoration(
          color: _glassBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: (accent ?? Colors.white).withAlpha(accent == null ? 26 : 90), width: 1.2),
          boxShadow: [BoxShadow(color: (accent ?? const Color(0xFF6E7BFF)).withAlpha(50), blurRadius: 26, spreadRadius: -6, offset: const Offset(0, 10))],
        ),
        child: child,
      );
}

class _Title extends StatelessWidget {
  final String emoji, text;
  const _Title(this.emoji, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 16))),
        ]),
      );
}

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  final VoidCallback? onTap;
  const _Chip(this.text, {this.color = const Color(0xFF8FA8FF), this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: color.withAlpha(40), borderRadius: BorderRadius.circular(30), border: Border.all(color: color.withAlpha(120))),
          child: Text(text, style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ),
      );
}

// ------------------------------------------------------------- live views
class CosmicSky extends StatefulWidget {
  final Color tint;
  const CosmicSky({super.key, this.tint = const Color(0xFF3B4BFF)});
  @override
  State<CosmicSky> createState() => _CosmicSkyState();
}

class _CosmicSkyState extends State<CosmicSky> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();
  final watch = Stopwatch()..start();
  static final stars = Sky.make(300, 91);
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([ctrl, CosmoTex.ready]),
          builder: (_, __) => CustomPaint(painter: _SkyPainter(stars, watch.elapsedMilliseconds / 1000.0, widget.tint), size: Size.infinite),
        ),
      );
}

class _SkyPainter extends CustomPainter {
  final List<SkyStar> stars;
  final double t;
  final Color tint;
  _SkyPainter(this.stars, this.t, this.tint);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF020309));
    final c = Offset(size.width * 0.5, size.height * 0.3);
    canvas.drawCircle(c, size.longestSide * 0.8, Paint()..shader = ui.Gradient.radial(c, size.longestSide * 0.8, [tint.withAlpha(40), tint.withAlpha(0)]));
    Sky.milkyWay(canvas, size, t, opacity: 0.7);
    Sky.paint(canvas, size, stars, t, drift: 0.5);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => true;
}

/// A live, optionally interactive 3-D view of a body.
class BodyView extends StatefulWidget {
  final Body body;
  final bool interactive;
  final Alignment align;
  final double size; // radius as a fraction of the shortest side
  final bool animate;
  final double? moonPhase;
  const BodyView({super.key, required this.body, this.interactive = false, this.align = Alignment.center, this.size = 0.32, this.animate = true, this.moonPhase});
  @override
  State<BodyView> createState() => _BodyViewState();
}

class _BodyViewState extends State<BodyView> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 30));
  final watch = Stopwatch()..start();
  double spin = 0, vel = 0, zoom = 1, baseZoom = 1;
  int lastMs = 0;

  @override
  void initState() {
    super.initState();
    ctrl.addListener(_tick);
    if (widget.animate) ctrl.repeat();
    CosmoTex.prewarm([widget.body]);
  }

  void _tick() {
    final ms = watch.elapsedMilliseconds;
    final dt = (ms - lastMs) / 1000.0;
    lastMs = ms;
    if (vel.abs() > 0.002 && dt > 0 && dt < 0.5) {
      spin += vel * dt;
      vel *= pow(0.15, dt).toDouble();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([ctrl, CosmoTex.ready]),
        builder: (_, __) => CustomPaint(
          painter: _BodyPainter(widget.body, widget.animate ? watch.elapsedMilliseconds / 1000.0 : 12.0, spin, zoom, widget.size, widget.align, widget.moonPhase),
          size: Size.infinite,
        ),
      ),
    );
    if (!widget.interactive) return view;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (_) {
        baseZoom = zoom;
        vel = 0;
      },
      onScaleUpdate: (d) {
        if (d.pointerCount > 1) {
          zoom = (baseZoom * d.scale).clamp(0.6, 2.4);
        } else {
          spin += d.focalPointDelta.dx / 110;
        }
      },
      onScaleEnd: (d) => vel = d.velocity.pixelsPerSecond.dx / 110,
      onDoubleTap: () => zoom = zoom > 1.25 ? 1.0 : 1.7,
      child: view,
    );
  }
}

class _BodyPainter extends CustomPainter {
  final Body body;
  final double t, spin, zoom, k;
  final Alignment align;
  final double? phase;
  _BodyPainter(this.body, this.t, this.spin, this.zoom, this.k, this.align, this.phase);

  static double radiusFor(Body b, double m, double k) {
    switch (b.kind) {
      case BodyKind.star:
        return m * k * (b.id == 'sun' ? 0.55 : 0.32);
      case BodyKind.nebula:
        return m * k * 1.5;
      case BodyKind.galaxy:
        return m * k * 1.6;
      case BodyKind.blackHole:
        return m * k * 0.38;
      default:
        return m * k * (b.look.rings ? 0.56 : 1.0);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final m = min(size.width, size.height);
    if (m <= 0) return;
    final c = align.alongSize(size);
    final r = radiusFor(body, m, k) * zoom;
    CosmoPaint.body(canvas, body, c, r, t, spin: spin, moonPhase: phase, detail: r > 40);
  }

  @override
  bool shouldRepaint(covariant _BodyPainter old) => true;
}

/// Cheap, non-animated thumbnail (repaints only when a texture arrives).
class BodyThumb extends StatelessWidget {
  final Body body;
  final double size;
  const BodyThumb(this.body, {super.key, this.size = 84});
  @override
  Widget build(BuildContext context) {
    CosmoTex.prewarm([body]);
    return SizedBox(
      width: size,
      height: size,
      child: ValueListenableBuilder<int>(
        valueListenable: CosmoTex.ready,
        builder: (_, __, ___) => CustomPaint(painter: _BodyPainter(body, 8.0 + body.look.seed, 0, 1, 0.36, Alignment.center, body.id == 'moon' ? Cosmos.moonPhase() : null)),
      ),
    );
  }
}

// ------------------------------------------------------------- CosmosPage
class CosmosPage extends StatefulWidget with FullWidthPage {
  const CosmosPage({super.key});
  @override
  State<CosmosPage> createState() => _CosmosPageState();
}

class _CosmosPageState extends State<CosmosPage> with SingleTickerProviderStateMixin {
  late final AnimationController warp = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool editing = !Cosmos.hasBirth;

  @override
  void initState() {
    super.initState();
    Cosmos.setAsked();
    warp.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    warp.dispose();
    super.dispose();
  }

  Future<void> _launch(DateTime g, bool jalali) async {
    HapticFeedback.mediumImpact();
    await Cosmos.setBirth(g, jalali: jalali);
    CosmoTex.prewarm([Cosmos.bodyNow, Cosmos.body('moon')]);
    await warp.forward(from: 0);
    if (!mounted) return;
    setState(() => editing = false);
    warp.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final body = Cosmos.bodyNow;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(child: CosmicSky(tint: body.accent)),
          Positioned.fill(
            child: SafeArea(
              child: editing
                  ? _BirthGate(onLaunch: _launch, onCancel: Cosmos.hasBirth ? () => setState(() => editing = false) : null)
                  : _Profile(onEdit: () => setState(() => editing = true)),
            ),
          ),
          if (warp.value > 0 && warp.value < 1) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: WarpPainter(warp.value, tint: body.accent)))),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- birth gate
class _BirthGate extends StatefulWidget {
  final Future<void> Function(DateTime g, bool jalali) onLaunch;
  final VoidCallback? onCancel;
  const _BirthGate({required this.onLaunch, this.onCancel});
  @override
  State<_BirthGate> createState() => _BirthGateState();
}

class _BirthGateState extends State<_BirthGate> {
  late bool jalali = Cosmos.jalaliInput;
  late int y, mo, d;
  late FixedExtentScrollController yc, mc, dc;
  late final int nowJy = Jalali.fromGregorian(DateTime.now().year, DateTime.now().month, DateTime.now().day).year;
  bool busy = false;

  int get minY => jalali ? 1300 : 1921;
  int get maxY => jalali ? nowJy : DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _setFrom(Cosmos.birth ?? DateTime(2000, 1, 1));
  }

  void _setFrom(DateTime g) {
    if (jalali) {
      final j = Jalali.fromGregorian(g.year, g.month, g.day);
      y = j.year;
      mo = j.month;
      d = j.day;
    } else {
      y = g.year;
      mo = g.month;
      d = g.day;
    }
    y = y.clamp(minY, maxY);
    yc = FixedExtentScrollController(initialItem: y - minY);
    mc = FixedExtentScrollController(initialItem: mo - 1);
    dc = FixedExtentScrollController(initialItem: d - 1);
  }

  int get dayCount => jalali ? Jalali.monthLength(y, mo) : DateUtils.getDaysInMonth(y, mo);

  DateTime get gregorian {
    final dd = d.clamp(1, dayCount);
    return jalali ? Jalali(y, mo, dd).toGregorian() : DateTime(y, mo, dd);
  }

  void _switch(bool toJalali) {
    if (toJalali == jalali) return;
    final g = gregorian;
    setState(() {
      jalali = toJalali;
      _setFrom(g);
    });
  }

  Widget _wheel(FixedExtentScrollController c, int count, String Function(int) label, void Function(int) onSel, {double width = 90}) => SizedBox(
        width: width,
        height: 170,
        child: ListWheelScrollView.useDelegate(
          controller: c,
          itemExtent: 40,
          diameterRatio: 1.35,
          perspective: 0.004,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: (i) {
            HapticFeedback.selectionClick();
            setState(() => onSel(i));
          },
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: count,
            builder: (_, i) => Center(child: Text(label(i), style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w800))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final g = gregorian;
    final sign = Cosmos.signOf(g);
    final ruler = Cosmos.body(sign.ruler);
    final names = jalali ? Jalali.monthNames : Jalali.gMonthNames;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
          Row(children: [
            IconButton(
                onPressed: () {
                  final cancel = widget.onCancel;
                  if (cancel != null) {
                    cancel();
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
                icon: const Icon(Icons.arrow_forward_rounded, color: _ink)),
            const Spacer(),
          ]),
          SizedBox(height: 210, child: BodyView(body: ruler, size: 0.34, key: ValueKey(ruler.id))),
          const SizedBox(height: 6),
          Text('${sign.symbol}  برج ${sign.fa} (${sign.oldFa})', textAlign: TextAlign.center, style: const TextStyle(color: _ink, fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('جهان فرمانروا: ${ruler.fa}', textAlign: TextAlign.center, style: TextStyle(color: ruler.accent, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _Glass(
            child: Column(children: [
              const Text('تاریخ تولدت را انتخاب کن', style: TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              const Text('هر ماه شمسی یک برج دارد و هر برج یک جهان فرمانروا. سفرت از همان جهان شروع می‌شود؛ بعد هر جای کیهان که خواستی برو.',
                  textAlign: TextAlign.center, style: TextStyle(color: _soft, fontSize: 12.5, height: 1.7)),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: true, label: Text('شمسی')), ButtonSegment(value: false, label: Text('میلادی'))],
                selected: {jalali},
                onSelectionChanged: (s) => _switch(s.first),
              ),
              const SizedBox(height: 10),
              Stack(alignment: Alignment.center, children: [
                Container(height: 42, decoration: BoxDecoration(color: Colors.white.withAlpha(18), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white24))),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _wheel(dc, 31, (i) => Cosmos.faNum(i + 1), (i) => d = i + 1, width: 70),
                  _wheel(mc, 12, (i) => names[i], (i) => mo = i + 1, width: 120),
                  _wheel(yc, maxY - minY + 1, (i) => Cosmos.faNum(minY + i), (i) => y = minY + i, width: 90),
                ]),
              ]),
              if (d > dayCount) Padding(padding: const EdgeInsets.only(top: 6), child: Text('این ماه ${Cosmos.faNum(dayCount)} روز دارد؛ روز ${Cosmos.faNum(dayCount)} در نظر گرفته می‌شود.', style: const TextStyle(color: _soft, fontSize: 11.5))),
              const SizedBox(height: 8),
              Text(jalali ? 'برابر با ${g.day} ${Jalali.gMonthNames[g.month - 1]} ${g.year}' : 'برابر با ${Jalali.fromGregorian(g.year, g.month, g.day).fa}',
                  style: const TextStyle(color: _soft, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: ruler.accent, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
              onPressed: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      await widget.onLaunch(g, jalali);
                      if (mounted) setState(() => busy = false);
                    },
              icon: const Text('🚀', style: TextStyle(fontSize: 20)),
              label: Text('پرتاب به ${ruler.fa}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 10),
          const Text('تاریخ تولد فقط روی همین دستگاه ذخیره می‌شود. طالع‌بینی این‌جا برای سرگرمی و الهام است؛ اعداد نجومی واقعی‌اند.',
              textAlign: TextAlign.center, style: TextStyle(color: _soft, fontSize: 11, height: 1.7)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- profile
class _Profile extends StatefulWidget {
  final VoidCallback onEdit;
  const _Profile({required this.onEdit});
  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  final weightCtl = TextEditingController(text: Cosmos.weightKg > 0 ? Cosmos.weightKg.toStringAsFixed(0) : '');

  @override
  void dispose() {
    weightCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Cosmos.changed,
      builder: (context, _, __) {
        final birth = Cosmos.birth!;
        final sign = Cosmos.signOf(birth);
        final ruler = Cosmos.body(sign.ruler);
        final cur = Cosmos.bodyNow;
        final comp = Cosmos.companionOf(birth);
        final decan = Cosmos.decanOf(birth);
        final age = Cosmos.ageYears();
        final light = Cosmos.birthLightStar(age);
        final ph = Cosmos.moonPhase();
        final illum = (1 - cos(2 * pi * ph)) / 2 * 100;
        final toBd = Cosmos.daysToBirthday();
        final word = Cosmos.wordOfDay(cur);
        final elColor = Cosmos.elementColor[sign.element]!;
        final h = MediaQuery.sizeOf(context).height;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              Row(children: [
                IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_forward_rounded, color: _ink)),
                const Expanded(child: Text('کیهان من', style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w900))),
                IconButton(tooltip: 'کاوش همه جهان‌ها', onPressed: () => Navigator.of(context).push(warpRoute(const CosmosExplorer())), icon: const Icon(Icons.travel_explore_rounded, color: _ink)),
                IconButton(tooltip: 'تغییر تاریخ تولد', onPressed: widget.onEdit, icon: const Icon(Icons.cake_rounded, color: _ink)),
              ]),
              SizedBox(height: max(260.0, h * 0.42), child: BodyView(body: cur, interactive: true, size: 0.36, key: ValueKey(cur.id), moonPhase: cur.id == 'moon' ? ph : null)),
              Text(cur.fa, textAlign: TextAlign.center, style: const TextStyle(color: _ink, fontSize: 28, fontWeight: FontWeight.w900)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(cur.en, textDirection: TextDirection.ltr, style: TextStyle(color: cur.accent, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                SpeakButton(cur.en, size: 20, color: cur.accent),
              ]),
              Text(cur.id == ruler.id ? 'جهان فرمانروای طالع تو • با انگشت بچرخانش' : 'کهکشانِ فعلی تو • جهان طالعت: ${ruler.fa}',
                  textAlign: TextAlign.center, style: const TextStyle(color: _soft, fontSize: 12)),
              if (cur.id != ruler.id)
                Center(
                  child: TextButton.icon(
                    onPressed: () => Cosmos.select(ruler.id),
                    icon: const Icon(Icons.home_rounded, size: 18),
                    label: Text('بازگشت به ${ruler.fa}'),
                  ),
                ),
              if (toBd == 0)
                _Glass(
                    accent: const Color(0xFFFFD166),
                    child: const Text('🎉 تولدت مبارک! امروز زمین یک دور کامل دیگر به افتخار تو دور خورشید زد. Happy birthday, star traveler!',
                        textAlign: TextAlign.center, style: TextStyle(color: _ink, fontWeight: FontWeight.w800, height: 1.8))),
              // -------- identity
              _Glass(
                accent: elColor,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Text(sign.symbol, style: TextStyle(fontSize: 44, color: elColor)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('برج ${sign.fa} (${sign.oldFa})', style: const TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w900)),
                        Text('${sign.en} • متولد ${sign.monthFa} • ${Jalali.fromGregorian(birth.year, birth.month, birth.day).fa}', style: const TextStyle(color: _soft, fontSize: 12)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _Chip('عنصر: ${Cosmos.elementFa[sign.element]}', color: elColor),
                    _Chip('فرمانروا: ${ruler.fa}', color: ruler.accent, onTap: () => openBody(context, ruler)),
                    _Chip('دهه ${Cosmos.faNum(decan)} • همراه: ${comp.fa}', color: comp.accent, onTap: () => openBody(context, comp)),
                    for (final tr in sign.traitsFa) _Chip(tr, color: const Color(0xFFB9A8FF)),
                  ]),
                  const SizedBox(height: 12),
                  Text('🎯 ${sign.learnFa}', style: const TextStyle(color: _ink, fontSize: 13, height: 1.8)),
                ]),
              ),
              // -------- light & stars
              _Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const _Title('🌟', 'ستاره‌های تو'),
                  Text('ستاره نگهبان برج تو «${sign.starFa}» (${sign.starEn}) است، در فاصله ${Cosmos.faInt(sign.starLy)} سال نوری. ${_lightLine(sign.starLy, age)}',
                      style: const TextStyle(color: _ink, fontSize: 13, height: 1.9)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0x22FFD166), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x55FFD166))),
                    child: Text(
                        '✨ ستاره نورِ تولد تو: «${light.$1}» (${light.$2})\nنوری که امشب از آن به چشمت می‌رسد حدود ${Cosmos.faDec(light.$3)} سال پیش راه افتاده؛ تقریباً همان روزهایی که تو به دنیا آمدی. انگار کیهان عکسی از لحظه تولدت را برایت فرستاده.',
                        style: const TextStyle(color: _ink, fontSize: 13, height: 1.9)),
                  ),
                ]),
              ),
              // -------- numbers
              _Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const _Title('🧮', 'تو به زبان اعداد کیهانی'),
                  _stat('روزهایی که زندگی کرده‌ای', '${Cosmos.faInt(Cosmos.daysAlive())} روز'),
                  _stat('دور خورشید چرخیده‌ای', '${Cosmos.faDec(age, 2)} دور'),
                  _stat('مسافتی که با زمین در فضا پیموده‌ای', '${Cosmos.faBig(Cosmos.kmAroundSun())} کیلومتر'),
                  _stat('تپش‌های قلبت (تقریبی)', '${Cosmos.faBig(Cosmos.daysAlive() * 24 * 60 * 75.0)} بار'),
                  _stat('تا تولد بعدی', toBd == 0 ? 'امروز! 🎂' : '${Cosmos.faInt(toBd)} روز'),
                  const SizedBox(height: 10),
                  const Text('سن تو در جهان‌های دیگر', style: TextStyle(color: _soft, fontSize: 12.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 84,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (final b in Cosmos.bodies.where((b) => b.yearInEarthYears > 0 && b.id != 'earth'))
                        GestureDetector(
                          onTap: () => openBody(context, b),
                          child: Container(
                            width: 104,
                            margin: const EdgeInsetsDirectional.only(end: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: b.accent.withAlpha(36), borderRadius: BorderRadius.circular(16), border: Border.all(color: b.accent.withAlpha(110))),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text(b.fa.split(' ').first, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                              Text(Cosmos.faDec(age / b.yearInEarthYears), style: TextStyle(color: b.accent, fontWeight: FontWeight.w900, fontSize: 18)),
                              const Text('ساله', style: TextStyle(color: _soft, fontSize: 10.5)),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    const Expanded(child: Text('وزنت روی جهان‌ها ⚖️', style: TextStyle(color: _soft, fontSize: 12.5, fontWeight: FontWeight.w800))),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: weightCtl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _ink),
                        decoration: const InputDecoration(isDense: true, hintText: 'کیلوگرم', contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8)),
                        onSubmitted: (v) => Cosmos.setWeight(double.tryParse(_latinDigits(v)) ?? 0),
                        onChanged: (v) {
                          final x = double.tryParse(_latinDigits(v));
                          if (x != null && x > 0 && x < 400) Cosmos.setWeight(x);
                        },
                      ),
                    ),
                  ]),
                  if (Cosmos.weightKg > 0) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final b in Cosmos.bodies.where((b) => b.gravity > 0))
                        _Chip('${b.fa.split(' ').first}: ${Cosmos.faDec(Cosmos.weightKg * b.gravity)}', color: b.accent, onTap: () => openBody(context, b)),
                    ]),
                  ],
                ]),
              ),
              // -------- tonight's moon
              _Glass(
                child: Row(children: [
                  SizedBox(width: 96, height: 96, child: BodyView(body: Cosmos.body('moon'), size: 0.42, moonPhase: ph, animate: false)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('ماه امشب (فاز واقعی)', style: TextStyle(color: _soft, fontSize: 12)),
                      Text(Cosmos.moonPhaseFa(ph), style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w900)),
                      Row(children: [
                        Text(Cosmos.moonPhaseEn(ph), textDirection: TextDirection.ltr, style: const TextStyle(color: Color(0xFFDAD8D2), fontSize: 13)),
                        SpeakButton(Cosmos.moonPhaseEn(ph), size: 18, color: const Color(0xFFDAD8D2)),
                      ]),
                      Text('روشنایی: ${Cosmos.faInt(illum)}٪', style: const TextStyle(color: _soft, fontSize: 12)),
                    ]),
                  ),
                ]),
              ),
              // -------- English corner
              _Glass(
                accent: cur.accent,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Title('🗣️', 'گوشه انگلیسیِ ${cur.fa.split(' ').first}'),
                  Row(children: [
                    Expanded(child: Text(cur.mottoEn, textDirection: TextDirection.ltr, style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, height: 1.5))),
                    SpeakButton(cur.mottoEn, color: cur.accent),
                  ]),
                  Text(cur.mottoFa, style: const TextStyle(color: _soft, fontSize: 13, height: 1.7)),
                  const SizedBox(height: 10),
                  Text('واژه امروز: ${word.en} = ${word.fa}', style: TextStyle(color: cur.accent, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final w in cur.words) _Chip('${w.en} • ${w.fa}', color: cur.accent, onTap: () => Voice.say(w.en)),
                  ]),
                ]),
              ),
              // -------- explore
              const SizedBox(height: 6),
              SizedBox(
                height: 58,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: cur.accent, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                  onPressed: () => Navigator.of(context).push(warpRoute(const CosmosExplorer())),
                  icon: const Icon(Icons.rocket_launch_rounded),
                  label: Text('کاوش ${Cosmos.faNum(Cosmos.bodies.length)} جهان • گذرنامه ${Cosmos.faNum(Cosmos.visited.length)}/${Cosmos.faNum(Cosmos.bodies.length)}',
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: widget.onEdit,
                  child: const Text('تغییر تاریخ تولد', style: TextStyle(color: _soft)),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  static String _latinDigits(String s) {
    const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = fa.indexOf(ch), j = ar.indexOf(ch);
      b.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : (ch == '٫' ? '.' : ch)));
    }
    return b.toString();
  }

  static String _lightLine(double ly, double age) {
    if (ly <= age) {
      return 'نوری که امشب از آن می‌بینی وقتی راه افتاد که تو حدوداً ${Cosmos.faInt(age - ly)} ساله بودی.';
    }
    return 'نوری که امشب از آن می‌بینی حدود ${Cosmos.faInt(ly - age)} سال پیش از تولد تو راه افتاده است.';
  }

  Widget _stat(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: _soft, fontSize: 13))),
          Text(v, style: const TextStyle(color: _ink, fontSize: 14.5, fontWeight: FontWeight.w900)),
        ]),
      );
}

// ------------------------------------------------------------- explorer
class CosmosExplorer extends StatefulWidget with FullWidthPage {
  const CosmosExplorer({super.key});
  @override
  State<CosmosExplorer> createState() => _CosmosExplorerState();
}

class _CosmosExplorerState extends State<CosmosExplorer> {
  @override
  void initState() {
    super.initState();
    CosmoTex.prewarm(Cosmos.bodies.where((b) => b.orbitAu > 0 || b.id == 'sun'));
  }

  @override
  Widget build(BuildContext context) {
    final groups = <(String, List<Body>)>[
      ('منظومه شمسی', Cosmos.bodies.where((b) => b.orbitAu > 0 || b.id == 'sun').toList()),
      ('قمرها', Cosmos.bodies.where((b) => b.kind == BodyKind.moon).toList()),
      ('ستارگان', Cosmos.bodies.where((b) => b.kind == BodyKind.star && b.id != 'sun').toList()),
      ('ژرفای کیهان', Cosmos.bodies.where((b) => b.kind == BodyKind.nebula || b.kind == BodyKind.galaxy || b.kind == BodyKind.blackHole || b.kind == BodyKind.exoplanet).toList()),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          const Positioned.fill(child: CosmicSky(tint: Color(0xFF2A3BAA))),
          SafeArea(
            child: ValueListenableBuilder<int>(
              valueListenable: Cosmos.changed,
              builder: (context, _, __) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 40), children: [
                    Row(children: [
                      IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_forward_rounded, color: _ink)),
                      const Expanded(child: Text('کاوشگر کیهان', style: TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w900))),
                    ]),
                    _Glass(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          const Text('🛂', style: TextStyle(fontSize: 22)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text('گذرنامه کیهانی: ${Cosmos.faNum(Cosmos.visited.length)} از ${Cosmos.faNum(Cosmos.bodies.length)} جهان',
                                  style: const TextStyle(color: _ink, fontWeight: FontWeight.w900))),
                          if (Cosmos.visited.length >= Cosmos.bodies.length) const Text('🏆 کاشف کیهان', style: TextStyle(color: Color(0xFFFFD166), fontWeight: FontWeight.w900)),
                        ]),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                              value: Cosmos.visited.length / Cosmos.bodies.length, minHeight: 8, backgroundColor: Colors.white12, color: Cosmos.bodyNow.accent),
                        ),
                        const SizedBox(height: 6),
                        const Text('به هر جهان که سفر کنی، مهرش در گذرنامه‌ات می‌خورد.', style: TextStyle(color: _soft, fontSize: 11.5)),
                      ]),
                    ),
                    const _Title('🪐', 'منظومه شمسی زنده (روی هر سیاره بزن)'),
                    SizedBox(height: 300, child: _Orrery(onPick: (b) => openBody(context, b))),
                    for (final g in groups) ...[
                      _Title(g.$1 == 'منظومه شمسی' ? '☀️' : (g.$1 == 'قمرها' ? '🌙' : (g.$1 == 'ستارگان' ? '✨' : '🌌')), g.$1),
                      LayoutBuilder(builder: (context, cons) {
                        final cols = max(2, (cons.maxWidth / 170).floor());
                        return GridView.count(
                          crossAxisCount: cols,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.82,
                          children: [for (final b in g.$2) _BodyCard(b)],
                        );
                      }),
                      const SizedBox(height: 10),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _BodyCard extends StatelessWidget {
  final Body b;
  const _BodyCard(this.b);
  @override
  Widget build(BuildContext context) {
    final seen = Cosmos.visited.contains(b.id);
    final mine = Cosmos.sign?.ruler == b.id;
    final cur = Cosmos.current.value == b.id;
    return GestureDetector(
      onTap: () => openBody(context, b),
      child: Container(
        decoration: BoxDecoration(
          color: _glassBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cur ? b.accent : b.accent.withAlpha(70), width: cur ? 2 : 1),
          boxShadow: [BoxShadow(color: b.accent.withAlpha(cur ? 90 : 30), blurRadius: 20, spreadRadius: -6)],
        ),
        padding: const EdgeInsets.all(10),
        child: Stack(children: [
          Column(children: [
            Expanded(child: Center(child: BodyThumb(b, size: 110))),
            Text(b.fa, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 13.5)),
            Text(b.en, maxLines: 1, textDirection: TextDirection.ltr, style: TextStyle(color: b.accent, fontSize: 11.5)),
            Text(b.kindFa, style: const TextStyle(color: _soft, fontSize: 10.5)),
          ]),
          if (seen) const Positioned(top: 0, left: 0, child: Text('🛂', style: TextStyle(fontSize: 16))),
          if (mine) const Positioned(top: 0, right: 0, child: Text('👑', style: TextStyle(fontSize: 16))),
        ]),
      ),
    );
  }
}

class _Orrery extends StatefulWidget {
  final void Function(Body) onPick;
  const _Orrery({required this.onPick});
  @override
  State<_Orrery> createState() => _OrreryState();
}

class _OrreryState extends State<_Orrery> with SingleTickerProviderStateMixin {
  late final AnimationController ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  final watch = Stopwatch()..start();
  final hits = <String, (Offset, double)>{};

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapUp: (d) {
          String? best;
          var bd = 1e9;
          hits.forEach((id, v) {
            final dist = (v.$1 - d.localPosition).distance - v.$2;
            if (dist < bd) {
              bd = dist;
              best = id;
            }
          });
          if (best != null && bd < 26) widget.onPick(Cosmos.body(best!));
        },
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([ctrl, CosmoTex.ready]),
            builder: (_, __) => CustomPaint(painter: _OrreryPainter(watch.elapsedMilliseconds / 1000.0, hits), size: Size.infinite),
          ),
        ),
      );
}

class _OrreryPainter extends CustomPainter {
  final double t;
  final Map<String, (Offset, double)> hits;
  _OrreryPainter(this.t, this.hits);

  static const _size = {'mercury': 3.2, 'venus': 5.0, 'earth': 5.3, 'mars': 4.2, 'jupiter': 10.5, 'saturn': 8.8, 'uranus': 6.6, 'neptune': 6.4, 'pluto': 2.8};

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width * 0.47, flat = min(0.48, size.height * 0.9 / (2 * rx));
    final planets = Cosmos.bodies.where((b) => b.orbitAu > 0).toList();
    final mine = Cosmos.sign?.ruler;
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withAlpha(34);
    final items = <(Body, Offset, double)>[];
    for (final b in planets) {
      final q = sqrt(b.orbitAu / 39.5);
      final R = rx * (0.13 + 0.87 * q);
      canvas.drawOval(Rect.fromCenter(center: c, width: R * 2, height: R * 2 * flat), b.id == mine ? (Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = b.accent.withAlpha(150)) : orbit);
      final ang = t * 0.5 / pow(b.yearInEarthYears, 0.55) + b.look.seed;
      final p = c + Offset(cos(ang) * R, sin(ang) * R * flat);
      final pr = (_size[b.id] ?? 4.0) * (size.width / 420).clamp(0.8, 1.8);
      items.add((b, p, pr));
    }
    items.sort((a, b) => a.$2.dy.compareTo(b.$2.dy));
    // the Sun sits in the middle of the draw order by depth
    var sunDrawn = false;
    void drawSun() {
      CosmoPaint.star(canvas, Cosmos.body('sun'), c, rx * 0.05, t, detail: false, spikes: false);
      sunDrawn = true;
    }

    hits.clear();
    hits['sun'] = (c, rx * 0.05);
    for (final it in items) {
      if (!sunDrawn && it.$2.dy > c.dy) drawSun();
      final b = it.$1;
      final light = c - it.$2;
      CosmoPaint.sphere(canvas, b, it.$2, it.$3, t, light: light, detail: false);
      if (b.id == mine) {
        canvas.drawCircle(
            it.$2,
            it.$3 + 6,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = b.accent.withAlpha(200));
      }
      final tp = TextPainter(
        text: TextSpan(text: b.fa.split(' ').first, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 10.5, fontFamily: 'AppFont', fontWeight: FontWeight.w700)),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, it.$2 + Offset(-tp.width / 2, it.$3 + (b.look.rings ? it.$3 * 0.9 : 3)));
      hits[b.id] = (it.$2, it.$3);
    }
    if (!sunDrawn) drawSun();
  }

  @override
  bool shouldRepaint(covariant _OrreryPainter old) => true;
}

// ------------------------------------------------------------- body page
class BodyPage extends StatefulWidget with FullWidthPage {
  final Body body;
  const BodyPage({super.key, required this.body});
  @override
  State<BodyPage> createState() => _BodyPageState();
}

class _BodyPageState extends State<BodyPage> {
  @override
  void initState() {
    super.initState();
    Cosmos.markVisited(widget.body.id);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.body;
    final ruler = Cosmos.sign?.ruler == b.id;
    final age = Cosmos.ageYears();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(child: CosmicSky(tint: b.accent)),
          Positioned.fill(
            bottom: MediaQuery.sizeOf(context).height * 0.30,
            child: BodyView(body: b, interactive: true, size: 0.34, moonPhase: b.id == 'moon' ? Cosmos.moonPhase() : null),
          ),
          SafeArea(
            child: Row(children: [
              IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_forward_rounded, color: _ink)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(b.fa, style: const TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.w900)),
                  Text('${b.kindFa} • با انگشت بچرخان، با دو انگشت بزرگ کن', style: const TextStyle(color: _soft, fontSize: 11)),
                ]),
              ),
            ]),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.36,
            minChildSize: 0.16,
            maxChildSize: 0.92,
            builder: (context, sc) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xE60A0C1C),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(color: b.accent.withAlpha(90)),
                    boxShadow: [BoxShadow(color: b.accent.withAlpha(60), blurRadius: 30)],
                  ),
                  child: ValueListenableBuilder<int>(
                    valueListenable: Cosmos.changed,
                    builder: (context, _, __) {
                      final isCurrent = Cosmos.current.value == b.id;
                      return ListView(controller: sc, padding: const EdgeInsets.fromLTRB(18, 10, 18, 30), children: [
                        Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(4)))),
                        const SizedBox(height: 12),
                        Row(children: [
                          Text(b.emoji, style: const TextStyle(fontSize: 30)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(b.fa, style: const TextStyle(color: _ink, fontSize: 22, fontWeight: FontWeight.w900)),
                              Text(b.subtitleFa, style: const TextStyle(color: _soft, fontSize: 12.5)),
                            ]),
                          ),
                          Text(b.en, textDirection: TextDirection.ltr, style: TextStyle(color: b.accent, fontWeight: FontWeight.w800)),
                          SpeakButton(b.en, size: 20, color: b.accent),
                        ]),
                        if (ruler)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: _Chip('👑 جهان فرمانروای طالع تو', color: Color(0xFFFFD166)),
                          ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                                backgroundColor: isCurrent ? Colors.white12 : b.accent, foregroundColor: isCurrent ? _ink : Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                            onPressed: isCurrent
                                ? null
                                : () {
                                    HapticFeedback.mediumImpact();
                                    Cosmos.select(b.id);
                                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('${b.fa} حالا کهکشان برنامه توست ✨')));
                                  },
                            icon: Icon(isCurrent ? Icons.check_circle_rounded : Icons.auto_awesome_rounded),
                            label: Text(isCurrent ? 'این جهان، کهکشان فعلی توست' : 'این را کهکشان برنامه‌ام کن', style: const TextStyle(fontWeight: FontWeight.w900)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final f in b.facts)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(color: Colors.white.withAlpha(14), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                Text(f.label, style: const TextStyle(color: _soft, fontSize: 11)),
                                Text(f.value, style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w800)),
                              ]),
                            ),
                        ]),
                        if (Cosmos.hasBirth && (b.yearInEarthYears > 0 || (b.gravity > 0 && Cosmos.weightKg > 0))) ...[
                          const SizedBox(height: 12),
                          _Glass(
                            accent: b.accent,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (b.yearInEarthYears > 0 && b.id != 'earth')
                                Text('🎂 این‌جا تو ${Cosmos.faDec(age / b.yearInEarthYears)} ساله‌ای.', style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
                              if (b.gravity > 0 && Cosmos.weightKg > 0)
                                Text('⚖️ وزنت این‌جا: ${Cosmos.faDec(Cosmos.weightKg * b.gravity)} کیلوگرم (گرانش ${Cosmos.faDec(b.gravity, 2)} برابر زمین)',
                                    style: const TextStyle(color: _ink, fontWeight: FontWeight.w800, height: 1.8)),
                            ]),
                          ),
                        ],
                        const SizedBox(height: 6),
                        const _Title('💡', 'آیا می‌دانستی؟'),
                        for (final w in b.wondersFa)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('✦ ', style: TextStyle(color: b.accent)),
                              Expanded(child: Text(w, style: const TextStyle(color: _ink, fontSize: 13.5, height: 1.8))),
                            ]),
                          ),
                        const SizedBox(height: 6),
                        const _Title('📜', 'داستان نام'),
                        Text(b.mythFa, style: const TextStyle(color: _ink, fontSize: 13.5, height: 1.9)),
                        const SizedBox(height: 14),
                        _Title('🗣️', 'انگلیسیِ ${b.fa.split(' ').first}'),
                        Row(children: [
                          Expanded(child: Text(b.mottoEn, textDirection: TextDirection.ltr, style: const TextStyle(color: _ink, fontSize: 16, fontStyle: FontStyle.italic, fontWeight: FontWeight.w800))),
                          SpeakButton(b.mottoEn, color: b.accent),
                        ]),
                        Text(b.mottoFa, style: const TextStyle(color: _soft, fontSize: 12.5, height: 1.7)),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final w in b.words) _Chip('🔊 ${w.en} • ${w.fa}', color: b.accent, onTap: () => Voice.say(w.en)),
                        ]),
                      ]);
                    },
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- home card
class CosmosHomeCard extends StatelessWidget {
  const CosmosHomeCard({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Cosmos.changed,
      builder: (context, _, __) {
        final b = Cosmos.bodyNow;
        final sign = Cosmos.sign;
        final word = Cosmos.wordOfDay(b);
        final ph = Cosmos.moonPhase();
        return GestureDetector(
          onTap: () => push(context, const CosmosPage()),
          child: Container(
            height: 150,
            margin: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xCC060816),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: b.accent.withAlpha(110), width: 1.3),
              boxShadow: [BoxShadow(color: b.accent.withAlpha(70), blurRadius: 28, spreadRadius: -6, offset: const Offset(0, 10))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Row(children: [
                SizedBox(width: 140, child: BodyView(body: b, size: 0.4, key: ValueKey(b.id), moonPhase: b.id == 'moon' ? ph : null)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 4, 14),
                    child: sign == null
                        ? const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('سیاره طالعت را کشف کن 🔭', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w900)),
                            SizedBox(height: 6),
                            Text('تاریخ تولدت را بده تا کهکشان برنامه با جهان و صورت فلکی تو ساخته شود.', style: TextStyle(color: _soft, fontSize: 12, height: 1.7)),
                          ])
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('جهان تو: ${b.fa}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w900)),
                            Text('${sign.symbol} برج ${sign.fa} • ماه امشب: ${Cosmos.moonPhaseFa(ph)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft, fontSize: 11.5)),
                            const SizedBox(height: 8),
                            Text('واژه امروز از ${b.fa.split(' ').first}:', style: const TextStyle(color: _soft, fontSize: 11.5)),
                            Text('${word.en} • ${word.fa}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: b.accent, fontSize: 14, fontWeight: FontWeight.w900)),
                          ]),
                  ),
                ),
                const Padding(padding: EdgeInsets.only(left: 10), child: Icon(Icons.chevron_left_rounded, color: _soft)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
