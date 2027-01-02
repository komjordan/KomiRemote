"""PR evidence workflow stays on pull_request and does not write for forks."""
from pathlib import Path
import json
import subprocess
import unittest
import yaml

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = ROOT / '.github/workflows/pr-evidence-check.yml'
EVENT_TYPES = ['opened', 'edited', 'synchronize', 'reopened', 'ready_for_review']

HARNESS = r"""
const fs = require('fs');
const input = JSON.parse(fs.readFileSync(0, 'utf8'));
const writes = [];
function write(name) {
  return async (args) => {
    writes.push({ name, args });
    if (input.forbidWrites) {
      const error = new Error('unexpected write ' + name);
      error.status = 403;
      throw error;
    }
    return { data: {} };
  };
}
const listFiles = [];
const github = {
  rest: {
    repos: {
      getCollaboratorPermissionLevel: async () => ({ data: { permission: input.permission } }),
    },
    pulls: { listFiles: async () => ({}) },
    issues: {
      listComments: async () => ({}),
      removeLabel: write('removeLabel'),
      updateComment: write('updateComment'),
      createLabel: write('createLabel'),
      addLabels: write('addLabels'),
      createComment: write('createComment'),
    },
  },
};
github.paginate = async (fn, args) => {
  if (fn === github.rest.pulls.listFiles) {
    listFiles.push(args);
    return input.files.map(filename => ({ filename }));
  }
  if (fn === github.rest.issues.listComments) return input.comments || [];
  throw new Error('unexpected paginate');
};
const errors = [];
const summary = [];
const core = {
  info() {},
  error(message) { errors.push(String(message)); },
  setFailed(message) { this.failed = String(message); this.error(message); },
  failed: null,
  summary: {
    addRaw(text) { summary.push(String(text)); return this; },
    async write() {},
  },
};
const context = {
  payload: { pull_request: input.pull_request },
  repo: input.repo,
};
const run = new (Object.getPrototypeOf(async function () {}).constructor)(
  'github', 'context', 'core', input.script,
);
run(github, context, core).then(() => {
  process.stdout.write(JSON.stringify({
    ok: true,
    failed: core.failed,
    errors,
    summary: summary.join(''),
    writes,
    listFiles,
  }));
}).catch((error) => {
  process.stdout.write(JSON.stringify({
    ok: false,
    error: String(error && error.stack || error),
    failed: core.failed,
    errors,
    summary: summary.join(''),
    writes,
    listFiles,
  }));
  process.exitCode = 1;
});
"""


def workflow_text():
    return WORKFLOW.read_text(encoding='utf-8')


def workflow():
    return yaml.load(workflow_text(), Loader=yaml.BaseLoader)


def script():
    return workflow()['jobs']['check']['steps'][0]['with']['script']


