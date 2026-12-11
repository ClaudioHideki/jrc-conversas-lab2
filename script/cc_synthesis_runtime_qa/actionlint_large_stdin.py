"""Run unchanged lint checks with the official stdin deadlock fix, only in owned CI."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import time
import urllib.request

BASE = "914e7df21a07ef503a81201c76d2b11c789d3fca"  # official v1.7.12
FIX = "fd33e9f582a01a02885c93ae3775e1190cf63653"  # merged upstream PR 651
BEFORE = "93431096768939a34aad0b5a7656ff39afc02d6944ce5f2d398e0e52c043ac72"
AFTER = "831c72bdf8e395e12102d910b235ef613afa4f59b38e5a42c6fefe766cc29788"
GO_MOD = "858b82eb613822def66e73aefca4c97189cfea3a25706854be03b6737c818818"
REPORT = Path("/tmp/call-center-actionlint-stdin.json")

def sha(data):
    return hashlib.sha256(data).hexdigest()

def command(args, cwd, name, timeout=120, expected=0):
    """Timeouts affect only the new process group owned by this command."""
    started = time.monotonic()
    process = subprocess.Popen(args, cwd=cwd, stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, text=True, start_new_session=True)
    timed_out = False
    try:
        output, _ = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        os.killpg(process.pid, signal.SIGQUIT)
        try:
            output, _ = process.communicate(timeout=5)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            output, _ = process.communicate(timeout=5)
    path = Path("/tmp/call-center-actionlint-" + name + ".txt")
    path.write_text(output)
    receipt = {"command": args, "exit_code": process.returncode, "timed_out": timed_out,
               "seconds": round(time.monotonic()-started, 3), "log": str(path),
               "log_sha256": sha(output.encode())}
    print(json.dumps(receipt), flush=True)
    if expected == "timeout":
        assert timed_out, "Regression did not reproduce old stdin deadlock"
    else:
        assert not timed_out and process.returncode == expected, receipt
    return receipt, output

def upstream(path, expected):
    url = "https://raw.githubusercontent.com/rhysd/actionlint/" + FIX + "/" + path
    with urllib.request.urlopen(url, timeout=30) as response:
        data = response.read(1024*1024)
    assert sha(data) == expected, path
    return data

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--old-binary", required=True)
    parser.add_argument("--workflow", action="append", required=True)
    args = parser.parse_args()
    assert os.environ["RUNNER_ENVIRONMENT"] == "github-hosted"
    assert os.environ["GITHUB_REPOSITORY"] == "ClaudioHideki/jrc-conversas-lab2"
    assert os.environ["PRODUCT_SHA"] == "ce03b30b27cf8a9d0ca1df0b15d3eb02f8ecbf74"
    assert shutil.which("go") and shutil.which("shellcheck")
    root = Path(os.environ["RUNNER_TEMP"]) / "actionlint-stdin-fix"
    assert not root.exists()
    root.mkdir()
    report = {"format":1, "base_source_sha":BASE, "official_fix_sha":FIX, "source_file_before_sha256":BEFORE,
              "source_file_after_sha256":AFTER, "shellcheck_enabled":True, "product_modified":False,
              "checks":[], "approved":False}
    try:
        command(["git","init","--quiet"], root, "init")
        command(["git","fetch","--quiet","--depth=1","https://github.com/rhysd/actionlint.git",BASE], root, "fetch")
        command(["git","checkout","--quiet","--detach","FETCH_HEAD"], root, "checkout")
        assert subprocess.check_output(["git","rev-parse","HEAD"],cwd=root,text=True).strip() == BASE
        assert sha((root/"process.go").read_bytes()) == BEFORE
        assert sha((root/"go.mod").read_bytes()) == GO_MOD
        fixed = upstream("process.go", AFTER)
        assert b'cmd.Stdin = strings.NewReader(e.stdin)' in fixed
        assert b'cmd.StdinPipe()' not in fixed.replace(b'// after Start(). Writing to cmd.StdinPipe()', b'')
        (root/"process.go").write_bytes(fixed)
        assert subprocess.check_output(["git","diff","--name-only"],cwd=root,text=True).splitlines() == ["process.go"]
        # The only production difference from v1.7.12 is the exact merged official process.go.
        regression = root/"jrc_large_stdin_test.go"
        regression.write_text("""package actionlint
