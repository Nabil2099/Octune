class QueueMergeResult {
  const QueueMergeResult({
    required this.added,
    required this.skippedDuplicates,
  });

  final int added;
  final int skippedDuplicates;
}
