# CI execution time

`.github/workflows/test.yml` runs one build through `make test` on each of four Emacs versions. Only 31.1 runs lint. Snapshot may fail. Both actions use release tags matching the lock file. There is no separate duplicate build, serialized jobs flag, Nix or Cargo workload, or explicit tool build from source.

## One conditional saving

Push and pull_request events can cover the same commit. There is no concurrency group. Group PR runs by workflow and PR number and cancel superseded runs, keeping push runs independent. This preserves checks on the current PR merge result. Cancellation can interrupt diagnostics on older commits.

For a superseded run cancelled before all four test steps, the Cloud median gives 4 x 0.28109091 = **1.12436 runner-seconds** of avoidable test execution at local speed. If all steps finish first the saving is **0 seconds**. This estimate excludes queue time, checkout, setup and lint. Parallel jobs make it unsuitable as a wall-clock prediction. Hosted timings are unavailable.

## Other checks

There is no job timeout override. A timeout limits hangs with no expected saving on successful runs. The 31.1 job refreshes archives and installs package-lint without a cache. Unpinned dependencies require a freshness strategy and no measured cache benefit is available. No workflow changes.

WORKFLOW_ACTIONS_LOCK_NEEDED: no
