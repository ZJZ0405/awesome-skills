---
name: openresearch
description: "Run local-first research workflows with the OpenResearch (orx) harness: create projects and experiment trees, launch and supervise compute, inspect logs and artifacts, review literature, and produce papers, figures and reports. Use when the user asks to run or manage experiments, compare runs, perform a literature review, or write research artifacts with OpenResearch. Requires the orx CLI or desktop app (not bundled); some connectors, remote compute and publishing features need network access or an account."
license: MIT
metadata:
  version: "0.2.30"
  upstream: "https://github.com/alphaXiv/OpenResearch"
  commit: "e9b80a661ef260729816b3e2675f2143f64ffa34"
---

# OpenResearch

A bundled copy of the upstream OpenResearch agent skills. OpenResearch is a
local-first harness and workspace for research agents: it keeps projects,
experiment branches and runs in a local Git repository and database, and lets an
agent plan experiments, launch compute, read results and write artifacts.

This skill contains the **instructions**, not the `orx` runtime. Install the
OpenResearch desktop app or CLI first; the upstream repository is the source of
truth for installation.

## Loading a module

The upstream root guide is copied to
[`references/openresearch-cli.md`](references/openresearch-cli.md). It describes
the `orx` CLI and how the modules fit together.

If the installed `orx` provides skills, load a module with:

```sh
orx skill <name>
orx skill <name>/<reference>
```

If that command is unavailable, read the bundled file directly:
`agent-skills/<name>/SKILL.md`. References named by a module sit beside it under
`agent-skills/<name>/references/`.

## Module map

| Module | Use it when |
| --- | --- |
| [`orx-experiment-tree`](agent-skills/orx-experiment-tree/SKILL.md) | Planning the experiment tree and deciding what to try next. Start here for the experiment loop. |
| [`orx-create`](agent-skills/orx-create/SKILL.md) | Starting a project or adding experiment nodes, choosing a baseline or parent. |
| [`orx-project-admin`](agent-skills/orx-project-admin/SKILL.md) | Sharing, publishing, importing or renaming a project; looking up ids. |
| [`orx-compute`](agent-skills/orx-compute/SKILL.md) | Choosing, sizing, launching, pricing or stopping compute on any backend. |
| [`orx-experiment-runs`](agent-skills/orx-experiment-runs/SKILL.md) | Making a run's progress, measures and view readable; before a baseline launch. |
| [`orx-results`](agent-skills/orx-results/SKILL.md) | Reading logs and reporting measured results, comparing runs, debugging failures. |
| [`orx-figures`](agent-skills/orx-figures/SKILL.md) | Making charts and publication figures. |
| [`orx-paper`](agent-skills/orx-paper/SKILL.md) | Drafting a paper or preprint in LaTeX. |
| [`orx-reports`](agent-skills/orx-reports/SKILL.md) | Writing reports, summaries and other project artifacts. |
| [`orx-lit-review`](agent-skills/orx-lit-review/SKILL.md) | Answering from the research literature, comparing concepts or writing related work. |
| [`orx-git`](agent-skills/orx-git/SKILL.md) | Experiment branches, worktrees, commits and comparisons. |
| [`orx-python-env`](agent-skills/orx-python-env/SKILL.md) | Choosing and setting up Python environments. |
| [`orx-customize`](agent-skills/orx-customize/SKILL.md) | Adding skills, LaTeX templates, agents or model providers; changing instructions. |
| [`orx-agent-delegation`](agent-skills/orx-agent-delegation/SKILL.md) | Delegating work to another model or chat through the orx MCP tools. |
| [`orx-feedback`](agent-skills/orx-feedback/SKILL.md) | Reporting a bug or feature request about OpenResearch itself. |

## Core workflow

1. Run `orx up` and open the local dashboard, or use the existing project.
2. Use `orx-create` / `orx-experiment-tree` to shape the project.
3. Use `orx-compute` and `orx-experiment-runs` before launching.
4. Read evidence with `orx-results`; make figures and artifacts with
   `orx-figures` and `orx-reports`; draft papers with `orx-paper`.
5. Use `orx-git` for experiment branches and shared worktrees.

Local project and run commands need no sign-in. Compute, account, publishing and
some literature-connector commands need `orx login` or network access; ask the
user rather than assuming credentials.

## Upstream

- Source: <https://github.com/alphaXiv/OpenResearch>
- Commit: `e9b80a661ef260729816b3e2675f2143f64ffa34`
- License: MIT (see `LICENSE`)
- Bundled changes: the upstream `agent-skills/` tree and root `SKILL.md` are
  copied; this top-level `SKILL.md` is added as the collection entry point. The
  Rust application, desktop assets, and the `.agents/skills/` development
  skills (accessibility, copy, flows, look, testing) are not included.
