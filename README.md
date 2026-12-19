# meta-repo template

A workspace template for making changes across multiple repositories with coding agents such as Claude Code.

The meta-repo itself contains no application code, only:

- the list of managed repositories (`repos.txt`)
- scripts to operate on them (`justfile`, `scripts/`)
- cross-repo instructions for agents (`AGENTS-meta-repo.md`)

Managed repositories are plain `git clone`s under `repos/`, excluded from the meta-repo's git via `.gitignore`.

This repository is not used as the workspace itself. Clone it anywhere and run `install.sh`, which copies the files under `template/` into your workspace. A workspace ends up looking like this:

```text
.
├── AGENTS-meta-repo.md   # agent instructions to adopt as CLAUDE.md or AGENTS.md
├── repos.txt             # list of managed repositories
├── justfile              # commands
├── scripts/              # implementations called from the justfile
├── .gitignore            # ignores repos/ and worktrees/
├── repos/<name>/         # cloned repositories (untracked)
└── worktrees/<branch>/<name>/   # worktrees for parallel work (untracked)
```

## Requirements

- `git`
- `bash` (works with bash 3.2, the macOS default)
- [`just`](https://just.systems/man/en/packages.html)

## Getting started

Clone this template to a temporary location:

```bash
git clone <this-template-url> /tmp/meta-repo-template
```

Install it into your workspace. The directory is created if it does not exist, and it can also be an existing repository:

```bash
/tmp/meta-repo-template/install.sh ~/src/my-workspace
```

`install.sh` never overwrites files. Files that already exist in the workspace are skipped and reported, and
entries missing from `.gitignore` are appended to it.

On a terminal it asks whether the agent uses the [superpowers](https://github.com/obra/superpowers) and
[Cartonaut](https://github.com/yatsu/cartonaut) plugins. Answer in advance with `--cartonaut` or `--no-cartonaut`;
without a terminal and without either option it installs without them, or keeps the setting of a workspace that is
already installed. See [With the Cartonaut plugin](#with-the-cartonaut-plugin) for what the answer changes.

```bash
/tmp/meta-repo-template/install.sh --cartonaut ~/src/my-workspace
```

Then, in the workspace:

1. Adopt the agent instructions as described in [Agent instructions](#agent-instructions).
2. List the repositories you want in `repos.txt` (or add them with `just add <name> <url>`).
3. Run `just bootstrap` to clone them into `repos/`.
4. Fill in "Repositories" and "Cross-repo changes" in the adopted instructions.
5. Start `claude` (or another agent) at the root.

## Agent instructions

`AGENTS-meta-repo.md` holds the instructions agents need in the workspace. They tell agents:

- how the workspace is laid out and how to run git against the right repository
- what each `just` recipe does and when to use it, so agents use the recipes instead of ad-hoc loops
- how to work inside a worktree set

Put them where your agent reads project instructions. Pick one:

- **Claude Code only**: if the workspace has no `CLAUDE.md` yet, make it the `CLAUDE.md`.

    ```bash
    mv AGENTS-meta-repo.md CLAUDE.md
    ```

- **Claude Code and other agents** (Codex, Cursor, etc.): if the workspace has neither `CLAUDE.md` nor `AGENTS.md`,
  make it `AGENTS.md` and have `CLAUDE.md` import it. Claude Code does not read `AGENTS.md` by default when a
  `CLAUDE.md` exists, so the import keeps both working.

    ```bash
    mv AGENTS-meta-repo.md AGENTS.md && printf '@AGENTS.md\n' > CLAUDE.md
    ```

- **Existing instructions**: if the workspace already has a `CLAUDE.md` or `AGENTS.md`, append the contents of
  `AGENTS-meta-repo.md` to it and delete `AGENTS-meta-repo.md`.

When you add or change recipes, update the "Commands" section of the adopted file as well.

### With the Cartonaut plugin

[Cartonaut](https://github.com/yatsu/cartonaut) is a development skill plugin for Claude Code that fits the way this
template works with worktree sets. It runs on top of [superpowers](https://github.com/obra/superpowers): a disposable
`PLAN.md` is agreed on in one session, a second session started in the worktree set breaks it into `TASKS.md` and
carries it out, and a human-facing specification and a record of design decisions are written as the work goes. In a
worktree set the plan and the tasks live in `worktrees/<branch>/`, next to the worktrees they describe.

`AGENTS-cartonaut.md` adjusts the superpowers and Cartonaut skills to this workspace. Those skills assume one
repository; the file tells them that the worktree set is the work location and that `just wt-new` creates it, that
every task changes one repository, how to brief subagents on worktree paths, where the specification and the decision
record are committed, that the final review runs once per repository from that repository's own base, and that a set
is finished as "Finishing a task" describes rather than through the skill's own merge options. It does not repeat what
Cartonaut's own instruction text decides: the names of the plan and the tasks, the two sessions, and which skill does
the final review.

Answering yes to `install.sh` (or passing `--cartonaut`) does two things: it installs `AGENTS-cartonaut.md`, and it
enables this line in the workspace's `justfile`, which ships commented out:

```just
export META_SUPERPOWERS := "1"
```

superpowers' helper scripts keep a change's ledger, task briefs, and review packages in `.superpowers/sdd/` at the top
of the git repository they run in, which no instruction can change. A worktree set is several repositories, so with
the line enabled `just wt-new` links `.superpowers` in each worktree to `worktrees/<branch>/.superpowers/`: run from any
repository of the set, the helpers share one workspace and one ledger. The link is hidden from git by a
`/.superpowers` line in each repository's `.git/info/exclude`, and a repository that already has its own
`.superpowers` is left alone. `just wt-rm` keeps `worktrees/<branch>/.superpowers/` next to the plan while it still
holds a ledger, so an unfinished change resumes when you create the set again, and removes it otherwise.

- **Using Cartonaut**:
    1. Install the plugins as Cartonaut's README describes: superpowers, Cartonaut, and the review skill it recommends,
       `ce-code-review`.
    2. Append `AGENTS-cartonaut.md` to the file you adopted above, after the meta-repo instructions, then delete it.
       Project instructions take precedence over the plugins' skills, so this is enough; nothing in the plugins needs
       changing.

        ```bash
        cat AGENTS-cartonaut.md >> CLAUDE.md && rm AGENTS-cartonaut.md
        ```

    3. Start the agent at the workspace root and ask for `cartonaut:setup`. It adds Cartonaut's own section,
       `## cartonaut`, to the same instructions, and asks where the specification and the decision record go. Name a
       repository for them, usually the one the others depend on; they do not go into the meta-repo.

- **Not using Cartonaut**: nothing to do. `AGENTS-cartonaut.md` is not installed, the line stays commented out,
  and `just wt-new` creates no links. superpowers without Cartonaut is not covered by this template.
- **Changing your mind**: run `install.sh --cartonaut <workspace>` or `install.sh --no-cartonaut <workspace>`
  again. It switches the line in the `justfile` and installs `AGENTS-cartonaut.md` if it is missing; it never deletes
  that file or text you appended elsewhere. A `justfile` without the line, such as one from an older version of this
  template, is not edited: add the line by hand. Sets that already exist get their links from
  `just wt-new <branch> <repo>` with a repository the set already has, and lose them with `just wt-rm`.
- **Coming from `AGENTS-superpowers.md`**: earlier versions of this template shipped that file for superpowers alone,
  with `--superpowers`. Its text told `writing-plans` to save its output as `PLAN.md`, which Cartonaut now uses for the
  agreed plan. Replace the "Superpowers in a meta-repo workspace" section in your instructions with
  `AGENTS-cartonaut.md`, then run `cartonaut:setup`. The `META_SUPERPOWERS` line in the `justfile` stays as it is.

## Commands

- `just bootstrap [repo...]`: Clone repositories that are not cloned yet. Local-only repositories are reported if missing.
- `just sync [repo...]`: Fetch, then fast-forward pull repositories without uncommitted changes.
- `just status [repo...]`: Show branch, uncommitted changes, and ahead/behind counts (no network access).
- `just exec '<cmd>' [repo...]`: Run a command at the root of each repository.
- `just add <name> <url> [branch]`: Append a repository to `repos.txt` and clone it.
- `just wt-new <branch> [repo[@base]...]`: Create same-branch worktrees grouped under `worktrees/<branch>/`, optionally forking each repository from a different base.
- `just wt-status [branch] [repo...]`: Show the status of a worktree set, including each repository's base and ahead/behind counts against it.
- `just wt-log [branch] [repo...]`: List the commits each worktree has on top of its base.
- `just wt-diff [branch] [repo...] [--stat]`: Show changes since the base, uncommitted changes included.
- `just wt-diff-head [branch] [repo...] [--stat]`: Show uncommitted changes, staged or not (like `git diff HEAD`).
- `just wt-diff-pr [branch] [repo...] [--stat]`: Show the diff a pull request against the base would show (committed changes only).
- `just wt-exec [branch] '<cmd>' [repo...]`: Run a command in each worktree, with `BASE` and `BASE_REF` set.
- `just wt-merge [branch] [repo...]`: Fast-forward each worktree's local base branch to the worktree branch (and `repos/<repo>` if it has the base checked out), without pushing.
- `just wt-push-base [branch] [repo...]`: Push each worktree's local base branch to origin (never forced; repositories without a remote are skipped).
- `just wt-list`: List worktree sets and the repositories in each.
- `just wt-rm <branch> [--force]`: Remove a worktree set, and delete branches that were never committed to or pushed.

When `[repo...]` is omitted, every repository in `repos.txt` is targeted.

## Parallel work with worktrees

```bash
just wt-new feature/foo repo-a repo-b
```

With `repo-a`, `repo-b`, and `repo-c` in `repos.txt`, the workspace then looks like this (`justfile`, `scripts/`, and other files omitted):

```text
.
├── AGENTS.md
├── CLAUDE.md
├── repos.txt
├── repos/
│   ├── repo-a/              # main checkout, still on its original branch
│   ├── repo-b/
│   └── repo-c/
└── worktrees/
    └── feature/
        └── foo/             # worktree set for branch feature/foo
            ├── repo-a/      # worktree of repos/repo-a on branch feature/foo
            └── repo-b/      # worktree of repos/repo-b on branch feature/foo
```

Only the repositories named on the command line get a worktree; `repo-c` is left out here.
Each worktree shares its git objects with the clone under `repos/`, so creating one is fast and takes little disk space.
The branch name is used as the path as is, so `feature/foo` becomes the nested directories `feature/foo/`.
Another branch gets its own directory, for example `worktrees/fix/bar/` from `just wt-new fix/bar repo-c`.
One worktree set cannot sit inside another, so `just wt-new feature` fails while `feature/foo` exists, and vice versa.
`just wt-rm` also removes parent directories that become empty, such as `worktrees/feature/`.
Branches live in the repositories under `repos/`, not in the worktrees, so they survive the removal.
`just wt-rm` deletes a branch only when it is unused: no commits on top of its recorded base and never pushed
(no upstream and no `origin/<branch>`), as with a repository you only read. Branches with commits, pushed branches,
and branches without a recorded base are kept, and each decision is printed.
Other files in the branch directory, such as plans or notes, are never deleted; `just wt-rm` lists them as kept.

Start the agent for that task inside the branch directory:

```bash
cd worktrees/feature/foo && claude
```

Because `worktrees/<branch>/` sits inside the meta-repo, an agent started there still loads the workspace's root instructions
(`CLAUDE.md`, `AGENTS.md`) and Claude Code skills in `.claude/skills/`. The template ships no `.claude/settings.json`,
but you can add one to the workspace root. Claude Code reads that file only from the directory it starts in, so if the
workspace has one, `just wt-new` links `worktrees/<branch>/.claude/settings.json` to it, and `just wt-rm` removes the
link again. A `settings.json` you put in the worktree set yourself is never replaced or removed.
No upstream is configured, so push the first time with `git push -u origin <branch>`.

### Base branches

A new branch is forked from its base, chosen per repository in this order:

1. the base given on the command line as `repo@<base>`
2. the branch given for the repository in `repos.txt`
3. the remote's default branch
4. the branch checked out in `repos/<repo>`, for a repository without a remote

Repositories can use different bases in the same set. Here `repo-a` is forked from `main` (its default) and
`repo-b` from `v2`:

```bash
just wt-new feature/foo repo-a repo-b@v2
```

Like `git switch -c`, `wt-new` never fetches, and `<base>` resolves to the local branch first, then to
`origin/<base>`, then to a tag or commit. A local branch is used even when `origin` is ahead, so local work that was
never pushed is included; run `just sync` first if you want the latest remote state.
The base is recorded in each repository's git config as `branch.<branch>.meta-base`, and `just wt-status` shows it:

```text
REPO    BRANCH       CHANGES  BASE        UPSTREAM
repo-a  feature/foo  clean    main +2 -0  (none)
repo-b  feature/foo  clean    v2 +1 -0    (none)
```

Open each pull request against the recorded base (for example `gh pr create --base v2` in `repo-b`).
For a branch that already exists or already has a worktree, `repo@<base>` only updates the record.
The record is removed together with the branch when the branch is deleted.

### Working inside a worktree set

Inside `worktrees/<branch>/` (or any directory below it), the `wt-status`, `wt-log`, `wt-diff`, `wt-diff-head`,
`wt-diff-pr`, and `wt-exec` recipes take the branch from the current directory, so it can be omitted. Any arguments
are then repository names:

```bash
cd worktrees/feature/foo
```

```bash
just wt-diff-pr repo-a --stat
```

Outside `worktrees/`, pass the branch as the first argument. `wt-new` and `wt-rm` always take it explicitly.

Run the recipes from the workspace root or from `worktrees/<branch>/`, not from inside a repository: `just` uses the
nearest justfile, so a repository that has its own justfile hides these recipes. From there, pass the workspace's
justfile explicitly, for example `just --justfile ../../../justfile wt-log` from `worktrees/fix/repo-a/`.

### Reviewing changes

These recipes look at every worktree of a set, each against its own base:

| Recipe | Compares | Same as, per worktree |
| ------ | -------- | --------------------- |
| `just wt-log <branch>` | commits on top of the base | `git log --oneline <base>..HEAD` |
| `just wt-diff <branch>` | the base to the working tree | `git diff $(git merge-base <base> HEAD)` |
| `just wt-diff-head <branch>` | `HEAD` to the working tree | `git diff HEAD` |
| `just wt-diff-pr <branch>` | the base to `HEAD` | `git diff <base>...HEAD` |

`<base>` is the recorded base, resolved as above (local branch first). `wt-diff` and `wt-diff-pr` start from the merge base, so
commits added to the base after the branch was forked do not show up. Add `--stat` for a per-file summary, and
repository names to limit the output. As with `git diff`, untracked files do not appear until they are added.

For anything else, `just wt-exec` runs a command in each worktree with `BASE` (for example `v2`) and `BASE_REF`
(for example `origin/v2`) set, and without a pager:

```bash
just wt-exec feature/foo 'git status --short'
```

```bash
just wt-exec feature/foo 'git log --stat "$BASE_REF..HEAD"'
```

### Walkthrough: one pull request per repository

The usual case. A task touches `api` (based on `main`) and `web` (based on its `v2` line), and each repository gets
its own pull request.

Create the worktree set, choosing the base per repository:

```bash
just wt-new feature/login api web@v2
```

Start an agent for the task inside it. The `wt-*` recipes run there need no branch argument:

```bash
cd worktrees/feature/login && claude
```

While working, or when done, review each repository against its own base:

```bash
just wt-status
```

```text
REPO  BRANCH         CHANGES  BASE        UPSTREAM
api   feature/login  clean    main +2 -0  (none)
web   feature/login  clean    v2 +1 -0    (none)
```

```bash
just wt-diff-pr --stat
```

`wt-diff-pr` shows what the pull requests will contain; `wt-diff` also includes uncommitted changes, and
`wt-diff-head` shows only those. Then push each branch and open a pull request against its recorded base:

```bash
git -C api push -u origin feature/login && (cd api && gh pr create --base main)
```

```bash
git -C web push -u origin feature/login && (cd web && gh pr create --base v2)
```

Once the pull requests are merged, remove the set from the workspace root. Pushed branches are kept:

```bash
just wt-rm feature/login
```

### Walkthrough: merging slices into a feature branch locally

A larger change lives on `feature/big`, which already has (or will get) its own pull request in each repository.
The work is split into slices, and each slice is merged into `feature/big` locally instead of getting a pull request.

Create a set for the first slice, based on the feature branch:

```bash
just wt-new feature/big-part1 api@feature/big web@feature/big
```

The worktree branch name cannot sit below the base: git does not allow `feature/big` and `feature/big/part1` together,
so use a name like `feature/big-part1`.

Work and commit inside `worktrees/feature/big-part1/` as usual, review with `just wt-diff-pr`, then merge:

```bash
just wt-merge
```

`wt-merge` fast-forwards the local `feature/big` branch to the worktree branch in each repository. It works on local
branches only: it never fetches, never pushes, and does not compare with `origin`, so it suits repositories developed
without syncing with a remote. If `repos/<repo>` has `feature/big` checked out, that checkout is fast-forwarded too, so
its files show the merged code; otherwise only the branch moves. The slice is now part of the base:

```text
REPO  BRANCH             CHANGES  BASE               UPSTREAM
api   feature/big-part1  clean    feature/big +0 -0  (none)
web   feature/big-part1  clean    feature/big +0 -0  (none)
```

It refuses for a repository, and leaves it unchanged, when:

- the worktree has uncommitted changes;
- the local `feature/big` has commits the worktree branch lacks, for example a slice merged earlier or work committed
  in `repos/<repo>`. Rebase the worktree branch onto it (`git rebase feature/big`) and run `just wt-merge` again;
- `feature/big` is checked out in `repos/<repo>` with uncommitted changes (untracked files are fine unless the merge
  would overwrite them);
- `feature/big` is checked out in another worktree, whose files would no longer match the branch.

More slices (`feature/big-part2`, ...) are merged into the same local `feature/big` the same way. A new slice created
with `repo@feature/big` starts from the local `feature/big`, including slices merged but not pushed.

If the repositories have a remote and you want the result there, push explicitly. `wt-push-base` lists the commits and
pushes the local base without forcing; repositories without an `origin` remote are skipped. Use `just status` to see
how far the local `feature/big` in `repos/<repo>` is ahead of `origin/feature/big`:

```bash
just wt-push-base
```

The slice's commits are in the local `feature/big`, so removing the set also deletes the worktree branches, whether
or not they were pushed:

```bash
just wt-rm feature/big-part1
```

## Local repositories

Nothing requires a remote. Repositories that are only used with git locally work with every recipe: `sync` skips
them, `wt-new` forks from local branches, `wt-merge` merges locally, and `wt-push-base` skips them.

`repos.txt` can also list repositories that live on your machine, in two ways.

**Clone from a local path.** Any path `git clone` accepts works as the URL:

```text
baz  /Users/me/src/baz
qux  ../qux
```

`just bootstrap` clones a copy into `repos/<name>/` whose `origin` is the original repository, so `sync`,
`wt-new`, and `wt-status` work as with a hosted remote. Keep in mind:

- Relative paths are resolved from the workspace root. `~` is not expanded, and paths cannot contain spaces.
- Changes reach the original repository only by pushing. Git refuses a push to the branch that is checked out
  in a non-bare repository, so push feature branches, or keep the original as a bare repository.

**Local-only.** Use `-` as the URL to use a repository in place without cloning it, including one with no remote:

```text
notes  -
```

Move or create the repository at `repos/notes/` yourself; `just bootstrap` never clones it and reports it while it
is missing. If the repository has no `origin`, `just sync` and `just wt-push-base` skip it, and `just wt-new` forks
new branches from the branch currently checked out in `repos/notes/` unless a base is given.

## Design choices

- **No symlinks**: Claude Code resolves symlinks to their real path before looking for `CLAUDE.md` in parent directories, so a session started inside a symlinked repository does not load the root `CLAUDE.md`.
- **No submodules**: this template assumes repositories you develop yourself, where pinning commits is unnecessary. Submodules add detached HEADs and pointer updates, which make branch operations by agents error-prone.
- **No permission allow rules for the recipes**: the template ships no `.claude/settings.json`. A rule such as `Bash(just status *)` matches the command text only, and `just` runs the nearest justfile, so the same command typed inside a repository that has its own justfile would run that repository's `status` recipe without a prompt. If you want read-only recipes to run without prompts, allow them in a form that names this workspace's justfile by absolute path, e.g. `Bash(just --justfile /path/to/workspace/justfile status *)`, in your own user settings, and have the agent use that form. A workspace installed from an earlier version of this template has a `.claude/settings.json` with the unsafe rules; remove the `just` entries from it.
- **Not built on `--add-dir`**: `CLAUDE.md` files in added directories are not loaded by default, and there is no place to keep cross-repo rules.
