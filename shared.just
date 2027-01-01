# Shared recipes of the language repositories (just recipe contract 0.2.0).
# Source: joulemark/.github templates/. Do not edit in a language repository; run `just sync-shared`.
set positional-arguments

# Install all pinned toolchains, or only those one variant needs, into .toolchains/
install variant="":
    bash scripts/bootstrap.sh
    bash scripts/jm.sh install "$1"

# Remove only what `install` added
uninstall variant="":
    bash scripts/jm.sh uninstall "$1"

# Print all registered combinations as JSON
list:
    bash scripts/jm.sh list

# Build one combination into out/<task>/<variant>/
build task variant:
    bash scripts/jm.sh build "$1" "$2"

# Run one combination without measuring it
run task variant size="S":
    bash scripts/jm.sh run "$1" "$2" "$3"

# Compare the output with the checks of the task
validate task variant size="S":
    bash scripts/jm.sh validate "$1" "$2" "$3"

# Build the container image of a toolchain
image variant:
    @echo "image: not implemented yet" >&2; exit 1

# Build and validate every registered combination in size S
verify:
    bash scripts/jm.sh ci

# Check commit subjects, and PR_TITLE if set, against Conventional Commits
commit-lint base="origin/main" head="HEAD":
    bash scripts/commit-lint.sh "$1" "$2"

# Run everything that CI runs for a pull request
ci: lint test verify

# Check the scripts, the folder layout, and that the files from joulemark/.github templates/ are unchanged
lint-shared:
    bash scripts/jm.sh layout
    .toolchains/shellcheck/shellcheck -x scripts/*.sh tests/*.sh
    bash scripts/shared.sh check

# Update the files that come from joulemark/.github templates/
sync-shared:
    bash scripts/shared.sh sync
