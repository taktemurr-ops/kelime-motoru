import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:studio_core/app/services/audio.dart';
import 'package:studio_core/core/level_plan.dart';
import 'package:studio_core/core/rng.dart';

import '../core.dart';
import '../texts.dart';
import '../ui.dart';
import '../words.dart';
import 'travel_logic.dart';
import 'travel_texts.dart';

class TravelPuzzle extends WPuzzle {
  final TravelLevel level;
  const TravelPuzzle(this.level);
}

/// Sözcük Gezgini: dünya şehirleri turu; harf çarkından kaydırarak kurulan
/// kelimeler çapraz ızgarayı doldurur, ızgarada olmayan geçerli kelimeler
/// bonus sayılır. Konum bilgisi kullanılmaz; şehirler sırayla gezilir.
class TravelKind extends WordKind {
  const TravelKind();

  @override
  String get id => 'sozcuk-gezgini';

  @override
  WPuzzle? make(Lexicon lx, int d, SeededRandom r) {
    final t = makeTravel(lx, d, r);
    return t == null ? null : TravelPuzzle(t);
  }

  @override
  bool check(WPuzzle p, Lexicon lx) => p is TravelPuzzle && checkTravel(p.level, lx);

  @override
  Widget build(WordPlay play) => TravelView(play: play);
}

/// Her şehirde kaç durak (bölüm).
const kStopsPerCity = 8;

(int, int) cityStop(WordPlay play) {
  final spec = play.ctx.spec;
  final n = spec.mode == GameModeId.campaign ? spec.levelId - 1 : (spec.seed & 0x7fffffff);
  return ((n ~/ kStopsPerCity) % kTravelCities.length, n % kStopsPerCity + 1);
}

class TravelView extends StatefulWidget {
  final WordPlay play;
  const TravelView({super.key, required this.play});

  @override
  State<TravelView> createState() => _TravelViewState();
}

class _TravelViewState extends State<TravelView> with SecondsTicker, Flash {
  late final TravelLevel t = (widget.play.puzzle as TravelPuzzle).level;
  late final List<String> cells = t.cells;
  late List<String> wheel = List.of(t.letters);
  final Set<String> found = {};
  final Set<String> bonus = {};
  final Set<int> revealed = {};
  final List<int> picked = [];
  Offset? finger;
  int hints = 0;
  final _wheelKey = GlobalKey();
  final _rnd = SeededRandom(DateTime.now().microsecondsSinceEpoch & 0x7fffffff);

  WordPlay get play => widget.play;
  Lexicon get lx => play.lx;
  String get lang => play.lang;

  @override
  void initState() {
    super.initState();
    final r = play.resume;
    for (final w in (r['f'] as List? ?? const [])) {
      found.add('$w');
    }
    for (final w in (r['b'] as List? ?? const [])) {
      bonus.add('$w');
    }
    for (final i in (r['rv'] as List? ?? const [])) {
      revealed.add((i as num).toInt());
    }
    hints = (r['hn'] as num?)?.toInt() ?? 0;
    startTicker((r['s'] as num?)?.toInt() ?? 0);
  }

  void _save() => play.save({'f': found.toList(), 'b': bonus.toList(), 'rv': revealed.toList(), 'hn': hints, 's': seconds});

  bool _shown(int i) {
    if (revealed.contains(i)) return true;
    final x = i % t.w, y = i ~/ t.w;
    for (final s in t.slots) {
      if (!found.contains(s.word)) continue;
      for (var q = 0; q < s.word.length; q++) {
        if (s.cx(q) == x && s.cy(q) == y) return true;
      }
    }
    return false;
  }

  bool _slotDone(TSlot s) {
    if (found.contains(s.word)) return true;
    for (var q = 0; q < s.word.length; q++) {
      if (!revealed.contains(s.cy(q) * t.w + s.cx(q))) return false;
    }
    return true;
  }

