// Çok istemcili çevrimiçi Kelime Tahtası: studio_core'un bellek içi sunucusu
// (Firestore düzeni ve kurallarının aynısı) üzerinden 2–4 gerçek WordStage
// aynı masada; kelime dilini 0. koltuk belirler (tr ev sahibi + ar misafir
// aynı harflerle oynar), sıra süresi dolunca pas geçilir, bot koltuğu ev
// sahibi oynar, kopan oyuncunun yerine bot geçer ve maç sonuna kadar sürer.
@Tags(['online'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_motoru/kelime_motoru.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studio_core/app/game_api.dart';
import 'package:studio_core/core/game_rules.dart';
import 'package:studio_core/core/level_plan.dart';
import 'package:studio_core/online/online.dart';
import 'package:studio_core/online/online_service.dart';
import 'package:studio_core/online/online_testing.dart';

PlayContext _ctx(GeneratedLevel gl, OnlineMatchLink link, String lang, void Function(RoundResult) fin) => PlayContext(
      spec: gl.spec,
      generated: gl,
      resume: const {},
      pieceColors: const [Color(0xFF3E6FB0), Color(0xFFC8553D), Color(0xFF4F9A6E)],
      background: const [Color(0xFF1A2E5C), Color(0xFF3A6FC4)],
      colorBlind: false,
      reducedMotion: true,
      leftHanded: false,
      lang: lang,
      t: (k, [p = const {}]) => k,
      finish: fin,
      saveResume: (_) {},
      requestHint: () async => false,
      requestBooster: () async => false,
      requestContinue: () async => false,
      sfx: (_) {},
      seats: [
        for (var i = 0; i < link.names.length; i++)
          i == link.mySeat ? SeatRole.local : (link.names[i].isEmpty ? SeatRole.ai : SeatRole.remote)
      ],
      match: link,
    );

Future<void> _run(WidgetTester tester, {required int seats, required int humans, required List<String> langs, bool drop = false}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(430.0 * humans, 900);
  addTearDown(tester.view.reset);
  kWordTurnSeconds = 2;
  addTearDown(() => kWordTurnSeconds = 90);
  final rules = wordRulesFor('oyun-kelime-kurma-tahtasi', 'kelime-kurma')..lang = 'tr';
  final t = await OnlineTestTable.open(gameId: rules.gameId, seats: seats, humans: humans, names: ['Mavi Tilki', 'نسر ذهبي', 'Ada', 'Kartal']);
  final gl = rules.build(LevelPlanner(gameId: rules.gameId, optionalMechanics: const []).run(GameModeId.online, t.seed, difficulty: 4));
  final results = List<RoundResult?>.filled(humans, null);
  final links = [for (var i = 0; i < humans; i++) t.link(i)];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Row(children: [
        for (var i = 0; i < humans; i++)
          Expanded(
            child: Directionality(
              textDirection: langs[i] == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              child: WordStage(ctx: _ctx(gl, links[i], langs[i], (r) => results[i] = r), rules: rules),
            ),
          ),
      ]),
    ),
  ));
  var ms = 0;
  var dropped = false;
  while (ms < 1200000 && !(t.status == MatchStatus.done && [for (var i = 0; i < humans; i++) if (!(drop && i == humans - 1)) results[i]].every((r) => r != null))) {
    await tester.pump(const Duration(milliseconds: 250));
    ms += 250;
    if (drop && !dropped && ms == 8000) {
      dropped = true;
      t.drop(humans - 1);
      t.advance(const Duration(seconds: 50));
    }
  }
  expect(t.status, MatchStatus.done, reason: 'maç bitmeli (hamle: ${t.moveCount})');
  for (var i = 0; i < humans; i++) {
    if (drop && i == humans - 1) continue;
    expect(results[i], isNotNull, reason: 'istemci $i sonucu görmeli');
  }
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  testWidgets('Kelime Tahtası 2 istemci: tr ev sahibi + ar misafir aynı dille sonuna kadar', (tester) async {
    await _run(tester, seats: 2, humans: 2, langs: ['tr', 'ar']);
  });

  testWidgets('Kelime Tahtası 4 koltuk: 3 istemci + 1 bot; bir oyuncu kopar, yerine bot geçer', (tester) async {
    await _run(tester, seats: 4, humans: 3, langs: ['tr', 'ar', 'ja'], drop: true);
  });
}
