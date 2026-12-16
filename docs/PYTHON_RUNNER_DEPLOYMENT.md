# Isolated Python Runner Deployment & Integration Guide

## 1. Architecture Overview

CODE BREAKER never executes player-submitted Python code inside the Godot Android client or inside the Node.js Express server (`server.ts`). Instead, `POST /api/python/execute` validates authentication, rate limits, request size, and predefined test-case identifiers, then delegates execution through `PythonRunnerAdapter`:

1. **`IsolatedSandboxPythonRunnerAdapter`** (`server/pythonRunner/sandboxAdapter.ts`)  
   Connects over HTTPS to a separately deployed, container-isolated Python sandbox configured via `PYTHON_RUNNER_URL` and `PYTHON_RUNNER_API_KEY`.
2. **`UnconfiguredPythonRunnerAdapter`**  
   Active whenever `PYTHON_RUNNER_URL` is unset or invalid. Returns `HTTP 503` with `status: "RUNNER_NOT_CONFIGURED"` and never fakes test results.
3. **`SimulationPythonRunnerAdapter`** (`server/pythonRunner/simulationAdapter.ts`)  
   Opt-in development-only mode (`simulationMode: true` or `PYTHON_SIMULATION_MODE=true` when `NODE_ENV !== "production"`). Returns predefined sample outputs clearly labeled as simulation and **always sets `missionCompleted: false`**.

---

## 2. Authoritative Mission Completion Rule

A programming mission is **never** marked complete from an AI mentor reply or from development simulation output. `isMissionEligibleForCompletion()` in `server/pythonRunner/types.ts` requires all of the following:
- `isSimulation === false`
- `mode === "sandbox"`
- `validatedBy === "test_runner"`
- `status === "PASSED"`
- Every server-resolved test case in `testResults` returned `passed: true`.

---

## 3. Deploying an Isolated Python Sandbox

Deploy a separate sandbox container (for example **Judge0**, **Piston**, or a dedicated Cloud Run / VM container running an unprivileged Python 3.11 worker) with these mandatory OS/container controls:

- **No network egress:** `--network=none` inside the execution container.
- **CPU & wall-clock limit:** 2 seconds max per submission.
- **Memory limit:** 128 MB RAM (`--memory=128m --memory-swap=128m`).
- **Process limit:** `--pids-limit=1` (blocks fork bombs).
- **Read-only filesystem:** `--read-only` with a tiny size-capped `/tmp` (`noexec,nosuid`).
- **Non-root user & dropped capabilities:** `--cap-drop=ALL --security-opt=no-new-privileges`.
- **Authentication:** Require a strong random `Authorization: Bearer <PYTHON_RUNNER_API_KEY>` header between `server.ts` / Firebase Cloud Functions and the sandbox service.

### Expected Sandbox HTTP Contract

`POST ${PYTHON_RUNNER_URL}/execute`

Request body sent by `IsolatedSandboxPythonRunnerAdapter`:
```json
{
  "requestId": "uuid",
  "language": "python",
  "version": "3.11",
  "sourceCode": "def solve(robot):\n    ...",
  "limits": {
    "timeoutMs": 2000,
    "memoryLimitMb": 128,
    "maxProcesses": 1,
    "maxOutputBytes": 4096,
    "networkAccess": false,
    "filesystemMode": "readonly_tmp"
  },
  "tests": [
    {
      "id": "m01_tc_visible_reach_switch",
      "input": { "gridWidth": 5, "gridHeight": 3, "start": [0, 1], "startDir": "east", "switchPos": [3, 1] },
      "expected": { "finalPos": [3, 1], "switchPressed": true }
    }
  ]
}
```

Expected response from your sandbox:
```json
{
  "timedOut": false,
  "results": [
    {
      "testCaseId": "m01_tc_visible_reach_switch",
      "passed": true,
      "message": "Bot-01 reached (3, 1) and activated switch.",
      "stdout": "",
      "stderr": "",
      "durationMs": 42
    }
  ]
}
```

---

## 4. Connecting Environment Variables

Set these variables **server-side only** (AI Studio Secrets / Cloud Run / Firebase Function secrets — never prefixed with `VITE_` and never placed in `godot/`):

| Variable | Required | Purpose |
| :--- | :--- | :--- |
| `PYTHON_RUNNER_URL` | Yes (for real execution) | HTTPS base URL of your deployed sandbox service |
| `PYTHON_RUNNER_API_KEY` | Recommended | Bearer secret sent from Node.js / Cloud Functions to sandbox |
| `SESSION_SECRET` | Recommended in prod | Secret for signing short-lived guest session tokens (`>= 16` chars) |
| `PYTHON_RUNNER_CLIENT_TOKEN` | Optional | Optional service-to-service Bearer token for Godot/backend clients |
| `PYTHON_SIMULATION_MODE` | Optional (`false` default) | Enables sample-only dev simulation when `NODE_ENV !== "production"` |

For Firebase Cloud Functions (`firebase/functions/src/index.ts`), configure the same `PYTHON_RUNNER_URL` and `PYTHON_RUNNER_API_KEY` in Firebase Functions secrets before running `firebase deploy --only functions`.
