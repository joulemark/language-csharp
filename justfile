import 'shared.just'

root := justfile_directory()
export DOTNET_CLI_TELEMETRY_OPTOUT := "1"
export DOTNET_NOLOGO := "1"
export DOTNET_CLI_HOME := root / ".toolchains/cache/home"
export NUGET_PACKAGES := root / ".toolchains/cache/nuget"

# _build-<recipe> toolchain path configuration out
_build-dotnet-jit toolchain path configuration out:
    .toolchains/dotnet-sdk/dotnet publish "$2/app.csproj" -c Release -f "$1" -o "$4" --artifacts-path "$4/obj"
    python3 -I scripts/jm.py runjson "$4" "{{root}}/.toolchains/$1/dotnet" "$4/app.dll"

lint: lint-shared
    .toolchains/dotnet-sdk/dotnet build n-body/common/app.csproj -f net11.0 --artifacts-path out/lint

test:
    python3 -m unittest discover -s tests
