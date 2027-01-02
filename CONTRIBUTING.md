# Contributing to language-csharp

This repository takes changes to the C# implementations of the Joulemark benchmarks.

All contributions follow the rules below, so that every Joulemark repository works the same way.

## Expectations

- Write code, comments, documentation, commit messages, issues, and pull requests in US English.
- Open or pick an issue before you start, and say that you work on it.
- Keep pull requests small and about one thing. Do not reformat unrelated code.
- Update the documentation when behavior or a public interface changes.
- Do not change repository settings, workflows, or shared configuration files unless the issue asks for it.
- Contributions are licensed under the license of this repository.

## Repository layout

| Path | Content |
|---|---|
| `tasks/<task>/<variant>/` | Benchmark programs |
| `joulemark.yaml` | Toolchains, configurations, and tasks |
| `justfile` | Build recipes |
| `shared.just` | Shared recipes; do not edit here |
| `scripts/` | Scripts behind the shared recipes; do not edit here |
| `tests/` | Tests of the scripts; do not edit here |

## Development workflow

1. Fork the repository, or create a branch if you have write access.
2. Branch from `main`. Keep the branch short-lived.
3. Install what is needed, then make your change.
4. Run all checks before you open a pull request.

| Command | Purpose |
|---|---|
| `just install` | Install the pinned toolchains; `just uninstall` removes them |
| `just lint` | Check the scripts, the folder layout, the shared files, and the sources |
| `just test` | Run the tests of the scripts |
| `just validate <task> <variant>` | Check the output of one built combination; run `just build <task> <variant>` first |
| `just ci` | Run `lint`, `test`, and build and validate every combination |
| `just commit-lint` | Check commit subjects against Conventional Commits |

You need `just` 1.60.0. Toolchain prerequisites are listed under "Usage" in the [README](README.md).

The shared files come from [`.github` templates](https://github.com/joulemark/.github/tree/main/templates). Change them there, then run `just sync-shared` here.

Pin every version you add: toolchains, packages, actions, and container base images (by digest).

## Commit messages

Commit messages and pull request titles follow [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>[optional scope]: <description>
```

| Type | Use for |
|---|---|
| `feat` | New behavior |
| `fix` | Bug fix |
| `perf` | Faster or leaner, with measurements |
| `refactor` | Restructuring without a change in behavior |
| `test` | Tests only |
| `docs` | Documentation only |
| `style` | Formatting only |
| `build` | Build system and dependencies |
| `ci` | Workflows and CI configuration |
| `chore` | Maintenance that fits no other type |
| `revert` | Reverts an earlier commit |

Mark a breaking change with `!` after the type or scope, or with a `BREAKING CHANGE:` footer.

## Pull requests

The description contains:

- What changes and why
- The issue: `Closes #<number>`, or `Refs #<number>` if the issue stays open
- The checks you ran and their results
- Tests for new behavior
- For performance changes: runtime and memory before and after, the environment, and the command to reproduce

## Review and merge

- `main` accepts changes through pull requests only.
- A pull request needs 1 approval from the code owners, `@joulemark/owners-language-csharp`.
- New commits dismiss an earlier approval.
- All review threads are resolved before the merge.
- Pull requests are squash merged. The pull request title becomes the commit title.

## Benchmark programs

- Follow the task definition in [`samples`](https://github.com/joulemark/samples): same algorithm, same output.
- `standard` programs use the usual allocation of the language and only the permitted libraries.
- No own measurement logic. Measurement is the same for every language.
- `just validate <task> <variant>` passes before you open a pull request.

## Data and security

- Never commit secrets, personal data, or customer data. Test data is synthetic.
- Code from a pull request does not run on the measurement machine.
- Do not report vulnerabilities in a public issue. [Report it privately in the `.github` repository](https://github.com/joulemark/.github/security/advisories/new) and name this repository.
