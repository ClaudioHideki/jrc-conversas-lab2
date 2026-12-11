"""Scope owned QA to native Ubuntu sources without weakening authentication."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys

PACKAGES = ["libpq-dev", "libvips", "libvips-dev", "fonts-dejavu-core",
            "postgresql-client", "poppler-utils", "ffmpeg", "libclamav12"]
KEYRING = "/usr/share/keyrings/ubuntu-archive-keyring.gpg"
REPORT = Path("/tmp/cc-synthesis-apt-scope.json")
SECURITY = {"Acquire::https::Verify-Peer": "true", "Acquire::https::Verify-Host": "true",
            "Acquire::AllowInsecureRepositories": "false",
            "Acquire::AllowDowngradeToInsecureRepositories": "false",
            "APT::Get::AllowUnauthenticated": "false", "APT::Update::Error-Mode": "any"}

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def source_module(product):
    spec = importlib.util.spec_from_file_location("native_ubuntu_sources", product / ".github/scripts/jrc_ci_ubuntu_sources.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

def input_sources(root):
    paths = [root/"sources.list", *(root/"sources.list.d").glob("*.list"), *(root/"sources.list.d").glob("*.sources")]
    paths += list(root.glob("apt-mirrors*.txt"))
    paths = sorted({p for p in paths if p.is_file()})
    if any(not p.resolve().is_relative_to(root.resolve()) for p in paths):
        raise ValueError("APT source outside owned source root")
    return {p: p.read_text(encoding="utf-8") for p in paths}

def ubuntu_records(native, path, text):
    rows = list(native.records(text, path.suffix))
    flags = []
    for row in rows:
        uris = row.get("uris", "").split()
        flag = any(native.ubuntu_uri(uri) or uri.startswith("mirror+file:") for uri in uris)
        flag |= "ubuntu-archive-keyring" in (row.get("signed-by", "") + row.get("options", ""))
        if flag:
            if not uris or not all(native.ubuntu_uri(uri) or uri.startswith("mirror+file:") for uri in uris):
                raise ValueError("Mixed or incomplete Ubuntu source")
            signed_by = row.get("signed-by")
            if path.suffix == ".list":
                match = re.search(r"(?:^|\s)signed-by=(\S+)", row.get("options", ""))
                signed_by = match[1] if match else None
            if signed_by != KEYRING:
                raise ValueError("Explicit native Ubuntu keyring required")
            forbidden = [key for key in native.INSECURE if row.get(key, "false").lower() not in {"false", "no", "0", "off"}]
            insecure = re.search(r"(?:trusted|allow-insecure|allow-weak|allow-downgrade-to-insecure)\s*=\s*(yes|true|1|on)",
                                 row.get("options", ""), re.I)
            if forbidden or insecure:
                raise ValueError("Insecure Ubuntu source refused")
        flags.append(flag)
    if any(flags) and not all(flags):
        raise ValueError("Ubuntu and third-party records share one file; explicit review required")
    return rows if flags and all(flags) else []

def prepare(root, target, native):
    root = root.resolve()
    if target.exists() or target.is_symlink():
        raise ValueError("Fresh exclusive APT scope required")
    if not re.fullmatch(r"/[A-Za-z0-9_./-]+", str(target)):
        raise ValueError("Unsupported APT path")
    texts = input_sources(root)
    selected, excluded, suites = {}, {}, set()
    for path, text in texts.items():
        if path.suffix not in {".sources", ".list"}:
            continue
        rows = ubuntu_records(native, path, text)
        if rows:
            selected[str(path)] = digest(path)
            for row in rows:
                suite = set(row.get("suites", "").split())
                if not suite or not suite <= native.SUITES:
                    raise ValueError("Unreviewed Ubuntu suite")
                suites |= suite
        else:
            excluded[str(path)] = digest(path)
    if suites != native.SUITES or not selected:
        raise ValueError("All four native Ubuntu suites required")
    target.mkdir(mode=0o755)
    parts = target/"sources.list.d"
    parts.mkdir(mode=0o755)
    (target/"lists"/"partial").mkdir(parents=True, mode=0o755)
    empty = target/"empty.list"
    empty.write_text("")
    links = {}
    for index, source in enumerate(selected):
        original = Path(source)
        link = parts/(f"ubuntu-{index}" + original.suffix)
        link.symlink_to(original)
        links[str(link)] = source
    values = {"Dir::Etc::sourcelist": str(empty), "Dir::Etc::sourceparts": str(parts),
              "Dir::State::lists": str(target/"lists"), **SECURITY}
    config = target/"scope.conf"
    config.write_text("".join(key+" "+json.dumps(value)+";\n" for key, value in values.items()))
    return {"format": 1, "selected_sources": selected, "excluded_sources_unchanged": excluded,
            "links": links, "configuration": values, "config_file": str(config),
            "suites": sorted(suites), "packages": PACKAGES, "verified": False}

def owned():
    required = {"GITHUB_ACTIONS": "true", "RUNNER_ENVIRONMENT": "github-hosted",
                "GITHUB_REPOSITORY": "ClaudioHideki/jrc-conversas-lab2", "RUNNER_OS": "Linux"}
    if platform.system() != "Linux" or any(os.environ.get(key) != value for key, value in required.items()):
        raise ValueError("Owned GitHub Linux runner required")
    release = Path("/etc/os-release").read_text()
    if not re.search(r"^ID=ubuntu$", release, re.M) or not re.search(r"^VERSION_CODENAME=noble$", release, re.M):
        raise ValueError("Ubuntu noble required")
    run = os.environ["GITHUB_RUN_ID"]
    attempt = os.environ["GITHUB_RUN_ATTEMPT"]
    if not run.isdigit() or not attempt.isdigit():
        raise ValueError("Native run identity required")
    root = Path("/tmp")
    product = Path(os.environ["JRC_QA_PRODUCT"]).resolve()
    if subprocess.check_output(["git","rev-parse","HEAD"],cwd=product,text=True).strip() != os.environ["PRODUCT_SHA"]:
        raise ValueError("Immutable product identity required")
    return root/("cc-qa-apt-scope-"+run+"-"+attempt), source_module(product)

def policy(report):
    expected = report["configuration"]
    config = subprocess.check_output(["apt-config", "dump"], text=True)
    for key, value in expected.items():
        if f'{key} "{value}";' not in config:
            raise ValueError("Effective APT configuration mismatch: "+key)
    if Path(expected["Dir::Etc::sourcelist"]).read_bytes():
        raise ValueError("Unexpected main source entry")
    parts = Path(expected["Dir::Etc::sourceparts"])
    if {str(p) for p in parts.iterdir()} != set(report["links"]):
        raise ValueError("Unexpected active source")
    for link, target in report["links"].items():
        if not Path(link).is_symlink() or Path(link).resolve() != Path(target).resolve():
            raise ValueError("Source identity changed")
    for path, sha in report["excluded_sources_unchanged"].items():
        if digest(Path(path)) != sha:
            raise ValueError("Unrelated inherited source was changed")
    return expected

def verify(report, native, root=Path("/etc/apt")):
    expected = policy(report)
    texts = input_sources(root)
    for path in report["selected_sources"]:
        if not ubuntu_records(native, Path(path), texts[Path(path)]):
            raise ValueError("Selected source is no longer Ubuntu-only")
    matches = []
    for mirror in sorted(native.MIRRORS):
        try:
            matches.append(native.validate_sources(texts, root, mirror))
        except native.SourceError:
            pass
    if len(matches) != 1:
        raise ValueError("One reviewed HTTPS mirror and four suites required")
    signatures = {}
    for suite in sorted(native.SUITES):
        files = list(Path(expected["Dir::State::lists"]).glob("*_dists_"+suite+"_InRelease"))
        if len(files) != 1:
            raise ValueError("Missing or ambiguous signed InRelease: "+suite)
        result = subprocess.run(["gpgv","--status-fd","1","--keyring",KEYRING,str(files[0])],capture_output=True,text=True)
        if result.returncode or "[GNUPG:] VALIDSIG " not in result.stdout:
            raise ValueError("Native Ubuntu signature verification failed: "+suite)
        signatures[suite] = {"inrelease_sha256": digest(files[0]), "gpgv_verified": True}
    packages = {package: installed_package(package) for package in PACKAGES}
    subprocess.run(["sudo","apt-get","check"],check=True)
    return {**report, "verified": True, "product_sha": os.environ["PRODUCT_SHA"],
            "infrastructure_sha": os.environ["INFRASTRUCTURE_SHA"],
            "selected_mirror": matches[0]["selected_mirror"], "signed_inrelease": signatures,
            "installed_packages": packages, "unrelated_sources_preserved": True,
            "credentials_recorded": False, "production_modified": False}

def installed_status(package):
    format_arg = chr(36)+"{db:Status-Status}|"+chr(36)+"{Version}"
    try:
        value = subprocess.check_output(["dpkg-query","-W","-f",format_arg,package],text=True,stderr=subprocess.PIPE,timeout=20).strip()
    except subprocess.CalledProcessError as error:
        if error.returncode == 1:
            return None
        raise
    return value.split("|",1)[1] if value.startswith("installed|") and value.split("|",1)[1] else None

def installed_package(package):
    version = installed_status(package)
    if version:
        return {"package":package,"version":version,"virtual":False}
    metadata = subprocess.check_output(["apt-cache","showpkg",package],text=True,timeout=20)
    providers = set()
    lines = metadata.splitlines()
    headers = [index for index,line in enumerate(lines) if line.strip() == "Reverse Provides:"]
    section = lines[headers[0]+1:] if len(headers) == 1 else []
    for line in section:
        if line.strip():
            provider = line.split()[0]
            if not re.fullmatch(r"[a-z0-9][a-z0-9+.-]*(?::[a-z0-9]+)?",provider):
                raise ValueError("Invalid APT virtual provider")
            providers.add(provider)
    if not providers or len(providers)>32:
        print(json.dumps({"unresolved_required_package":package,"native_metadata_tail":metadata[-2000:]}))
        raise ValueError("Required package missing: "+package)
    installed = []
    for provider in sorted(providers):
        version = installed_status(provider)
        if not version:
            continue
        declared = subprocess.check_output(["dpkg-query","-W","-f",chr(36)+"{Provides}",provider],text=True,timeout=20)
        names = {entry.strip().split()[0] for entry in declared.split(",") if entry.strip()}
        if package not in names:
            raise ValueError("Installed package does not declare requested capability")
        installed.append({"package":provider,"version":version,"virtual":True})
    if len(installed)!=1:
        raise ValueError("Missing or ambiguous installed provider: "+package)
    return installed[0]

def main():
    target, native = owned()
    if sys.argv[1:] == ["prepare"]:
        report = prepare(Path("/etc/apt"), target, native)
    elif sys.argv[1:] == ["verify"]:
        report = verify(json.loads(REPORT.read_text()), native)
    elif sys.argv[1:] == ["policy"]:
        report = json.loads(REPORT.read_text())
        policy(report)
    else:
        raise ValueError("Explicit prepare, policy or verify required")
    REPORT.write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps({"apt_scope_report":str(REPORT),"selected_sources":list(report["selected_sources"]),
                      "excluded_source_count":len(report["excluded_sources_unchanged"]),"verified":report["verified"]}))
if __name__ == "__main__":
    main()
