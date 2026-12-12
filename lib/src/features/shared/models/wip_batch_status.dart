enum WipBatchStatus {
  waiting('waiting'),
  inUse('in_use'),
  processed('processed');

  const WipBatchStatus(this.apiValue);
  final String apiValue;

  static WipBatchStatus? fromApiValue(String raw) {
    final value = raw.trim().toLowerCase();
    for (final status in values) {
      if (status.apiValue == value) return status;
    }
    return null;
  }
}
