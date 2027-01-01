#!/usr/bin/env bash
# Check or update the files that come from joulemark/.github templates/.
set -euo pipefail

main() {
    local base=https://raw.githubusercontent.com/joulemark/.github/main/templates
    local files=(shared.just scripts/bootstrap.sh scripts/jm.sh scripts/shared.sh tests/test_jm.sh)
    local file mode=${1:-check} status=0
    [[ $mode == check || $mode == sync ]] || { echo "usage: shared.sh [check|sync]" >&2; exit 2; }
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    for file in "${files[@]}"; do
        mkdir -p "$tmp/$(dirname "$file")"
        curl -fsSL --proto '=https' -o "$tmp/$file" "$base/$file"
        if [[ $mode == sync ]]; then
            mkdir -p "$(dirname "$file")"
            cp "$tmp/$file" "$file"
        elif ! cmp -s "$tmp/$file" "$file"; then
            echo "shared: $file differs from the template" >&2
            status=1
        fi
    done
    exit "$status"
}

main "$@"
