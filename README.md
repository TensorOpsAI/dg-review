# dg-review

Architecture-first PR review skill for [Claude Code](https://claude.ai/code). Clone this repo, open Claude Code, and it auto-guides you through installation into any project.

## What It Does

Installs a Claude Code skill that reviews your pending PRs with focus on:

- Data model scalability
- Genericity and reuse
- Module hierarchy placement
- Contract boundaries and wire formats
- Dependency chains and merge order
- Side-effects and fragile wiring
- Deploy order safety
- Semantic correctness of side-effects

It also installs a **deep-review agent** that runs the base review, then spawns subagents to investigate each major concern in depth.

## Quick Start

```bash
git clone https://github.com/TensorOpsAI/dg-review.git
cd dg-review
# Open Claude Code here — it will guide you through setup
```

Claude will ask you:
1. Which project to install into (path to your repo)
2. Your GitHub username (auto-detected from `gh auth`)
3. How you discover PRs (label, review-request, or both)
4. What to name the skill

Then it writes the configured skill directly into your project's `.claude/` directory.

## Prerequisites

- [Claude Code](https://claude.ai/code) installed
- [`gh` CLI](https://cli.github.com) installed and authenticated
- Access to the GitHub repository you want to review PRs for

## What Gets Installed

```
your-project/
  .claude/
    skills/<skill-name>/SKILL.md    # The review skill (slash command)
    agents/deep-review.md           # Deepdive agent
```

## Usage (after install)

In Claude Code, from your project directory:

| Command | What it does |
|---------|-------------|
| `/<skill-name>` | Full PR review — discovery, ordering, resolved comments, architecture analysis |
| `deep-review` agent | Runs the review, then spawns subagents for each major architectural concern |

## Manual Install (without Claude)

If you prefer to run the shell installer directly:

```bash
cd /path/to/your/project
chmod +x /path/to/dg-review/install.sh
/path/to/dg-review/install.sh
```

## Customization

After installation, edit the generated `SKILL.md` in your project to:

- Add/remove architecture checks (Step 6 sections)
- Change the output format (Step 7)
- Adjust what NOT to review
- Tune the tone

## Discovery Modes

| Mode | How it finds PRs |
|------|-----------------|
| `label` | PRs with a specific GitHub label |
| `reviewer` | PRs where you're a requested reviewer |
| `both` | Label AND review-requested combined |

## License

MIT
