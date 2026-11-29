// Sosyal kipler: yalnız sıra tabanlı Kelime Tahtası sıra bekletmeli arkadaş
// maçına ve yakında (yerel ağ) masaya açılır; anlık yarış türleri açılmaz.
import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_motoru/kelime_motoru.dart';

void main() {
  test('sıra bekletmeli ve yakında oyna yalnız sıra tabanlı türlerde', () {
    for (final e in kWordKinds.entries) {
      final r = WordRules(gameId: 'oyun-${e.key}', kindFor: (_) => e.value, lang: 'tr');
      final turn = e.value.turnBased && e.value.players >= 2;
      expect(r.asyncPlay, turn, reason: e.key);
      expect(r.nearbyPlay, turn, reason: e.key);
      expect(r.spectate, isFalse, reason: e.key);
    }
    final board = WordRules(gameId: 'oyun-kelime-kurma-tahtasi', kindFor: (_) => kWordKinds['kelime-kurma']!, lang: 'tr');
    expect(board.asyncPlay, isTrue);
  });
}
