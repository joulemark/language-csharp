# Shared recipes of the language repositories (just recipe contract 0.2.0).
# Source: joulemark/.github templates/. Do not edit in a language repository; run `just sync-shared`.
set positional-arguments

# Install all pinned toolchains, or only those one variant needs, into .toolchains/
install variant="":
    sh scripts/bootstrap
    python3 -I scripts/jm.py install "$1"

# Remove only what `install` added
uninstall variant="":
    python3 -I scripts/jm.py uninstall "$1"

# Print all registered combinations as JSON
list:
    python3 -I scripts/jm.py list

# Build one combination into out/<task>/<variant>/
build task variant:
    python3 -I scripts/jm.py build "$1" "$2"

# Run one combination without measuring it
run task variant size="S":
    python3 -I scripts/jm.py run "$1" "$2" "$3"

# Compare the output with the checks of the task
validate task variant size="S":
    python3 -I scripts/jm.py validate "$1" "$2" "$3"

# Build the container image of a toolchain
image variant:
    @echo "image: not implemented yet" >&2; exit 1

# Run everything that CI runs for a pull request
ci: lint test
    python3 -I scripts/jm.py ci

# Check the folder layout and that the files from joulemark/.github templates/ are unchanged
lint-shared:
    python3 -I scripts/jm.py layout
    sh scripts/shared check

# Update the files that come from joulemark/.github templates/
sync-shared:
    sh scripts/shared sync
