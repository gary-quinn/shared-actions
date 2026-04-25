#!/usr/bin/env bash
# Forbid Unicode typography characters in tracked files.
#
# Per-line bypass: append `typo-ok` to the offending line. The pragma is
#                  matched against content only (file:line prefix stripped),
#                  so filenames cannot smuggle a bypass.
# Path-level bypass: extend EXCLUDES via the `extra_excludes` input.
#
# Requires git compiled with PCRE2 (default on ubuntu-latest runners).
# No `-e`: git grep's exit code is part of normal control flow (1 = no matches).
set -uo pipefail

# em-dash, en-dash, single curly quotes, double curly quotes, ellipsis, NBSP
pattern='(*UTF)[\x{2013}\x{2014}\x{2018}\x{2019}\x{201C}\x{201D}\x{2026}\x{00A0}]'

EXCLUDES=(
  ':(glob,exclude)**/testdata/**'
  ':(glob,exclude)**/*.fixture.*'
)

if [ -n "${EXTRA_EXCLUDES:-}" ]; then
  while IFS= read -r line; do
    [ -n "$line" ] && EXCLUDES+=("$line")
  done <<< "$EXTRA_EXCLUDES"
fi

out=$(git grep -nP "$pattern" -- "${EXCLUDES[@]}")
rc=$?
case $rc in
  0) ;;          # matches found; fall through to filter
  1) echo "No forbidden typography found."; exit 0 ;;
  *) echo "::error::git grep failed (exit $rc)"; exit $rc ;;
esac

# Strip `file:line:` prefix before checking the pragma so it can't be
# smuggled via filename or path.
violations=$(printf '%s\n' "$out" | awk '{
  s = $0
  sub(/^[^:]+:[0-9]+:/, "", s)
  if (s !~ /typo-ok/) print $0
}')

if [ -z "$violations" ]; then
  echo "All matches suppressed by 'typo-ok' pragma."
  exit 0
fi

echo "Forbidden Unicode typography (em/en-dash, smart quote, ellipsis, NBSP):"
echo "$violations"
echo ""
echo "Use ASCII (-, ', \", ...) or append 'typo-ok' to the line to allow."
echo ""

# Per-line GitHub annotations so violations surface in the PR diff view.
echo "$violations" | sed -E 's|^([^:]+):([0-9]+):(.*)$|::error file=\1,line=\2::Forbidden Unicode typography: \3|'

exit 1
