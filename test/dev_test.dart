import 'package:easylesson/ui/dev.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('esadecimale: si legge e si riscrive', () {
    expect(parseHex('#3b82f6'), const Color(0xFF3B82F6));
    expect(parseHex('3B82F6'), const Color(0xFF3B82F6));
    expect(parseHex('#12345'), isNull);
    expect(parseHex('#GGGGGG'), isNull);
    expect(toHex(const Color(0xFF0A0B0C)), '#0A0B0C');
  });

  test('lunghezza d\'onda: blu, verde, rosso, bordi scuri', () {
    expect(wavelengthColor(450).b, greaterThan(0.9));
    expect(wavelengthColor(530).g, greaterThan(0.9));
    expect(wavelengthColor(680).r, greaterThan(0.9));
    expect(wavelengthColor(380).computeLuminance(), lessThan(wavelengthColor(450).computeLuminance()));
  });
}
