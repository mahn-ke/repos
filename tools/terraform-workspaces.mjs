// One Terraform workspace per service (see infrastructure/workspaces.tf).
//
//   list              which workspaces a change has to plan (called by the shared deploy template)
//   guard <workspace> refuse to plan a workspace whose state is still in the default workspace
//   migrate <keys>    move services from the default workspace into their own ("all" or a comma list)
//   delete-backups    delete the migration-backup-* workspaces once every service is migrated
//
// State files hold secrets: they stay in the runner's temporary directory and are never uploaded.
import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync, chmodSync, copyFileSync, cpSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { protectedRepository } from './generated-config.mjs';

export const sharedWorkspace = 'default';
const serviceModules = ['general', 'subdomain', 'oauth_client', 'nodejs'];
const sharedModules = ['highscores_console_oauth', 'wger_oauth_reports'];
// Changes here affect only what the default workspace manages
const sharedOnlyFiles = [/^infrastructure\/shared\.tf$/, /^infrastructure\/modules\/(console_oauth|wger_oauth)\//];

export const monitorKey = key => key.replaceAll('-', '.');

// files: paths changed between base and head, or null when unknown (plan everything)
export function classifyChanges(files) {
  if (!files) return { all: true, services: false };
  let all = false;
  let services = false;
  for (const file of files) {
    if (!file.startsWith('infrastructure/')) continue;
    if (file === 'infrastructure/services.tf') services = true;
    else if (!sharedOnlyFiles.some(pattern => pattern.test(file))) all = true;
  }
  return { all, services };
}

// Services whose fingerprint differs, including added and removed ones
export function changedServices(base, head) {
  return [...new Set([...Object.keys(base), ...Object.keys(head)])].filter(key => base[key] !== head[key]).sort();
}

export const isMigrationBackup = name => /^migration-backup-\d+$/.test(name);

// Workspaces that still hold state for a service no longer in services.tf. Only the run whose
// commit range removes a service would plan it otherwise; if that run fails, or a later run is
// started by hand (no base to compare), the service's repository and resources stay forever.
export function orphanedWorkspaces(remote, head) {
  return (remote || []).filter(name => name !== sharedWorkspace && !isMigrationBackup(name) && !(name in head)).sort();
}

export function planWorkspaces({ files, base, head, orphans = [] }) {
  const { all, services } = classifyChanges(files);
  let keys = [];
  if (all) keys = [...new Set([...Object.keys(base || {}), ...Object.keys(head)])].sort();
  else if (services) keys = changedServices(base, head);
  // Planning an orphan destroys what is left of it; applying still needs the production approval
  keys = [...new Set([...keys, ...orphans])].sort();
  // The default workspace is cheap (a few resources) and keeps one stable plan per run
  return [sharedWorkspace, ...keys.filter(key => key !== sharedWorkspace)];
}

const topModule = /^module\.([a-z_]+)\[("(?:[^"\\]|\\.)*")\]/;

// The state addresses that belong to one service: its module instances and its root resources
export function serviceAddresses(state, key) {
  const addresses = new Set();
  for (const resource of state.resources || []) {
    if (resource.module) {
      const match = resource.module.match(topModule);
      if (match && serviceModules.includes(match[1]) && JSON.parse(match[2]) === key) {
        addresses.add(`module.${match[1]}[${JSON.stringify(key)}]`);
      }
      continue;
    }
    const wanted = resource.type === 'github_repository_topics' && resource.name === 'repo_topics' ? key
      : resource.type === 'uptimekuma_monitor_http' && resource.name === 'http_monitor' ? monitorKey(key) : null;
    if (wanted === null || resource.mode !== 'managed') continue;
    if ((resource.instances || []).some(instance => instance.index_key === wanted)) {
      addresses.add(`${resource.type}.${resource.name}[${JSON.stringify(wanted)}]`);
    }
  }
  return [...addresses].sort();
}

export function stateServiceKeys(state) {
  const keys = new Set();
  for (const resource of state.resources || []) {
    const match = resource.module?.match(topModule);
    if (match && match[1] === 'general') keys.add(JSON.parse(match[2]));
  }
  return [...keys].sort();
}

// Addresses (as `terraform state list` prints them) that the default workspace must no longer hold
export function pendingInDefault(addresses) {
  return addresses.filter(address =>
    /^module\.(general|subdomain|oauth_client|nodejs)\[/.test(address)
    || /^(github_repository_topics\.repo_topics|uptimekuma_monitor_http\.http_monitor)\[/.test(address)
    || new RegExp(`^module\\.(${sharedModules.join('|')})\\.`).test(address));
}

export function guardMessage(workspace, ownAddresses, defaultAddresses) {
  const migration = 'run the "Migrate Terraform state to one workspace per service" workflow first';
  if (workspace === sharedWorkspace) {
    const pending = pendingInDefault(defaultAddresses);
    return pending.length ? `The default workspace still holds ${pending.length} per-service resources; ${migration}` : null;
  }
  const prefix = `module.general[${JSON.stringify(workspace)}].`;
  if (defaultAddresses.some(address => address.startsWith(prefix))) {
    return ownAddresses.length
      ? `${workspace} is in both its own and the default workspace; resolve the state by hand before planning`
      : `${workspace} is still in the default workspace; planning its own empty workspace would recreate it; ${migration}`;
  }
  return null;
}

function run(command, args, options = {}) {
  return execFileSync(command, args, {
    encoding: 'utf8', maxBuffer: 256 * 1024 * 1024, stdio: ['ignore', 'pipe', 'inherit'], ...options,
    env: { ...process.env, ...options.env },
  });
}
const terraform = (args, options = {}) => run('terraform', args, options);
const lines = text => text.split('\n').map(line => line.trim()).filter(Boolean);

function output(name, value) {
  if (process.env.GITHUB_OUTPUT) appendFileSync(process.env.GITHUB_OUTPUT, `${name}=${value}\n`);
  console.log(`${name}=${value}`);
}
function summary(text) {
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${text}\n`);
}

function privateDirectory(prefix) {
  const directory = mkdtempSync(join(process.env.RUNNER_TEMP || tmpdir(), prefix));
  chmodSync(directory, 0o700);
  return directory;
}

// A copy of a Terraform root that keeps its state locally instead of in the shared backend
function localProject(source, target) {
  cpSync(source, target, { recursive: true, filter: path => !/[\\/]\.terraform([\\/]|$)/.test(path) });
  writeFileSync(join(target, 'zz_local_backend_override.tf'), 'terraform {\n  backend "local" {}\n}\n');
  terraform(['init', '-input=false', '-no-color'], { cwd: target, stdio: ['ignore', 'ignore', 'inherit'] });
  return target;
}

function fingerprints(directory) {
  const text = run('terraform', ['console'], { cwd: directory, input: 'jsonencode(local.service_fingerprints)\n', stdio: ['pipe', 'pipe', 'inherit'] });
  return JSON.parse(JSON.parse(text.trim()));
}

function list() {
  process.env.TF_PLUGIN_CACHE_DIR ||= privateDirectory('terraform-plugins-');
  const work = privateDirectory('terraform-workspaces-');
  const head = run('git', ['rev-parse', 'HEAD']).trim();
  const baseSha = process.env.BASE_SHA || '';
  let files = null;
  if (/^[0-9a-f]{40}$/.test(baseSha) && !/^0+$/.test(baseSha)) {
    try {
      try {
        run('git', ['cat-file', '-e', `${baseSha}^{commit}`], { stdio: 'ignore' });
      } catch {
        run('git', ['fetch', '--no-tags', '--depth=1', 'origin', baseSha], { stdio: ['ignore', 'ignore', 'inherit'] });
      }
      files = lines(run('git', ['diff', '--name-only', baseSha, head]));
    } catch {
      console.log(`::warning::Cannot compare with ${baseSha}; planning every workspace`);
    }
  }
  const headFingerprints = fingerprints(localProject(resolve('infrastructure'), join(work, 'head')));
  const { all, services } = classifyChanges(files);
  let baseFingerprints = null;
  if (files && (all || services)) {
    try {
      const archive = join(work, 'base-archive');
      mkdirSync(archive);
      run('sh', ['-c', 'git archive --format=tar "$0" infrastructure | tar -x -C "$1"', baseSha, archive], { stdio: ['ignore', 'ignore', 'inherit'] });
      baseFingerprints = fingerprints(localProject(join(archive, 'infrastructure'), join(work, 'base')));
    } catch {
      // A base from before per-service workspaces has no fingerprints to compare
      console.log(`::warning::Cannot evaluate the services of ${baseSha}; planning every workspace`);
      files = null;
    }
  }
  rmSync(work, { recursive: true, force: true });
  const orphans = removedServiceWorkspaces(headFingerprints);
  const workspaces = planWorkspaces({ files, base: baseFingerprints, head: headFingerprints, orphans });
  const reason = !files ? 'no comparable base revision: every workspace'
    : all ? 'shared Terraform configuration changed: every workspace'
      : services ? 'services whose configuration changed' : 'no service changed';
  const removed = orphans === null ? '\n\nRemoved services were not checked: no access to the state backend.'
    : orphans.length ? `\n\nRemoved services that still have state (their plan destroys it): ${orphans.map(key => `\`${key}\``).join(', ')}` : '';
  summary(`### Terraform workspaces to plan\n\n${reason}${removed}\n\n${workspaces.map(workspace => `- \`${workspace}\``).join('\n')}`);
  output('workspaces', JSON.stringify(workspaces));
  output('generated_config_workspace', protectedRepository);
}

// Workspaces of removed services that still hold state; null without access to the state backend
function removedServiceWorkspaces(head) {
  if (!process.env.PGHOST && !process.env.PG_CONN_STR) return null;
  // The pg state backend intermittently drops connections while many deploys run at once
  for (let attempt = 1; ; attempt++) {
    try {
      terraform(['-chdir=infrastructure', 'init', '-input=false', '-no-color'], { stdio: ['ignore', 'ignore', 'inherit'] });
      break;
    } catch (error) {
      if (attempt === 4) throw error;
      console.log(`::warning::terraform init failed (attempt ${attempt}); retrying`);
      execFileSync('sleep', [String(attempt * 20)]);
    }
  }
  return orphanedWorkspaces(remoteWorkspaces(), head).filter(name => stateList(name).length);
}

const remoteWorkspaces = () => lines(terraform(['-chdir=infrastructure', 'workspace', 'list'])).map(name => name.replace(/^\*\s*/, ''));

// Addresses in a workspace's state; none for a workspace that does not exist (yet) or is empty
function stateList(workspace) {
  if (workspace !== sharedWorkspace && !remoteWorkspaces().includes(workspace)) return [];
  try {
    return lines(terraform(['-chdir=infrastructure', 'state', 'list'], { env: { TF_WORKSPACE: workspace }, stdio: ['ignore', 'pipe', 'pipe'] }));
  } catch (error) {
    if (/No state file was found/.test(String(error.stderr))) return [];
    process.stderr.write(String(error.stderr));
    throw error;
  }
}

function guard(workspace) {
  const own = workspace === sharedWorkspace ? [] : stateList(workspace);
  const message = guardMessage(workspace, own, stateList(sharedWorkspace));
  if (message) {
    console.log(`::error title=Terraform state not migrated::${message}`);
    process.exit(1);
  }
  console.log(`${workspace}: state is in place`);
}

function plan(directory, workspace) {
  const result = spawnSync('terraform', ['plan', '-input=false', '-lock=false', '-detailed-exitcode', '-no-color'], {
    cwd: directory, stdio: 'inherit', env: { ...process.env, TF_WORKSPACE: workspace },
  });
  return result.status;
}

function migrate(selection) {
  if (!selection) throw new Error('Name the services to migrate, or "all"');
  process.env.TF_PLUGIN_CACHE_DIR ||= privateDirectory('terraform-plugins-');
  const work = privateDirectory('terraform-migration-');
  const current = join(work, 'default.tfstate');
  const moves = join(work, 'moves');
  mkdirSync(moves);
  const mv = (from, to, extra = []) => terraform(['state', 'mv', '-lock=false', `-state=${current}`, ...extra, from, to], {
    cwd: moves, stdio: ['ignore', 'ignore', 'inherit'],
  });
  const push = (workspace, file) => terraform(['-chdir=infrastructure', 'state', 'push', '-lock-timeout=5m', file], {
    env: { TF_WORKSPACE: workspace }, stdio: ['ignore', 'inherit', 'inherit'],
  });
  const createWorkspace = name => {
    if (remoteWorkspaces().includes(name)) {
      if (stateList(name).length) throw new Error(`Workspace ${name} already holds state; resolve it by hand`);
      return;
    }
    terraform(['-chdir=infrastructure', 'workspace', 'new', name], { stdio: ['ignore', 'ignore', 'inherit'] });
    terraform(['-chdir=infrastructure', 'workspace', 'select', sharedWorkspace], { stdio: ['ignore', 'ignore', 'inherit'] });
  };

  // Pushing raises the stored serial, so continue from what the backend holds after every push
  const pullDefault = () => writeFileSync(current, terraform(['-chdir=infrastructure', 'state', 'pull'], { env: { TF_WORKSPACE: sharedWorkspace } }), { mode: 0o600 });
  pullDefault();
  const backup = `migration-backup-${process.env.GITHUB_RUN_ID || Date.now()}`;
  createWorkspace(backup);
  push(backup, current);
  summary(`### Terraform state migration\n\nThe default workspace's state before this run is kept in workspace \`${backup}\`.\n\n| Service | Moved | Plan |\n|---|---|---|`);

  const verify = localProject(resolve('infrastructure'), join(work, 'verify'));
  const keys = selection === 'all' ? stateServiceKeys(JSON.parse(readFileSync(current, 'utf8')))
    : selection.split(',').map(key => key.trim()).filter(Boolean);
  for (const key of keys) {
    const before = readFileSync(current, 'utf8');
    const addresses = serviceAddresses(JSON.parse(before), key);
    if (!addresses.length) {
      console.log(`${key}: not in the default workspace; skipped`);
      summary(`| ${key} | nothing (already migrated?) | - |`);
      continue;
    }
    if (stateList(key).length) throw new Error(`Workspace ${key} already holds state; resolve it by hand`);
    const moved = join(moves, `${key}.tfstate`);
    rmSync(moved, { force: true });
    for (const address of addresses) mv(address, address, [`-state-out=${moved}`]);
    chmodSync(moved, 0o600);
    // Plan the moved state against the real resources before touching the shared backend:
    // an incomplete move or a configuration difference shows up as changes here
    const local = join(verify, 'terraform.tfstate.d', key);
    mkdirSync(local, { recursive: true });
    copyFileSync(moved, join(local, 'terraform.tfstate'));
    console.log(`::group::${key}: plan of the moved state (${addresses.length} addresses)`);
    const status = plan(verify, key);
    console.log('::endgroup::');
    rmSync(local, { recursive: true, force: true });
    if (status !== 0) {
      writeFileSync(current, before, { mode: 0o600 });
      summary(`| ${key} | not moved | ${status === 2 ? 'changes' : 'failed'} |`);
      throw new Error(`${key}: the moved state does not plan cleanly (exit ${status}); nothing was changed for it. Earlier services stay migrated.`);
    }
    createWorkspace(key);
    push(key, moved);
    push(sharedWorkspace, current);
    pullDefault();
    console.log(`${key}: migrated`);
    summary(`| ${key} | ${addresses.length} addresses | no changes |`);
  }

  const remaining = stateServiceKeys(JSON.parse(readFileSync(current, 'utf8')));
  if (remaining.length) {
    summary(`\n${remaining.length} services remain in the default workspace; its plans stay blocked until they are migrated.`);
    return;
  }
  // Last step: what spans services is counted per workspace now (count = 1 only in default)
  const before = readFileSync(current, 'utf8');
  for (const name of sharedModules) {
    if (JSON.parse(readFileSync(current, 'utf8')).resources?.some(resource => resource.module === `module.${name}` || resource.module?.startsWith(`module.${name}.`))) {
      mv(`module.${name}`, `module.${name}[0]`);
    }
  }
  copyFileSync(current, join(verify, 'terraform.tfstate'));
  console.log('::group::default: plan of the remaining shared state');
  const status = plan(verify, sharedWorkspace);
  console.log('::endgroup::');
  if (status !== 0) {
    writeFileSync(current, before, { mode: 0o600 });
    summary(`| (shared, default) | not changed | ${status === 2 ? 'changes' : 'failed'} |`);
    throw new Error(`The shared state does not plan cleanly (exit ${status}); the default workspace keeps its shared modules unindexed and its plans stay blocked`);
  }
  push(sharedWorkspace, current);
  summary('| (shared, default) | re-indexed | no changes |\n\nEvery service has its own workspace now.');
  rmSync(work, { recursive: true, force: true });
}

// Only when the migration is complete: the backups are the last copy of the single state
function deleteBackups() {
  const pending = pendingInDefault(stateList(sharedWorkspace));
  if (pending.length) throw new Error(`The default workspace still holds ${pending.length} per-service resources; keep the backups`);
  const services = JSON.parse(terraform(['console'], { cwd: 'infrastructure', input: 'jsonencode(keys(local.services))\n', stdio: ['pipe', 'pipe', 'inherit'] }).trim());
  const workspaces = remoteWorkspaces();
  const unmigrated = JSON.parse(services).filter(key => !workspaces.includes(key) || !stateList(key).length);
  if (unmigrated.length) throw new Error(`No state in the workspaces of ${unmigrated.join(', ')}; keep the backups`);
  const backups = workspaces.filter(isMigrationBackup);
  summary(`### Migration backups\n\nEvery service has its own non-empty workspace.\n`);
  for (const name of backups) {
    terraform(['-chdir=infrastructure', 'workspace', 'delete', '-force', '-lock-timeout=5m', name], { stdio: ['ignore', 'inherit', 'inherit'] });
    summary(`- deleted \`${name}\``);
  }
  if (!backups.length) summary('No backup workspaces left.');
}

if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(resolve(process.argv[1]))).href) {
  const [command, argument] = process.argv.slice(2);
  if (command === 'list') list();
  else if (command === 'guard') guard(argument);
  else if (command === 'migrate') migrate(argument);
  else if (command === 'delete-backups') deleteBackups();
  else throw new Error('Usage: terraform-workspaces.mjs list | guard <workspace> | migrate <all|key,...> | delete-backups');
}
