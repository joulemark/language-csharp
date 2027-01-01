"""Registry logic behind the shared recipes. joulemark.yaml says what exists; the justfile says how."""
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / ".toolchains"
SAMPLES = ROOT / ".samples"
SAMPLES_URL = "https://github.com/joulemark/samples.git"
NAME = re.compile(r"^[a-z0-9][a-z0-9.-]{0,127}$")


def fail(message):
    sys.exit(f"error: {message}")


def name(value):
    if not isinstance(value, str) or not NAME.match(value):
        fail(f"invalid name: {value!r}")
    return value


def inside(base, relative):
    path = (base / relative).resolve()
    if not path.is_relative_to(base.resolve()):
        fail(f"path leaves {base.name}: {relative}")
    return path


def yaml(path):
    yq = TOOLS / "yq" / "yq"
    if not yq.exists():
        fail("run `just install` first")
    return json.loads(subprocess.check_output([str(yq), "-o=json", ".", str(path)]))


def expand(registry):
    """All combinations of task and variant. Variant ID = toolchain-configuration-form."""
    entries = []
    for task, items in registry["tasks"].items():
        for item in items:
            for toolchain in item["toolchains"]:
                for configuration in item["configurations"]:
                    if toolchain not in registry["toolchains"] or configuration not in registry["configurations"]:
                        fail(f"unknown toolchain or configuration in task {task}")
                    entries.append({
                        "task": name(task),
                        "variant": name(f"{toolchain}-{configuration}-{item['form']}"),
                        "toolchain": name(toolchain), "configuration": name(configuration),
                        "form": name(item["form"]), "recipe": name(item["recipe"]), "path": item["path"],
                    })
    keys = [(e["task"], e["variant"]) for e in entries]
    if len(keys) != len(set(keys)):
        fail("duplicate variant")
    return entries


def find(registry, task, variant):
    for entry in expand(registry):
        if entry["task"] == task and entry["variant"] == variant:
            return entry
    fail(f"not registered: {task} {variant}")


def out_dir(entry):
    return inside(ROOT / "out", f"{entry['task']}/{entry['variant']}")


def install_toolchain(registry, ident, done):
    if ident in done:
        return
    done.add(ident)
    spec = registry["toolchains"][ident]
    for needed in spec.get("needs", []):
        install_toolchain(registry, needed, done)
    if spec["install"] == "system":
        found = subprocess.check_output([spec["command"], "-dumpfullversion"], text=True).strip()
        if found.split(".")[0] != str(spec["major"]):
            fail(f"{ident}: {spec['command']} {found} found, major {spec['major']} required")
        print(f"{ident}: using system {spec['command']} {found}", file=sys.stderr)
        return
    target = inside(TOOLS, name(ident))
    marker = target / ".installed"
    if marker.exists() and marker.read_text() == spec["sha512"]:
        return
    if not spec["url"].startswith("https://"):
        fail(f"{ident}: only https downloads are allowed")
    shutil.rmtree(target, ignore_errors=True)
    target.mkdir(parents=True)
    with tempfile.NamedTemporaryFile(dir=TOOLS) as archive:
        print(f"{ident}: downloading", file=sys.stderr)
        digest = hashlib.sha512()
        with urllib.request.urlopen(spec["url"], timeout=600) as response:
            while chunk := response.read(1 << 20):
                digest.update(chunk)
                archive.write(chunk)
        if digest.hexdigest() != spec["sha512"]:
            fail(f"{ident}: checksum mismatch")
        archive.flush()
        with tarfile.open(archive.name) as tar:
            tar.extractall(target, filter="data")
    marker.write_text(spec["sha512"])


def install_samples(commit):
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        fail("samples.commit must be a full commit SHA")
    if not SAMPLES.exists():
        subprocess.run(["git", "clone", "--quiet", SAMPLES_URL, str(SAMPLES)], check=True)
    subprocess.run(["git", "-C", str(SAMPLES), "fetch", "--quiet", "origin", commit], check=True)
    subprocess.run(["git", "-C", str(SAMPLES), "checkout", "--quiet", "--detach", commit], check=True)


def install(registry, variant):
    entries = [e for e in expand(registry) if not variant or e["variant"] == variant]
    if not entries:
        fail(f"not registered: {variant}")
    done = set()
    for entry in entries:
        install_toolchain(registry, entry["toolchain"], done)
    install_samples(registry["samples"]["commit"])


def uninstall(variant):
    if not variant:
        for path in (TOOLS, SAMPLES):
            shutil.rmtree(path, ignore_errors=True)
        return
    registry = yaml(ROOT / "joulemark.yaml")
    for ident in {e["toolchain"] for e in expand(registry) if e["variant"] == variant}:
        shutil.rmtree(inside(TOOLS, ident), ignore_errors=True)


