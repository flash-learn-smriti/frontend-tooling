/// Jobs to run at once for [cores] cores.
int defaultJobs(int cores) => cores ~/ 2 < 1 ? 1 : cores ~/ 2;

/// Concurrency inside one job when [jobs] jobs share [cores] cores.
int perPackageConcurrency(int cores, int jobs) =>
    cores ~/ jobs < 1 ? 1 : cores ~/ jobs;
