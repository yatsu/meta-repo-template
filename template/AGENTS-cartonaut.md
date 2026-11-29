# Cartonaut in a meta-repo workspace

<!-- Keep this section only if the agent uses the superpowers plugin (obra/superpowers) together with the cartonaut
     plugin (yatsu/cartonaut). Append it below the "Meta-repo workspace" instructions in your CLAUDE.md or AGENTS.md,
     then delete this file. It relies on `export META_SUPERPOWERS := "1"` in the justfile, which
     `install.sh --cartonaut` enables, and on the "## cartonaut" section that `cartonaut:setup` adds to the same
     instructions. Without cartonaut, delete the file. -->

Superpowers and cartonaut assume one repository. This workspace is several repositories in a worktree set. The
"## cartonaut" section of these instructions (added by `cartonaut:setup`) says which document is which, when each
cartonaut skill runs, and which skill does the final review; the rules below say how all of that is done in a worktree
set. Where a skill's own instructions differ from the rules below, the rules below win: they are project instructions,
which superpowers and cartonaut both place above their skills.

## The work location

- The work location of a change is its worktree set, `worktrees/<branch>/`, whatever the number of repositories in it.
  A set with a single repository is still a worktree set here, and the meta-repo root is never the work location.
- Create the set before the PLAN is written, so the PLAN can name real paths: `just wt-new <branch> <repo>...` from the
  meta-repo root, with the repositories the change touches. Ask the user for the branch name and the repositories if
  they were not given. This is the way `cartonaut:plan` is told to create the set.
- Isolation is provided by the set, so `using-git-worktrees` creates nothing, also when `cartonaut:plan` invokes it:
  inside `worktrees/<branch>/` you are already isolated. Never create `.worktrees/` or `worktrees/` inside a
  repository, and never run `git worktree add` yourself; `just wt-new` is the only way worktrees are created here.
- The PLAN and TASKS live in `worktrees/<branch>/`, next to the worktrees they describe. They are untracked by the
  meta-repo and survive `just wt-rm`, which reports them as kept. Never create `.cartonaut/` in this workspace, at the
  meta-repo root or in a repository, and save nothing under `docs/superpowers/` in any repository.
- The execution session starts in the set: `cd worktrees/<branch> && claude`.

## What the PLAN and TASKS hold

- The PLAN's section on how the work is finished holds the user's choice from "Finishing a task" above: pull requests
  per repository, or `just wt-merge` into a feature branch.
- Every task in TASKS changes exactly one repository and names it as its worktree path,
  e.g. `worktrees/<branch>/repo-a/`. Split a change that spans two repositories into one task per repository: a task's
  commit range and its review belong to a single repository.
  Order tasks across repositories as "Cross-repo changes" above prescribes (provider before consumers).

## Helper scripts and the plan workspace

The helper scripts of `subagent-driven-development` and `executing-plans` (`sdd-workspace`, `task-brief`,
`review-package`, `task-start`, `task-done`) act on the git repository of the directory they run in. They keep the
ledger, briefs, reports, and review packages in `.superpowers/sdd/<TASKS file name>/` at the top of that repository, and
they read BASE and HEAD there. With `export META_SUPERPOWERS := "1"` in the workspace's justfile, `just wt-new` links
`.superpowers` in every worktree of a set to `worktrees/<branch>/.superpowers/`, so all repositories of the set share
one workspace and one ledger: `worktrees/<branch>/.superpowers/sdd/TASKS/` for `TASKS.md`, and `sdd/TASKS-<topic>/` for
`TASKS-<topic>.md`.

- Before the first helper call, check that the link is there: `test -L <repo>/.superpowers`. Without it each repository
  would keep a ledger of its own, so do not start; see the last item of this list.
- Run every helper in the worktree of the repository the task changes, and pass the TASKS file by its absolute path.
  Either run it from `worktrees/<branch>/<repo>/`, or give `-C <repo>` as the first argument (`sdd-workspace`,
  `task-brief`, and `review-package` take it; `task-start` and `task-done` do not).
