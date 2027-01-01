import 'shared.just'

root := justfile_directory()
export DOTNET_CLI_TELEMETRY_OPTOUT := "1"
export DOTNET_NOLOGO := "1"
export DOTNET_CLI_HOME := root / ".toolchains/cache/home"
export NUGET_PACKAGES := root / ".toolchains/cache/nuget"

# _build-<recipe> toolchain path configuration out
_build-dotnet-jit toolchain path configuration out:
    .toolchains/dotnet-sdk/dotnet publish "$2/app.csproj" -c Release -f "$1" -p:TargetFrameworks="$1" -o "$4" --artifacts-path "$4/obj"
    if test "$1" = netcoreapp1.1; then bash scripts/jm.sh runjson "$4" env "LD_LIBRARY_PATH={{root}}/.toolchains/icu57/usr/lib/x86_64-linux-gnu" "{{root}}/.toolchains/$1/dotnet" "$4/app.dll"; else bash scripts/jm.sh runjson "$4" "{{root}}/.toolchains/$1/dotnet" "$4/app.dll"; fi

lint: lint-shared
    for task in tasks/*/common; do .toolchains/dotnet-sdk/dotnet build "$task/app.csproj" -f net11.0 -p:TargetFrameworks=net11.0 --artifacts-path "out/lint/$(basename "$(dirname "$task")")" || exit 1; done

test:
    bash tests/test_jm.sh
