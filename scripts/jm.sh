#!/usr/bin/env bash
# Registry logic behind the shared recipes. joulemark.yaml says what exists; the justfile says how.
# jq programs are single-quoted on purpose.
# shellcheck disable=SC2016
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SAMPLES_URL=https://github.com/joulemark/samples.git
NAME_PATTERN='^[a-z0-9][a-z0-9.-]{0,127}$'

fail() { echo "error: $*" >&2; exit 1; }

check_name() { [[ $1 =~ $NAME_PATTERN ]] || fail "invalid name: $1"; }

# Print the absolute path of $2 below $1; fail if it leaves $1.
inside() {
    local base path
    base=$(realpath -m -- "$1")
    path=$(realpath -m -- "$base/$2")
    [[ $path == "$base" || $path == "$base"/* ]] || fail "path leaves $1: $2"
    printf '%s\n' "$path"
}

jq_() { "$ROOT/.toolchains/jq/jq" "$@"; }

yaml() {
    [[ -x $ROOT/.toolchains/yq/yq ]] || fail "run 'just install' first"
    "$ROOT/.toolchains/yq/yq" -o=json . "$1"
}

registry() { yaml "$ROOT/joulemark.yaml"; }

# All combinations of task and variant, as a JSON array. Variant ID = toolchain-configuration-form.
expand() {
    registry | jq_ -c '
        def name: if type == "string" and test("\\A[a-z0-9][a-z0-9.-]{0,127}\\z") then . else error("invalid name: \(.)") end;
        .toolchains as $tools | .configurations as $configs
        | [ .tasks | to_entries[] | (.key | name) as $task | .value[] | . as $item
            | .toolchains[] as $tool | .configurations[] as $config
            | if ($tools | has($tool)) and ($configs | has($config)) then . else error("unknown toolchain or configuration in task \($task)") end
            | { task: $task, variant: ("\($tool)-\($config)-\($item.form)" | name), toolchain: ($tool | name),
                configuration: ($config | name), form: ($item.form | name), recipe: ($item.recipe | name), path: $item.path } ]
        | if (map([.task, .variant]) | unique | length) != length then error("duplicate variant") else . end'
}

find_entry() { # task variant
    local entries
    entries=$(expand)
    jq_ -ce --arg t "$1" --arg v "$2" '.[] | select(.task == $t and .variant == $v)' <<<"$entries" \
        || fail "not registered: $1 $2"
}

field() { jq_ -r --arg f "$2" '.[$f]' <<<"$1"; }

spec_of() { registry | jq_ -r --arg t "$1" --arg f "$2" '.toolchains[$t][$f] // empty'; }

install_toolchain() { # ident
    local ident=$1 kind needed target url sum command major found archive
    check_name "$ident"
    for needed in $(registry | jq_ -r --arg t "$ident" '.toolchains[$t].needs // [] | .[]'); do
        install_toolchain "$needed"
    done
    kind=$(spec_of "$ident" install)
    if [[ $kind == system ]]; then
        command=$(spec_of "$ident" command)
        major=$(spec_of "$ident" major)
        check_name "$command"
        found=$("$command" -dumpfullversion)
        [[ ${found%%.*} == "$major" ]] || fail "$ident: $command $found found, major $major required"
        echo "$ident: using system $command $found" >&2
        return 0
    fi
    [[ $kind == archive || $kind == deb ]] || fail "$ident: unknown install kind"
    target=$(inside "$ROOT/.toolchains" "$ident")
    url=$(spec_of "$ident" url)
    sum=$(spec_of "$ident" sha512)
    [[ $sum =~ ^[0-9a-f]{128}$ ]] || fail "$ident: sha512 missing"
    [[ -f $target/.installed && $(<"$target/.installed") == "$sum" ]] && return 0
    [[ $url == https://* ]] || fail "$ident: only https downloads are allowed"
    rm -rf -- "$target"
    mkdir -p "$target"
    archive=$target.download
    echo "$ident: downloading" >&2
    curl -fsSL --proto '=https' --max-time 600 -o "$archive" "$url"
    echo "$sum  $archive" | sha512sum -c --status || { rm -f -- "$archive"; fail "$ident: checksum mismatch"; }
    if [[ $kind == deb ]]; then
        dpkg-deb -x "$archive" "$target" # unpacks only; no maintainer scripts run
    else
        tar -xf "$archive" -C "$target" --no-same-owner
    fi
    rm -f -- "$archive"
    printf '%s' "$sum" >"$target/.installed"
}

install_samples() {
    local commit
    commit=$(registry | jq_ -r '.samples.commit')
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "samples.commit must be a full commit SHA"
    [[ -d $ROOT/.samples ]] || git clone --quiet "$SAMPLES_URL" "$ROOT/.samples"
    git -C "$ROOT/.samples" fetch --quiet origin "$commit"
    git -C "$ROOT/.samples" checkout --quiet --detach "$commit"
}

cmd_install() { # [variant]
    local entries tools tool
    entries=$(expand)
    tools=$(jq_ -r --arg v "$1" '[.[] | select($v == "" or .variant == $v) | .toolchain] | unique | .[]' <<<"$entries")
    [[ -n $tools ]] || fail "not registered: $1"
    for tool in $tools; do install_toolchain "$tool"; done
    install_samples
}

cmd_uninstall() { # [variant]
    local entries tool target
    if [[ -z $1 ]]; then
        rm -rf -- "$ROOT/.toolchains" "$ROOT/.samples"
        return 0
    fi
    entries=$(expand)
    for tool in $(jq_ -r --arg v "$1" '[.[] | select(.variant == $v) | .toolchain] | unique | .[]' <<<"$entries"); do
        target=$(inside "$ROOT/.toolchains" "$tool")
        rm -rf -- "$target"
    done
}

cmd_list() {
    local entries config
    entries=$(expand)
    config=$(registry | jq_ -c '.configurations')
    jq_ --argjson c "$config" '{contract: "0.2.0", entries: [.[] |
        {task, variant, factors: ({toolchain, form} + $c[.configuration])}]}' <<<"$entries"
}

# Code lives in tasks/<task>/<variant>/; no other code folders are allowed.
cmd_layout() {
    local entries task form path dir child
    entries=$(expand) || exit 1
    while IFS=$'\t' read -r -u 3 task form path; do
        [[ $path == "tasks/$task/$form" && -d $ROOT/$path ]] || fail "layout: $task must live in the folder tasks/$task/$form/"
    done 3< <(jq_ -r '.[] | [.task, .form, .path] | @tsv' <<<"$entries")
    for dir in "$ROOT"/*/; do
        case $(basename "$dir") in
            out | scripts | tasks | tests) ;;
            *) fail "layout: unexpected folder $(basename "$dir")/" ;;
        esac
    done
    while IFS= read -r -u 3 child; do
        task=$(basename "$(dirname "$child")")
        form=$(basename "$child")
        if [[ ! -d $child ]] || ! jq_ -e --arg t "$task" --arg f "$form" 'any(.[]; .task == $t and .form == $f)' <<<"$entries" >/dev/null; then
            fail "layout: unexpected entry tasks/$task/$form"
        fi
    done 3< <(find "$ROOT/tasks" -mindepth 2 -maxdepth 2)
    while IFS= read -r -u 3 child; do
        task=$(basename "$child")
        if [[ ! -d $child ]] || ! jq_ -e --arg t "$task" 'any(.[]; .task == $t)' <<<"$entries" >/dev/null; then
            fail "layout: unexpected entry tasks/$task"
        fi
    done 3< <(find "$ROOT/tasks" -mindepth 1 -maxdepth 1)
}

