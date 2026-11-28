# Superpowers in a meta-repo workspace

<!-- Keep this section only if the agent uses the superpowers plugin (obra/superpowers).
     Append it below the "Meta-repo workspace" instructions in your CLAUDE.md or AGENTS.md, then delete this file.
     It relies on `export META_SUPERPOWERS := "1"` in the justfile, which `install.sh --superpowers` enables.
     Without superpowers, delete the file. -->

The superpowers skills assume one repository and one session. This workspace is several repositories in a worktree
set, planned in one session and executed in another. Where a skill's own instructions differ from the rules below, the
rules below win; superpowers states that project instructions take precedence over its skills.

## Plans

- Save the plan written by `writing-plans` (or by `brainstorming` when it ends in a plan) as `worktrees/<branch>/PLAN.md`,
  next to the worktrees it describes, not under `docs/superpowers/plans/` in any repository. The file is untracked by the
  meta-repo and survives `just wt-rm`, which reports it as kept.
- Create the worktree set before writing the plan, so the plan can name real paths:
  `just wt-new <branch> <repo>...` from the meta-repo root, with the repositories the change touches. Ask the user for the
  branch name and the repositories if they were not given.
- Every task in the plan changes exactly one repository and names it as its worktree path,
  e.g. `worktrees/<branch>/repo-a/`. Split a change that spans two repositories into one task per repository: a task's
  commit range and its review belong to a single repository.
  Order tasks across repositories as "Cross-repo changes" above prescribes (provider before consumers).
- The plan ends with the way the set is finished, chosen from "Finishing a task" above: pull requests per repository,
  or `just wt-merge` into a feature branch.

## Handoff to execution

- A plan is executed in a new session started in the worktree set: `cd worktrees/<branch> && claude`. When the plan is
  complete, tell the user that command and stop. Do not start executing in the planning session unless the user asks
  for inline execution there.
- `executing-plans` and `subagent-driven-development` read `worktrees/<branch>/PLAN.md` (`./PLAN.md` from the session's
  working directory).

## Helper scripts and the plan workspace

The helper scripts of `subagent-driven-development` and `executing-plans` (`sdd-workspace`, `task-brief`,
`review-package`, `task-start`, `task-done`) act on the git repository of the directory they run in. They keep the
ledger, briefs, reports, and review packages in `.superpowers/sdd/<plan name>/` at the top of that repository, and
they read BASE and HEAD there. With `export META_SUPERPOWERS := "1"` in the workspace's justfile, `just wt-new` links
`.superpowers` in every worktree of a set to `worktrees/<branch>/.superpowers/`, so all repositories of the set share
one workspace and one ledger: `worktrees/<branch>/.superpowers/sdd/PLAN/`.

- Before the first helper call, check that the link is there: `test -L <repo>/.superpowers`. Without it each repository
  would keep a ledger of its own, so do not start; see the last item of this list.
- Run every helper in the worktree of the repository the task changes, and pass the plan by its absolute path. Either
  run it from `worktrees/<branch>/<repo>/`, or give `-C <repo>` as the first argument (`sdd-workspace`, `task-brief`,
  and `review-package` take it; `task-start` and `task-done` do not).
- Never run a helper from `worktrees/<branch>/` itself. That directory belongs to the meta-repo, so the workspace would
  land in `.superpowers/` at the meta-repo root, shared by every set, and BASE and HEAD would be the meta-repo's commits.
  A `.superpowers/` at the meta-repo root means this happened; tell the user instead of resuming from its ledger.
- The helpers print the workspace as `<repo>/.superpowers/sdd/PLAN/`. That is the shared directory, whichever
  repository they ran in. Name the plan by its absolute path in the ledger's first line as well.
- A commit range belongs to one repository: record BASE in the repository the task changes
  (`git -C <repo> rev-parse HEAD`). A range in the ledger is in the repository its task names in the plan.
- The final whole-branch review takes one review package per repository that has commits. Run `review-package` in each
  of those worktrees with that repository's own merge base, never `main` by default;
  `just wt-exec 'git merge-base "$BASE_REF" HEAD'` prints them.
- `just wt-rm` keeps `worktrees/<branch>/.superpowers/` while a ledger is left in it, so an unfinished plan resumes
  when the set is created again. For the same reason, check that directory before writing a new plan into an existing
  set: a ledger left in `sdd/PLAN/` would be read as the new plan's progress. Delete `sdd/PLAN/` when the old plan is
  finished or abandoned, and ask the user when that is not clear.
- A worktree has no link when the justfile lacks the `META_SUPERPOWERS` line or has it commented out (ask the user
  before changing the justfile), or when the set was created before the line was enabled. With the line enabled,
  `just wt-new <branch> <repo>` from the meta-repo root, naming a repository already in the set, adds the missing
  links and creates nothing else. A repository that tracks its own `.superpowers` keeps it and cannot share the
  workspace; tell the user when a set contains one.

## Worktrees

- Isolation is provided by the worktree set, so `using-git-worktrees` creates nothing: inside `worktrees/<branch>/` you
  are already isolated. Never create `.worktrees/` or `worktrees/` inside a repository, and never run `git worktree add`
  yourself; `just wt-new` is the only way worktrees are created here.
- A session started outside `worktrees/` that needs isolation asks the user for the branch and repositories and runs
  `just wt-new`, then continues in `worktrees/<branch>/` (or tells the user to start a session there).

## Subagents

- A brief for an implementer, reviewer, or any other subagent names the worktree directory it works in,
  e.g. `worktrees/<branch>/repo-a/`, and says that it edits files only there, never under `repos/`.
- Subagents run a repository's build, tests, and lint from that worktree's root, following the repository's own
  instructions, and never create worktrees of their own.
- A task review reads the review package of the task's repository. A review without a package reads the change with
  `just wt-diff-pr <repo>` (committed) or `just wt-diff <repo>` (uncommitted included) from inside
  `worktrees/<branch>/`, one repository at a time.

## Finishing

- `finishing-a-development-branch` offers to merge, open a pull request, or keep the branch. Do not take any of those
  through the skill: finish as "Finishing a task" above describes, which the plan already chose, and only when the user
  asks. Cleanup is `just wt-rm <branch>` from the meta-repo root, not a `git worktree remove` by the skill.
- `verification-before-completion` applies per repository: run each repository's checks from its own worktree root and
  report them per repository.
