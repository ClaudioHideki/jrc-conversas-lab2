"""Read-only image-admission verification. Never builds or publishes."""
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import stat
import zipfile

REPOSITORY = 'ClaudioHideki/jrc-conversas-lab2'
REPOSITORY_ID = 1402004925
BRANCH = 'codex/control-desk-homologacao-20261202'
WORKFLOW = '.github/workflows/call-center-administration.yml'
REQUIRED_STEPS = (
    'Confirm immutable identity and disposable resources',
    'Preserve migration identities and unchanged historical source',
    'Incremental Ruby lint without suppressing new offenses',
    'Require positive examples and zero failures, pending or outside errors',
    'Syntax and migration timestamp protections',
    'Require human review source, installation and native reports',
    'Guarded build of real CSS and components for the isolated Chrome test',
    'Require actual Chrome bootstrap before the full UI assertions',
    'Chrome desktop and mobile, real CSS and PostgreSQL persistence',
    'Preserve source identity',
)


class EvidenceError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise EvidenceError(message)


def positive_integer(value):
    return type(value) is int and value > 0


def zero_integer(value):
    return type(value) is int and value == 0


def validate_run(run, jobs, source, run_id, current_run_id):
    require(re.fullmatch('[0-9a-f]{40}', source or '') is not None, 'Exact product SHA required')
    require(positive_integer(run_id) and run_id != current_run_id, 'Independent prior native run required')
    require(run['id'] == run_id and run['head_sha'] == source and run['head_branch'] == BRANCH, 'Native run origin mismatch')
    require(run['path'] == WORKFLOW and run['event'] == 'push' and run['run_attempt'] == 1, 'Unexpected native workflow or attempt')
    require(run['status'] == 'completed' and run['conclusion'] == 'success', 'Native run is not approved')
    for field in ('repository', 'head_repository'):
        require(run[field]['id'] == REPOSITORY_ID and run[field]['full_name'] == REPOSITORY, 'Repository identity mismatch')
    native = [job for job in jobs if job['name'] == 'native']
    require(len(native) == 1, 'Exactly one native job required; inherited or duplicate identities are not accepted')
    others = [job for job in jobs if job['name'] != 'native']
    require(len(others) <= 1, 'Unexpected extra native workflow jobs')
    for other in others:
        require(other['name'] == 'image_candidate' and other['run_id'] == run_id and other['head_sha'] == source, 'Unexpected extra job identity')
        require(other['status'] == 'completed' and other['conclusion'] == 'skipped' and other['steps'] == [], 'Image job was not an unexecuted conditional placeholder')
        require(other.get('runner_id') in (None, 0) and not other.get('runner_name'), 'Skipped image job had a runner; contradictory evidence')
    job = native[0]
    require(job['run_id'] == run_id and job['head_sha'] == source, 'Native job source mismatch')
    require(job['status'] == 'completed' and job['conclusion'] == 'success', 'Native job is not approved')
    for name in REQUIRED_STEPS:
        steps = [step for step in job['steps'] if step['name'] == name]
        require(len(steps) == 1 and steps[0]['status'] == 'completed' and steps[0]['conclusion'] == 'success', 'Required native step missing or unapproved: ' + name)
    require(not any(step['conclusion'] in ('failure', 'cancelled', 'timed_out') for step in job['steps']), 'Contradictory native step result')


def validate_artifact(artifact, source, run_id, artifact_id, digest, size):
    require(positive_integer(artifact_id) and artifact['id'] == artifact_id, 'Artifact identity mismatch')
    require(artifact['name'] == 'call-center-native-' + source, 'Artifact name mismatch')
    require(artifact['expired'] is False, 'Expired artifact is not accepted')
    require(positive_integer(size) and artifact['size_in_bytes'] == size, 'Artifact size mismatch')
    require(re.fullmatch('[0-9a-f]{64}', digest or '') is not None and artifact['digest'] == 'sha256:' + digest, 'Remote artifact digest mismatch')
    origin = artifact['workflow_run']
    require(origin['id'] == run_id and origin['head_sha'] == source and origin['head_branch'] == BRANCH, 'Artifact run origin mismatch')
    require(origin['repository_id'] == origin['head_repository_id'] == REPOSITORY_ID, 'Artifact repository identity mismatch')


class VerifiedArchive:
    def __init__(self, path, expected_digest):
        require(re.fullmatch('[0-9a-f]{64}', expected_digest or '') is not None, 'Exact artifact SHA-256 required')
        digest = hashlib.sha256()
        with Path(path).open('rb') as stream:
            for chunk in iter(lambda: stream.read(256 * 1024), b''):
                digest.update(chunk)
        require(digest.hexdigest() == expected_digest, 'Artifact digest mismatch')
        self.bundle = zipfile.ZipFile(path)
        try:
            infos = self.bundle.infolist()
            self.names = [entry.filename for entry in infos]
            require(len(self.names) == len(set(self.names)), 'Duplicate archive entries')
            require(sum(entry.file_size for entry in infos) <= 1024 ** 3, 'Uncompressed artifact exceeds bounded admission')
            require(all(not stat.S_ISLNK(entry.external_attr >> 16) for entry in infos), 'Archive symlinks are not accepted')
        except BaseException:
            self.bundle.close()
            raise

    def close(self):
        self.bundle.close()

    def read(self, name):
        matches = [entry for entry in self.names if entry == name or entry.endswith('/' + name)]
        require(len(matches) == 1, 'Missing or ambiguous report: ' + name)
        entry = self.bundle.getinfo(matches[0])
        require(0 < entry.file_size <= 32 * 1024 ** 2, 'Report exceeds bounded admission: ' + name)
        with self.bundle.open(entry) as stream:
            raw = stream.read(32 * 1024 ** 2 + 1)
        require(len(raw) == entry.file_size, 'Report size mismatch: ' + name)
        return json.loads(raw), hashlib.sha256(raw).hexdigest()