cmd_build() { # task variant
    local entry out path
    entry=$(find_entry "$1" "$2")
    out=$(inside "$ROOT/out" "$1/$2")
    path=$(inside "$ROOT" "$(field "$entry" path)")
    rm -rf -- "$out"
    mkdir -p "$out"
    (cd "$ROOT" && just "_build-$(field "$entry" recipe)" "$(field "$entry" toolchain)" "$path" \
        "$(field "$entry" configuration)" "$out" >&2)
}

cmd_runjson() { # out-dir command...
    local out=$1
    shift
    jq_ -cn '$ARGS.positional' --args -- "$@" >"$out/run.json"
}

# Run a built variant. Sets OUT, FOLDER, SPEC (size definition), and STATUS.
execute() { # task variant size
    local command args stdin input=/dev/null
    find_entry "$1" "$2" >/dev/null
    [[ $3 =~ ^(S|M|L)$ ]] || fail "unknown size: $3"
    OUT=$(inside "$ROOT/out" "$1/$2")
    [[ -f $OUT/run.json ]] || fail "build the variant first"
    FOLDER=$(inside "$ROOT/.samples/tasks" "$1")
    SPEC=$(yaml "$FOLDER/task.yaml" | jq_ -ce --arg s "$3" '.sizes[$s] // empty') || fail "unknown size: $3"
    mapfile -d '' -t command < <(jq_ -j '.[] + "\u0000"' "$OUT/run.json")
    mapfile -d '' -t args < <(jq_ -j '.args[] | tostring + "\u0000"' <<<"$SPEC")
    stdin=$(jq_ -r '.stdin // empty' <<<"$SPEC")
    [[ -z $stdin ]] || input=$(inside "$FOLDER" "$stdin")
    STATUS=0
    (cd "$OUT" && timeout 3600 "${command[@]}" "${args[@]}" <"$input" >"$OUT/stdout" 2>"$OUT/stderr") || STATUS=$?
}

