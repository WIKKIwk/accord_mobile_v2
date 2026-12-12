/// Exponential backoff of 1, 2, 4, 8, 16, then 30 seconds.
Duration liveReconnectDelay(int attempt) {
  if (attempt >= 5) return const Duration(seconds: 30);
  return Duration(seconds: 1 << (attempt < 0 ? 0 : attempt));
}
