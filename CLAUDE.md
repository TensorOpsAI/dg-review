# DG Review — Auto-Setup

This repo is a portable PR review skill for Claude Code. When a team member opens Claude Code here, guide them through installation into their target project.

## On First Interaction

When the user starts a conversation, immediately:

1. Explain what this is: an architecture-first PR review skill that installs into any project's `.claude/` directory.
2. Ask which project they want to install it into (path on their machine, must be a git repo with a GitHub remote).
3. Run the interactive setup (see below).

## Setup Flow

Run these steps without stopping:

### 1. Detect Target Project

Ask the user for the path to their project. Validate:
- It's a git repo (`git -C <path> rev-parse --is-inside-work-tree`)
- It has an `origin` remote pointing to GitHub

Extract `REPO` (org/repo) from the remote URL.

### 2. Detect GitHub Username

```bash
gh api user --jq '.login'
```

Confirm with the user.

### 3. PR Discovery Mode

Ask how they find PRs to review:
- **By label** — they have a specific GitHub label (e.g., `ready-for-review`)
- **By review request** — PRs where they're a requested reviewer
- **Both** — label AND review request combined

If label mode: ask for the label name.

### 4. Skill Name

Ask what to name the skill (default: `pr-review`). This becomes the slash command (`/<name>`).

### 5. Generate and Install

Use the templates in `./templates/` to generate:
- `<target-project>/.claude/skills/<skill-name>/SKILL.md`
- `<target-project>/.claude/agents/deep-review.md`

Replace all `{{placeholders}}` with the collected values:
- `{{SKILL_NAME}}` — chosen skill name
- `{{SKILL_DESC}}` — auto-generated from discovery mode
- `{{GH_USER}}` — GitHub username
- `{{REPO}}` — org/repo from remote
- `{{LIST_CMD}}` — the `gh pr list` command based on discovery mode
- `{{FILTER_CMD}}` — the filter variant (just outputs PR numbers)

Discovery mode commands:
- **label**: `gh pr list --label "<label>" --state open --json ...`
- **reviewer**: `gh pr list --state open --search "review-requested:<user>" --json ...`
- **both**: `gh pr list --state open --search "review-requested:<user> label:<label>" --json ...`

### 6. Confirm

Show what was installed and how to use it:
```
/<skill-name>          — run the full PR review
deep-review agent      — review + deepdive into architectural concerns
```

## Important

- Never install into THIS repo — always into a target project the user specifies.
- The templates in `./templates/` are the source of truth. Read them, substitute placeholders, write the result.
- If `.claude/skills/` or `.claude/agents/` already exist in the target project, don't overwrite without asking.
- The user needs `gh` CLI authenticated with access to the target repo.
