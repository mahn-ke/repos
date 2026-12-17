import assert from 'node:assert/strict';
import { test } from 'node:test';
import { changedServices, isMigrationBackup, orphanedWorkspaces, classifyChanges, guardMessage, monitorKey, pendingInDefault, planWorkspaces, serviceAddresses, stateServiceKeys } from './terraform-workspaces.mjs';

const state = {
  resources: [
    { module: 'module.general["wazuh-by-vincent"]', mode: 'managed', type: 'github_repository', name: 'repos', instances: [{}] },
    { module: 'module.general["wazuh-by-vincent"]', mode: 'managed', type: 'github_repository_file', name: 'renovate', instances: [{}] },
    { module: 'module.subdomain["wazuh-by-vincent"]', mode: 'managed', type: 'github_repository_file', name: 'subdomain', instances: [{}] },
    { module: 'module.general["wazuh-by-vincent-old"]', mode: 'managed', type: 'github_repository', name: 'repos', instances: [{}] },
    { module: 'module.oauth_client["cloud-by-vincent"]', mode: 'managed', type: 'random_uuid', name: 'uuid', instances: [{}] },
    { module: 'module.general["cloud-by-vincent"]', mode: 'managed', type: 'github_repository', name: 'repos', instances: [{}] },
    { module: 'module.highscores_console_oauth', mode: 'managed', type: 'keycloak_openid_client', name: 'console', instances: [{ index_key: 'a' }] },
    { mode: 'managed', type: 'github_repository_topics', name: 'repo_topics', instances: [{ index_key: 'wazuh-by-vincent' }, { index_key: 'cloud-by-vincent' }] },
    { mode: 'managed', type: 'uptimekuma_monitor_http', name: 'http_monitor', instances: [{ index_key: 'wazuh.by.vincent' }] },
    { mode: 'data', type: 'github_user', name: 'current', instances: [{}] },
  ],
};

test('a service owns its module instances, topics and monitor', () => {
  assert.deepEqual(serviceAddresses(state, 'wazuh-by-vincent'), [
    'github_repository_topics.repo_topics["wazuh-by-vincent"]',
    'module.general["wazuh-by-vincent"]',
    'module.subdomain["wazuh-by-vincent"]',
    'uptimekuma_monitor_http.http_monitor["wazuh.by.vincent"]',
  ]);
  assert.deepEqual(serviceAddresses(state, 'cloud-by-vincent'), [
    'github_repository_topics.repo_topics["cloud-by-vincent"]',
    'module.general["cloud-by-vincent"]',
    'module.oauth_client["cloud-by-vincent"]',
  ]);
  assert.deepEqual(serviceAddresses(state, 'missing'), []);
});

test('monitor keys follow the configuration', () => {
  assert.equal(monitorKey('api-rustdesk-by-vincent'), 'api.rustdesk.by.vincent');
});

test('service keys come from module.general', () => {
  assert.deepEqual(stateServiceKeys(state), ['cloud-by-vincent', 'wazuh-by-vincent', 'wazuh-by-vincent-old']);
});

test('changes outside services.tf plan every or only the default workspace', () => {
  assert.deepEqual(classifyChanges(null), { all: true, services: false });
  assert.deepEqual(classifyChanges(['README.md', 'tools/x.mjs']), { all: false, services: false });
  assert.deepEqual(classifyChanges(['infrastructure/services.tf']), { all: false, services: true });
  assert.deepEqual(classifyChanges(['infrastructure/shared.tf', 'infrastructure/modules/wger_oauth/main.tf']), { all: false, services: false });
  assert.deepEqual(classifyChanges(['infrastructure/modules/general/main.tf']), { all: true, services: false });
  assert.deepEqual(classifyChanges(['infrastructure/.terraform.lock.hcl']), { all: true, services: false });
});

test('only services whose fingerprint changed are planned, added and removed ones included', () => {
  assert.deepEqual(changedServices({ a: '1', b: '2', c: '3' }, { a: '1', b: '9', d: '4' }), ['b', 'c', 'd']);
  assert.deepEqual(planWorkspaces({ files: ['infrastructure/services.tf'], base: { a: '1', b: '2' }, head: { a: '1', b: '3' } }), ['default', 'b']);
  assert.deepEqual(planWorkspaces({ files: ['README.md'], base: null, head: { a: '1' } }), ['default']);
  assert.deepEqual(planWorkspaces({ files: null, base: null, head: { b: '1', a: '2' } }), ['default', 'a', 'b']);
  assert.deepEqual(planWorkspaces({ files: ['infrastructure/workspaces.tf'], base: { gone: '1' }, head: { a: '2' } }), ['default', 'a', 'gone']);
});

test('the default workspace is blocked while it holds per-service or unindexed shared state', () => {
  assert.deepEqual(pendingInDefault([
    'data.github_user.current',
    'module.general["a"].github_repository.repos',
    'github_repository_topics.repo_topics["a"]',
    'uptimekuma_monitor_http.http_monitor["a"]',
    'module.highscores_console_oauth.keycloak_openid_client.console["x"]',
    'module.highscores_console_oauth[0].keycloak_openid_client.console["x"]',
    'module.wger_oauth_reports[0].random_password.client_secret',
  ]), [
    'module.general["a"].github_repository.repos',
    'github_repository_topics.repo_topics["a"]',
    'uptimekuma_monitor_http.http_monitor["a"]',
    'module.highscores_console_oauth.keycloak_openid_client.console["x"]',
  ]);
});

test('a service workspace is blocked while its service is still in default', () => {
  const inDefault = ['module.general["a"].github_repository.repos'];
  assert.match(guardMessage('a', [], inDefault), /still in the default workspace/);
  assert.match(guardMessage('a', ['module.general["a"].github_repository.repos'], inDefault), /both its own and the default/);
  assert.equal(guardMessage('b', [], inDefault), null);
  assert.equal(guardMessage('a', ['module.general["a"].github_repository.repos'], []), null);
  assert.match(guardMessage('default', [], inDefault), /per-service resources/);
  assert.equal(guardMessage('default', [], ['module.wger_oauth_reports[0].random_password.client_secret']), null);
});

test('only migration backups are deleted', () => {
  assert.equal(isMigrationBackup('migration-backup-49156600006'), true);
  assert.equal(isMigrationBackup('default'), false);
  assert.equal(isMigrationBackup('migration-backup-x'), false);
  assert.equal(isMigrationBackup('wazuh-by-vincent'), false);
});

test('workspaces of removed services are planned even without a comparable base', () => {
  const head = { a: '1', b: '2' };
  assert.deepEqual(orphanedWorkspaces(['default', 'a', 'b', 'gone', 'migration-backup-123'], head), ['gone']);
  assert.deepEqual(orphanedWorkspaces(null, head), []);
  assert.deepEqual(planWorkspaces({ files: null, base: null, head, orphans: ['gone'] }), ['default', 'a', 'b', 'gone']);
  assert.deepEqual(planWorkspaces({ files: ['README.md'], base: null, head, orphans: ['gone'] }), ['default', 'gone']);
  assert.deepEqual(planWorkspaces({ files: ['infrastructure/services.tf'], base: { a: '1', b: '2', gone: '3' }, head, orphans: ['gone'] }), ['default', 'gone']);
});
