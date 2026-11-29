---
name: who-ate-my-flops
description: "Diagnose and optimize end-to-end PyTorch training or inference performance with a measured, correctness-gated workflow. Use when a PyTorch job is slow, the user wants a benchmark or baseline, GPU/CPU profiling, kernel or data-loading analysis, a measured speedup, or a clean optimization branch and PR write-up. Bundles the upstream who-ate-my-flops skills. Requires the job's repository, a repeatable launch command, and an available GPU environment."
license: Apache-2.0
metadata:
  version: "0.1.0"
  upstream: "https://github.com/OpenPerfAgent/who-ate-my-flops"
  commit: "20577a5af7c9be58cbca61a131222f781b8745a7"
---

# who-ate-my-flops

A bundled copy of the upstream `who-ate-my-flops` plugin. It provides a
repeatable harness for optimizing a real PyTorch training or inference job:
profile the job, find the largest loss of time, make one measured change, gate
it on correctness, and hand back a clean branch.

The upstream plugin exposes nine sub-skills. This collection installs the whole
plugin as one skill directory, so read the matching sub-skill before acting.
`template/` and `tools/` sit at this skill's root, which is the `<plugin root>`
those files refer to.

## Pick the sub-skill

| Task | Read |
| --- | --- |
| Pin down the job, goals, constraints and correctness instrumentation | `skills/init/SKILL.md` |
| One investigation, one finding, one measured fix | `skills/diagnose/SKILL.md` |
| Run a full optimize campaign until nothing worth doing is left | `skills/optimize/SKILL.md` |
| Profile with `torch.profiler` and diagnose a bottleneck | `skills/torch-profile/SKILL.md` |
| Build the baseline worktree, workspace and measurements | `skills/setup-baseline/SKILL.md` |
| Record the computation graph and execution schedule from code | `skills/extract-computation-graph/SKILL.md` |
| Turn the real launch script into a short repeatable benchmark | `skills/convert-to-benchmark-script/SKILL.md` |
| Deliver the optimized branch and strip instrumentation | `skills/clean-up/SKILL.md` |
| Draft the PR description and issue, without posting them | `skills/publish-pr/SKILL.md` |

## Normal flow

1. `skills/init/SKILL.md` writes `contract.md` and sets up correctness checks.
2. `skills/setup-baseline/SKILL.md` creates a worktree and the
   `workspace-who-ate-my-flops/` workspace, measures the base commit, and
   records a profile and diagnosis.
3. `skills/diagnose/SKILL.md` stops after one measured fix;
   `skills/optimize/SKILL.md` loops until no worthwhile change remains.
4. `skills/clean-up/SKILL.md` cherry-picks the surviving changes and delivers a
   clean branch. `skills/publish-pr/SKILL.md` only drafts the write-up; the user
   posts it.

Do not skip `init`: the later skills read `contract.md` for the job command,
correctness requirement and tolerance.

## Requirements

- A PyTorch job with a repeatable launch command, plus access to an idle GPU
  environment.
- Python 3 for `tools/workspace.py`; the profiler uses the user's existing
  PyTorch environment.
- The skill files are local and do not require a network connection. Profiling
  and benchmarking run whatever is already installed in the job's environment.

## Upstream

- Source: <https://github.com/OpenPerfAgent/who-ate-my-flops>
- Commit: `20577a5af7c9be58cbca61a131222f781b8745a7`
- License: Apache-2.0 (see `LICENSE`)
- Bundled changes: the plugin's `skills/`, `template/` and `tools/` directories
  are kept as-is; this top-level `SKILL.md` is added because the upstream
  repository has no root skill. The 8.8 MB `assets/` demo video and images and
  the plugin marketplace manifests are not included.
