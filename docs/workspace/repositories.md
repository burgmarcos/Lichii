# Repository layout

This workspace is one public fork plus a transient fork for the website work. The old private
`lichii-perf` repo is archived and no longer used.

## Remotes

| Remote | URL | Use |
|---|---|---|
| `origin` | `https://github.com/burgmarcos/Lichii` | The fork. Every branch and every PR head lives here. |
| `private` | same URL as `origin` | Kept only so older commands that say `git push private ...` still work. It is not a second repo any more. |
| `upstream` | `https://github.com/zortos293/Lichii` | Read-only; rebase and compare against `upstream/nx2`. |

Fetch with `git fetch --all --prune`. Push branches to `origin`, never to `private` (it points at
the same place, which makes the mistake harmless but confusing).

## Branches

| Pattern | Meaning |
|---|---|
| `fix/<topic>` | A branch with an open PR against `upstream/nx2`. Do not rewrite it after the PR is under review; add commits instead. |
| `test/<topic>` | Workspace branches: rebased integration trains, experiment bases, a branch kept only to build something. Not PR heads. |
| `docs/<topic>` | Documentation-only branches. |
| `nx2` | The fork's default branch, a copy of upstream's `nx2` at the time of the last sync. |

When a PR branch is superseded, keep it until the PR closes, then delete it. Branches that only
mirror upstream (a fork copies upstream's whole branch list) were pruned on 2026-12-12: the fork
went from 1,283 branches to 19, keeping only branches whose tip commit is not already in
`upstream`. A second pass on the same day removed the closed-PR, archived and duplicate branches,
leaving seven:

| Branch | Role |
|---|---|
| `nx2` | Default branch, force-synced to `upstream/nx2` (42783bc7dc at the last sync). |
| `test/nx2-dec9` | The workspace branch: rebased integration train plus all the docs below. |
| `fix/guest-timeout-clock` | PR #3314 |
| `fix/autoassign-single-controller` | PR #3241 |
| `fix/direct-boot-waits-for-scan` | PR #3175 |
| `fix/late-controller-detection` | PR #3203 |
| `fix/msvc-gpu-split` | PR #3204 |

Deleted in the second pass: `test/nx2-dec8` (its docs are on `test/nx2-dec9`), `test/nx2-direct`
(the PR #3433 head, refetchable from the PR), `fix/msvc-pipeline-flags` (closed PR #3178),
`fix/late-controller-detection-old` (superseded variant), `ui/library-scan-state` (closed PR
#3059) and the seven detached `capy/*` tips.

The default branch is a mirror of upstream. Do not commit workspace changes to it: put them on
`test/nx2-dec9` so a later sync can force-push `nx2` back to upstream's tip without losing work.

### Local clone

The local clone carries the same seven branches. Review refs for other people's PRs are fetched on
 demand and deleted afterwards (git fetch upstream pull/<n>/head:pr<n>), so no pr<n> branches are kept.
`git fetch --all --prune` plus `git branch -D <branch>` for anything whose remote is gone.

## Build trees

| Directory | Toolchain | Purpose |
|---|---|---|
| `C:\Users\mrburg\build-lichii` | MSVC 19.44, Ninja | The normal build. Output `bin\lichii.exe`, deployed to `Z:\Games\Switch\Lichii`. |
| `C:\Users\mrburg\build-lichii-clang` | clang-cl 23.1.7, Ninja, `ENABLE_NVN_DIRECT=ON` | The NVN direct renderer (PR #3433). Its C sources are GNU C and do not build with `cl.exe`. |

Configure scripts: `build-lichii-configure.bat` (MSVC), `configure-clang-direct.bat` (clang-cl).
Build scripts: `build-lichii-build.bat`, `build-lichii-clang.bat`.

The clang tree is only needed for Direct NVN experiments; the MSVC binary is what the Sunshine apps
run. Rebuild the tree that matches the branch you are testing - the two share `Z:\Lichii`, so a
branch switch invalidates both.

## Documentation map

| File | Content |
|---|---|
| `docs/perf/low-end-notes.md` | The 4 GB laptop record: resolutions, FSR3, frame generation, the settings sweep, the upstream trains and the two regressions found (`render_thread`, `fast_cpu_time`), the timing fix, the Sunshine profile. |
| `docs/community/resident-evil-requiem.md` | RE Requiem: Standard black screen, Direct NVN adoption with fence stalls, the nxnative reference profile, the key-generation note. |
| `docs/workspace/repositories.md` | This file. |
| `tools/perf/` | The measurement harness and the build/deploy helpers, with their own README. |

## Pull request flow

1. Branch from `upstream/nx2` as `fix/<topic>` in this repo.
2. Push to `origin` and open the PR with `--repo zortos293/Lichii --base nx2 --head burgmarcos:fix/<topic>`.
3. Keep the branch after the PR closes only if its content is not merged; otherwise delete it.
4. The website contribution lives in the separate fork `burgmarcos/Lichii-Website` (branch
   `guide/reporting-details`, PR #24). It exists only because a PR needs a head repo; delete the
   fork once #24 is resolved.

## Notes

- Security: Dependabot and vulnerability alerts were enabled on the fork on 2026-12-12 (they were off, and upstream has no .github/dependabot.yml). Secret scanning has no alerts. GitHub Actions are enabled in the fork but only upstream's workflows exist.
- The private repo urgmarcos/lichii-perf is archived. Its eight branches were copied to the fork
  and verified by SHA before archiving. Deleting it needs the `delete_repo` token scope:
  `gh auth refresh -s delete_repo` then `gh repo delete burgmarcos/lichii-perf --yes`.
- Fork branches that no longer exist upstream but still hold unique commits are kept on purpose
  (seven `capy/*` branches at the time of the prune).
