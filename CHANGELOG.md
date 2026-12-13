# Changelog

## Unreleased

### Changed

- `runtime_overlay/crystal/system/thread.cr` moves to the `crimson-knight/crystal`
  `v1.22.3-incremental-11` source (commit
  `4dfa742dbdb623b89a1d8f8cd7da0c5df4be90ae`) with the `Thread#current_fiber=`
  switch-out hook applied unchanged. incremental-11's
  `crystal/system/unix/pthread_mutex.cr` and `pthread_condition_variable.cr`
  call `Thread.fork_generation`, which the incremental-1 overlay did not define,
  so specs built against an installed incremental-11 standard library stopped
  with `undefined method 'fork_generation' for Thread.class`. The new file
  only adds to the incremental-1 one, so earlier 1.22.3 standard libraries
  still build with it. `fiber.cr` and `gc/boehm.cr` are unchanged: their
  incremental-11 sources match incremental-1's, and `runtime_overlay/manifest.json`
  names the incremental-11 commit as the base of all three.
- The runtime overlay (`runtime_overlay/gc/boehm.cr`, `fiber.cr` and
  `crystal/system/thread.cr`) moves to Crystal 1.22.3. Each file is the
  `crimson-knight/crystal` `v1.22.3-incremental-1` source (commit
  `8ccce497524ef3e35fdc48c487854ab0743b0541`) with memory_budget's allocation
  tally hooks applied unchanged: the `GC.malloc`, `GC.malloc_atomic` and
  `GC.realloc` records, the fiber live-list and thread-start hooks, and the
  `Thread#current_fiber=` switch-out hook. Crystal 1.22.3 calls `GC.syscall`
  from `crystal/system/unix/pthread_condition_variable.cr`, which the 1.21
  overlay's `gc/boehm.cr` did not define, so specs built against an installed
  1.22.3 standard library stopped with `undefined method 'syscall' for
  GC:Module`.
- The overlay now requires Crystal 1.22.3 or newer and stops at compile time
  with a message naming the compiler version when an older compiler reads it.
  Use commit `58c20acfed71e27cbcf207014f29d7c7b53dab18` with Crystal 1.21.
  `shard.yml` declares `crystal: ">= 1.22.3, < 2.0.0"`.
- `toolchain.darwin-arm64.json` still names the Crystal 1.21 build it was
  measured on (`9c1e8ec`). Prepare a profile for an installed 1.22.3 compiler
  with the [profile-preparation CLI](docs/0.1.1/prepare-toolchain.md) before
  running `scripts/budget.rb` on darwin-arm64.
