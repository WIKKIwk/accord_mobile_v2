/// Leave the failed label at the front so retry uses its original QR.
Future<void> drainRezkaPrintQueue<T>(
  List<T> queue, {
  required bool Function() canContinue,
  required Future<void> Function(T) printLabel,
  void Function(T)? onPrinted,
}) async {
  while (queue.isNotEmpty && canContinue()) {
    final request = queue.first;
    await printLabel(request);
    if (!canContinue() || queue.isEmpty || !identical(queue.first, request)) {
      return;
    }
    queue.removeAt(0);
    onPrinted?.call(request);
  }
}
