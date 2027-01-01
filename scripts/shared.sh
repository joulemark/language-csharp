#!/usr/bin/env bash
# Check or update the files that come from joulemark/.github templates/.
set -euo pipefail

main() {
    local repo=https://github.com/joulemark/.github.git
    local files=(shared.just scripts/bootstrap.sh scripts/commit-lint.sh scripts/jm.sh scripts/shared.sh tests/test_jm.sh)
    local file mode=${1:-check} status=0
    [[ $mode == check || $mode == sync ]] || { echo "usage: shared.sh [check|sync]" >&2; exit 2; }
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    git clone --quiet --depth 1 "$repo" "$tmp/repo"
    for file in "${files[@]}"; do
        if [[ $mode == sync ]]; then
            mkdir -p "$(dirname "$file")"
            cp "$tmp/repo/templates/$file" "$file"
        elif ! cmp -s "$tmp/repo/templates/$file" "$file"; then
            echo "shared: $file differs from the template" >&2
            status=1
        fi
    done
    exit "$status"
}

main "$@"