- Never run a helper from `worktrees/<branch>/` itself. That directory belongs to the meta-repo, so the workspace would
  land in `.superpowers/` at the meta-repo root, shared by every set, and BASE and HEAD would be the meta-repo's commits.
  A `.superpowers/` at the meta-repo root means this happened; tell the user instead of resuming from its ledger.
- The helpers print the workspace as `<repo>/.superpowers/sdd/TASKS/`. That is the shared directory, whichever
  repository they ran in. Name the TASKS file by its absolute path in the ledger's first line as well.
- A commit range belongs to one repository: record BASE in the repository the task changes
  (`git -C <repo> rev-parse HEAD`). A range in the ledger is in the repository its task names in TASKS.
- `just wt-rm` keeps `worktrees/<branch>/.superpowers/` while a ledger is left in it, so an unfinished change resumes
  when the set is created again. For the same reason, check that directory before writing a new TASKS file into an
  existing set: a ledger left in `sdd/TASKS/` would be read as the new file's progress. Delete `sdd/TASKS/` when the old
  change is finished or abandoned, and ask the user when that is not clear.
- A worktree has no link when the justfile lacks the `META_SUPERPOWERS` line or has it commented out (ask the user
  before changing the justfile), or when the set was created before the line was enabled. With the line enabled,
  `just wt-new <branch> <repo>` from the meta-repo root, naming a repository already in the set, adds the missing
  links and creates nothing else. A repository that tracks its own `.superpowers` keeps it and cannot share the
  workspace; tell the user when a set contains one.

## Subagents

- A brief for an implementer, reviewer, or any other subagent names the worktree directory it works in,
  e.g. `worktrees/<branch>/repo-a/`, and says that it edits files only there, never under `repos/`.
- Subagents run a repository's build, tests, and lint from that worktree's root, following the repository's own
  instructions, and never create worktrees of their own.
- A task review reads the review package of the task's repository. A review without a package reads the change with
  `just wt-diff-pr <repo>` (committed) or `just wt-diff <repo>` (uncommitted included) from inside
  `worktrees/<branch>/`, one repository at a time.

## The specification and the decision record

- `cartonaut:spec` and `cartonaut:design-decisions` write to the repository these instructions name for the
  specification and the decision record. When none is named, the candidate to offer the user is the repository the
  others depend on, read from the "Repositories" table above. Neither document goes into the meta-repo.
- Edit and commit them in that repository's worktree in the set, `worktrees/<branch>/<repo>/`, never under `repos/`.
  If the set has no worktree of that repository, add one first: `just wt-new <branch> <repo>` from the meta-repo root.
- Those commits are part of the change: they are on the worktree branch and are finished with it.

## Reviews

- `cartonaut:review-guide` takes its diff per repository, against each repository's recorded base:
  `just wt-diff-pr [repo...]` from inside `worktrees/<branch>/`. Each place it lists names its repository in the path.
- The final review is one whole-branch review per repository that has commits (`just wt-log` shows which), each from
  that repository's own merge base to its HEAD, never `main` by default;
  `just wt-exec 'git merge-base "$BASE_REF" HEAD'` prints the merge bases. Run the review skill the "## cartonaut"
  section names from inside the worktree of the repository under review. When a review needs a review package, run
  `review-package` in that worktree with that merge base.
- Report the reviews per repository.

## Finishing

- `finishing-a-development-branch` offers to merge, open a pull request, or keep the branch. Do not take any of those
  through the skill: finish as "Finishing a task" above describes, which the PLAN already chose, and only when the user
  asks. Cleanup is `just wt-rm <branch>` from the meta-repo root, not a `git worktree remove` by the skill.
- `verification-before-completion` applies per repository: run each repository's checks from its own worktree root and
  report them per repository.
