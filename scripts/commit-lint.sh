#!/usr/bin/env bash
# Check commit subjects in base..head, and PR_TITLE if set, against Conventional Commits.
set -euo pipefail

PATTERN='^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9._/-]+\))?!?: [^ ].*$'

base=$(git rev-parse --verify --quiet --end-of-options "${1:-origin/main}^{commit}") || { echo "commit-lint: unknown base" >&2; exit 2; }
head=$(git rev-parse --verify --quiet --end-of-options "${2:-HEAD}^{commit}") || { echo "commit-lint: unknown head" >&2; exit 2; }
status=0

check() { # kind text
    [[ $2 =~ $PATTERN ]] && return 0
    printf 'commit-lint: %s is not a Conventional Commit: %s\n' "$1" "$2" >&2
    status=1
}

[[ -z ${PR_TITLE:-} ]] || check "pull request title" "$PR_TITLE"
subjects=$(git log --no-merges --format=%s "$base..$head")
while IFS= read -r subject; do
    [[ -z $subject ]] || check commit "$subject"
done <<<"$subjects"
exit "$status"
