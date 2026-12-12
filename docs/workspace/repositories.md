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
`upstream`.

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

- The private repo `burgmarcos/lichii-perf` is archived. Its eight branches were copied to the fork
  and verified by SHA before archiving. Deleting it needs the `delete_repo` token scope:
  `gh auth refresh -s delete_repo` then `gh repo delete burgmarcos/lichii-perf --yes`.
- Fork branches that no longer exist upstream but still hold unique commits are kept on purpose
  (seven `capy/*` branches at the time of the prune).
