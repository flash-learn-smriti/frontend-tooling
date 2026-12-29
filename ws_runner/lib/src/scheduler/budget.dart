import 'package:meta/meta.dart';

/// Bytes in one GiB.
const int bytesPerGiB = 1024 * 1024 * 1024;

/// Memory kept free for the OS and everything that is not a job, in GiB,
/// when only the machine's total memory is known.
const double reservedMemoryGiB = 4;

/// Memory kept free out of what is available now, in GiB.
const double availableReserveGiB = 2;

/// Memory one `flutter test` package job costs at its concurrency, in GiB;
/// what [defaultJobs] sizes by.
const double memoryPerJobGiB = 2.5;

/// What one test job costs before its testers: the flutter tool and the
/// frontend server compiling the package, in GiB.
const double jobBaseGiB = 1.25;

/// What each concurrent tester process of a job adds, in GiB.
const double testerGiB = 0.35;

/// The most concurrency the default budget gives one package.
const int maxDefaultConcurrency = 4;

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

/// Memory one test job takes at [concurrency], in GiB.
double jobGiB(int concurrency) => jobBaseGiB + concurrency * testerGiB;

/// Memory test jobs may take, in GiB: what is available now less
/// [availableReserveGiB], else the total less [reservedMemoryGiB], else
/// `null` (no cap).
double? usableGiB({int? memoryBytes, int? availableBytes}) {
  if (availableBytes != null) {
    return availableBytes / bytesPerGiB - availableReserveGiB;
  }
  if (memoryBytes != null) {
    return memoryBytes / bytesPerGiB - reservedMemoryGiB;
  }
  return null;
}

/// Package jobs at once and `--concurrency` inside each.
@immutable
class TestBudget {
  const TestBudget({required this.jobs, required this.concurrency});

  final int jobs;
  final int concurrency;

  @override
  bool operator ==(Object other) =>
      other is TestBudget &&
      other.jobs == jobs &&
      other.concurrency == concurrency;

  @override
  int get hashCode => Object.hash(jobs, concurrency);

  @override
  String toString() => '$jobs jobs × concurrency $concurrency';
}

/// The most jobs, then the most concurrency, that [cores] and the memory
/// hold: each job costs [jobGiB] of its concurrency. A given [jobs] keeps its
/// count and shrinks concurrency from `cores ~/ jobs`; a given [concurrency]
/// shrinks the job count; both given win outright. Unknown memory keeps
/// `cores ~/ 2` jobs at `cores ~/ jobs`.
TestBudget testBudget(
  int cores, {
  int? memoryBytes,
  int? availableBytes,
  int? jobs,
  int? concurrency,
}) {
  if (jobs != null && concurrency != null) {
    return TestBudget(jobs: jobs, concurrency: concurrency);
  }
  final double? usable = usableGiB(
    memoryBytes: memoryBytes,
    availableBytes: availableBytes,
  );
  bool fits(int j, int c) => usable == null || j * jobGiB(c) <= usable;
  if (jobs != null) {
    return _budgetForJobs(cores, jobs, fits);
  }
  if (concurrency != null) {
    return _budgetForConcurrency(cores, concurrency, fits);
  }
  return _budgetByDefault(cores, fits);
}

TestBudget _budgetForJobs(int cores, int jobs, bool Function(int, int) fits) {
  int c = perPackageConcurrency(cores, jobs);
  while (c > 1 && !fits(jobs, c)) {
    c--;
  }
  return TestBudget(jobs: jobs, concurrency: c);
}

TestBudget _budgetForConcurrency(
  int cores,
  int concurrency,
  bool Function(int, int) fits,
) {
  for (int j = _atLeastOne(cores ~/ concurrency); j > 1; j--) {
    if (fits(j, concurrency)) {
      return TestBudget(jobs: j, concurrency: concurrency);
    }
  }
  return TestBudget(jobs: 1, concurrency: concurrency);
}

TestBudget _budgetByDefault(int cores, bool Function(int, int) fits) {
  for (int j = defaultJobs(cores); j >= 1; j--) {
    final int top = _topConcurrency(cores, j);
    final int floor = j == 1 || top < 2 ? 1 : 2;
    for (int c = top; c >= floor; c--) {
      if (fits(j, c)) {
        return TestBudget(jobs: j, concurrency: c);
      }
    }
  }
  return const TestBudget(jobs: 1, concurrency: 1);
}

int _topConcurrency(int cores, int jobs) {
  final int share = perPackageConcurrency(cores, jobs);
  return share < maxDefaultConcurrency ? share : maxDefaultConcurrency;
}

int _atLeastOne(int n) => n < 1 ? 1 : n;