  void _checkWin() {
    if (ended || !t.slots.every(_slotDone)) return;
    ended = true;
    play.ctx.sfx(Sfx.win);
    final stars = hints == 0 ? 3 : (hints <= 2 ? 2 : 1);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      play.win(
        score: math.max(100, 600 + found.length * 120 + bonus.length * 60 - hints * 80 - seconds),
        stars: stars,
        seconds: seconds,
        hints: hints,
        stats: {'rounds_won': 1, 'words_found': found.length + bonus.length},
      );
    });
  }

  void _submit() {
    if (picked.isEmpty || ended) return;
    final w = [for (final i in picked) wheel[i]].join();
    picked.clear();
    finger = null;
    final minLen = lx.tiled ? 2 : 3;
    if (t.slots.any((s) => s.word == w)) {
      if (found.contains(w)) {
        flash(tgT(lang, 'tg_have'));
      } else {
        found.add(w);
        play.ctx.sfx(Sfx.place);
        _checkWin();
      }
    } else if (w.length >= minLen && (t.bonus.contains(w) || lx.has(w))) {
      if (bonus.add(w)) {
        flash(tgT(lang, 'tg_bonus'));
        play.ctx.sfx(Sfx.tap);
      } else {
        flash(tgT(lang, 'tg_have'));
      }
    } else if (w.length > 1) {
      flash(tgT(lang, 'tg_no'));
      play.ctx.sfx(Sfx.error);
    }
    _save();
    setState(() {});
  }

  Future<void> _hint() async {
    if (ended) return;
    final open = <int>[];
    for (final s in t.slots) {
      if (_slotDone(s)) continue;
      for (var q = 0; q < s.word.length; q++) {
        final i = s.cy(q) * t.w + s.cx(q);
        if (!_shown(i)) open.add(i);
      }
    }
    if (open.isEmpty) return;
    if (!await play.ctx.requestHint()) return;
    setState(() {
      hints++;
      revealed.add(open[_rnd.nextInt(open.length)]);
    });
    _save();
    _checkWin();
  }

  void _shuffle() {
    setState(() {
      picked.clear();
      for (var k = 0; k < 6; k++) {
        wheel.shuffle(math.Random(_rnd.nextInt(1 << 30)));
        if (wheel.join() != t.letters.join()) break;
      }
    });
  }

  // ---------------------------------------------------------------- çark

  List<Offset> _wheelPos(Size s) {
    final n = wheel.length;
    final c = Offset(s.width / 2, s.height / 2);
    final rad = s.shortestSide * 0.34;
    return [for (var i = 0; i < n; i++) c + Offset(math.cos(-math.pi / 2 + 2 * math.pi * i / n), math.sin(-math.pi / 2 + 2 * math.pi * i / n)) * rad];
  }

  double _letterR(Size s) => math.min(s.shortestSide * 0.14, s.shortestSide * 0.95 / wheel.length);

  int _hit(Offset p, Size s) {
    final pos = _wheelPos(s);
    final rr = _letterR(s) * 1.15;
    for (var i = 0; i < pos.length; i++) {
      if ((pos[i] - p).distance <= rr) return i;
    }
    return -1;
  }

  void _drag(Offset p, Size s) {
    finger = p;
    final i = _hit(p, s);
    if (i >= 0) {
      if (picked.length >= 2 && picked[picked.length - 2] == i) {
        picked.removeLast();
      } else if (!picked.contains(i)) {
        picked.add(i);
        play.ctx.sfx(Sfx.tap);
      }
    }
    setState(() {});
  }

  Widget _wheel(double side) {
    final s = Size(side, side);
    return SizedBox(
      key: _wheelKey,
      width: side,
      height: side,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) {
          picked.clear();
          _drag(d.localPosition, s);
        },
        onPanUpdate: (d) => _drag(d.localPosition, s),
        onPanEnd: (_) => _submit(),
        onTapUp: (d) {
          final i = _hit(d.localPosition, s);
          if (i < 0) return;
          setState(() {
            if (picked.isNotEmpty && picked.last == i) {
              picked.removeLast();
            } else if (!picked.contains(i)) {
              picked.add(i);
            }
          });
        },
        child: CustomPaint(painter: _WheelPainter(this, s, DefaultTextStyle.of(context).style)),
      ),
    );
  }

  // ---------------------------------------------------------------- ekran

  @override
  Widget build(BuildContext context) {
    final (city, stop) = cityStop(play);
    final current = [for (final i in picked) lx.upCh(wheel[i])].join();
    return Column(children: [
      WordBar(
        play: play,
        left: tgT(lang, 'tg_stop', {'city': cityName(city, lang), 'n': stop, 'm': kStopsPerCity}),
        status: '${t.slots.where(_slotDone).length}/${t.slots.length}',
        onHint: ended ? null : _hint,
        actions: [
          IconButton(key: const ValueKey('tg_shuffle'), tooltip: kt(lang, 'shuffle'), onPressed: ended ? null : _shuffle, icon: const Icon(Icons.shuffle)),
        ],
      ),
      SizedBox(height: 78, width: double.infinity, child: CustomPaint(painter: SkylinePainter(city))),
      flashLine(),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final cs = math.min(box.maxWidth > 700 ? 58.0 : 46.0, math.min((box.maxWidth - 24) / t.w, (box.maxHeight - 8) / t.h));
          // Sağdan sola yazılan dillerde yatay kelimeler sağdan sola okunur.
          final rtl = const {'ar', 'fa', 'he', 'ur'}.contains(lx.lang);
          return Center(
            child: SizedBox(
              width: cs * t.w,
              height: cs * t.h,
              child: Stack(children: [
                for (var i = 0; i < cells.length; i++)
                  if (cells[i].isNotEmpty)
                    Positioned(
                      left: (rtl ? t.w - 1 - i % t.w : i % t.w) * cs,
                      top: (i ~/ t.w) * cs,
                      child: Padding(
                        padding: const EdgeInsets.all(1.5),
                        child: LetterTile(
                          key: ValueKey('cell$i'),
                          letter: _shown(i) ? lx.upCh(cells[i]) : '',
                          size: cs - 3,
                          raised: _shown(i),
                          fill: _shown(i) ? (revealed.contains(i) ? WColors.near : WColors.hit) : WColors.soft.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
              ]),
            ),
          );
        }),
      ),
      SizedBox(
        height: 40,
        child: Center(
          child: Text(current,
              key: const ValueKey('tg_current'),
              style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2)),
        ),
      ),
      LayoutBuilder(builder: (context, box) {
        final side = math.min(300.0, math.min(box.maxWidth - 120, MediaQuery.sizeOf(context).height * 0.3));
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 52,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, color: Color(0xFFF2C230)),
                Text('${bonus.length}', key: const ValueKey('tg_bonus'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
            _wheel(math.max(150, side)),
            SizedBox(
              width: 52,
              child: IconButton(
                key: const ValueKey('tg_submit'),
                tooltip: kt(lang, 'submit'),
                onPressed: picked.isEmpty || ended ? null : _submit,
                icon: const Icon(Icons.check_circle, size: 34),
                color: Colors.white,
              ),
            ),
          ]),
        );
      }),
    ]);
  }
}

