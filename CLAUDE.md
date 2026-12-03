# Datum

## Layout
Each folder under `src` holding `.low` files is a Low module; `build.low` at the repository root names `src` as the modules directory and `src/datum` as the application, a Windows GUI program. The compiler is the global `low` on PATH, built from `simon-curtis/lowlang` `main`. From the repository root `low run` starts the app, `low build` writes `datum.exe` there and `low install` places it in `~/.low/bin`; `low build -o <exe> ./src/datum` writes it elsewhere, and `--subsystem console` builds one whose output shows in a terminal. `low run` and `low build` make a `debug` build, which shows the `dev` badge in its title bar, and `low install` a `release` one; `-c release` or `-c debug` names the other. Tests run through `scripts/low-test.ps1 <module> --timeout 300000`, which runs `low test` from `src` with its arguments, takes a `-Compiler <exe>` for any other compiler, and holds a machine-wide lock so one run goes at a time, as each `datum` run takes over a gigabyte. Without `--run` it runs every test but the timing budgets first, then the tests whose names contain `budget` one at a time, so a frame budget is measured on a quiet machine; a test that asserts elapsed time carries `budget` in its name. The default 30-second test timeout is too short for the git-heavy tests.

Look an API up with `low doc std` or `low doc ./src/<module>`, which print every public item's signature, doc comment, file and line as JSON, before reading source.

`low test` caches results and re-runs only what changed, so every run while a feature is in progress uses the cache. Iterate on the tests you are changing with `--run <name fragment>`. When the feature is done, run the whole suite once with `--nocache`, which re-measures the timing budgets the cache would replay.

Icons are Lucide's, drawn with `islands.icon` from `std/ui/islands`. An icon missing there goes upstream to `simon-curtis/lowlang`: copy it from `assets/icons`, or lucide.dev when missing there, into `std/ui/islands/icons` and add it to `std/ui/islands/icons_table.low`.

When a check or chore repeats, extend `scripts/` before doing it by hand again. `docs/icon.md` covers the app icon, and `docs/releases.md` covers releases, the signing key and updates.

## Worktrees
Several agent sessions work on this repository at once, so every change is made in its own worktree through worktrunk, and the primary checkout stays untouched: `git wt switch -c <branch> -b main --no-cd -y` creates `..\datum.<branch>`, `git wt merge -y --no-squash` run from inside it rebases the branch onto `main`, fast-forwards `main` to it with every commit kept and removes the worktree, and `git wt remove -y <branch>` drops an abandoned one.

## Commits
Subjects are `<type>(<area>[:<id>]): <description>`, where `area` comes from `Home.md` and `id` names the vault note, for example `feat(editor:F001): ...`.

## Secrets
Connection strings carry passwords: they travel only through the environment (`DATUM_CONNECTION`, `DATUM_TEST_MSSQL`, `DATUM_TEST_POSTGRES`), never into the repository, the vault or agent-brain. A credential a check stores with `cmdkey` is deleted when the check ends.

## Terms
- Island: a bordered, rounded `islands.island` standing alone on the canvas, with canvas showing between it and each neighbour, as JetBrains' Islands theme sets each tool window apart. The main window shows up to three, the side panel, the editor and the details pane, with the status bar inside the editor island; each tool window is one island.

## Code
- `win32` holds the Windows API declarations; any other call into a system library goes there too.
- The look and every widget another app could use live in `std/ui/islands` in `simon-curtis/lowlang`, imported as `islands`: theme tokens and colour schemes, controls and cards, the backdrop, motion, menus, popovers, dialogs, tooltips, the title bar and the grid. A new widget goes there upstream before `datum` uses it.
- Layouts: read `DESIGN.md` before building or changing a panel, tab or tool window, and check the result against each of its guidelines.
- `emblem` holds Datum's own marks: the app and script icons in every scheme, the coil and the `.ico` packing.
- A gap in `std/ui` or the compiler goes upstream to `simon-curtis/lowlang` as an issue with a minimal repro, after a duplicate check, naming nothing from this repository or its users.
