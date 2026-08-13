#!/usr/bin/env bash
set -euo pipefail

# PR Review Skill Installer
# Installs a Claude Code skill + deep-review agent for architecture-first PR review.
# Run this from the root of the target project (must be a git repo with a remote).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES_DIR="$SCRIPT_DIR/templates"

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${CYAN}→${NC} $1"; }
ok()    { echo -e "${GREEN}✓${NC} $1"; }
err()   { echo -e "${RED}✗${NC} $1" >&2; }
header() { echo -e "\n${BOLD}$1${NC}"; }

# --- Preflight ---
if ! git rev-parse --is-inside-work-tree &>/dev/null; then
  err "Not inside a git repository. Run this from the project root."
  exit 1
fi

if ! command -v gh &>/dev/null; then
  err "'gh' CLI not found. Install it: https://cli.github.com"
  exit 1
fi

PROJECT_ROOT="$(git rev-parse --show-toplevel)"

# --- Auto-detect repo ---
header "Repository Detection"

REMOTE_URL="$(git remote get-url origin 2>/dev/null || true)"
if [[ -z "$REMOTE_URL" ]]; then
  err "No 'origin' remote found."
  read -rp "Enter GitHub org/repo (e.g., myorg/myrepo): " REPO
else
  # Extract org/repo from SSH or HTTPS URL
  REPO="$(echo "$REMOTE_URL" | sed -E 's#^(https://github\.com/|git@github\.com:)##' | sed -E 's/\.git$//')"
  info "Detected repo: ${BOLD}$REPO${NC}"
  read -rp "Correct? [Y/n] " confirm
  if [[ "${confirm:-Y}" =~ ^[Nn] ]]; then
    read -rp "Enter GitHub org/repo: " REPO
  fi
fi

# --- GitHub username ---
header "GitHub Username"

GH_USER="$(gh api user --jq '.login' 2>/dev/null || true)"
if [[ -n "$GH_USER" ]]; then
  info "Detected from gh auth: ${BOLD}$GH_USER${NC}"
  read -rp "Correct? [Y/n] " confirm
  if [[ "${confirm:-Y}" =~ ^[Nn] ]]; then
    read -rp "Enter your GitHub username: " GH_USER
  fi
else
  read -rp "Enter your GitHub username: " GH_USER
fi

# --- Label configuration ---
header "PR Discovery Method"

echo "How do you want to find PRs to review?"
echo "  1) By label (e.g., 'ready-for-review', 'needs-review')"
echo "  2) By review request (PRs where you're a requested reviewer)"
echo "  3) Both — label AND review request"
read -rp "Choose [1/2/3]: " LABEL_MODE

PR_LABEL=""
case "$LABEL_MODE" in
  1)
    read -rp "Enter the label name: " PR_LABEL
    DISCOVERY_MODE="label"
    ;;
  2)
    DISCOVERY_MODE="reviewer"
    ;;
  3)
    read -rp "Enter the label name: " PR_LABEL
    DISCOVERY_MODE="both"
    ;;
  *)
    err "Invalid choice. Defaulting to review-request mode."
    DISCOVERY_MODE="reviewer"
    ;;
esac

# --- Skill name ---
header "Skill Naming"

DEFAULT_SKILL_NAME="pr-review"
read -rp "Skill name [${DEFAULT_SKILL_NAME}]: " SKILL_NAME
SKILL_NAME="${SKILL_NAME:-$DEFAULT_SKILL_NAME}"

# --- Review focus areas (optional) ---
header "Review Focus (Architecture Checks)"

echo "The skill includes these architecture checks by default:"
echo "  - Data model scalability"
echo "  - Genericity and reuse"
echo "  - Module hierarchy placement"
echo "  - Contract boundaries / wire formats"
echo "  - Dependency chains and merge order"
echo "  - Side-effects and fragile wiring"
echo "  - Deploy order"
echo "  - Semantic correctness of side-effects"
echo ""
read -rp "Add custom focus areas? (comma-separated, or Enter to skip): " CUSTOM_AREAS