import ("bytes"; "fmt"; "strings"; "sync"; "testing")
func TestProcessJrcOversizeStdin(t *testing.T) {
 for _, size := range []int{4096,65536,262144,1048576} {
  for _, combined := range []bool{false,true} {
   t.Run(fmt.Sprintf("%d_combined_%v",size,combined),func(t *testing.T) {
    payload:=strings.Repeat("x",size)
    var wg sync.WaitGroup
    for i:=0;i<5;i++ { wg.Add(1); go func() { defer wg.Done()
     cmd:=cmdExecution{cmd:"cat",stdin:payload,combineOutput:combined}
     output,err:=cmd.run()
     if err!=nil {t.Errorf("cat: %v",err)}
     if !bytes.Equal(output,[]byte(payload)) {t.Errorf("stdin data changed")}
    }() }; wg.Wait()
   })
  }
 }
}
""")
        check, output = command(["go","test","-mod=readonly","-json","-run","^TestProcess","-count=1","-timeout","60s","."],
                                root, "go-process-regression", timeout=240)
        events = [json.loads(line) for line in output.splitlines() if line.startswith("{")]
        passed = [e["Test"] for e in events if e.get("Test") and e["Action"]=="pass"]
        assert passed and len([x for x in passed if x.startswith("TestProcessJrcOversizeStdin/")])==8
        assert not [e for e in events if e["Action"] in ("fail","skip")], "Zero skipped or failed process tests required"
        report["go_process_tests_passed"] = passed
        report["checks"].append(check)
        binary = root/"actionlint-fixed"
        check,_ = command(["go","build","-mod=readonly","-trimpath","-o",str(binary),"./cmd/actionlint"],
                           root,"build", timeout=240)
        report["checks"].append(check)
        report["binary_sha256"] = sha(binary.read_bytes())
        repro = root/"stdin-regression.yml"
        # >256 KiB, above the Linux buffer, with meaningful ShellCheck input.
        repro.write_text("on: push\njobs:\n  lint:\n    runs-on: ubuntu-latest\n    steps:\n      - run: |\n"+
                         "".join('          echo "pad %05d aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"\n'%i for i in range(4400)))
        assert repro.stat().st_size > 262144
        report["checks"].append(command([str(Path(args.old_binary).resolve()),str(repro)],root,"old-red",timeout=5,expected="timeout")[0])
        report["checks"].append(command([str(binary),str(repro)],root,"fixed-green")[0])
        invalid = root/"shellcheck-must-reject.yml"
        invalid.write_text('on: push\njobs:\n  lint:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo $unquoted\n')
        check, output = command([str(binary),str(invalid)],root,"shellcheck-negative",expected=1)
        assert "SC2086" in output, "ShellCheck must still reject unquoted variable"
        report["checks"].append(check)
        for index, workflow in enumerate(args.workflow):
            path = Path(workflow).resolve()
            assert path.is_file()
            check,_ = command([str(binary),str(path)],path.parent.parent.parent,
                               "workflow-"+str(index+1),timeout=120)
            report["checks"].append(check)
        assert sha((root/"process.go").read_bytes())==AFTER
        assert sha((root/"go.mod").read_bytes())==GO_MOD
        report["approved"] = True
    finally:
        REPORT.write_text(json.dumps(report,indent=2)+"\n")
        print(json.dumps({"actionlint_report":str(REPORT),"approved":report["approved"]}),flush=True)

if __name__=="__main__":
    main()
