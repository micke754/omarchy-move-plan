# Maintaining the Omarchy setup

## Purpose

This repo began as a migration plan from macOS to Omarchy on an M1 MacBook Air (`omarchy-move-plan`), and `PLAN.md` / `RUNSHEET.md` retain that history. Today, its primary purpose is a reproducible Omarchy setup (`omarchy/bootstrap.sh` and the files under `omarchy/`) for recreating a similar build on another device. `cachyos/` does the same for Oberon, a PS5 running CachyOS, and `pi400/` for a Raspberry Pi home server. `shared/` holds the packages, tools and steps they share.

## Workflow

- When the user asks you to make a setup change, inspect the current setup first. If they only ask for diagnosis or advice, don't change the machine or the repo.
- For each approved change, update the live setting and its bootstrap-managed source in the same task. Prefer the files under `omarchy/` and reuse `omarchy/bootstrap.sh`'s existing install steps. If a setting belongs to the separate Dotfiles repo, check its stow coverage here. Keep changes portable across devices where practical, and guard or clearly scope hardware-, architecture-, or machine-specific settings (such as Apple Silicon packages, built-in Mac keyboard rules, or display-port overrides) rather than assuming every target is this Mac. For machine-specific or manual settings that shouldn't be automated, record the restore steps in `RUNSHEET.md`. Never copy credentials, secrets, or private state into the repo.
- Document changes as you make them, in the same commit as the config. Use `RUNSHEET.md` for setup steps, shortcuts, and checklist status; use `PLAN.md` for rationale, hardware findings, and trade-offs. Note what bootstrap restores automatically and what still needs manual verification.
- Back up live configs before editing. Verify with the relevant config check, compare the live setting with the repo source, and run `git diff --check`. If bootstrap logic changed, run `bash -n omarchy/bootstrap.sh` and test the changed step in isolation where practical; don't rerun the full bootstrap just to validate an edit.
- Review the diff and **commit completed changes locally in this repo** with a descriptive message. Stage only related files; leave unrelated changes alone. **Do not push** unless the user explicitly asks. Report the commit hash, what was verified, and any manual follow-up.
