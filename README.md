<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/brand/hero-dark.svg">
  <img alt="Memory Budget: a memory limit that fails the build. An illustration with example numbers: a program used 8 MiB; against a 64 MiB limit the check passes, against a 4 MiB limit it fails" src="docs/brand/hero-light.svg" width="100%">
</picture>
</p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/brand/badges-dark.svg">
  <img alt="Crystal 1.22.3, crystal-alpha toolchain, checker exit code 0 on pass and 2 on failure, MIT license" src="docs/brand/badges-light.svg">
</picture>
</p>

Memory Budget gives Crystal specs and CI one typed enforcement contract for memory. Crystal owns the allocation counters; this shard owns the limits, the measurement adapters, the validation and the verdict. [Amber](https://github.com/amberframework/amber) connects those measurements to routes, jobs, models and native journeys.

> [!NOTE]
> **Status: source only.** This is the 0.1.1 source for the memory-budget-experiment. No release has been published yet. Hosted CI runs the Ruby fixtures, the hash-verified bundle installation and the documentation and skill corpus; it starts no Crystal compiler job. The native-measurement workflow is manual and needs a resource-admitted runner with a reviewed schema-3 profile.

[Start with a spec](#use-it-in-a-spec) or [run the examples](#run-the-examples-the-toolchain-and-ci).

## The idea

```mermaid
flowchart TD
  Spec["within_allocation_budget"] --> Counts["Fiber allocation calls and requested bytes"]
  Counts --> Expectation["Check the limits in the spec"]
  Expectation -->|exceeded| Failure["Failed spec · exit 1"]
  Wrapper["CI wrapper"] --> Evidence["Measurements and hashes of the executable and policy"]
  Evidence --> Checker["memory-budget check"]
  Policy["Memory policy"] --> Checker
  Checker -->|accepted| Pass["Checker exit 0"]
  Checker -->|rejected| Fail["Checker exit 2"]
  classDef step fill:#2B3245,stroke:#DAB56E,color:#ECE7DD
  classDef good fill:#3F7A5F,stroke:#DAB56E,color:#ECE7DD
  classDef bad fill:#B23A26,stroke:#DAB56E,color:#ECE7DD
  class Spec,Counts,Expectation,Wrapper,Evidence,Checker,Policy step
  class Pass good
  class Failure,Fail bad
```

The operating system measures process memory separately from Crystal’s allocation counters. The banner uses a hypothetical 8 MiB process peak. The process example allocates an 8 MiB buffer and measures the lifetime peak of the entire process, including the runtime.

## Use it in a spec

Require `memory_budget/spec_expectations` from the existing spec helper. For the embedded distribution, require `../performance/vendor/memory_budget/src/memory_budget/spec_expectations` instead. App-owned memory policies stay in `performance/memory_budget.json` or the typed configuration API, with package metadata in `shard.yml`. Existing latency policies retain `performance/budget.json`.

Both helpers require the verified runtime overlay. Compile the spec with `-Dfiber_allocation_tally` to enable the counters. The [working spec](docs/0.1.1/fiber-budget.md) shows how to build once and exercise both a passing and a failing run.

```crystal
within_allocation_budget("render_summary", calls: 4, bytes: 256) do
  render_summary
end

within_process_allocation_budget("joined_import", calls: 200, bytes: 16_384) do
  import_records_and_join_workers
end
```

The example operation names describe application-owned methods. The runnable programs and specs supply complete working examples. Use `within_memory_budget` with a typed `ScenarioMemoryPolicy`, or select a policy by scenario from `ScenarioMemoryContract`. Fixed-plus-per-item policies use checked arithmetic and exercise explicitly declared input sizes. Construct the inputs and policy before the measurement window.

## One fail-closed contract

Every scenario declares its exact metric roster and scope. The checker validates nonempty policies, unique required scenarios, complete observations, matching scopes/platforms/backend revisions, and checked limits. Missing counters, incomplete C maps, unsupported required capabilities, unknown policy and evidence JSON fields, omitted readings, and exceeded limits fail acceptance. Zero is a valid explicit limit.

The command reads a typed contract and evidence receipt and writes a report:

```sh
memory-budget check performance/memory_budget.json performance/evidence.json performance/report.json
```

Exit 0 requires every declared scenario to have an enforced pass. Exit 2 identifies a failed acceptance. The receipt names source commit, executable SHA-256, policy SHA-256, compiler identity, instrumentation mode, capabilities, and observations. Raw measurements and the report belong in CI artifacts, including failed runs.

## Where each measurement belongs

| Check | Implementation layer | Intended use and limit |
| --- | --- | --- |
| Per-fiber calls/requested bytes | Crystal GC/fiber hooks | Deterministic allocation specs for synchronous model, renderer, parser, or request work |
| Joined-process allocation traffic | Crystal process tally | An isolated operation that joins workers; every allocation in that process window counts |
| Fixed plus per item | Shared policy checker | Check declared cardinalities; the same rule applies to calls or bytes |
| C calls/requested bytes | Validated C instrument plus typed adapter | All required windows and zero loss counters; cold startup and warm library work have distinct scopes |
| C allocation-owned live bytes | Allocation-owner map | Count releases against their allocating source even when an optimized free loses a Crystal frame |
| SQLite cache bytes | SQLite connection-status API | Bound a real connection's cache; a successful global zero does not prove an empty cache |
| Process footprint/peak | Public OS counters | Whole web/native app checkpoints and fresh-process lifetime peaks |
| Compiler RSS | Supervisor and compile roster in the library integration | Keep semantic/codegen/LLVM phases and model counts separate from runtime allocation limits |

Darwin physical footprint and Linux resident memory have separate metric names. Peak means lifetime peak, and a fresh process provides an independent scenario. A checkpoint reading establishes its checkpoint value. The metric family makes that boundary explicit.

Requested allocation bytes, live C blocks, collector reservation, and physical pages overlap. Compare each with its own limit. Freed blocks can remain resident in an allocator's retained pages.

## Documentation and agent skill

Read the [0.1.1 guide](docs/0.1.1/index.md),
[capability table](docs/0.1.1/capabilities.md), [CI guide](docs/0.1.1/ci.md), and
[native toolchain guide](docs/0.1.1/native-toolchain.md).
The [agent skill](skills/crystal-memory-budgets/SKILL.md) uses the same versioned
corpus. Both are included in the hash-verified consumer bundle. The
[corpus manifest](docs/corpus-manifest.json) binds their source bytes; the
projection verifier checks Amber's pages and downloadable skill against them.
Public source readback, normal public installation, and independent device
qualification have their own acceptance receipts.

## Run the examples, the toolchain and CI

> [!IMPORTANT]
> The runtime overlay requires crystal-alpha 1.22.3 or newer within the 1.x series. On Apple silicon, the checked-in `toolchain.darwin-arm64.json` describes an older 1.21.0 build. Before running the examples, [prepare and review a profile for your installed compiler](docs/0.1.1/prepare-toolchain.md). Export the variables in that guide, including `MEMORY_BUDGET_TOOLCHAIN_LOCK` and the reviewed profile’s SHA-256. Keep them set for every command below.

<!-- The sections below are the detail behind the pages above; they are collapsed so the first screen stays short. -->

<details>
<summary>Run the examples and choose a toolchain profile</summary>

A reviewed profile identifies the compiler binary and standard-library tree by SHA-256. `scripts/budget.rb` resolves the installed `crystal-alpha` wrapper, verifies its backend and stdlib, verifies the four runtime overlay files, and runs the compiler with the counter-enabled stdlib. Every file in the prepared stdlib is checked. The profile preparation tool creates an unadmitted draft. Review the installation receipts and extract the approved profile before using it.

The runner defaults `build`, `spec`, `run`, and `eval` to one compiler code-generation
thread with an explicit `--threads 1`. Arguments after `--` stay with the compiled
program. A caller's explicit `--threads` option is preserved; measurements with a
different worker count require their own recorded profile and qualification.
`CRYSTAL_WORKERS=1` separately configures the compiled Crystal runtime.

The 0.1.1 bootstrap selects a profile by the complete compiler, standard-library,
and actual Ruby executable identity. A declared compiler-wrapper or Ruby-launcher
hash participates in admission. Multiple profiles may share a compiler backend;
the matching Ruby and stdlib select the supported combination. More than one
complete match requires explicit selection. An explicit profile remains an exact
choice, and a mismatch produces a named refusal.

```sh
# Use the absolute path to the reviewed profile from the preparation guide.
export MEMORY_BUDGET_TOOLCHAIN_LOCK=/absolute/reviewed-toolchain.json
ruby scripts/toolchain_profile.rb --json
ruby scripts/budget.rb --version
```

The profile command prints the admitted paths, hashes, profile, and counter protocol
without compiling. Discovery finds `crystal-alpha` through `PATH`, or uses the
explicit `MEMORY_BUDGET_COMPILER` path. Static wrappers use an absolute `exec`
backend followed by `"$@"`; quoted and shell-escaped spaces are supported. The
bootstrap reads this wrapper as data and invokes its pinned backend directly.
An installation with a changed wrapper needs its reviewed wrapper hash. A
direct-backend profile can omit `wrapper_sha256`; a profile that declares that
hash requires the matching entrypoint. `MEMORY_BUDGET_STDLIB` names an explicit
installed standard-library root when automatic discovery is unsuitable.

Legacy compiler profiles use schema 1. Native-aware profiles use schema 2 and
require `native_component_manifest_sha256` plus an explicit
`MEMORY_BUDGET_NATIVE_COMPONENT_LOCK`. The helper admits complete versioned native
directory rosters and restores their approved search paths after each Ruby
boundary. The [native guide](docs/0.1.1/native-toolchain.md) covers preparation
and actual loaded-image/ordinary-entrypoint qualification.

Schema 3 adds `git_provider_manifest_sha256` and an explicit
`MEMORY_BUDGET_GIT_PROVIDER_LOCK`. The frozen dependency installer and CI source
identity command require this Git capability. A private account-owned delegate
selects the pinned backend and complete helper/alias target roster. The
[Git provider guide](docs/0.1.1/git-provider.md) covers candidate preparation,
legacy scope, isolated configuration and ordinary-entrypoint acceptance. The frozen installer selects that admitted compiler backend for Minecart metadata and records its path/hash while retaining wrapper admission; compiler selection follows the profile across ordinary installation paths.

All three profile schemas require a nonblank `profile`, counter protocol 1, and
`compiler_sha256`, `stdlib_sha256`, and `ruby_sha256`. Optional
`ruby_launcher_sha256` is enforced when present. A script compiler entrypoint
requires its own `wrapper_sha256`; a direct native backend uses its exact
`compiler_sha256` and can omit the wrapper field.
The Ruby launcher is located through `PATH` or
`MEMORY_BUDGET_RUBY_LAUNCHER`; the actual running Ruby is always independently
checked through `RbConfig.ruby`. `MEMORY_BUDGET_TOOLCHAIN_PROFILE_SHA256` binds an
explicit profile's bytes during a consumer run. Profiles are reviewed tool
configuration, separate from app settings and package metadata.

```sh
ruby scripts/budget.rb
ruby scripts/budget.rb run examples/fiber_and_items.cr -Dfiber_allocation_tally
ruby scripts/budget.rb run examples/process_memory.cr -- 67108864
ruby scripts/budget.rb run examples/process_memory.cr -- 1024
ruby scripts/budget.rb run examples/c_allocation_owner.cr -- 1680
ruby scripts/budget.rb run examples/c_allocation_owner.cr -- 1679
ruby scripts/budget.rb run examples/joined_process.cr -Dfiber_allocation_tally -- 65536
ruby scripts/budget.rb run examples/joined_process.cr -Dfiber_allocation_tally -- 1
ruby scripts/budget.rb run examples/sqlite_cache.cr -- 1048576
ruby scripts/budget.rb run examples/sqlite_cache.cr -- 1
```

The first process and C-owner commands pass; their tight-limit counterparts exit 2. The C example replays hash-pinned research evidence, while the process example measures its own live touched 8 MiB buffer. The SQLite specification opens a real connection, grows its cache with 100 blobs, and checks sufficient and tight limits. Instrumented spec runs require the runtime capability explicitly.

The SQLite adapter supplies its own SQLite link by default. A caller whose driver
already owns that link compiles with `-Dmemory_budget_sqlite_linked_by_caller`.
This gives the final executable one link owner while preserving the live
connection-status API. Grant's runnable SQLite example exercises that integration.

</details>

<details>
<summary>Research boundaries carried into the implementation</summary>

The original C experiment retains six SQLite cold-scope comparison failures and three optimized free-source failures. The supported checks use broad process/C cold budgets, connection cache counters, and allocation-owned releases. An exact optimized free call site remains outside the declared capability. Nested-hook live-map loss is a rejection fixture. A reporting program's successful exit alone establishes process completion; the verdict and required roster establish acceptance.

Runtime counters are compiled with `-Dfiber_allocation_tally`. Ordinary release process-memory runs can omit them. Instrumentation mode and compiler profile travel with the evidence, and timing/footprint thresholds use the corresponding build profile.

</details>

<details>
<summary>Distribution, the consumer bundle and CI</summary>

The shard has no runtime dependencies. Its embedded distribution carries one identical source bundle, a per-file SHA-256 manifest, the four maintained-runtime overlay files, and a versioned counter protocol. This lets an Amber application or library use the same code before a public shard release exists. Generated wrappers verify that manifest before invoking it. A standalone shard release can use the same public entry points.

The runtime overlay is derived from Crystal Alpha 1.22.3 (`crimson-knight/crystal` tag `v1.22.3-incremental-11`, commit `4dfa742dbdb623b89a1d8f8cd7da0c5df4be90ae`) and requires a Crystal 1.22.3 compiler; commit `58c20acfed71e27cbcf207014f29d7c7b53dab18` carries the Crystal 1.21 overlay. Its Crystal source license is preserved in `LICENSE-RUNTIME`. Application thresholds remain product decisions based on measured workloads and admitted platform profiles.

The included CI template uses `memory-budgets / darwin-arm64-v1` on a controlled
runner labeled `atlas-memory-budget-v1`. Its preflight verifies the approved
backend, Ruby executable, entire standard library, and shared bundle by hash.
Runner admission and required-check configuration are deployment steps. The
same script executes locally; a workflow file alone is not an executed CI result.

The CI job installs dependencies from a committed checksum-bearing lock using the
verified Minecart executable before running specs. Commit the generated app's
lock after its initial strict install. The isolated Crystal stdlib gate requires
its checkout sources and compiler profile; compiler-shard dependencies belong to
the compiler's separate build workflow.

The dependency step uses the same admitted compiler profile and resolves
`minecart` through `PATH`, with an optional explicit `MEMORY_BUDGET_MINECART`
path. That profile supplies exact `minecart_sha256` and `minecart_version`
values. The tool hash is verified before its version or install command runs.
The installer retains frozen checksum coverage, one worker, and unchanged
manifest/lock checks. It records the resolved toolchain and dependency identities
in `performance/results/dependency-toolchain.json`. The consumer wrapper also
selects the admitted profile rather than fixing its filename to Darwin.

```sh
ruby performance/vendor/memory_budget/scripts/install_frozen_dependencies.rb
ruby performance/run_memory_budgets.rb --self-test
```

The workflow still declares its controlled Darwin ARM64 runner and calibrated
workload. Portable path discovery supplies reviewed prefixes, including spaces;
it establishes no additional OS, public installation, or second-device support.
The historical Darwin profile pins crystal-alpha 1.21.0, Ruby and [Minecart](https://github.com/crimson-knight/shards) by hash.
Each Linux or other Ruby/compiler combination needs an exact reviewed profile,
its own workload calibration, and executed installation/consumer receipts.
The separate public Homebrew/archive and actual-device qualification remains a
release acceptance stage.

Ruby entrypoint and neighboring contract controls run with the built-in test
library:

```sh
ruby test/portable_toolchain_test.rb
```

They exercise the actual bootstrap and workflow dependency step with identified
fixture executables. These controls verify path and refusal behavior; actual
Crystal counter specs and installed consumers supply compiler/runtime evidence.

The spec/CI wrapper compiles one named spec executable and runs that same file
for its normal and injected-regression controls. It then sends raw measurements
and capabilities to the common typed checker. The emitted verdict label is
supplemental information; the checker independently compares every value.
Reports bind the executable, checker, toolchain profile, policy, source files,
and installed dependency files by SHA-256. A changed source, dependency, policy,
or executable during the run fails acceptance.

</details>

## Contribute

Read [CONTRIBUTING.md](.github/CONTRIBUTING.md) to get started. Ask to take an issue, then link it in your pull request. Report a vulnerability as [SECURITY.md](SECURITY.md) describes.

## License

MIT, see [LICENSE](LICENSE). The runtime overlay keeps Crystal's own license in [LICENSE-RUNTIME](LICENSE-RUNTIME).

---

<p align="center"><a href="https://agentc.consulting"><sub>Maintained with <b>AgentC Consulting</b></sub></a></p>
