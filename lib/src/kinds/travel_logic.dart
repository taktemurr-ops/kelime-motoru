import 'dart:math' as math;

import 'package:studio_core/core/rng.dart';

import '../words.dart';

/// Sözcük Gezgini: harf çarkından kurulan kelimelerle dolan çapraz ızgara
/// (dünya şehirleri turu). Saf Dart: üretim, tek çözüm denetimi.

/// Izgaraya yerleşen kelime.
class TSlot {
  final String word;
  final int x, y;
  final bool down;
  const TSlot(this.word, this.x, this.y, this.down);
  int cx(int i) => down ? x : x + i;
  int cy(int i) => down ? y + i : y;
}

class TravelLevel {
  /// Çarktaki harfler (taş dillerinde taşlar).
  final List<String> letters;
  final List<TSlot> slots;
  final int w, h;

  /// Izgarada olmayan ama geçerli kelimeler (bonus).
  final List<String> bonus;
  const TravelLevel(this.letters, this.slots, this.w, this.h, this.bonus);

  /// Hücre harfleri ('' boş).
  List<String> get cells {
    final c = List<String>.filled(w * h, '');
    for (final s in slots) {
      for (var i = 0; i < s.word.length; i++) {
        c[s.cy(i) * w + s.cx(i)] = s.word[i];
      }
    }
    return c;
  }
}

Map<String, int> _counts(String w) {
  final m = <String, int>{};
  for (final ch in w.split('')) {
    m[ch] = (m[ch] ?? 0) + 1;
  }
  return m;
}

bool _spell(String w, Map<String, int> pool) {
  final need = _counts(w);
  for (final e in need.entries) {
    if ((pool[e.key] ?? 0) < e.value) return false;
  }
  return true;
}

class _Grid {
  final Map<int, String> g = {};
  final List<TSlot> slots = [];
  final int maxW, maxH;
  int minX = 0, maxX = 0, minY = 0, maxY = 0;
  _Grid(this.maxW, this.maxH);
  static int k(int x, int y) => (y + 100) * 1000 + x + 100;
  String at(int x, int y) => g[k(x, y)] ?? '';

  bool fits(String w, int x, int y, bool down) {
    final dx = down ? 0 : 1, dy = down ? 1 : 0;
    if (at(x - dx, y - dy).isNotEmpty || at(x + dx * w.length, y + dy * w.length).isNotEmpty) return false;
    var cross = 0;
    for (var i = 0; i < w.length; i++) {
      final cx = x + dx * i, cy = y + dy * i;
      final c = at(cx, cy);
      if (c.isNotEmpty) {
        if (c != w[i]) return false;
        cross++;
        continue;
      }
      if (at(cx + dy, cy + dx).isNotEmpty || at(cx - dy, cy - dx).isNotEmpty) return false;
    }
    if (slots.isNotEmpty && cross == 0) return false;
    if (cross == w.length) return false;
    final nx0 = math.min(minX, x), nx1 = math.max(maxX, x + dx * (w.length - 1));
    final ny0 = math.min(minY, y), ny1 = math.max(maxY, y + dy * (w.length - 1));
    return slots.isEmpty || (nx1 - nx0 + 1 <= maxW && ny1 - ny0 + 1 <= maxH);
  }

  void put(String w, int x, int y, bool down) {
    final dx = down ? 0 : 1, dy = down ? 1 : 0;
    for (var i = 0; i < w.length; i++) {
      g[k(x + dx * i, y + dy * i)] = w[i];
    }
    slots.add(TSlot(w, x, y, down));
    final ex = x + dx * (w.length - 1), ey = y + dy * (w.length - 1);
    if (slots.length == 1) {
      minX = x;
      maxX = ex;
      minY = y;
      maxY = ey;
    } else {
      minX = math.min(minX, x);
      maxX = math.max(maxX, ex);
      minY = math.min(minY, y);
      maxY = math.max(maxY, ey);
    }
  }

  bool tryPlace(String w, SeededRandom r) {
    if (slots.isEmpty) {
      put(w, 0, 0, r.chance(0.3));
      return true;
    }
    final opts = <(int, int, bool, int)>[];
    for (final s in slots) {
      for (var i = 0; i < s.word.length; i++) {
        for (var j = 0; j < w.length; j++) {
          if (s.word[i] != w[j]) continue;
          final down = !s.down;
          final x = down ? s.cx(i) : s.cx(i) - j, y = down ? s.cy(i) - j : s.cy(i);
          if (fits(w, x, y, down)) {
            // Daha çok kesişen yerleşim tercih edilir (sıkı ızgara).
            var cross = 0;
            for (var q = 0; q < w.length; q++) {
              if (at(down ? x : x + q, down ? y + q : y).isNotEmpty) cross++;
            }
            opts.add((x, y, down, cross));
          }
        }
      }
    }
    if (opts.isEmpty) return false;
    final best = opts.fold<int>(0, (a, o) => math.max(a, o.$4));
    final top = opts.where((o) => o.$4 == best).toList();
    final o = r.pick(top);
    put(w, o.$1, o.$2, o.$3);
    return true;
  }

