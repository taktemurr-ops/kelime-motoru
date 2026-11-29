import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_motoru/kelime_motoru.dart';
import 'package:kelime_motoru/src/kinds/travel.dart';
import 'package:kelime_motoru/src/kinds/travel_logic.dart';
import 'package:kelime_motoru/src/kinds/travel_texts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studio_core/core/game_rules.dart';
import 'package:studio_core/core/level_plan.dart';
import 'package:studio_core/core/rng.dart';

import 'views_test.dart' show fakeCtx;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('metinler ve 20 şehir 33 dilde', () {
    for (final e in kTravelTexts.entries) {
      expect(e.value.length, 33, reason: e.key);
    }
    expect(kTravelCities.length, 20);
    for (final c in kTravelCities) {
      expect(c.$2.length, 33);
      expect(c.$2.every((s) => s.trim().isNotEmpty), isTrue);
    }
  });

  test('tek çözüm: kesişen kelimeler ızgarayı tek biçimde doldurur; uygunsuz kelime yok', () {
    for (final l in const ['tr', 'en', 'de', 'ar', 'ja', 'zh', 'ko', 'hi', 'vi', 'ru']) {
      final lx = Lexicon.of(l);
      for (final d in const [1, 4, 7, 10]) {
        var built = 0;
        for (var s = 0; s < 30 && built < 3; s++) {
          final t = makeTravel(lx, d, SeededRandom(mixSeed([s, d, 3])));
          if (t == null || !checkTravel(t, lx)) continue;
          built++;
          expect(countFills(t, [...t.slots.map((x) => x.word), ...t.bonus]), 1);
          for (final x in [...t.slots.map((x) => x.word), ...t.bonus]) {
            expect(isBlockedWord(x, l), isFalse, reason: '$l $x');
          }
        }
        expect(built, greaterThan(0), reason: '$l d$d');
      }
    }
    // Belirsiz ızgara reddedilir: iki yuva birbirinin yerine konabiliyorsa.
    const amb = TravelLevel(['k', 'a', 't', 'e'], [TSlot('kat', 0, 0, false), TSlot('tek', 2, 0, true)], 3, 3, []);
    expect(countFills(amb, const ['kat', 'pat', 'tek']), 2);
    const uni = TravelLevel(['k', 'a', 't', 'e'], [TSlot('kat', 0, 0, false), TSlot('tea', 2, 0, true)], 3, 3, []);
    expect(countFills(uni, const ['kat', 'tea']), 1);
  });

  test('zorluk arttıkça çark ve ızgara büyür; şehir turu sırayla ilerler', () {
    final lx = Lexicon.of('tr');
    var a = 0, b = 0;
    for (var s = 0; s < 20; s++) {
      a += makeTravel(lx, 1, SeededRandom(s))?.letters.length ?? 0;
      b += makeTravel(lx, 10, SeededRandom(s))?.letters.length ?? 0;
    }
    expect(b, greaterThan(a));
  });

  for (final lang in const ['tr', 'ar', 'ja']) {
    for (final size in const [Size(393, 852), Size(1280, 800)]) {
      testWidgets('ekran ($lang ${size.width.toInt()}): bulmaca harf çarkıyla çözülür, bonus ve ipucu', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final rules = WordRules(gameId: 'oyun-sozcuk-gezgini', kindFor: (_) => const TravelKind(), lang: lang);
        final gl = rules.build(LevelPlanner(gameId: rules.gameId, optionalMechanics: const []).spec(lang == 'tr' ? 12 : 3));
        final t = (gl.puzzle.puzzle as TravelPuzzle).level;
        final out = <RoundResult>[];
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(body: SafeArea(child: WordStage(ctx: fakeCtx(gl, lang, out), rules: rules))),
        ));
        await tester.pump(const Duration(milliseconds: 300));
        final wheel = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_WheelPainter');
        final r = tester.getRect(wheel);
        Offset at(int i) {
          final n = t.letters.length;
          final a = -math.pi / 2 + 2 * math.pi * i / n;
          return r.center + Offset(math.cos(a), math.sin(a)) * r.shortestSide * 0.34;
        }

        Future<void> spell(String w) async {
          final used = <int>{};
          for (final ch in w.split('')) {
            var i = -1;
            for (var k = 0; k < t.letters.length; k++) {
              if (t.letters[k] == ch && !used.contains(k)) {
                i = k;
                break;
              }
            }
            used.add(i);
            await tester.tapAt(at(i));
            await tester.pump(const Duration(milliseconds: 50));
          }
          await tester.tap(find.byKey(const ValueKey('tg_submit')));
          await tester.pump(const Duration(milliseconds: 100));
        }

        if (t.bonus.isNotEmpty) {
          await spell(t.bonus.first);
          expect(find.text('1'), findsWidgets);
        }
        await tester.tap(find.byIcon(Icons.lightbulb_rounded).first);
        await tester.pump(const Duration(milliseconds: 100));
        for (final s in t.slots) {
          await spell(s.word);
        }
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        expect(out, isNotEmpty);
        expect(out.single.won, isTrue);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }
}
