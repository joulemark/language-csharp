<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/joulemark/.github/main/assets/logo/lockup-horizontal-on-dark.svg">
  <img src="https://raw.githubusercontent.com/joulemark/.github/main/assets/logo/lockup-horizontal-on-light.svg" alt="Joulemark" width="280">
</picture>

C# implementations of the Joulemark benchmarks.

## Contains

- [`tasks/n-body`](tasks/n-body/common), one source for all toolchains
- [`joulemark.yaml`](joulemark.yaml): toolchains, configurations, and tasks
- [`justfile`](justfile): how to build; [`shared.just`](shared.just) comes from [`.github` templates](https://github.com/joulemark/.github/tree/main/templates)

## Does not contain

- Measurement logic: [`rapl`](https://github.com/joulemark/rapl)
- Task definitions and expected output: [`samples`](https://github.com/joulemark/samples)

## Usage

- `just install` installs the pinned toolchains: .NET 11, .NET 10, and .NET Core 3.1, downloaded into `.toolchains/`. It needs `just` 1.60.0.
- `just list` prints all combinations as JSON.
- `just build n-body <variant>` and `just validate n-body <variant>` build and check one combination.
- `just commit-lint` checks commit subjects against Conventional Commits.
- `just ci` runs what CI runs; `just uninstall` removes what `install` added.

## Status

`n-body` is implemented. Container images and the other tasks are missing.

## License

MIT, see [LICENSE](https://github.com/joulemark/language-csharp/blob/main/LICENSE).

The Joulemark name and logo are all rights reserved, see [NOTICE](https://github.com/joulemark/.github/blob/main/NOTICE.md).