def build(registry, task, variant):
    entry = find(registry, task, variant)
    out = out_dir(entry)
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    subprocess.run(["just", f"_build-{entry['recipe']}", entry["toolchain"], str(inside(ROOT, entry["path"])),
                    entry["configuration"], str(out)], cwd=ROOT, check=True, stdout=sys.stderr)


def execute(registry, task, variant, size):
    entry = find(registry, task, variant)
    out = out_dir(entry)
    if not (out / "run.json").exists():
        fail("build the variant first")
    folder = inside(SAMPLES / "tasks", name(task))
    definition = yaml(folder / "task.yaml")
    if size not in definition["sizes"]:
        fail(f"unknown size: {size}")
    spec = definition["sizes"][size]
    command = json.loads((out / "run.json").read_text()) + spec["args"]
    stdin = open(inside(folder, spec["stdin"]), "rb") if "stdin" in spec else subprocess.DEVNULL
    result = subprocess.run(command, cwd=out, stdin=stdin, capture_output=True, timeout=3600)
    return result, spec["checks"], folder, out


def numbers_equal(actual, expected, tolerance):
    left, right = actual.split("\n"), expected.split("\n")
    if len(left) != len(right):
        return False
    for a, b in zip(left, right):
        x, y = a.split(), b.split()
        if len(x) != len(y):
            return False
        for i, j in zip(x, y):
            try:
                if not abs(float(i) - float(j)) <= tolerance:
                    return False
            except ValueError:
                if i != j:
                    return False
    return True


def check(spec, result, folder, out):
    source = spec["source"]
    if source == "exit-code":
        return result.returncode == spec["value"]
    data = result.stdout if source == "stdout" else inside(out, source.removeprefix("file:")).read_bytes()
    if spec["type"] == "text":
        return data == inside(folder, spec["expected"]).read_bytes()
    if spec["type"] == "sha256":
        return hashlib.sha256(data).hexdigest() == spec["value"]
    if spec["type"] == "numbers":
        return numbers_equal(data.decode(), inside(folder, spec["expected"]).read_text(), spec["tolerance"])
    fail(f"check type not supported yet: {spec['type']}")


def validate(registry, task, variant, size):
    result, checks, folder, out = execute(registry, task, variant, size)
    expects_exit = any(c["source"] == "exit-code" for c in checks)
    ok = (expects_exit or result.returncode == 0) and all(check(c, result, folder, out) for c in checks)
    if not ok:
        sys.stderr.buffer.write(result.stderr[-2000:])
        fail(f"validation failed: {task} {variant} {size} (exit {result.returncode})")
    print(f"valid: {task} {variant} {size}", file=sys.stderr)


def layout(registry):
    """Code lives in <task>/<variant>/; nothing else is allowed at the top level."""
    registered = {}
    for entry in expand(registry):
        expected = f"{entry['task']}/{entry['form']}"
        if entry["path"] != expected or not (ROOT / expected).is_dir():
            fail(f"layout: {entry['task']} {entry['variant']} must live in the folder {expected}/")
        registered.setdefault(entry["task"], set()).add(entry["form"])
    for path in ROOT.iterdir():
        if not path.is_dir() or path.name.startswith(".") or path.name in ("out", "scripts", "tests"):
            continue
        if path.name not in registered:
            fail(f"layout: unregistered folder {path.name}/")
        for child in path.iterdir():
            if not child.is_dir() or child.name not in registered[path.name]:
                fail(f"layout: unexpected entry {path.name}/{child.name}")


def main(argv):
    command, args = argv[0], argv[1:]
    if command == "uninstall":
        return uninstall(args[0])
    registry = yaml(ROOT / "joulemark.yaml")
    if command == "install":
        install(registry, args[0])
    elif command == "list":
        entries = [{"task": e["task"], "variant": e["variant"],
                    "factors": {"toolchain": e["toolchain"], "form": e["form"],
                                **registry["configurations"][e["configuration"]]}} for e in expand(registry)]
        print(json.dumps({"contract": "0.2.0", "entries": entries}, indent=2))
    elif command == "layout":
        layout(registry)
    elif command == "build":
        build(registry, *args)
    elif command == "run":
        result = execute(registry, *args)[0]
        sys.stdout.buffer.write(result.stdout)
        sys.stderr.buffer.write(result.stderr)
        sys.exit(result.returncode)
    elif command == "validate":
        validate(registry, *args)
    elif command == "ci":
        install(registry, "")
        for entry in expand(registry):
            build(registry, entry["task"], entry["variant"])
            validate(registry, entry["task"], entry["variant"], "S")
    else:
        fail(f"unknown command: {command}")


if __name__ == "__main__":
    if sys.argv[1] == "runjson":
        Path(sys.argv[2], "run.json").write_text(json.dumps(sys.argv[3:]))
    else:
        main(sys.argv[1:])