def verify_native(data, name, expected_count=None):
    summary, examples = data['summary'], data['examples']
    require(positive_integer(summary['example_count']), 'No native examples: ' + name)
    require(all(zero_integer(summary[key]) for key in ('failure_count', 'pending_count', 'errors_outside_of_examples_count')), 'Native failures, pending or outside errors: ' + name)
    require(len(examples) == summary['example_count'] and len({row['id'] for row in examples}) == len(examples), 'Native case inventory mismatch: ' + name)
    require(all(row['status'] == 'passed' and not row.get('exception') for row in examples), 'Unapproved native example: ' + name)
    if expected_count is not None:
        require(summary['example_count'] == expected_count, 'Required focused native coverage mismatch: ' + name)
    return summary['example_count']


def verify_vue(data, name, expected_count=None):
    count = data['numTotalTests']
    require(positive_integer(count) and data['numPassedTests'] == count, 'No complete positive Vue execution: ' + name)
    require(all(zero_integer(data[key]) for key in ('numFailedTests', 'numPendingTests')), 'Vue failures or pending: ' + name)
    cases = [case for file in data['testResults'] for case in file['assertionResults']]
    require(len(cases) == count and all(case['status'] == 'passed' and not case.get('failureMessages') for case in cases), 'Vue case inventory mismatch: ' + name)
    require(all(file['status'] == 'passed' and file['assertionResults'] for file in data['testResults']), 'Unapproved Vue file: ' + name)
    if expected_count is not None:
        require(count == expected_count, 'Required focused Vue coverage mismatch: ' + name)
    if name == 'call-center-vitest.json':
        require(len(data['testResults']) == 214, 'Broad Vue file coverage must be retained')
        require(len({file['name'] for file in data['testResults']}) == 214, 'Broad Vue file identities must be unique')
    return count


def verify_chrome(data, inventory):
    stats = data['stats']
    require(stats['expected'] == inventory['expected_Chrome'] and all(zero_integer(stats[key]) for key in ('skipped', 'unexpected', 'flaky')), 'Chrome matrix is incomplete or unapproved')
    require(not data.get('errors'), 'Chrome outside-test errors')
    cases = []
    identities = set()

    def visit(suite):
        for spec in suite.get('specs', []):
            for case in spec.get('tests', []):
                require(case['projectName'] in inventory['projects'], 'Unknown Chrome project')
                require(isinstance(spec['id'], str) and bool(spec['id']), 'Chrome spec identity required')
                require(isinstance(spec['file'], str) and bool(spec['file']), 'Chrome source file required')
                require(isinstance(spec['title'], str) and bool(spec['title']), 'Chrome case title required')
                identity = (spec['file'], spec['id'], case['projectName'])
                require(identity not in identities, 'Duplicate Chrome logical identity')
                identities.add(identity)
                require(case['status'] == 'expected' and len(case['results']) == 1, 'Chrome retries or inherited/nonpassing cases are not accepted')
                require(case['results'][0]['status'] == 'passed' and not case['results'][0].get('errors'), 'Chrome result mismatch')
                cases.append(case['projectName'])
        for child in suite.get('suites', []):
            visit(child)

    for suite in data['suites']:
        visit(suite)
    require(len(cases) == inventory['expected_Chrome'], 'Chrome logical case inventory mismatch')
    require(Counter(cases) == {project: inventory['per_project'] for project in inventory['projects']}, 'Chrome per-project coverage mismatch')
    return len(cases)


def verify_reports(reader, inventory):
    require(len(set(inventory['native_reports'])) == len(inventory['native_reports']) == 74, 'The 74-report native inventory must be retained')
    require(len(set(inventory['Vue_reports'])) == len(inventory['Vue_reports']) == 15, 'The 15-report Vue inventory must be retained')
    proof = {'native': [], 'Vue': [], 'do_not_sum_overlapping_reports': True, 'not_external_homologation': True}
    for name in inventory['native_reports']:
        data, digest = reader(name)
        count = verify_native(data, name, inventory['prepared_expected_quality_counts'].get(name))
        proof['native'].append({'name': name, 'examples': count, 'sha256': digest})
    for name in inventory['Vue_reports']:
        data, digest = reader(name)
        count = verify_vue(data, name, inventory['prepared_expected_Vue_counts'].get(name))
        proof['Vue'].append({'name': name, 'examples': count, 'sha256': digest})
    data, digest = reader('call-center-native-e2e/results.json')
    proof['Chrome'] = {'cases': verify_chrome(data, inventory), 'sha256': digest}
    return proof


if __name__ == '__main__':
    raise SystemExit('Use verify_native_evidence_bundle.py with independently retrieved immutable evidence; no standalone build or publication is enabled.')
