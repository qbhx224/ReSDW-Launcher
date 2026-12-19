import 'package:flutter_test/flutter_test.dart';
import 'package:resdw_flutter_ui/utils/formatters.dart';

void main() {
  test('formats byte sizes across the B, KB and MB boundaries', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1023), '1023 B');
    expect(formatBytes(1024), '1.0 KB');
    expect(formatBytes(1024 * 1024), '1.0 MB');
  });

  test('supports the existing backup and download display options', () {
    expect(formatBytes(0, showBytes: false, kbDecimals: 0), '0 KB');
    expect(formatBytes(256, showBytes: false, kbDecimals: 0), '0 KB');
    expect(formatBytes(-1, hideZero: true), '');
    expect(formatBytes(1536 * 1024, mbDecimals: 2), '1.50 MB');
  });
}
