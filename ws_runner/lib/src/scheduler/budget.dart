/// Bytes in one GiB.
const int bytesPerGiB = 1024 * 1024 * 1024;

/// Memory kept free for the OS and everything that is not a test job, in GiB.
const double reservedMemoryGiB = 4;

/// Memory one `flutter test` package job costs at its concurrency, in GiB.
const double memoryPerJobGiB = 2.5;

/// Jobs to run at once for [cores] usable cores; with [memoryBytes] known,
/// also no more than the memory holds.
int defaultJobs(int cores, {int? memoryBytes}) {
  final int byCores = cores ~/ 2 < 1 ? 1 : cores ~/ 2;
  if (memoryBytes == null) {
    return byCores;
  }
  final int byMemory =
      ((memoryBytes / bytesPerGiB - reservedMemoryGiB) / memoryPerJobGiB)
          .floor();
  final int capped = byMemory < byCores ? byMemory : byCores;
  return capped < 1 ? 1 : capped;
}

/// Concurrency inside one job when [jobs] jobs share [cores] cores.
int perPackageConcurrency(int cores, int jobs) =>
    cores ~/ jobs < 1 ? 1 : cores ~/ jobs;
