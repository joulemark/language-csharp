#!/usr/bin/env bash
# Tests for scripts/jm.sh. Needs the tools from `just install`.
# shellcheck disable=SC1091,SC2034
set -uo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../scripts/jm.sh
source "$here/scripts/jm.sh"
set +e

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
failures=0

expect() { # pass|fail description command...
    local want=$1 what=$2 status=0
    shift 2
    ("$@") >/dev/null 2>&1 || status=$?
    if { [[ $want == pass ]] && ((status != 0)); } || { [[ $want == fail ]] && ((status == 0)); }; then
        echo "not ok: $what" >&2
        failures=$((failures + 1))
    fi
}

for value in ../x 'a b' 'a;b' '' A $'a\nb'; do
    expect fail "rejects the name '$value'" check_name "$value"
done
expect pass "accepts a variant ID" check_name net11.0-release-common
expect fail "rejects a path outside the base" inside "$tmp" ../x
expect pass "accepts a path inside the base" inside "$tmp" a/b

printf -- '-0.1690751640\n' >"$tmp/actual"
printf -- '-0.169075164\n' >"$tmp/expected"
expect pass "numbers within tolerance" numbers_equal "$tmp/actual" "$tmp/expected" 1e-8
printf -- '-0.17\n' >"$tmp/actual"
expect fail "numbers outside tolerance" numbers_equal "$tmp/actual" "$tmp/expected" 1e-8
printf 'nan\n' >"$tmp/actual"
expect fail "not a number" numbers_equal "$tmp/actual" "$tmp/expected" 1e-8
: >"$tmp/actual"
expect fail "empty output" numbers_equal "$tmp/actual" "$tmp/expected" 1e-8

# Registry and layout checks in a temporary repository that reuses the installed tools.
ln -s "$here/.toolchains" "$tmp/.toolchains"
ROOT=$tmp
write_registry() { # task form configuration
    cat >"$tmp/joulemark.yaml" <<YAML
toolchains:
  t1: { install: system }
configurations:
  release: { mode: native }
tasks:
  "$1":
    - { form: "$2", path: "tasks/$1/$2", recipe: r, toolchains: [t1], configurations: [$3] }
YAML
}
mkdir -p "$tmp/tasks/demo/common"
write_registry demo common release
expect pass "valid registry and layout" cmd_layout
mkdir "$tmp/tasks/demo/stray"
expect fail "unexpected folder in a task" cmd_layout
rmdir "$tmp/tasks/demo/stray"
mkdir "$tmp/extra"
expect fail "unregistered top-level folder" cmd_layout
rmdir "$tmp/extra"
mkdir "$tmp/tasks/other"
expect fail "unregistered task folder" cmd_layout
rmdir "$tmp/tasks/other"
expect fail "unknown size" execute demo t1-release-common XL
write_registry demo common missing
expect fail "unknown configuration" expand
write_registry 'a;b' common release
expect fail "unsafe task name in the registry" expand

lint_title() { cd "$here" && PR_TITLE=$1 bash scripts/commit-lint.sh HEAD HEAD; }
expect pass "conventional title" lint_title "feat(c)!: add a task"
expect fail "title without a type" lint_title "add a task"
expect fail "unknown type" lint_title "feature: add a task"

json_case() { # pass|fail description actual check
    printf '%s\n' "$3" >"$tmp/actual"
    expect "$1" "$2" json_equal "$tmp/actual" "$tmp/expected" "$4"
}
ROOT=$here
printf '{"a":1,"b":[1.5,"x"],"time":3}\n' >"$tmp/expected"
json_case pass "json ignores key order" '{"time":3,"b":[1.5,"x"],"a":1}' '{}'
json_case fail "json value differs" '{"a":2,"b":[1.5,"x"],"time":3}' '{}'
json_case fail "json missing key" '{"a":1,"b":[1.5,"x"]}' '{}'
json_case fail "json array order" '{"a":1,"b":["x",1.5],"time":3}' '{}'
json_case fail "json string instead of number" '{"a":"1","b":[1.5,"x"],"time":3}' '{}'
json_case pass "json within tolerance" '{"a":1,"b":[1.5000001,"x"],"time":3}' '{"tolerance":1e-3}'
json_case fail "json NaN with tolerance" '{"a":nan,"b":[1.5,"x"],"time":3}' '{"tolerance":1e-3}'
json_case pass "json ignored pointer" '{"a":1,"b":[1.5,"x"],"time":9}' '{"ignore":["/time"]}'
json_case fail "json two documents" '{"a":1,"b":[1.5,"x"],"time":3} {}' '{}'
json_case fail "json invalid" '{"a":1,' '{}'
json_case fail "json empty output" '' '{}'

if ((failures)); then
    echo "$failures test(s) failed" >&2
    exit 1
fi
echo "all tests passed"
