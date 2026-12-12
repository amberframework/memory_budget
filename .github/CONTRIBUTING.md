# Contributing to Memory Budget

Thank you for helping. Memory Budget gives Crystal specs and CI typed memory budgets. Everyone, person or agent, follows the same steps. Follow the [Code of Conduct](CODE_OF_CONDUCT.md).

This repository uses the same contributor process as [Amber](https://github.com/amberframework/amber/blob/v2-dev/.github/CONTRIBUTING.md): every change starts from an issue, one person claims it, and the pull request links it.

## How a change starts

1. Find or open an issue. Read the comments and linked pull requests to see who is working on it.
2. Comment `/claim` on its own line. Wait for confirmation of your assignment and the `claimed` label. Retry the command if labeling was interrupted.
3. Open a draft against `main`. Under a single `## Issue` heading, write `Closes #N` or `Part of #N` on a separate line for each issue. The check accepts one to ten distinct open issues in this repository. You must be the sole assignee of each, with the `claimed` label in place.
4. If you stop, comment `/release` on its own line. Send one command per comment. A holder releases their own assignment. The last holder also drops the label. A maintainer with write access who is not a holder can release a reserved issue or clear its assignments. Retry an interrupted release.

Every pull request runs the check. For a typo, broken link or initial rollout of this process, a maintainer with write access may request an exception under `## Issue` with `No issue:` followed by at least three words on the same line. The check verifies the author's repository permission and rejects mixed issue and exception declarations. A reviewer decides whether the reason applies before merging.

The `Contributor process / claimed issue` status runs from the default branch. It refreshes after pull request edits and pushes, issue assignments, label changes, closure, reopening and claim commands. Comment `/recheck` on a line by itself on the pull request to retry. On the issue it refreshes all linked open pull requests. Commands run one at a time per issue with up to 100 waiting. If GitHub cancels a command when the queue fills, check the issue and submit it again.

Run `node --test .github/contributor.test.cjs` from the root with Node.js to test the workflows against simulated GitHub responses. The board workflow adds new issues and pull requests to [Amber: open work](https://github.com/orgs/amberframework/projects/6) when a maintainer configures `AMBER_PROJECT_TOKEN` with project write access.

## Run the checks before you push

```sh
ruby test/portable_toolchain_test.rb
crystal-alpha tool format --check src spec
```

## House style

- Crystal follows the official conventions, and `shard.yml` stays a package manifest.
- Every new dependency is pinned to an exact version and checked by hash.
- Write American English in code, comments, docs and commit messages.
- Describe what changed and how you checked it: paste the command and its result line.

## Security

Report a vulnerability privately as [SECURITY.md](../SECURITY.md) describes, never in a public issue.