class _WheelPainter extends CustomPainter {
  final _TravelViewState st;
  final Size s;
  final TextStyle base;
  _WheelPainter(this.st, this.s, this.base);

  @override
  void paint(Canvas c, Size size) {
    final center = Offset(s.width / 2, s.height / 2);
    c.drawCircle(center, s.shortestSide * 0.49, Paint()..color = const Color(0xE6F4ECD8));
    c.drawCircle(center, s.shortestSide * 0.49, Paint()
      ..color = const Color(0xFFB08D57)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    final pos = st._wheelPos(s);
    final rr = st._letterR(s);
    if (st.picked.isNotEmpty) {
      final path = Path()..moveTo(pos[st.picked.first].dx, pos[st.picked.first].dy);
      for (final i in st.picked.skip(1)) {
        path.lineTo(pos[i].dx, pos[i].dy);
      }
      final f = st.finger;
      if (f != null) path.lineTo(f.dx, f.dy);
      c.drawPath(path, Paint()
        ..color = const Color(0xCC3E6FB0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = rr * 0.45
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);
    }
    for (var i = 0; i < pos.length; i++) {
      final on = st.picked.contains(i);
      c.drawCircle(pos[i], rr, Paint()..color = on ? const Color(0xFF3E6FB0) : const Color(0x00000000));
      final tp = TextPainter(
        text: TextSpan(
            text: st.lx.upCh(st.wheel[i]),
            style: base.copyWith(fontSize: rr * (st.lx.tiled ? 0.8 : 1.15), fontWeight: FontWeight.w900, color: on ? Colors.white : const Color(0xFF243142), height: 1.0)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rr * 2.4);
      tp.paint(c, pos[i] - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => true;
}

/// Şehir silüeti (özgün çizim): gökyüzü, şehre özgü simge yapı ve çevre binalar.
class SkylinePainter extends CustomPainter {
  final int city;
  SkylinePainter(this.city);

  static const _skies = [
    [Color(0xFF1E3C72), Color(0xFFF2A65A)],
    [Color(0xFF2B5876), Color(0xFF4E4376)],
    [Color(0xFF355C7D), Color(0xFFF67280)],
    [Color(0xFF134E5E), Color(0xFF71B280)],
    [Color(0xFF3A1C71), Color(0xFFFFAF7B)],
  ];

  @override
  void paint(Canvas c, Size s) {
    final sky = _skies[city % _skies.length];
    final r = Offset.zero & s;
    c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky).createShader(r));
    c.drawCircle(Offset(s.width * (0.15 + (city % 5) * 0.17), s.height * 0.3), s.height * 0.12, Paint()..color = const Color(0x55FFF4D6));
    final rnd = math.Random(city * 31 + 7);
    final far = Paint()..color = const Color(0x55101828);
    final near = Paint()..color = const Color(0xCC101828);
    var x = 0.0;
    while (x < s.width) {
      final w = 14 + rnd.nextDouble() * 22, h = s.height * (0.15 + rnd.nextDouble() * 0.3);
      c.drawRect(Rect.fromLTWH(x, s.height - h, w, h), far);
      x += w + 2;
    }
    final style = kTravelCities[city % kTravelCities.length].$1;
    final m = Offset(s.width / 2, s.height);
    final u = s.height / 10;
    final p = Path();
    switch (style) {
      case 'dome':
      case 'minaret':
        p.addOval(Rect.fromCenter(center: m - Offset(0, u * 4), width: u * 7, height: u * 5));
        p.addRect(Rect.fromLTWH(m.dx - u * 4, m.dy - u * 4, u * 8, u * 4));
        p.addRect(Rect.fromLTWH(m.dx - u * 6, m.dy - u * 8.5, u * 0.7, u * 8.5));
        p.addRect(Rect.fromLTWH(m.dx + u * 5.3, m.dy - u * 8.5, u * 0.7, u * 8.5));
        if (style == 'dome') p.addRect(Rect.fromLTWH(m.dx - u * 0.3, m.dy - u * 7.6, u * 0.6, u * 1.2));
      case 'lattice':
      case 'needle':
      case 'tower':
        p.moveTo(m.dx - u * 3, m.dy);
        p.lineTo(m.dx - u * 0.4, m.dy - u * 9.5);
        p.lineTo(m.dx + u * 0.4, m.dy - u * 9.5);
        p.lineTo(m.dx + u * 3, m.dy);
        p.close();
      case 'clock':
        p.addRect(Rect.fromLTWH(m.dx - u * 1.2, m.dy - u * 8, u * 2.4, u * 8));
        p.moveTo(m.dx - u * 1.4, m.dy - u * 8);
        p.lineTo(m.dx, m.dy - u * 9.8);
        p.lineTo(m.dx + u * 1.4, m.dy - u * 8);
        p.close();
      case 'arena':
        p.addRect(Rect.fromLTWH(m.dx - u * 6, m.dy - u * 4.5, u * 12, u * 4.5));
      case 'pyramid':
      case 'stepped':
        for (var k = 0; k < (style == 'stepped' ? 5 : 1); k++) {
          if (style == 'stepped') {
            p.addRect(Rect.fromLTWH(m.dx - u * (5 - k), m.dy - u * (k + 1) * 1.3, u * (10 - 2 * k), u * 1.3));
          } else {
            p.moveTo(m.dx - u * 6, m.dy);
            p.lineTo(m.dx, m.dy - u * 6.5);
            p.lineTo(m.dx + u * 6, m.dy);
            p.close();
            p.moveTo(m.dx + u * 3, m.dy);
            p.lineTo(m.dx + u * 7, m.dy - u * 4);
            p.lineTo(m.dx + u * 11, m.dy);
            p.close();
          }
        }
      case 'pagoda':
      case 'gate':
        for (var k = 0; k < 4; k++) {
          final y = m.dy - u * (k * 2 + 2);
          p.moveTo(m.dx - u * (4 - k * 0.7), y);
          p.lineTo(m.dx + u * (4 - k * 0.7), y);
          p.lineTo(m.dx + u * (3 - k * 0.7), y - u * 0.8);
          p.lineTo(m.dx - u * (3 - k * 0.7), y - u * 0.8);
          p.close();
          p.addRect(Rect.fromLTWH(m.dx - u * (2.5 - k * 0.5), y, u * (5 - k), u * 2));
        }
      case 'sky':
        for (var k = 0; k < 7; k++) {
          final h = u * (4 + (k * 37 % 6));
          p.addRect(Rect.fromLTWH(m.dx - u * 7 + k * u * 2, m.dy - h, u * 1.7, h));
        }
        p.moveTo(m.dx - u * 0.6, m.dy - u * 9);
        p.lineTo(m.dx, m.dy - u * 10);
        p.lineTo(m.dx + u * 0.6, m.dy - u * 9);
        p.close();
      case 'mountain':
        p.moveTo(m.dx - u * 9, m.dy);
        p.quadraticBezierTo(m.dx - u * 2, m.dy - u * 12, m.dx + u * 2, m.dy - u * 7);
        p.quadraticBezierTo(m.dx + u * 5, m.dy - u * 3, m.dx + u * 9, m.dy);
        p.close();
      case 'shells':
        for (var k = 0; k < 4; k++) {
          p.moveTo(m.dx - u * 5 + k * u * 2.5, m.dy - u * 1.5);
          p.quadraticBezierTo(m.dx - u * 4 + k * u * 2.5, m.dy - u * (6 - k % 2), m.dx - u * 1.5 + k * u * 2.5, m.dy - u * 1.5);
          p.close();
        }
        p.addRect(Rect.fromLTWH(m.dx - u * 6, m.dy - u * 1.5, u * 12, u * 1.5));
      case 'onion':
        for (var k = -1; k <= 1; k++) {
          final cx = m.dx + k * u * 3.5;
          final top = m.dy - u * (k == 0 ? 8.5 : 6.5);
          p.addRect(Rect.fromLTWH(cx - u, top + u * 2, u * 2, m.dy - top - u * 2));
          p.addOval(Rect.fromCenter(center: Offset(cx, top + u * 1.6), width: u * 2.6, height: u * 2.4));
          p.moveTo(cx - u * 0.6, top + u * 0.6);
          p.lineTo(cx, top - u * 0.6);
          p.lineTo(cx + u * 0.6, top + u * 0.6);
          p.close();
        }
      case 'arch':
        p.addRect(Rect.fromLTWH(m.dx - u * 4, m.dy - u * 7, u * 8, u * 7));
      case 'stupa':
        p.moveTo(m.dx - u * 4, m.dy);
        p.quadraticBezierTo(m.dx - u * 3, m.dy - u * 5, m.dx, m.dy - u * 9.5);
        p.quadraticBezierTo(m.dx + u * 3, m.dy - u * 5, m.dx + u * 4, m.dy);
        p.close();
      case 'temple':
        p.moveTo(m.dx - u * 6, m.dy - u * 5);
        p.lineTo(m.dx, m.dy - u * 7.5);
        p.lineTo(m.dx + u * 6, m.dy - u * 5);
        p.close();
        for (var k = 0; k < 6; k++) {
          p.addRect(Rect.fromLTWH(m.dx - u * 5.5 + k * u * 2.1, m.dy - u * 5, u * 0.9, u * 5));
        }
      case 'spire':
        for (var k = 0; k < 4; k++) {
          final cx = m.dx - u * 3 + k * u * 2;
          p.moveTo(cx - u * 0.8, m.dy);
          p.lineTo(cx, m.dy - u * (7 + (k % 2) * 2));
          p.lineTo(cx + u * 0.8, m.dy);
          p.close();
        }
      default:
        // Kanal evleri: üçgen alınlıklı dar evler.
        for (var k = 0; k < 6; k++) {
          final x0 = m.dx - u * 6 + k * u * 2;
          final h = u * (5 + k % 3);
          p.addRect(Rect.fromLTWH(x0, m.dy - h, u * 1.9, h));
          p.moveTo(x0, m.dy - h);
          p.lineTo(x0 + u * 0.95, m.dy - h - u * 1.2);
          p.lineTo(x0 + u * 1.9, m.dy - h);
          p.close();
        }
    }
    c.drawPath(p, near);
    if (style == 'arch') {
      c.drawOval(Rect.fromCenter(center: m - Offset(0, u * 3), width: u * 3, height: u * 5), Paint()..color = sky.last.withValues(alpha: 0.6));
    }
    if (style == 'arena') {
      for (var k = 0; k < 6; k++) {
        c.drawOval(Rect.fromLTWH(m.dx - u * 5.5 + k * u * 1.9, m.dy - u * 3.8, u * 1.1, u * 1.6), Paint()..color = sky.last.withValues(alpha: 0.55));
      }
    }
    c.drawRect(Rect.fromLTWH(0, s.height - 3, s.width, 3), Paint()..color = const Color(0xFF101828));
  }

  @override
  bool shouldRepaint(covariant SkylinePainter old) => old.city != city;
}
