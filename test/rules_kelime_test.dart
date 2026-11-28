import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_motoru/kelime_motoru.dart';
import 'package:kelime_motoru/src/kinds/search.dart' show scrubGrid, SearchKind, SearchPuzzle;
import 'package:kelime_motoru/src/words.dart' show upWord, upLetter, foldWord;
import 'package:studio_core/core/rng.dart';

/// QA (28.11): kelime geçerliliği, cevap kalitesi, harf kuralları ve tahta
/// puanlaması. Kırılırsa CI kırmızı olur.
void main() {
  test('özel adlar, altyazı izleri ve uygunsuz kelimeler cevap olmaz ama kabul edilir', () {
    const noAnswer = {
      'en': ['harry', 'peter', 'jimmy', 'bobby', 'sighs', 'bleep', 'laughs', 'balls', 'liquor', 'devil', 'china'],
      'tr': ['alice', 'frank', 'susan', 'martin', 'allah', 'defol', 'herif', 'sigara', 'mermi'],
      'de': ['david', 'harry', 'james', 'henry', 'maria', 'prost', 'knast', 'hölle'],
      'es': ['henry', 'maria', 'coger', 'perra', 'diablo'],
      'ru': ['генри', 'бобби', 'кларк', 'черта', 'дьявол'],
      'ar': ['مايكل', 'فرانك', 'الموت', 'الجحيم'],
      'ja': ['タバコ', 'パチンコ', 'フリン'],
    };
    for (final e in noAnswer.entries) {
      final lx = Lexicon.of(e.key);
      final na = noAnswerSet(e.key);
      for (final w in e.value) {
        expect(lx.words.contains(w), isFalse, reason: '${e.key}: $w cevap olmamalı');
        expect(na.contains(w) || isBlockedWord(w, e.key), isTrue, reason: '${e.key}: $w');
      }
    }
    // Kabul edilmeye devam eder (tahmin, tahta, zincir).
    expect(Lexicon.of('en').has('harry'), isTrue);
    expect(Lexicon.of('de').has('david'), isTrue);
  });

  test('kaba kelimeler hiç kabul edilmez', () {
    const bad = {
      'ru': ['сукин', 'сучка', 'задница'],
      'es': ['pene', 'tetas'],
      'ar': ['اللعين', 'تبا', 'الوغد'],
      'en': ['pervert', 'prostitute'],
    };
    for (final e in bad.entries) {
      final lx = Lexicon.of(e.key);
      for (final w in e.value) {
        expect(lx.has(w), isFalse, reason: '${e.key}: $w');
      }
    }
  });

  test('kendi dilinde gerçek kelime olan adlar korunur', () {
    final tr = Lexicon.of('tr');
    for (final w in ['adam', 'anne', 'ben', 'kedi', 'kitap']) {
      expect(tr.words.contains(w), isTrue, reason: w);
    }
    expect(Lexicon.of('it').words.contains('sara'), isTrue); // sarà
    expect(Lexicon.of('nl').words.contains('ben'), isTrue); // (ik) ben
  });

  test('Türkçe ve Arapça çekimli biçimler cevap olmaz ama kabul edilir', () {
    final tr = Lexicon.of('tr');
    for (final w in ['olmuş', 'etmiş', 'gidip', 'yapacak', 'kitaplar']) {
      expect(tr.words.contains(w), isFalse, reason: w);
    }
    expect(tr.has('olmuş'), isTrue);
    for (final w in ['kadın', 'emir', 'kalem', 'araba', 'kitap']) {
      expect(tr.words.contains(w), isTrue, reason: w);
    }
    final ar = Lexicon.of('ar');
    for (final w in ['ساكون', 'لانني', 'لهذا', 'والان']) {
      expect(ar.words.contains(w), isFalse, reason: w);
    }
    for (final w in ['كتاب', 'واحد', 'سيارة']) {
      expect(ar.words.contains(w), isTrue, reason: w);
    }
  });

  test('öbür 25 dil: kaba kelime engeli ve özel ad süzgeci', () {
    const bad = {'fr': ['baise', 'garce'], 'it': ['pene'], 'pt': ['puto'], 'nl': ['trut'], 'cs': ['děvka'], 'he': ['כלבה'], 'ms': ['tahi']};
    for (final e in bad.entries) {
      for (final w in e.value) {
        expect(Lexicon.of(e.key).has(w), isFalse, reason: '${e.key}: $w');
      }
    }
    const names = {'fr': ['diane', 'tommy'], 'nl': ['donna'], 'pl': ['donna'], 'uk': ['джек'], 'fa': ['سارا'], 'fil': ['http']};
    for (final e in names.entries) {
      for (final w in e.value) {
        expect(Lexicon.of(e.key).words.contains(w), isFalse, reason: '${e.key}: $w');
      }
    }
  });

  test('Arapçada belirlik takılı biçim cevap olmaz, kökü olur', () {
    final ar = Lexicon.of('ar');
    expect(ar.words.where((w) => w.length >= 5 && w.startsWith('ال')), isEmpty);
    expect(ar.has('الوقت'), isTrue);
    expect(ar.words.contains('وقت'), isTrue);
  });

  test('Arapça edat/zamir gibi işlev kelimeleri cevap olmaz ama kabul edilir', () {
    final ar = Lexicon.of('ar');
    for (final w in ['منك', 'فيه', 'كنتم', 'ادري', 'هذا', 'لكن']) {
      expect(ar.words.contains(w), isFalse, reason: w);
    }
    expect(ar.has('فيه'), isTrue);
  });

  test('Türkçe büyük harf: i→İ, ı→I; hemze ve sonek harfleri', () {
    expect(upLetter('i', 'tr'), 'İ');
    expect(upLetter('ı', 'tr'), 'I');
    expect(upLetter('i', 'en'), 'I');
    expect(upWord('istanbul', 'tr'), 'İSTANBUL');
    expect(upWord('ışık', 'tr'), 'IŞIK');
    expect(upWord('straße', 'de'), 'STRAẞE');
    expect(foldWord('أمل', 'ar'), 'امل');
    expect(upWord('שלום', 'he'), 'שלום');
    expect(upWord('מלכ', 'he'), 'מלך');
  });

  test('cevap havuzları: 1. bölüm havuzu dolu ve süzgeçten geçmiş', () {
    for (final l in ['tr', 'en', 'de', 'es', 'ru', 'ar', 'ja']) {
      final lx = Lexicon.of(l);
      final p = lx.pool(5, 1);
      expect(p.length, greaterThanOrEqualTo(40), reason: l);
      final na = noAnswerSet(l);
      expect(p.where(na.contains), isEmpty, reason: l);
      expect(p.where((w) => isBlockedWord(w, l)), isEmpty, reason: l);
    }
  });

  test('tahta: ilk hamle merkezden geçer, dizilim ve puan', () {
    final lx = Lexicon.of('tr');
    final rules = BoardRules(lx);
    final board = List<String>.filled(121, '');
    // Merkez dışı ilk hamle geçersiz.
    expect(rules.evaluate(board, {0: 'k', 1: 'e', 2: 'd', 3: 'i'}), isNull);
    // Aralıklı yerleştirme geçersiz.
    expect(rules.evaluate(board, {58: 'k', 59: 'e', 61: 'i'}), isNull);
    // Çapraz geçersiz.
    expect(rules.evaluate(board, {60: 'k', 72: 'e'}), isNull);
    // KEDİ satır 5, sütun 3..6: merkez (kelime×2) dışında ödül yok.
    final mv = rules.evaluate(board, {58: 'k', 59: 'e', 60: 'd', 61: 'i'})!;
    final sum = ['k', 'e', 'd', 'i'].fold<int>(0, (a, c) => a + lx.letterValue(c));
    expect(mv.score, sum * 2);
    expect(mv.words, ['kedi']);
    // Sözlükte olmayan kelime reddedilir.
    expect(rules.evaluate(board, {58: 'k', 59: 'q', 60: 'x', 61: 'z'}), isNull);
  });

  test('harf değerleri: sık harf ucuz, seyrek harf pahalı', () {
    final en = Lexicon.of('en');
    expect(en.letterValue('e'), 1);
    expect(en.letterValue('q'), greaterThanOrEqualTo(8));
    expect(en.letterValue('z'), greaterThanOrEqualTo(8));
    final tr = Lexicon.of('tr');
    expect(tr.letterValue('a'), 1);
    expect(tr.letterValue('j'), greaterThanOrEqualTo(8));
  });

  test('kelime avı: dolgu harfleri uygunsuz kelime oluşturmaz, gizli kelimeler yerinde', () {
    for (final l in ['tr', 'en', 'de', 'es']) {
      final lx = Lexicon.of(l);
      // Dolgu tamamen serbestken uygunsuz dizi zorla yazılır, temizlenir.
      const n = 8;
      final g = List<String>.generate(n * n, (i) => lx.randomLetter(SeededRandom(i)));
      final bad = {'tr': 'göt', 'en': 'fuck', 'de': 'fick', 'es': 'puta'}[l]!;
      for (var i = 0; i < bad.length; i++) {
        g[9 + i] = bad[i];
      }
      expect(scrubGrid(g, n, <int>{}, lx, SeededRandom(7)), 0, reason: l);
      for (var d = 1; d <= 10; d += 3) {
        for (var s = 0; s < 20; s++) {
          final p = const SearchKind().make(lx, d, SeededRandom(s * 31 + d));
          if (p == null) continue;
          expect(const SearchKind().check(p, lx), isTrue, reason: '$l d$d s$s');
          final sp = p as SearchPuzzle;
          for (final w in sp.words) {
            expect(noAnswerSet(l).contains(w), isFalse, reason: '$l $w');
          }
        }
      }
    }
  });
}
