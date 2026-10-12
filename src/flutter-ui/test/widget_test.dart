import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/theme/palettes.dart';

void main() {
  test('MD3 palettes resolve light and dark themes cleanly', () {
    final light = resolveColorScheme(theme: 'md3', brightness: Brightness.light);
    final dark = resolveColorScheme(theme: 'bay', brightness: Brightness.dark);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
  });
}
