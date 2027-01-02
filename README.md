<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/joulemark/.github/main/assets/logo/lockup-horizontal-on-dark.svg">
  <img src="https://raw.githubusercontent.com/joulemark/.github/main/assets/logo/lockup-horizontal-on-light.svg" alt="Joulemark" width="280">
</picture>

C# implementations of the Joulemark benchmarks.

## Contains

- [`tasks/n-body`](tasks/n-body/common) and [`tasks/binary-trees`](tasks/binary-trees/common), one source per task for all toolchains
- [`Directory.Build.props`](Directory.Build.props) and [`Directory.Build.targets`](Directory.Build.targets): build settings of all tasks
- [`joulemark.yaml`](joulemark.yaml): toolchains, configurations, and tasks
- [Contributing guide](CONTRIBUTING.md)
- [`justfile`](justfile): how to build; [`shared.just`](shared.just) comes from [`.github` templates](https://github.com/joulemark/.github/tree/main/templates)

## Does not contain

- Measurement logic: [`rapl`](https://github.com/joulemark/rapl)
- Task definitions and expected output: [`samples`](https://github.com/joulemark/samples)

## Usage

- `just install` installs the pinned toolchains: .NET Core 1.1 to .NET 11 (13 versions), downloaded into `.toolchains/`; 1.1 also gets a private ICU 57. Versions that are no longer maintained must only run this repository's code. It needs `just` 1.60.0.
- `just list` prints all combinations as JSON.
- `just build n-body <variant>` and `just validate n-body <variant>` build and check one combination.
- `just commit-lint` checks commit subjects against Conventional Commits.
- `just ci` runs what CI runs; `just uninstall` removes what `install` added.

## Status

`n-body` and `binary-trees` are implemented. Container images and the other tasks are missing.

## License

MIT, see [LICENSE](https://github.com/joulemark/language-csharp/blob/main/LICENSE).

The Joulemark name and logo are all rights reserved, see [NOTICE](https://github.com/joulemark/.github/blob/main/NOTICE.md).
