/**
 * @license
 * SPDX-License-Identifier: Apache-2.0
 */

import { useEffect, useState } from 'react';

interface RunnerStatus {
  configured: boolean;
  simulationAvailable: boolean;
  maxCodeBytes: number;
  limits: {
    timeoutMs: number;
    memoryLimitMb: number;
    maxOutputBytes: number;
  };
  availableTestCases: Array<{
    id: string;
    missionId: string;
    name: string;
    visibility: 'visible' | 'hidden';
  }>;
}

interface ExecutionResult {
  ok: boolean;
  status: string;
  mode?: string;
  isSimulation?: boolean;
  missionCompleted: boolean;
  simulationLabel?: string;
  message: string;
  testResults?: Array<{
    testCaseId: string;
    name: string;
    passed: boolean;
    message: string;
    stdout: string;
  }>;
}

const SAMPLE_PYTHON_CODE = `def solve(robot):
    robot.move_forward()
    robot.move_forward()
    robot.move_forward()
    robot.press_switch()
`;

export default function App() {
  const [runnerStatus, setRunnerStatus] = useState<RunnerStatus | null>(null);
  const [sessionToken, setSessionToken] = useState<string | null>(null);
  const [sourceCode, setSourceCode] = useState<string>(SAMPLE_PYTHON_CODE);
  const [selectedTestIds, setSelectedTestIds] = useState<string[]>([
    'm01_tc_visible_reach_switch',
  ]);
  const [executionResult, setExecutionResult] = useState<ExecutionResult | null>(null);
  const [loading, setLoading] = useState<boolean>(false);

  useEffect(() => {
    fetch('/api/python/status')
      .then((res) => (res.ok ? res.json() : null))
      .then((data) => {
        if (data?.ok) {
          setRunnerStatus(data);
        }
      })
      .catch(() => {
        // Keep status null if backend is unreachable
      });
  }, []);

  async function fetchNewGuestToken(): Promise<string | null> {
    const res = await fetch('/api/auth/session', { method: 'POST' });
    const data = await res.json();
    if (res.ok && data?.token) {
      setSessionToken(data.token);
      return data.token;
    }
    return null;
  }

  async function ensureSessionToken(): Promise<string | null> {
    if (sessionToken) return sessionToken;
    return fetchNewGuestToken();
  }

  async function handleRunCheck(simulationMode: boolean) {
    setLoading(true);
    try {
      let token = await ensureSessionToken();
      if (!token) {
        setExecutionResult({
          ok: false,
          status: 'AUTH_ERROR',
          missionCompleted: false,
          message: 'Could not initialize guest session token.',
        });
        return;
      }

      const executeRequest = (bearer: string) =>
        fetch('/api/python/execute', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${bearer}`,
          },
          body: JSON.stringify({
            missionId: 'm01_robot_route',
            sourceCode,
            testCaseIds: selectedTestIds,
            simulationMode,
          }),
        });

      let res = await executeRequest(token);
      if (res.status === 401) {
        token = await fetchNewGuestToken();
        if (token) {
          res = await executeRequest(token);
        }
      }
      const data = (await res.json()) as ExecutionResult;
      setExecutionResult(data);
    } catch {
      setExecutionResult({
        ok: false,
        status: 'NETWORK_ERROR',
        missionCompleted: false,
        message: 'Failed to reach /api/python/execute.',
      });
    } finally {
      setLoading(false);
    }
  }

  function toggleTestCase(id: string) {
    setSelectedTestIds((prev) =>
      prev.includes(id)
        ? prev.length > 1
          ? prev.filter((item) => item !== id)
          : prev
        : [...prev, id]
    );
  }

  return (
    <main className="min-h-screen bg-slate-950 text-slate-100 flex items-center justify-center p-6">
      <div className="max-w-3xl w-full space-y-6">
        <section className="rounded-xl border border-slate-800 bg-slate-900/90 p-6 space-y-5">
          <header className="space-y-1">
            <p className="text-xs font-mono uppercase tracking-widest text-sky-400">
              CODE BREAKER — Godot 4.3 Android Workspace
            </p>
            <h1 className="text-2xl font-bold tracking-tight">
              THINK. CODE. BREAK THE SYSTEM.
            </h1>
          </header>

          <div className="rounded-lg border border-amber-500/30 bg-amber-500/10 p-4 text-sm text-amber-200 space-y-1">
            <p className="font-semibold">Environment Limitation Notice</p>
            <p>
              Google AI Studio Build mode does not include the Godot 4 engine, Android SDK/NDK,
              or Android export templates, so the 3D game cannot run or export an APK directly
              inside this browser preview.
            </p>
          </div>

          <div className="space-y-2 text-sm text-slate-300">
            <h2 className="font-semibold text-slate-100">Generated Native Project Files</h2>
            <ul className="list-disc pl-5 space-y-1 font-mono text-xs text-slate-300">
              <li>/godot/project.godot — Godot 4.3 Mobile renderer &amp; autoloads</li>
              <li>/godot/scenes/main/AppRoot.tscn — Portrait Splash, Dashboard, Passport, Settings</li>
              <li>/godot/scenes/world/FacilityRoom01.tscn — Bay 01 3D Milestone 1 Vertical Slice</li>
              <li>/godot/missions/m01_robot_route.json — Data-driven Mission 1 definition</li>
              <li>/server.ts &amp; /server/pythonRunner/ — Express Python Runner foundation</li>
              <li>/firebase/firestore.rules &amp; /firebase/functions/ — Security rules &amp; Cloud Functions</li>
            </ul>
          </div>

          <div className="space-y-2 text-sm text-slate-300">
            <h2 className="font-semibold text-slate-100">Exact Next Step</h2>
            <p>
              Import <code className="font-mono text-sky-300">godot/project.godot</code> in Godot 4.3+
              on desktop and press <strong>F5</strong> to playtest Bay 01, or see{' '}
              <code className="font-mono text-sky-300">docs/PYTHON_RUNNER_DEPLOYMENT.md</code> to
              connect an isolated Python sandbox.
            </p>
          </div>
        </section>

        <section className="rounded-xl border border-slate-800 bg-slate-900/90 p-6 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <h2 className="text-lg font-semibold text-slate-100">
                Python Runner Endpoint Foundation
              </h2>
              <p className="text-xs text-slate-400">
                Calls server-side <code className="font-mono text-sky-300">POST /api/python/execute</code>{' '}
                with guest session auth (no secrets in browser).
              </p>
            </div>
            <span
              className={`px-2.5 py-1 rounded text-xs font-mono ${
                runnerStatus?.configured
                  ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/30'
                  : 'bg-slate-800 text-slate-300 border border-slate-700'
              }`}
            >
              {runnerStatus === null
                ? 'Checking...'
                : runnerStatus.configured
                  ? 'SANDBOX CONFIGURED'
                  : 'RUNNER_NOT_CONFIGURED'}
            </span>
          </div>

          {runnerStatus && (
            <div className="text-xs font-mono text-slate-400 flex flex-wrap gap-4">
              <span>Max Code: {runnerStatus.maxCodeBytes} B</span>
              <span>Timeout: {runnerStatus.limits.timeoutMs} ms</span>
              <span>Memory Cap: {runnerStatus.limits.memoryLimitMb} MB</span>
              <span>Output Cap: {runnerStatus.limits.maxOutputBytes} B</span>
            </div>
          )}

          <div className="space-y-2">
            <label htmlFor="python-source" className="block text-xs font-medium text-slate-300">
              Developer Mode Python Source (Mission 1)
            </label>
            <textarea
              id="python-source"
              value={sourceCode}
              onChange={(e) => setSourceCode(e.target.value)}
              rows={5}
              className="w-full rounded-lg border border-slate-700 bg-slate-950 p-3 font-mono text-xs text-slate-100 focus:outline-none focus:border-sky-500"
            />
          </div>

          {runnerStatus?.availableTestCases && (
            <div className="space-y-1.5">
              <p className="text-xs font-medium text-slate-300">Predefined Test-Case Identifiers</p>
              <div className="flex flex-wrap gap-2">
                {runnerStatus.availableTestCases.map((tc) => {
                  const checked = selectedTestIds.includes(tc.id);
                  return (
                    <button
                      key={tc.id}
                      type="button"
                      onClick={() => toggleTestCase(tc.id)}
                      className={`px-3 py-1.5 rounded-md text-xs font-mono border transition ${
                        checked
                          ? 'bg-sky-500/20 border-sky-400 text-sky-200'
                          : 'bg-slate-950 border-slate-700 text-slate-400'
                      }`}
                    >
                      {tc.id} ({tc.visibility})
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          <div className="flex flex-wrap gap-3">
            <button
              type="button"
              disabled={loading}
              onClick={() => handleRunCheck(false)}
              className="px-4 py-2 rounded-lg bg-sky-600 hover:bg-sky-500 disabled:opacity-50 text-sm font-medium text-white"
            >
              Execute via Isolated Runner
            </button>
            {runnerStatus?.simulationAvailable && (
              <button
                type="button"
                disabled={loading}
                onClick={() => handleRunCheck(true)}
                className="px-4 py-2 rounded-lg border border-amber-500/40 bg-amber-500/15 hover:bg-amber-500/25 disabled:opacity-50 text-sm font-medium text-amber-200"
              >
                Run Dev Simulation (Token Sample Only)
              </button>
            )}
          </div>
          {runnerStatus?.simulationAvailable && (
            <p className="text-xs text-slate-400">
              Dev Simulation checks predefined sample substrings only — it does not validate Python
              syntax, run Python code, or mark a mission completed.
            </p>
          )}

          {executionResult && (
            <div className="rounded-lg border border-slate-700 bg-slate-950 p-4 space-y-2 text-xs">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="font-mono font-semibold text-sky-300">
                  Status: {executionResult.status}
                  {executionResult.isSimulation ? ' (SIMULATED)' : ''}
                </span>
                <span className="font-mono text-slate-400">
                  missionCompleted: {String(executionResult.missionCompleted)}
                </span>
              </div>
              {executionResult.simulationLabel && (
                <p className="font-mono text-amber-300 bg-amber-500/10 border border-amber-500/30 rounded px-2.5 py-1">
                  {executionResult.simulationLabel}
                </p>
              )}
              <p className="text-slate-300">{executionResult.message}</p>
              {executionResult.testResults && executionResult.testResults.length > 0 && (
                <ul className="space-y-1.5 pt-1">
                  {executionResult.testResults.map((tr) => (
                    <li
                      key={tr.testCaseId}
                      className="rounded border border-slate-800 bg-slate-900 p-2 font-mono space-y-0.5"
                    >
                      <div className="flex justify-between">
                        <span>{tr.name}</span>
                        <span className={tr.passed ? 'text-emerald-400' : 'text-rose-400'}>
                          {tr.passed ? 'PASS' : 'FAIL'}
                        </span>
                      </div>
                      <p className="text-slate-400">{tr.message}</p>
                      {tr.stdout && <p className="text-slate-300">{tr.stdout}</p>}
                    </li>
                  ))}
                </ul>
              )}
            </div>
          )}
        </section>
      </div>
    </main>
  );
}
