# GUILDA: Claude Code workflow

Git, naming, placement, and documentation rules are in the For Developer pages
(`_GUILDAdoc/developer/`), which are the source of truth. Follow them; this file
only covers how Claude sessions split the work.

## Coordinator and sub-sessions
- The session the user starts is the coordinator. It investigates, settles
  specifications with the user, writes briefs for sub-sessions, reviews their
  diffs, and merges them. It does not edit code itself.
- Code development is split by feature into sub-sessions that run in parallel.
  Each sub-session gets its own worktree, cut from the coordinator's current
  development branch.
- Parallel sub-sessions must not touch the same files. Shared files such as
  `_GUILDAdoc/style.css` are edited by only one session at a time.
- A sub-session's title starts with its work branch name, e.g.
  `docs/visualize-git-workflow: Git Workflow page`.
- A sub-session's first step is renaming the `claude/<name>-<suffix>` branch the
  app creates: `git branch -m <type>/<slug>` (see `git-workflow.html#branch-names`).

## Merging and pushing
- After review, the coordinator merges each sub-session branch into the
  development branch `develop` with `git merge --no-ff`.
- The development branch reaches `versionX.Y` only as snapshot commits made by
  `bash .claude/release/integrate.sh X.Y -F <message file>` (see
  `git-workflow.html#integration`). Draft the message from `--log`: a subject
  and a body summarising what the integration newly adds or changes, never
  `chore: integrate`, and show it to the user before running;
  never merge into or commit on `versionX.Y` directly.
- Nothing is pushed without the user's approval.
- Exception: the repositories guilda-slides and guilda-verification use `main`
  only. Commit directly on `main` (no work branches, no `--no-ff` merges), and
  Claude may push them, but never force-push or delete their `main`.

## Repository layout
- guilda-doc (the documentation site), guilda-slides and guilda-verification
  (private: model verification and the tests `+DebugScript`) use GUILDA, so
  each holds GUILDA as the submodule `guilda/` and finds it with
  `setup_guilda.m` (`GUILDA_ROOT` first, then the submodule). This repository
  has no submodule and holds none of them: edit them in their own checkouts.
  To test a GUILDA checkout or worktree, run `DebugScript.run_all` in a
  guilda-verification checkout with `GUILDA_ROOT` set to it.
- `scripts/publish_doc.m` of guilda-doc is the developer script that rebuilds
  the class reference and copies `_GUILDAdoc` (reference, For Developer) into the
  site. The sources of those pages stay in `_GUILDAdoc` here.
  The `gh-pages` branch of this repository holds only redirect pages to the
  guilda-doc site.
- `integrate.sh` and `release.sh` stop when a snapshot or `main` would list a
  submodule of a private repository (`PRIVATE_SUBMODULE_URLS` in `common.sh`).

## Assistant files
- No assistant files at the repository root. Assistant config lives in
  `.claude/`, `.codex/`, and `.github/copilot-instructions.md`, is tracked only
  on the development and work branches, and never lands in `versionX.Y` or
  `main`: `integrate.sh` leaves it (and `notes/`, `.vscode/`) out of every
  snapshot, and `release.sh` removes any that reaches a release merge (see
  `git-workflow.html#integration` and `#release`).
