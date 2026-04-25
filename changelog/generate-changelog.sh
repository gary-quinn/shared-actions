#!/usr/bin/env bash
set -euo pipefail

# Generates Keep-a-Changelog entries from PRs merged between two tags.
#
# Extracts PR numbers from merge commits ("Merge pull request #N") and
# squash commits ("subject (#N)"), fetches title + labels via gh, then
# categorizes by conventional commit prefix and PR labels.
#
# Falls back to raw commit subjects when no PRs are found.
#
# Inputs (environment variables):
#   INPUT_PREV_TAG     - previous release tag (empty = first release)
#   INPUT_CURRENT_TAG  - current release tag
#   GH_TOKEN           - GitHub token for PR metadata
#
# Outputs:
#   entries      - changelog markdown (via $GITHUB_OUTPUT)
#   entries_file - path to file with entries (via $GITHUB_OUTPUT)

PREV_TAG="${INPUT_PREV_TAG:-}"
TAG="${INPUT_CURRENT_TAG:?INPUT_CURRENT_TAG is required}"

if [ -z "$PREV_TAG" ]; then
  # First release - use full history from root commit
  PREV_TAG=$(git rev-list --max-parents=0 HEAD | head -1)
fi

ADDED=""
CHANGED=""
FIXED=""
OTHER=""

is_automated() {
  echo "$1" | grep -qiE "^docs: update (README|docs) for"
}

categorize() {
  local title="$1"
  local labels="${2:-}"

  if echo "$labels" | grep -qi "added" || echo "$title" | grep -qiE "^feat(\(.*\))?!?:"; then
    ADDED="${ADDED}- ${title}\n"
  elif echo "$labels" | grep -qi "fixed" || echo "$title" | grep -qiE "^(fix|revert)(\(.*\))?!?:"; then
    FIXED="${FIXED}- ${title}\n"
  elif echo "$labels" | grep -qi "changed" || echo "$title" | grep -qiE "^(refactor|perf|chore|build|ci|style|test)(\(.*\))?!?:"; then
    CHANGED="${CHANGED}- ${title}\n"
  else
    OTHER="${OTHER}- ${title}\n"
  fi
}

# Extract PR numbers from merge and squash commit formats only:
#   merge:  "Merge pull request #42 from ..."  → #42
#   squash: "feat(shared): add adapter (#42)"  → #42 (trailing parens only)
#
# Avoids false positives from issue references like "fixes #123" or
# mid-message numbers like "see #45 for context" by requiring either
# the "Merge pull request #N" prefix or the "(#N)" suffix pattern.
PR_NUMBERS=$(
  git log "${PREV_TAG}..HEAD" --oneline | {
    while IFS= read -r line; do
      # Merge commit format
      echo "$line" | grep -oE 'Merge pull request #[0-9]+' | grep -oE '[0-9]+' || true
      # Squash commit format - only trailing (#N)
      echo "$line" | grep -oE '\(#[0-9]+\)$' | grep -oE '[0-9]+' || true
    done
  } | sort -un
)

SEEN_PR=false
for PR in $PR_NUMBERS; do
  PR_DATA=$(gh pr view "$PR" --json title,labels --jq '{title: .title, labels: [.labels[].name]}' 2>/dev/null) || continue
  TITLE=$(echo "$PR_DATA" | jq -r '.title')
  LABELS=$(echo "$PR_DATA" | jq -r '.labels[]' 2>/dev/null || true)

  is_automated "$TITLE" && { SEEN_PR=true; continue; }
  categorize "$TITLE" "$LABELS"
  SEEN_PR=true
done

if [ "$SEEN_PR" = false ]; then
  while IFS= read -r MSG; do
    [ -z "$MSG" ] && continue
    is_automated "$MSG" && continue
    categorize "$MSG" ""
  done <<< "$(git log "${PREV_TAG}..HEAD" --no-merges --format="%s" || true)"
fi

ENTRIES=""
[ -n "$ADDED" ]   && ENTRIES="${ENTRIES}\n### Added\n${ADDED}"
[ -n "$CHANGED" ] && ENTRIES="${ENTRIES}\n### Changed\n${CHANGED}"
[ -n "$FIXED" ]   && ENTRIES="${ENTRIES}\n### Fixed\n${FIXED}"
[ -n "$OTHER" ]   && ENTRIES="${ENTRIES}\n### Other\n${OTHER}"

if [ -z "$ENTRIES" ]; then
  ENTRIES="\n_No notable changes._\n"
fi

# Write to file
ENTRIES_FILE="/tmp/changelog_entries.txt"
echo -e "$ENTRIES" > "$ENTRIES_FILE"

# Set outputs for GitHub Actions
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "entries_file=$ENTRIES_FILE"
    echo "entries<<CHANGELOG_EOF"
    cat "$ENTRIES_FILE"
    echo "CHANGELOG_EOF"
  } >> "$GITHUB_OUTPUT"
fi