class PullRequestEvidenceWorkflow(unittest.TestCase):
    def run_case(self, pull_request, files, forbid_writes=False, permission='read'):
        payload = {
            'script': script(),
            'pull_request': pull_request,
            'files': files,
            'permission': permission,
            'forbidWrites': forbid_writes,
            'repo': {'owner': 'komi', 'repo': 'KomiRemote'},
        }
        result = subprocess.run(
            ['node', '-e', HARNESS],
            input=json.dumps(payload),
            text=True,
            capture_output=True,
            check=False,
        )
        self.assertTrue(result.stdout.strip(), result.stderr)
        data = json.loads(result.stdout)
        self.assertTrue(data['ok'], data.get('error'))
        self.assertEqual(result.returncode, 0, data.get('error'))
        return data

    def pull_request(self, full_name, body=''):
        repo = None if full_name is None else {'full_name': full_name}
        return {
            'number': 42,
            'created_at': '2026-12-15T00:00:00Z',
            'user': {'login': 'contributor', 'type': 'User'},
            'body': body,
            'head': {'ref': 'patch', 'sha': 'abc', 'repo': repo},
        }

    def test_uses_pull_request_without_checkout_or_extra_permissions(self):
        body = workflow_text()
        parsed = workflow()
        self.assertEqual(list(parsed['on']), ['pull_request'])
        self.assertEqual(parsed['on']['pull_request']['types'], EVENT_TYPES)
        self.assertNotIn('pull_request_target', body)
        self.assertEqual(parsed['permissions'], {
            'issues': 'write',
            'pull-requests': 'write',
        })
        self.assertNotIn('actions/checkout', body)
        self.assertNotIn('secrets.', body)
        step = parsed['jobs']['check']['steps']
        self.assertEqual(len(step), 1)
        self.assertTrue(step[0]['uses'].startswith('actions/github-script@'))
        self.assertIn('github.event.pull_request.draft == false', parsed['jobs']['check']['if'])
        self.assertIn("!= 'Bot'", parsed['jobs']['check']['if'])
        offenders = sorted(
            str(path.relative_to(ROOT))
            for path in (ROOT / '.github').rglob('*')
            if path.suffix in {'.yml', '.yaml'} and 'pull_request_target' in path.read_text(encoding='utf-8')
        )
        self.assertEqual(offenders, [])

    def test_fork_pull_requests_fail_closed_without_write_calls(self):
        missing = self.run_case(self.pull_request('other/KomiRemote'), ['src/client.rs'], forbid_writes=True)
        self.assertEqual(missing['writes'], [])
        self.assertEqual(missing['listFiles'][0]['pull_number'], 42)
        self.assertEqual(missing['failed'], 'Pull request description is missing required evidence.')
        self.assertIn('from a fork', missing['summary'])
        self.assertIn('cannot add a label or comment', missing['summary'])
        self.assertIn('test sections', missing['summary'])
        self.assertIn('feature approval', missing['summary'])
        self.assertTrue(any('test sections' in error for error in missing['errors']))

        present = self.run_case(self.pull_request('other/KomiRemote'), ['docs/README.md'], forbid_writes=True)
        self.assertEqual(present['writes'], [])
        self.assertIsNone(present['failed'])
        self.assertEqual(present['errors'], [])
        self.assertEqual(present['summary'], '')
        self.assertEqual(len(present['listFiles']), 1)

        deleted = self.run_case(self.pull_request(None), ['src/client.rs'], forbid_writes=True)
        self.assertEqual(deleted['writes'], [])
        self.assertEqual(deleted['failed'], 'Pull request description is missing required evidence.')

        maintainer = self.run_case(
            self.pull_request('other/KomiRemote'),
            ['src/client.rs'],
            forbid_writes=True,
            permission='write',
        )
        self.assertEqual(maintainer['writes'], [])
        self.assertIsNone(maintainer['failed'])
        self.assertEqual(maintainer['listFiles'], [])

    def test_same_repository_pull_requests_still_label_and_comment(self):
        missing = self.run_case(self.pull_request('komi/KomiRemote'), ['src/client.rs'])
        self.assertIsNone(missing['failed'])
        names = [call['name'] for call in missing['writes']]
        self.assertEqual(names, ['createLabel', 'addLabels', 'createComment'])
        self.assertEqual(missing['writes'][0]['args']['name'], 'needs-evidence')
        self.assertEqual(missing['writes'][1]['args']['labels'], ['needs-evidence'])
        self.assertEqual(missing['writes'][1]['args']['issue_number'], 42)
        self.assertIn('pr-evidence-check', missing['writes'][2]['args']['body'])
        self.assertIn('test sections', missing['writes'][2]['args']['body'])

        present = self.run_case(self.pull_request('komi/KomiRemote'), ['README.md'])
        self.assertIsNone(present['failed'])
        self.assertEqual([call['name'] for call in present['writes']], ['removeLabel'])
        self.assertEqual(present['writes'][0]['args']['name'], 'needs-evidence')


if __name__ == '__main__':
    unittest.main()