  TravelLevel finish(List<String> letters, List<String> bonus) {
    final norm = [for (final s in slots) TSlot(s.word, s.x - minX, s.y - minY, s.down)];
    return TravelLevel(letters, norm, maxX - minX + 1, maxY - minY + 1, bonus);
  }
}

/// Izgara tek biçimde mi dolar: harf çarkıyla yazılabilen kelimelerden
/// ([dict]) kesişmelere uyan başka bir doldurma var mı (en çok 2 çözüm sayılır).
int countFills(TravelLevel t, List<String> dict) {
  final byLen = <int, List<String>>{};
  for (final w in dict) {
    byLen.putIfAbsent(w.length, () => []).add(w);
  }
  final cell = <int, String>{};
  final used = <String>{};
  // Çok kesişen yuvalardan başla.
  final order = List.of(t.slots)..sort((a, b) => a.word.length.compareTo(b.word.length));
  var found = 0;
  void rec(int i) {
    if (found >= 2) return;
    if (i == order.length) {
      found++;
      return;
    }
    final s = order[i];
    for (final w in byLen[s.word.length] ?? const <String>[]) {
      if (used.contains(w)) continue;
      var ok = true;
      for (var q = 0; q < w.length && ok; q++) {
        final c = cell[s.cy(q) * 1000 + s.cx(q)];
        if (c != null && c != w[q]) ok = false;
      }
      if (!ok) continue;
      final added = <int>[];
      for (var q = 0; q < w.length; q++) {
        final key = s.cy(q) * 1000 + s.cx(q);
        if (!cell.containsKey(key)) {
          cell[key] = w[q];
          added.add(key);
        }
      }
      used.add(w);
      rec(i + 1);
      used.remove(w);
      for (final a in added) {
        cell.remove(a);
      }
      if (found >= 2) return;
    }
  }

  rec(0);
  return found;
}

/// Zorluk 1..10 için bölüm (kurulamazsa null).
TravelLevel? makeTravel(Lexicon lx, int d, SeededRandom r) {
  final tiled = lx.tiled;
  final minLen = tiled ? 2 : 3;
  var len = tiled ? (d <= 3 ? 4 : (d <= 7 ? 5 : 6)) : (d <= 2 ? 4 : (d <= 4 ? 5 : (d <= 7 ? 6 : 7)));
  var pool0 = lx.pool(len, d);
  // Taş dillerinde uzun kelime az (Çince, Vietnamca): kısa tabanla dene.
  while (pool0.length < 20 && len > minLen + 1) {
    len--;
    pool0 = lx.pool(len, d);
  }
  if (pool0.isEmpty) return null;
  final base = r.pick(pool0);
  final pool = _counts(base);
  // Hedefler sık kelimelerden; bonus için bütün sözlük.
  final limit = 2500 + d * 1200;
  final common = <String>[];
  final all = <String>[];
  for (var i = 0; i < lx.words.length; i++) {
    final w = lx.words[i];
    if (w.length < minLen || w.length > len) continue;
    if (!_spell(w, pool)) continue;
    all.add(w);
    if (i < limit) common.add(w);
  }
  if (!common.contains(base)) common.add(base);
  final want = math.min(common.length, 3 + (d + 1) ~/ 2 + (d >= 8 ? 1 : 0));
  if (want < 3) return null;
  final maxSide = tiled ? 7 : (len <= 5 ? 7 : 9);
  final g = _Grid(maxSide, maxSide);
  final order = List.of(common)..remove(base);
  r.shuffle(order);
  order.sort((a, b) => b.length.compareTo(a.length));
  g.tryPlace(base, r);
  for (final w in order) {
    if (g.slots.length >= want) break;
    g.tryPlace(w, r);
  }
  if (g.slots.length < math.min(want, 3)) return null;
  final placed = {for (final s in g.slots) s.word};
  final bonus = [for (final w in all) if (!placed.contains(w)) w];
  final letters = base.split('');
  for (var t = 0; t < 8; t++) {
    r.shuffle(letters);
    if (letters.join() != base) break;
  }
  final lv = g.finish(letters, bonus);
  return lv;
}

/// Bölüm kurallara uygun mu: kelimeler çarktan yazılır, ızgara tutarlı,
/// kelimeler birbirinden farklı ve ızgara tek biçimde dolar.
bool checkTravel(TravelLevel t, Lexicon lx) {
  final pool = _counts(t.letters.join());
  final seen = <String>{};
  final cells = List<String?>.filled(t.w * t.h, null);
  for (final s in t.slots) {
    if (!_spell(s.word, pool) || !seen.add(s.word)) return false;
    if (isBlockedWord(s.word, lx.lang)) return false;
    for (var i = 0; i < s.word.length; i++) {
      final x = s.cx(i), y = s.cy(i);
      if (x < 0 || y < 0 || x >= t.w || y >= t.h) return false;
      final c = cells[y * t.w + x];
      if (c != null && c != s.word[i]) return false;
      cells[y * t.w + x] = s.word[i];
    }
  }
  if (t.slots.length < 3) return false;
  return countFills(t, [...t.slots.map((s) => s.word), ...t.bonus]) == 1;
}
