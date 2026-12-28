#!/usr/bin/env bash
set -euo pipefail
candidate="$IMAGE"
! docker image inspect "$candidate" >/dev/null 2>&1 || exit 1
docker image load -i "$RUNNER_TEMP/image.tar.gz"
python3 - <<'PY'
import json,os,subprocess,pathlib
r=pathlib.Path(os.environ['RUNNER_TEMP'])
m=json.loads((r/'manifest.json').read_bytes())
i=json.loads(subprocess.check_output(['docker','image','inspect',m['tag']]))[0]
assert i['Id']==m['image_id'] and i['Os']=='linux' and i['Architecture']=='amd64'
print('DOCKER_INSPECT',{'bytes_build':m['image_bytes'],'bytes_restored':i['Size'],'layers':len(i['RootFS']['Layers']),'same_diff_ids':i['RootFS']['Layers']==m['diff_ids']},flush=True)
assert i['RootFS']['Layers']==m['diff_ids'] and len(m['diff_ids'])==m['layers']==13
# Digest each archived tar uncompressed, independently of Docker's storage accounting.
import tarfile, hashlib, gzip, shutil
target=r/'image.tar.gz'
with tarfile.open(target,'r:gz') as archive:
    entries=json.load(archive.extractfile('manifest.json'))
    assert len(entries)==1 and entries[0]['RepoTags']==[m['tag']]
    config=archive.extractfile(entries[0]['Config']).read()
    assert 'sha256:'+hashlib.sha256(config).hexdigest()==i['Id']
    assert json.loads(config)['rootfs']['diff_ids']==m['diff_ids']
files=entries[0]['Layers']
assert len(files)==m['layers']
verified={}
with tarfile.open(target,'r|gz') as archive:
    for entry in archive:
        if entry.name not in files: continue
        assert entry.isfile() and entry.name not in verified
        part=r/'one-layer'
        with part.open('wb') as out:
            shutil.copyfileobj(archive.extractfile(entry),out)
        with part.open('rb') as inp:
            magic=inp.read(4)
            inp.seek(0)
            if magic[:2]==b'\x1f\x8b':
                with gzip.GzipFile(fileobj=inp) as u:
                    checksum=hashlib.file_digest(u,'sha256')
            elif magic==bytes.fromhex('28b52ffd'):
                proc=subprocess.Popen(['zstd','-dc',str(part)],stdout=subprocess.PIPE)
                checksum=hashlib.sha256()
                while chunk:=proc.stdout.read(1048576):
                    checksum.update(chunk)
                assert proc.wait()==0
            else:
                checksum=hashlib.file_digest(inp,'sha256')
        verified[entry.name]='sha256:'+checksum.hexdigest()
        part.unlink()
assert [verified[f] for f in files]==m['diff_ids']
print('LAYER_CONTENT_OK',len(files),flush=True)
(r/'layers.json').write_text(json.dumps(dict(uncompressed_diff_ids=m['diff_ids'],build_inspect_bytes=m['image_bytes'],restored_inspect_bytes=i['Size'])))
assert i['Config']['Labels']['org.opencontainers.image.revision']==m['source_sha']
assert i['Config']['Labels']['org.opencontainers.image.source']=='https://github.com/'+m['repository']
assert i['Config']['Labels']['io.jrc.control-desk.native-run']=='52337808069'
print('INDEPENDENT_LOAD_OK',i['Id'],len(m['diff_ids']))
PY
