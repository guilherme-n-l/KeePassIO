# Notes for Claude

Follow [CONTRIBUTING.md](CONTRIBUTING.md) and [PLAN.md](PLAN.md). The rules the owner set explicitly:

- **Commit messages** are clear and explain what was done and why, with ASCII diagrams in the body where they help. Screenshots, GIFs and recordings go in `docs/media/` or the pull request and are linked.
- **Code comments** are normal prose about the code. No "Phase 1", "Step A", "M2" or other plan references in code.
- **Lint and formatting** pass before every commit: run `scripts/lint.sh` (use `--fix` to format).
- **Hooks run before every commit.** Run `scripts/bootstrap.sh` in a fresh clone; never commit with `--no-verify`.
- **Branch from `develop`** and target pull requests at it. `main` only receives releases and hotfixes ([docs/releasing.md](docs/releasing.md)).
- **Merges create merge commits.** Bring `develop` into a branch with `git merge --no-ff`; no fast-forward, no rebase onto `develop`.
- **Subagents are allowed** for parallel or exploratory work.
- **Handroll only when necessary**; prefer maintained MIT/BSD/Apache/CC0 dependencies (PLAN.md section 9b). For performance-critical code, prefer Rust over C over assembly, and only when profiling justifies it (section 9c).

## Skills

Project skills live in `.claude/skills/` (see its README for sources and licenses): SwiftUI (`swiftui-expert-skill`, `swiftui-pro`), Swift concurrency and testing, test-driven development, systematic debugging, verification before completion, and the opt-in `caveman` terse mode. Use them when the task matches; they are vendored, so don't edit them.

## Token use

- Keep this file short: it loads every turn. Long guidance belongs in a skill or in `PLAN.md`/`CONTRIBUTING.md`, read on demand.
- Delegate broad searches and large reads to subagents and keep only their conclusions.
- Read the part of a file you need, not the whole file, when the location is known.
- `/caveman` switches replies to terse mode when the owner wants fewer output tokens; commit messages and docs stay in full prose regardless.

## Owner's setup

- Repositories live under `$HOME/repos` as bare clones with one worktree per branch (for example `$HOME/repos/KDBXKit` with `fix-…` worktrees inside). Give git commands that fetch into the bare repo and use `git worktree add`, not `git clone`/`checkout`, and write paths with `$HOME`.
- Files sent with SendUserFile end up in `$HOME/Downloads`; write instructions with that path.

## Environment notes

- A SessionStart hook runs `scripts/bootstrap.sh`, so git hooks are active in every Claude session.
- `flake.nix` defines the dev shell (`nix develop`) for the owner's Mac and Linux; Swift itself comes from Xcode or the Linux toolchain script, not Nix. In this container GitHub archive downloads are blocked, so update `flake.lock` by locking with `git+https` overrides and rewriting the entries to `github:` (same narHash).
- In Claude cloud sessions (Linux) the same hook runs `scripts/setup-linux-toolchain.sh`, which installs Swift, swift-format, SwiftLint and ShellCheck. The core packages build, test and lint here; the iOS app targets need Xcode on the owner's Mac or macOS CI.
