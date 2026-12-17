"""Complete static diagnostics even if the first lint command rejects the candidate."""
from native_validation import (os, sys, json, importlib, subprocess, PRODUCT, OUT, PLAN,
                               PRODUCT_PARENT, PUBLISHED_PARENT, write, identity, git, run)

def ruby_style():
    spec = importlib.util.spec_from_file_location("native_lint", PRODUCT / "script/jrc_call_center_lint.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    paths = PLAN["merged_ruby"]
    candidates = module.candidate_reports(paths)
    results = []
    for index, path in enumerate(paths):
        new = (PRODUCT / path).read_text()
        findings = []
        for parent_index, ref in enumerate((PRODUCT_PARENT, PUBLISHED_PARENT)):
            before = subprocess.run(["git", "show", ref + ":" + path], cwd=PRODUCT, capture_output=True, text=True)
            previous = []
            if before.returncode == 0:
                target = OUT / ("rubocop-parent-" + str(index) + "-" + str(parent_index) + ".json")
                run("rubocop-parent-" + str(index) + "-" + str(parent_index),
                    ["bundle", "exec", "rubocop", "--stdin", path, "--format", "json", "--out", str(target)],
                    input=before.stdout, allowed=(0, 1))
                previous = json.loads(target.read_text())["files"][0]["offenses"]
            added, _ = module.classify(previous, candidates[path], before.stdout if before.returncode == 0 else "", new)
            findings.append(added)
        # A finding is introduced only if neither preserved line already had it.
        keys = lambda rows: {json.dumps(row, sort_keys=True) for row in rows}
        introduced = keys(findings[0]) & keys(findings[1])
        results.append({"path": path, "introduced": [json.loads(r) for r in sorted(introduced)]})
    write("merged-ruby-style.json", results)
    assert all(not row["introduced"] for row in results), "New full-cop Ruby offenses remain"

def javascript():
    js = git("diff", "--name-only", "--diff-filter=ACMR", "a24adc6dd8bb660f955b76cce0172ae1638deee2", "HEAD", "--", "app/javascript").splitlines()
    js = [p for p in js if p.endswith((".js", ".vue"))]
    assert js
    import hashlib
    raw = OUT.parent/"eslint-full.private"
    assert not raw.exists()
    try:
        run("eslint", ["pnpm", "exec", "eslint", "--format", "json", "--output-file", str(raw), *js])
    finally:
        if raw.is_file() and not raw.is_symlink():
            data = raw.read_bytes()
            report = json.loads(data)
            summary = []
            for row in report:
                path = row["filePath"]
                assert path.startswith(str(PRODUCT)+"/")
                summary.append(dict(filePath=path, errorCount=row["errorCount"], warningCount=row["warningCount"],
                                    messages=[{key:m.get(key) for key in ("ruleId","severity","line","column","endLine","endColumn","messageId")}
                                              for m in row["messages"]]))
            write("eslint-source-hash.json",dict(sha256=hashlib.sha256(data).hexdigest(),bytes=len(data),files=len(summary)))
            (OUT/"eslint.json").write_text(json.dumps(summary,separators=(",",":")))

def ruby_lint():
    files = git("diff", "--name-only", "--diff-filter=ACMR", "a24adc6dd8bb660f955b76cce0172ae1638deee2", "HEAD", "--", "*.rb").splitlines()
    run("ruby-lint", ["bundle", "exec", "rubocop", "--only", "Lint", "--format", "json", "--out", str(OUT / "ruby-lint.json"), *files])

if __name__=="__main__":
    identity()
    assert git("rev-parse","HEAD")=="13b4cb950176192d0c07ee430d07aa907651a604"
    failures=[]
    for check in (ruby_style,javascript,ruby_lint):
        try:
            check()
        except Exception as exc:
            failures.append(dict(phase=check.__name__,error=type(exc).__name__,message=str(exc)))
    write("static-diagnostics.json",failures)
    assert not git("status","--porcelain")
    if failures: sys.exit(1)
