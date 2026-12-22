// CI-only candidate construction. No registry authentication, push, merge or deploy.
import { spawn, execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import {
  createWriteStream,
  mkdirSync,
  readFileSync,
  readdirSync,
  statfsSync,
  writeFileSync,
} from 'node:fs';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const BUILD_KIT =
  'mirror.gcr.io/moby/buildkit:v0.33.1@sha256:98cc6a3fc46220d00f8224ae483f3274fc874e9be8d7dd1e2e2c5481209228b5';
export const PRODUCT_SHA = '023fdafd65b589dc370a577404c5f55f563eb35e';
const SHA = /^[0-9a-f]{40}$/;
const DIGEST = /^sha256:[0-9a-f]{64}$/;
const requireValue = (condition, message) => {
  if (!condition) throw new Error(message);
};
const git = (...args) => execFileSync('git', args, { encoding: 'utf8' }).trim();
const dockerJSON = (...args) =>
  JSON.parse(execFileSync('docker', args, { encoding: 'utf8' }));

export function identity(env, platform) {
  requireValue(
    platform === 'linux' &&
      env.GITHUB_ACTIONS === 'true' &&
      env.RUNNER_ENVIRONMENT === 'github-hosted',
    'Exclusive hosted Linux runner required'
  );
  requireValue(
    env.GITHUB_REPOSITORY === 'ClaudioHideki/jrc-conversas-lab2' &&
      env.GITHUB_REPOSITORY_ID === '1402004925',
    'Owned LAB2 repository required'
  );
  requireValue(
    env.GITHUB_REF === 'refs/heads/codex/control-desk-visual-image-ci-20261217' &&
      env.GITHUB_EVENT_NAME === 'workflow_dispatch',
    'Explicit Control Desk manual workflow required'
  );
  requireValue(
    env.GITHUB_RUN_ATTEMPT === '1' &&
      /^[1-9][0-9]*$/.test(env.GITHUB_RUN_ID || ''),
    'One owned first attempt required'
  );
  requireValue(
    SHA.test(env.GITHUB_SHA || '') &&
      env.EXPECTED_INFRA_SHA === env.GITHUB_SHA &&
      env.SOURCE_SHA === PRODUCT_SHA &&
      env.JRC_CC_AUTHORIZED_IMAGE_SHA === PRODUCT_SHA,
    'Exact image authorization SHA required'
  );
  return {
    source: PRODUCT_SHA,
    builder: `jrc-cc-image-${env.GITHUB_RUN_ID}-1`,
    image: `ghcr.io/claudiohideki/jrc-conversas-lab2:sha-${PRODUCT_SHA}`,
  };
}

export const previewGates = [
  'core-rspec', 'concurrency-rspec', 'main-integration-rspec', 'culture-concurrency-rspec', 'approvals-backoffice-rspec',
  'core-vitest', 'consolidated-vitest', 'ruby-lint', 'eslint', 'migration-guards', 'migration-source-identity', 'ownership-manifest', 'ownership-manifest-tests'
];

export function verifyProof(raw, digest, source, currentRun) {
  requireValue(
    /^[0-9a-f]{64}$/.test(digest || '') &&
      createHash('sha256').update(raw).digest('hex') === digest,
    'Native proof bytes changed'
  );
  const proof = JSON.parse(raw);
  requireValue(
    proof.source_sha === source &&
      Number.isSafeInteger(proof.native_run) &&
      proof.native_run > 0 &&
      String(proof.native_run) !== currentRun,
    'Independent exact-source native proof required'
  );
  requireValue(
    proof.native_run_completed_successfully === true &&
      proof.native_and_browser_evidence_verified === true,
    'Successful independently verified native evidence required'
  );
  requireValue(
    proof.preview_only === true &&
      proof.blocked_originals === 5 && proof.original_passes === 0 &&
      proof.independent_public_passes === 5 &&
      proof.prior_run === 50163904530 && proof.retest_run === 50174007843 &&
      proof.privacy_cases === 16 && proof.browser_cases === 32 && proof.additional_layout_cases === 36 && proof.restricted_browser_cases === 16 &&
      proof.native_run === 51143936098 && proof.browser_run === 51143978790 &&
      proof.schema_run === 50151648100 &&
      new Set([proof.native_run, proof.browser_run, proof.schema_run, Number(currentRun)]).size === 4 &&
      proof.artifact_sha256 === '29b5c67a102ac9ab4ebe3ded788ea7fd48a881d39afbe26e94a5d59747511a62' && proof.browser_sha256 === '906abe307086e67910916f3d8d0c5dc98c8519a2ae456fad3ca158ef5e27c23a' &&
      proof.schema_sha256 === 'e600c71ecd6cdaa633bb2c1d97fa1b4e25cb573382b7977cefd31b6c03f85d30' &&
      JSON.stringify(proof.all_gates) === JSON.stringify(previewGates) &&
      Object.keys(proof.tests).length === 7 &&
      previewGates.slice(0, 7).every(k => Number.isSafeInteger(proof.tests[k]) && proof.tests[k] > 0),
    'Bound schema, permission, regression and browser reports required'
  );
  requireValue(
    /^[0-9a-f]{64}$/.test(proof.artifact_sha256),
    'Native artifact digest required'
  );
  return proof;
}

export function verifyResourceContract(limits) {
  requireValue(
    limits.startMemory === 8 * 1024 ** 3 &&
      limits.startDisk === 3 * 1024 ** 3 &&
      limits.reserveMemory === 750 * 1024 ** 2 &&
      limits.reserveDisk === 750_000_000 &&
      limits.heapMiB === 6144,
    'Approved resource and child-only heap contract changed'
  );
}

export function ownedBuilderId(current, expected, name) {
  requireValue(
    /^[0-9a-f]{64}$/.test(expected.Id || '') &&
      current.Id === expected.Id &&
      current.Name === '/' + name &&
      current.Config.Image === BUILD_KIT,
    'Builder identity changed; no container stopped'
  );
  return current.Id;
}

function noOtherBuild() {
  for (const pid of readdirSync('/proc').filter(name =>
    /^[0-9]+$/.test(name)
  )) {
    let args;
    try {
      args = readFileSync(`/proc/${pid}/cmdline`)
        .toString()
        .split('\0')
        .filter(Boolean);
    } catch (error) {
      if (['ENOENT', 'EACCES', 'ESRCH'].includes(error.code)) continue;
      throw error;
    }
    requireValue(
      !(
        args.includes('build') &&
        args.some(arg =>
          ['vite', 'vite.js', 'vite.mjs', 'buildctl'].includes(basename(arg))
        )
      ),
      'Another frontend or image build is active; no process was stopped'
    );
    requireValue(
      !(args.includes('buildx') && args.includes('build')),
      'Another Docker build client is active; no process was stopped'
    );
  }
}

export async function execute() {
  const env = process.env;
  const target = identity(env, process.platform);
  const root = resolve(env.JRC_CC_PRODUCT_WORKSPACE);
  requireValue(
    process.cwd() === root && git('rev-parse', 'HEAD') === target.source,
    'Exact fresh product checkout required; the Actions SHA identifies separate infrastructure'
  );
  requireValue(
    git('status', '--porcelain') === '',
    'Source checkout is not clean'
  );
  const proof = verifyProof(
    readFileSync(env.JRC_CC_NATIVE_PROOF),
    env.JRC_CC_NATIVE_PROOF_SHA256,
    target.source,
    env.GITHUB_RUN_ID
  );
  const resource = await import(
    pathToFileURL(join(root, 'script/jrc_vite_build.mjs'))
  );
  verifyResourceContract(resource.LIMITS);
  const temporary = resolve(env.RUNNER_TEMP);
  requireValue(
    temporary !== root && !temporary.startsWith(root + '/'),
    'Output must be outside the source'
  );
  const dockerRoot = execFileSync(
    'docker',
    ['info', '--format', '{{.DockerRootDir}}'],
    { encoding: 'utf8' }
  ).trim();
  const existing = execFileSync(
    'docker',
    [
      'image',
      'ls',
      '--filter',
      `reference=${target.image}`,
      '--format',
      '{{.ID}}',
    ],
    { encoding: 'utf8' }
  ).trim();
  requireValue(
    existing === '',
    'An image already uses this local tag; no image overwritten or build repeated'
  );
  requireValue(
    dockerRoot.startsWith('/'),
    'Actual Docker storage filesystem required'
  );
  const sample = () => {
    const value = resource.sampleResources(root);
    const disks = [root, temporary, dockerRoot].map(path => {
      const fs = statfsSync(path);
      return { path, available: fs.bavail * fs.bsize };
    });
    return {
      ...value,
      diskFree: Math.min(...disks.map(disk => disk.available)),
      disks,
    };
  };
  noOtherBuild();
  const initial = sample();
  requireValue(
    !resource.resourceReason(initial, true),
    resource.resourceReason(initial, true)
  );
  const output = join(temporary, target.builder);
  mkdirSync(output); // Never overwrite, reuse or clean another attempt.
  const result = {
    source_sha: target.source,
    infrastructure_sha: env.GITHUB_SHA,
    native_run: proof.native_run,
    native_artifact_sha256: proof.artifact_sha256,
    image: target.image,
    image_build_started: false,
    build_passed: false,
    published: false,
    initial,
    minimum_memory: initial.availableMemory,
    minimum_disk: initial.diskFree,
  };
  const observe = () => {
    const current = sample();
    result.minimum_memory = Math.min(
      result.minimum_memory,
      current.availableMemory
    );
    result.minimum_disk = Math.min(result.minimum_disk, current.diskFree);
    return current;
  };
  const container = `buildx_buildkit_${target.builder}0`;
  let ownedBuilder;
  const started = Date.now();
  async function command(args, name) {
    const log = createWriteStream(join(output, name), { flags: 'wx' });
    const child = spawn('docker', args, {
      cwd: root,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.pipe(log, { end: false });
    child.stderr.pipe(log, { end: false });
    let failure;
    let escalation;
    const stop = reason => {
      if (failure) return;
      failure = reason;
      child.kill('SIGTERM'); // Only this invocation's owned client handle.
      escalation = setTimeout(() => child.kill('SIGKILL'), 10_000);
      escalation.unref();
    };
    const watch = setInterval(() => {
      try {
        const current = observe();
        const reason = resource.resourceReason(current);
        if (reason || Date.now() - started > 60 * 60_000)
          stop(reason || 'Owned build deadline reached');
      } catch {
        stop('Resource measurement failed');
      }
    }, 500);
    const outcome = await new Promise(resolveOutcome => {
      child.once('error', error => resolveOutcome({ error }));
      child.once('close', (code, signal) => resolveOutcome({ code, signal }));
    });
    clearInterval(watch);
    clearTimeout(escalation);
    await new Promise(resolveLog => log.end(resolveLog));
    requireValue(
      !failure && !outcome.error && outcome.code === 0,
      failure || `${name} failed`
    );
  }
  try {
    await command(
      [
        'buildx',
        'create',
        '--name',
        target.builder,
        '--driver',
        'docker-container',
        '--driver-opt',
        `image=${BUILD_KIT}`,
        '--bootstrap',
      ],
      'builder.log'
    );
    ownedBuilder = dockerJSON('inspect', container)[0];
    requireValue(
      ownedBuilder.Name === '/' + container &&
        ownedBuilder.Config.Image === BUILD_KIT &&
        ownedBuilder.State.Running,
      'Owned pinned BuildKit identity required'
    );
    noOtherBuild();
    requireValue(
      !resource.resourceReason(observe(), true),
      'Resources no longer meet build admission'
    );
    result.image_build_started = true;
    await command(
      [
        'buildx',
        'build',
        '--builder',
        target.builder,
        '--platform',
        'linux/amd64',
        '--load',
        '--tag',
        target.image,
        '--label',
        `org.opencontainers.image.revision=${target.source}`,
        '--label',
        `io.jrc.control-desk.native-run=${proof.native_run}`,
        '--build-arg',
        `GIT_SHA=${target.source}`,
        '--metadata-file',
        join(output, 'metadata.json'),
        '--iidfile',
        join(output, 'image-id.txt'),
        '-f',
        'docker/Dockerfile',
        '.',
      ],
      'build.log'
    );
    const image = dockerJSON('image', 'inspect', target.image)[0];
    const metadata = JSON.parse(readFileSync(join(output, 'metadata.json')));
    const imageId = readFileSync(join(output, 'image-id.txt'), 'utf8').trim();
    requireValue(
      DIGEST.test(imageId) &&
        image.Id === imageId &&
        DIGEST.test(metadata['containerimage.digest']),
      'Image content identity mismatch'
    );
    requireValue(
      image.Os === 'linux' &&
        image.Architecture === 'amd64' &&
        image.Config.Labels['org.opencontainers.image.revision'] ===
          target.source,
      'Image source or architecture mismatch'
    );
    requireValue(
      !image.Config.Env.some(
        value => value.startsWith('NODE_OPTIONS=') && value.includes('6144')
      ),
      'Frontend compilation heap must not become a runtime environment setting'
    );
    requireValue(
      git('rev-parse', 'HEAD') === target.source &&
        git('status', '--porcelain') === '',
      'Source changed during construction'
    );
    requireValue(
      !resource.resourceReason(observe()),
      'Resource reserve reached at build completion'
    );
    Object.assign(result, {
      build_passed: true,
      image_config_digest: imageId,
      local_manifest_digest: metadata['containerimage.digest'],
      registry_digest: null,
      smoke_tests_pending: true,
    });
  } catch (error) {
    result.error = error.message;
    if (ownedBuilder) {
      const current = dockerJSON('inspect', container)[0];
      const id = ownedBuilderId(current, ownedBuilder, container);
      execFileSync('docker', ['stop', '--time', '10', id], { stdio: 'ignore' });
      result.stopped_only_owned_builder = true;
    }
  } finally {
    result.seconds = Math.round((Date.now() - started) / 1000);
    try {
      result.final = observe();
    } catch {
      result.build_passed = false;
      result.final_measurement_failed = true;
    }
    writeFileSync(
      join(output, 'result.json'),
      JSON.stringify(result, null, 2) + '\n',
      { flag: 'wx' }
    );
    console.log(JSON.stringify(result));
  }
  return result.build_passed ? 0 : 1;
}

if (
  process.argv[1] &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url)
) {
  if (process.argv.slice(2).join(' ') !== '--execute')
    console.log(
      JSON.stringify({
        requires_explicit_verified_manual_workflow: true,
        image_build_started: false,
      })
    );
  else
    execute()
      .then(code => {
        process.exitCode = code;
      })
      .catch(error => {
        console.error(error.message);
        process.exitCode = 1;
      });
}
