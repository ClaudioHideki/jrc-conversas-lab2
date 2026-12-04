"""Offline evidence verification only. Does not fetch, build or publish anything."""
import argparse
import hashlib
import json
from pathlib import Path

from verify_native_evidence import (
    VerifiedArchive, require, validate_artifact, validate_run, verify_reports,
)


def verify_bundle(run, jobs, artifact, archive, *, source, native_run, current_run,
                  artifact_id, digest, inventory):
    require(jobs['total_count'] == len(jobs['jobs']) and 1 <= len(jobs['jobs']) <= 2, 'Complete bounded API response required')
    validate_run(run, jobs['jobs'], source, native_run, current_run)
    validate_artifact(artifact, source, native_run, artifact_id, digest, archive.stat().st_size)
    reader = VerifiedArchive(archive, digest)
    try:
        reports = verify_reports(reader.read, inventory)
    finally:
        reader.close()
    return {
        'source_sha': source, 'native_run': native_run,
        'native_job': next(job['id'] for job in jobs['jobs'] if job['name'] == 'native'),
        'non_native_conditional_jobs': [
            {'id': job['id'], 'name': job['name'], 'conclusion': job['conclusion'], 'counted_as_approval': False}
            for job in jobs['jobs'] if job['name'] != 'native'
        ],
        'artifact_id': artifact_id, 'artifact_sha256': digest,
        'native_run_completed_successfully': True,
        'native_and_browser_evidence_verified': True,
        'reports': reports,
        'not_a_new_test_execution': True,
        'not_external_homologation': True,
        'does_not_build_or_publish_an_image': True,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('run', 'jobs', 'artifact', 'archive', 'output'):
        parser.add_argument('--' + name, required=True, type=Path)
    parser.add_argument('--source', required=True)
    parser.add_argument('--native-run', required=True, type=int)
    parser.add_argument('--current-run', required=True, type=int)
    parser.add_argument('--artifact-id', required=True, type=int)
    parser.add_argument('--artifact-sha256', required=True)
    args = parser.parse_args()
    require(not args.output.exists(), 'Existing proof must not be overwritten')
    inventory = json.loads(Path(__file__).with_name('evidence_inventory.json').read_text())
    proof = verify_bundle(
        json.loads(args.run.read_text()), json.loads(args.jobs.read_text()),
        json.loads(args.artifact.read_text()), args.archive,
        source=args.source, native_run=args.native_run, current_run=args.current_run,
        artifact_id=args.artifact_id, digest=args.artifact_sha256, inventory=inventory,
    )
    proof['input_sha256'] = {
        name: hashlib.sha256(getattr(args, name).read_bytes()).hexdigest()
        for name in ('run', 'jobs', 'artifact')
    }
    payload = (json.dumps(proof, indent=2, ensure_ascii=False) + '\n').encode()
    with args.output.open('xb') as stream:
        stream.write(payload)
    print(json.dumps({'source_sha': args.source, 'native_run': args.native_run,
                      'proof': str(args.output), 'sha256': hashlib.sha256(payload).hexdigest(),
                      'native_reports': len(proof['reports']['native']),
                      'Vue_reports': len(proof['reports']['Vue']),
                      'Chrome_cases': proof['reports']['Chrome']['cases'],
                      'image_build_started': False}))


if __name__ == '__main__':
    main()
