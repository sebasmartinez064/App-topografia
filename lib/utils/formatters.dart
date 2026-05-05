import 'package:intl/intl.dart';

String formatProgressive(double km) {
  final parts = km.toStringAsFixed(3).split('.');
  final kmInt = parts[0].padLeft(1, '0');
  final meters = parts[1];
  return '$kmInt+$meters';
}

double parseProgressive(String text) {
  final clean = text.replaceAll(RegExp(r'[^0-9+.]'), '');
  if (clean.contains('+')) {
    final parts = clean.split('+');
    return double.tryParse(parts[0]) ?? 0;
  }
  return double.tryParse(clean) ?? 0;
}

String formatDate(DateTime date) =>
    DateFormat('dd/MM/yyyy HH:mm', 'es').format(date);

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1048576).toStringAsFixed(1)} MB';
}

String progressiveRange(double start, double end) =>
    '${formatProgressive(start)} – ${formatProgressive(end)}';
