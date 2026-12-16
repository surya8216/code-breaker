import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import test from 'node:test';
import { createApp } from '../server.ts';
import { isMissionEligibleForCompletion, type PythonExecutionResponse } from '../server/pythonRunner/types.ts';

async function startTestServer(options: Parameters<typeof createApp>[0] = {}) {
  const app = await createApp({ serveFrontend: false, ...options });
  const server = http.createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  assert(address && typeof address === 'object');
  const baseUrl = `http://127.0.0.1:${address.port}`;
  return {
    baseUrl,
    close: () => new Promise<void>((resolve, reject) => server.close((err) => (err ? reject(err) : resolve()))),
  };
}

async function getGuestToken(baseUrl: string): Promise<string> {
  const res = await fetch(`${baseUrl}/api/auth/session`, { method: 'POST' });
  assert.equal(res.status, 200);
  const data = (await res.json()) as { token: string };
  assert.ok(data.token);
  return data.token;
}

test('rejects unauthenticated requests to POST /api/python/execute', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'development' } });
  try {
    const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        sourceCode: 'print(1)',
        testCaseIds: ['m01_tc_visible_reach_switch'],
      }),
    });
    assert.equal(res.status, 401);
    const body = (await res.json()) as { status: string; missionCompleted: boolean };
    assert.equal(body.status, 'UNAUTHORIZED');
    assert.equal(body.missionCompleted, false);
  } finally {
    await srv.close();
  }
});

test('validates empty, oversized, and invalid testCaseIds payloads', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'development' } });
  try {
    const token = await getGuestToken(srv.baseUrl);

    const emptyRes = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({ sourceCode: '   \n  ', testCaseIds: ['m01_tc_visible_reach_switch'] }),
    });
    assert.equal(emptyRes.status, 400);
    assert.equal(((await emptyRes.json()) as { status: string }).status, 'EMPTY_SOURCE_CODE');

    const tooLargeCode = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({ sourceCode: 'a'.repeat(9000), testCaseIds: ['m01_tc_visible_reach_switch'] }),
    });
    assert.equal(tooLargeCode.status, 413);
    assert.equal(((await tooLargeCode.json()) as { status: string }).status, 'CODE_TOO_LARGE');

    const badTestCase = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({ sourceCode: 'print(1)', testCaseIds: ['unknown_test_case'] }),
    });
    assert.equal(badTestCase.status, 400);
    assert.equal(((await badTestCase.json()) as { status: string }).status, 'INVALID_TEST_CASES');
  } finally {
    await srv.close();
  }
});

test('returns RUNNER_NOT_CONFIGURED when PYTHON_RUNNER_URL is unset', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'development' } });
  try {
    const token = await getGuestToken(srv.baseUrl);
    const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        sourceCode: 'def solve(robot):\n    robot.move_forward()\n',
        testCaseIds: ['m01_tc_visible_reach_switch'],
      }),
    });
    assert.equal(res.status, 503);
    const data = (await res.json()) as PythonExecutionResponse;
    assert.equal(data.status, 'RUNNER_NOT_CONFIGURED');
    assert.equal(data.isSimulation, false);
    assert.equal(data.missionCompleted, false);
  } finally {
    await srv.close();
  }
});

test('development simulation mode is explicitly labeled and never marks missionCompleted', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'development' } });
  try {
    const token = await getGuestToken(srv.baseUrl);
    const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        sourceCode: 'def solve(robot):\n    robot.move_forward()\n    robot.press_switch()\n',
        testCaseIds: ['m01_tc_visible_reach_switch'],
        simulationMode: true,
      }),
    });
    assert.equal(res.status, 200);
    const data = (await res.json()) as PythonExecutionResponse;
    assert.equal(data.status, 'SIMULATION_PASSED');
    assert.equal(data.isSimulation, true);
    assert.equal(data.missionCompleted, false);
    assert.match(data.simulationLabel ?? '', /SIMULATION/i);
    assert.match(data.message, /syntax/i);
  } finally {
    await srv.close();
  }
});

test('simulation explicitly reports it does not validate Python syntax even on broken code with matching tokens', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'development' } });
  try {
    const token = await getGuestToken(srv.baseUrl);
    const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        sourceCode: 'def solve(: ??? invalid python syntax ::: move_forward press_switch',
        testCaseIds: ['m01_tc_visible_reach_switch'],
        simulationMode: true,
      }),
    });
    assert.equal(res.status, 200);
    const data = (await res.json()) as PythonExecutionResponse;
    assert.equal(data.isSimulation, true);
    assert.equal(data.validatedBy, 'simulation');
    assert.equal(data.missionCompleted, false);
    assert.match(data.simulationLabel ?? '', /NOT PYTHON EXECUTION OR SYNTAX CHECK/i);
    assert.match(data.message, /does NOT validate Python syntax/i);
    assert.match(data.testResults[0]?.message ?? '', /Python syntax was NOT validated/i);
  } finally {
    await srv.close();
  }
});

