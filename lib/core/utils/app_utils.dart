String formatDateTime(DateTime date) {
  return '${date.day}/${date.month}/${date.year}';
}

String truncateString(String text, int maxLength) {
  if (text.length <= maxLength) return text;
  return '${text.substring(0, maxLength)}...';
}