numbers_equal() { # actual-file expected-file tolerance
    awk -v tolerance="$3" '
        function number(s) { return s ~ /^[-+]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([eE][-+]?[0-9]+)?$/ }
        FILENAME == ARGV[1] { actual[FNR] = $0; lines = FNR; next }
        {
            expected = FNR
            n = split(actual[FNR], a, " ")
            if (n != NF) bad = 1
            for (i = 1; i <= NF; i++) {
                if (number(a[i]) && number($i)) { d = a[i] - $i; if (d < 0) d = -d; if (!(d <= tolerance)) bad = 1 }
                else if (a[i] "" != $i "") bad = 1
            }
        }
        END { exit (bad || lines != expected) ? 1 : 0 }' "$1" "$2"
}

# Compare two JSON documents; key order and whitespace do not matter.
json_equal() { # actual-file expected-file check-json
    jq_ -ne --slurpfile actual "$1" --slurpfile expected "$2" --argjson check "$3" '
        def drop($pointer):
            ($pointer | split("/")[1:] | map(gsub("~1"; "/") | gsub("~0"; "~"))) as $parts
            | . as $doc
            | (reduce $parts[] as $part ([];
                . as $path | $doc | getpath($path) | type as $type
                | $path + [if $type == "array" then ($part | tonumber) else $part end])) as $path
            | delpaths([$path]);
        def same($a; $b; $tolerance):
            ($a | type) == ($b | type)
            and if ($a | type) == "object" then
                    ($a | keys) == ($b | keys) and all($a | keys[]; same($a[.]; $b[.]; $tolerance))
                elif ($a | type) == "array" then
                    ($a | length) == ($b | length) and all(range($a | length); same($a[.]; $b[.]; $tolerance))
                elif ($a | type) == "number" and $tolerance > 0 then
                    ($a - $b | fabs) as $d | ($d | isnan | not) and $d <= $tolerance
                else $a == $b
                end;
        if ($actual | length) != 1 or ($expected | length) != 1 then false
        else
            (reduce ($check.ignore // [])[] as $p ($actual[0]; drop($p))) as $a
            | (reduce ($check.ignore // [])[] as $p ($expected[0]; drop($p))) as $b
            | same($a; $b; $check.tolerance // 0)
        end' >/dev/null
}

run_check() { # check-json
    local source type data expected sum
    source=$(field "$1" source)
    if [[ $source == exit-code ]]; then
        [[ $STATUS == "$(field "$1" value)" ]]
        return
    fi
    data=$OUT/stdout
    [[ $source == stdout ]] || data=$(inside "$OUT" "${source#file:}")
    type=$(field "$1" type)
    case $type in
        text) expected=$(inside "$FOLDER" "$(field "$1" expected)"); cmp -s "$data" "$expected" ;;
        sha256) sum=$(sha256sum <"$data"); [[ ${sum%% *} == "$(field "$1" value)" ]] ;;
        numbers)
            expected=$(inside "$FOLDER" "$(field "$1" expected)")
            numbers_equal "$data" "$expected" "$(field "$1" tolerance)"
            ;;
        json)
            expected=$(inside "$FOLDER" "$(field "$1" expected)")
            json_equal "$data" "$expected" "$1"
            ;;
        *) fail "unknown check type: $type" ;;
    esac
}

cmd_validate() { # task variant size
    local checks check ok=1
    execute "$@"
    checks=$(jq_ -c '.checks[]' <<<"$SPEC")
    [[ -n $checks ]] || fail "no checks defined"
    jq_ -e 'any(.checks[]; .source == "exit-code")' <<<"$SPEC" >/dev/null || [[ $STATUS == 0 ]] || ok=0
    while IFS= read -r -u 3 check; do
        run_check "$check" || ok=0
    done 3<<<"$checks"
    if [[ $ok != 1 ]]; then
        tail -c 2000 "$OUT/stderr" >&2
        fail "validation failed: $1 $2 $3 (exit $STATUS)"
    fi
    echo "valid: $1 $2 $3" >&2
}

cmd_ci() {
    local entries task variant
    cmd_install ""
    entries=$(expand)
    while IFS=$'\t' read -r -u 3 task variant; do
        cmd_build "$task" "$variant"
        cmd_validate "$task" "$variant" S
    done 3< <(jq_ -r '.[] | [.task, .variant] | @tsv' <<<"$entries")
}

main() {
    local action=${1:-}
    shift || true
    case $action in
        install | uninstall | list | layout | build | runjson | validate | ci) "cmd_$action" "$@" ;;
        run)
            execute "$@"
            cat "$OUT/stdout"
            cat "$OUT/stderr" >&2
            exit "$STATUS"
            ;;
        *) fail "unknown command: $action" ;;
    esac
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