# --- Generate discovery commands ---
generate_discovery_commands() {
  local list_cmd filter_cmd

  case "$DISCOVERY_MODE" in
    label)
      list_cmd="gh pr list --label \"${PR_LABEL}\" --state open --json number,title,author,createdAt,baseRefName,headRefName,additions,deletions,changedFiles,url"
      filter_cmd="gh pr list --label \"${PR_LABEL}\" --state open --json number --jq '.[].number'"
      ;;
    reviewer)
      list_cmd="gh pr list --state open --search \"review-requested:${GH_USER}\" --json number,title,author,createdAt,baseRefName,headRefName,additions,deletions,changedFiles,url"
      filter_cmd="gh pr list --state open --search \"review-requested:${GH_USER}\" --json number --jq '.[].number'"
      ;;
    both)
      list_cmd="gh pr list --state open --search \"review-requested:${GH_USER} label:${PR_LABEL}\" --json number,title,author,createdAt,baseRefName,headRefName,additions,deletions,changedFiles,url"
      filter_cmd="gh pr list --state open --search \"review-requested:${GH_USER} label:${PR_LABEL}\" --json number --jq '.[].number'"
      ;;
  esac

  echo "$list_cmd"$'\n'"$filter_cmd"
}

# --- Generate custom areas section ---
generate_custom_areas() {
  if [[ -z "$CUSTOM_AREAS" ]]; then
    return
  fi
  local idx=9
  IFS=',' read -ra areas <<< "$CUSTOM_AREAS"
  for area in "${areas[@]}"; do
    area="$(echo "$area" | xargs)"  # trim whitespace
    echo ""
    echo "### 6.${idx} ${area}"
    echo "- <describe what to check for this area>"
    ((idx++))
  done
}

# --- Install ---
header "Installing..."

SKILL_DIR="${PROJECT_ROOT}/.claude/skills/${SKILL_NAME}"
AGENT_DIR="${PROJECT_ROOT}/.claude/agents"

mkdir -p "$SKILL_DIR" "$AGENT_DIR"

# Read discovery commands
IFS=$'\n' read -rd '' LIST_CMD FILTER_CMD <<< "$(generate_discovery_commands)" || true

# Build description based on mode
case "$DISCOVERY_MODE" in
  label)    SKILL_DESC="Review PRs tagged '${PR_LABEL}' — dependency-ordered, architecture-first" ;;
  reviewer) SKILL_DESC="Review PRs where you're requested reviewer — dependency-ordered, architecture-first" ;;
  both)     SKILL_DESC="Review PRs (label '${PR_LABEL}' + review-requested) — dependency-ordered, architecture-first" ;;
esac

# Generate SKILL.md
sed \
  -e "s|{{SKILL_NAME}}|${SKILL_NAME}|g" \
  -e "s|{{SKILL_DESC}}|${SKILL_DESC}|g" \
  -e "s|{{GH_USER}}|${GH_USER}|g" \
  -e "s|{{REPO}}|${REPO}|g" \
  -e "s|{{LIST_CMD}}|${LIST_CMD}|g" \
  -e "s|{{FILTER_CMD}}|${FILTER_CMD}|g" \
  "${TEMPLATES_DIR}/SKILL.md.template" > "${SKILL_DIR}/SKILL.md"

# Append custom areas if any
CUSTOM_SECTION="$(generate_custom_areas)"
if [[ -n "$CUSTOM_SECTION" ]]; then
  # Insert before "## Step 7" line
  if grep -q "## Step 7" "${SKILL_DIR}/SKILL.md"; then
    sed -i.bak "/## Step 7/i\\
${CUSTOM_SECTION}
" "${SKILL_DIR}/SKILL.md"
    rm -f "${SKILL_DIR}/SKILL.md.bak"
  else
    echo "$CUSTOM_SECTION" >> "${SKILL_DIR}/SKILL.md"
  fi
fi

# Generate deep-review agent
sed \
  -e "s|{{SKILL_NAME}}|${SKILL_NAME}|g" \
  -e "s|{{GH_USER}}|${GH_USER}|g" \
  -e "s|{{REPO}}|${REPO}|g" \
  "${TEMPLATES_DIR}/deep-review.md.template" > "${AGENT_DIR}/deep-review.md"

ok "Installed skill: ${SKILL_DIR}/SKILL.md"
ok "Installed agent: ${AGENT_DIR}/deep-review.md"

# --- Summary ---
header "Done!"
echo ""
echo "  Skill name:    ${SKILL_NAME}"
echo "  GitHub user:   ${GH_USER}"
echo "  Repository:    ${REPO}"
echo "  Discovery:     ${DISCOVERY_MODE}${PR_LABEL:+ (label: ${PR_LABEL})}"
echo "  Skill path:    ${SKILL_DIR}/SKILL.md"
echo "  Agent path:    ${AGENT_DIR}/deep-review.md"
echo ""
echo "Usage in Claude Code:"
echo "  /${SKILL_NAME}          — run the review"
echo "  Use deep-review agent   — review + deepdive into major concerns"
echo ""
echo "Prerequisites on the target machine:"
echo "  - gh CLI authenticated (gh auth login)"
echo "  - Access to the repository"
echo "  - Claude Code installed"
