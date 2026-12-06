import 'package:easylesson/ui/common.dart';
import 'package:easylesson/ui/search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('classi e docenti nella stessa lista, prima chi inizia con la ricerca', () {
    final r = searchRefs(['1A CAT', '3C INF'], ['A027 Cati Luigi', 'A012 Bocati Anna'], 'cat');
    expect(r.map((e) => e.name), ['1A CAT', 'A027 Cati Luigi', 'A012 Bocati Anna']);
    expect(r.map((e) => e.prof), [false, true, true]);
  });

  test('icona della materia', () {
    expect(subjectIcon('Scienze motorie'), Icons.sports_basketball_rounded);
    expect(subjectIcon('Matematica e fisica'), Icons.calculate_rounded);
    expect(subjectIcon(null), Icons.person_outline_rounded);
  });
}
