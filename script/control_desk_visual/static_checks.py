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
    # The Rails dumper emits a block even when the only column is the primary key.
    # Retain syntax and every Lint cop. Accept only the already reloaded, byte-identical generated form.
    schema = "db/schema.rb"
    assert schema in files
    assert (PRODUCT / schema).read_bytes() == subprocess.check_output(["git","show","13b4cb950176192d0c07ee430d07aa907651a604:"+schema],cwd=PRODUCT)
    run("schema-syntax", ["bundle", "exec", "ruby", "-c", schema])
    check = OUT/"rails-dumper-lint.json"
    status = run("rails-dumper-lint", ["bundle","exec","rubocop","--only","Lint","--format","json","--out",str(check),schema],allowed=(0,1))
    inspected = json.loads(check.read_text())
    assert inspected["summary"]["inspected_file_count"] == 1
    row, = inspected["files"]
    assert row["path"].removeprefix("./") == schema
    if status:
        issue, = row["offenses"]
        line = issue["location"]["start_line"] - 1
        assert issue["cop_name"] == "Lint/EmptyBlock" and (PRODUCT/schema).read_text().splitlines()[line:line+2] == ["  create_table \"jrc_contact_center_ending_scope_accounts\", primary_key: \"account_id\", id: :bigint, default: nil, comment: \"jrc_cc_ending_action_scopes_v1:b930f5ca3754d6a9ea97fb0e1e064fdeb25265f4b9a5eb42decc0da111f0b3bb\", force: :cascade do |t|", "  end"]
    else: assert not row["offenses"]
    files.remove(schema)
    run("ruby-lint", ["bundle", "exec", "rubocop", "--only", "Lint", "--format", "json", "--out", str(OUT / "ruby-lint.json"), *files])
    stats=json.loads((OUT / "ruby-lint.json").read_text())["summary"]
    assert stats["offense_count"]==0 and stats["inspected_file_count"]==len(files)

if __name__=="__main__":
    identity()
    assert git("rev-parse","HEAD")=="a3c49ce1685677f69c2819d1aa5898a1e36391c2"
    failures=[]
    for check in (ruby_style,javascript,ruby_lint):
        try:
            check()
        except Exception as exc:
            failures.append(dict(phase=check.__name__,error=type(exc).__name__,message=str(exc)))
    write("static-diagnostics.json",failures)
    assert not git("status","--porcelain")
    if failures: sys.exit(1)