test('disables simulation mode in production', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'production' } });
  try {
    const token = await getGuestToken(srv.baseUrl);
    const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        sourceCode: 'print(1)',
        testCaseIds: ['m01_tc_visible_reach_switch'],
        simulationMode: true,
      }),
    });
    assert.equal(res.status, 403);
    assert.equal(((await res.json()) as { status: string }).status, 'SIMULATION_DISABLED_IN_PRODUCTION');
  } finally {
    await srv.close();
  }
});

test('isolated sandbox adapter forwards auth header, truncates oversized output, and validates test results', async () => {
  let capturedHeaders: Record<string, string> = {};
  const fakeFetch: typeof fetch = async (_url, init) => {
    capturedHeaders = (init?.headers ?? {}) as Record<string, string>;
    return new Response(
      JSON.stringify({
        timedOut: false,
        results: [
          {
            testCaseId: 'm01_tc_visible_reach_switch',
            passed: true,
            message: 'Bot-01 activated the floor switch.',
            stdout: 'X'.repeat(6000),
            stderr: '',
            durationMs: 31,
          },
        ],
      }),
      { status: 200, headers: { 'Content-Type': 'application/json' } }
    );
  };

  const srv = await startTestServer({
    env: {
      NODE_ENV: 'production',
      PYTHON_RUNNER_URL: 'https://sandbox.codebreaker.internal.example.org',
      PYTHON_RUNNER_API_KEY: 'test_secret_key_never_in_client',
    },
    fetchImpl: fakeFetch,
  });

  try {
    const statusRes = await fetch(`${srv.baseUrl}/api/python/status`);
    const statusText = await statusRes.text();
    assert.equal(statusText.includes('test_secret_key_never_in_client'), false);
    assert.equal(statusText.includes('sandbox.codebreaker'), false);

    const token = await getGuestToken(srv.baseUrl);
    const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({
        sourceCode: 'def solve(robot):\n    pass\n',
        testCaseIds: ['m01_tc_visible_reach_switch'],
      }),
    });
    assert.equal(res.status, 200);
    assert.equal(capturedHeaders.Authorization, 'Bearer test_secret_key_never_in_client');
    const data = (await res.json()) as PythonExecutionResponse;
    assert.equal(data.status, 'PASSED');
    assert.equal(data.isSimulation, false);
    assert.equal(data.outputTruncated, true);
    assert.equal(data.missionCompleted, true);
  } finally {
    await srv.close();
  }
});

test('enforces per-user rate limiting and blocks completion without real passing tests', async () => {
  const srv = await startTestServer({ env: { NODE_ENV: 'development' } });
  try {
    const token = await getGuestToken(srv.baseUrl);
    let lastStatus = 0;
    for (let i = 0; i < 21; i += 1) {
      const res = await fetch(`${srv.baseUrl}/api/python/execute`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
        body: JSON.stringify({
          sourceCode: 'print(1)',
          testCaseIds: ['m01_tc_visible_reach_switch'],
        }),
      });
      lastStatus = res.status;
    }
    assert.equal(lastStatus, 429);

    const aiOnlyFake: PythonExecutionResponse = {
      ok: true,
      status: 'SIMULATION_PASSED',
      mode: 'simulation',
      isSimulation: true,
      validatedBy: 'simulation',
      missionCompleted: true,
      message: 'Fake',
      limits: {
        timeoutMs: 2000,
        memoryLimitMb: 128,
        maxProcesses: 1,
        maxOutputBytes: 4096,
        networkAccess: false,
        filesystemMode: 'readonly_tmp',
      },
      outputTruncated: false,
      summary: { totalTests: 1, passedTests: 1, failedTests: 0 },
      testResults: [
        {
          testCaseId: 'm01_tc_visible_reach_switch',
          name: 'Reach',
          passed: true,
          message: 'ok',
          stdout: '',
          stderr: '',
          durationMs: 1,
        },
      ],
    };
    assert.equal(isMissionEligibleForCompletion(aiOnlyFake, 1), false);
  } finally {
    await srv.close();
  }
});

test('no direct child_process python execution exists in server code and no secrets exist in src/', () => {
  const root = path.resolve(process.cwd());
  const serverFiles = [
    path.join(root, 'server.ts'),
    ...fs.readdirSync(path.join(root, 'server', 'pythonRunner')).map((f) =>
      path.join(root, 'server', 'pythonRunner', f)
    ),
  ];

  for (const file of serverFiles) {
    const content = fs.readFileSync(file, 'utf8');
    assert.equal(/child_process|execSync|spawnSync/.test(content), false, `Forbidden process execution in ${file}`);
  }

  const appCode = fs.readFileSync(path.join(root, 'src', 'App.tsx'), 'utf8');
  assert.equal(/PYTHON_RUNNER_API_KEY|PYTHON_RUNNER_URL|SESSION_SECRET/.test(appCode), false);
});
