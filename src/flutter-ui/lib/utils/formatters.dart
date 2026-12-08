String formatBytes(
  int bytes, {
  bool showBytes = true,
  bool hideZero = false,
  int kbDecimals = 1,
  int mbDecimals = 1,
}) {
  const kb = 1024;
  const mb = kb * 1024;

  if (bytes <= 0) {
    if (hideZero) return '';
    return showBytes ? '0 B' : '0 KB';
  }
  if (showBytes && bytes < kb) return '$bytes B';
  if (bytes < mb) return '${(bytes / kb).toStringAsFixed(kbDecimals)} KB';
  return '${(bytes / mb).toStringAsFixed(mbDecimals)} MB';
}
