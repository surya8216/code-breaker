import {
  isMissionEligibleForCompletion,
  truncateUtf8,
  type AdapterExecutionInput,
  type PythonExecutionResponse,
  type PythonRunnerAdapter,
  type PythonTestCaseResult,
} from './types.ts';

const PLACEHOLDER_HOST_PATTERNS = ['example.com', 'your-hosted-runner', 'placeholder'];

function isPrivateOrMetadataHost(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, '');
  if (
    host === 'localhost' ||
    host === '127.0.0.1' ||
    host === '0.0.0.0' ||
    host === '::1' ||
    host === '169.254.169.254' ||
    host === 'metadata.google.internal' ||
    host.endsWith('.internal') ||
    host.endsWith('.local')
  ) {
    return true;
  }
  if (/^10\./.test(host) || /^192\.168\./.test(host)) return true;
  const match172 = host.match(/^172\.(\d+)\./);
  if (match172) {
    const second = Number(match172[1]);
    if (second >= 16 && second <= 31) return true;
  }
  return false;
}

export function getRunnerConfigStatus(env: NodeJS.ProcessEnv = process.env): {
  configured: boolean;
  reason?: string;
  runnerUrl?: string;
  apiKey?: string;
} {
  const rawUrl = (env.PYTHON_RUNNER_URL ?? '').trim();
  const rawKey = (env.PYTHON_RUNNER_API_KEY ?? '').trim();

  if (!rawUrl || PLACEHOLDER_HOST_PATTERNS.some((p) => rawUrl.toLowerCase().includes(p))) {
    return {
      configured: false,
      reason: 'PYTHON_RUNNER_URL is not configured.',
    };
  }

  let parsed: URL;
  try {
    parsed = new URL(rawUrl);
  } catch {
    return {
      configured: false,
      reason: 'PYTHON_RUNNER_URL is not a valid URL.',
    };
  }

  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
    return {
      configured: false,
      reason: 'PYTHON_RUNNER_URL must use https: or http:.',
    };
  }

  if (env.NODE_ENV === 'production' && parsed.protocol !== 'https:') {
    return {
      configured: false,
      reason: 'PYTHON_RUNNER_URL must use https: in production.',
    };
  }

  if (
    env.ALLOW_LOCAL_SANDBOX_FOR_TESTING !== 'true' &&
    isPrivateOrMetadataHost(parsed.hostname)
  ) {
    return {
      configured: false,
      reason: 'PYTHON_RUNNER_URL points to a blocked private or metadata host.',
    };
  }

  const effectiveKey =
    rawKey && rawKey !== 'MY_RUNNER_API_KEY' ? rawKey : undefined;

  return {
    configured: true,
    runnerUrl: parsed.toString().replace(/\/$/, ''),
    apiKey: effectiveKey,
  };
}

/**
 * Unconfigured adapter: never fakes execution results.
 */
export class UnconfiguredPythonRunnerAdapter implements PythonRunnerAdapter {
  public readonly mode = 'unconfigured' as const;

  public async execute(input: AdapterExecutionInput): Promise<PythonExecutionResponse> {
    return {
      ok: false,
      status: 'RUNNER_NOT_CONFIGURED',
      mode: 'unconfigured',
      isSimulation: false,
      validatedBy: 'none',
      missionCompleted: false,
      message:
        'Isolated Python sandbox is not configured (PYTHON_RUNNER_URL missing or placeholder). No code was executed.',
      limits: input.limits,
      outputTruncated: false,
      summary: {
        totalTests: input.testCases.length,
        passedTests: 0,
        failedTests: 0,
      },
      testResults: [],
    };
  }
}

/**
 * Isolated Sandbox Adapter: forwards code + server-resolved test cases to a separately
 * deployed Python sandbox service over HTTPS/HTTP with strict timeouts and output caps.
 * Never executes Python locally in Node.js.
 */
export class IsolatedSandboxPythonRunnerAdapter implements PythonRunnerAdapter {
  public readonly mode = 'sandbox' as const;
  private readonly runnerUrl: string;
  private readonly apiKey?: string;
  private readonly fetchImpl: typeof fetch;

  constructor(runnerUrl: string, apiKey?: string, fetchImpl: typeof fetch = fetch) {
    this.runnerUrl = runnerUrl;
    this.apiKey = apiKey;
    this.fetchImpl = fetchImpl;
  }

  public async execute(input: AdapterExecutionInput): Promise<PythonExecutionResponse> {
    const controller = new AbortController();
    const networkTimeoutMs = input.limits.timeoutMs + 1500;
    const timer = setTimeout(() => controller.abort(), networkTimeoutMs);

    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
        'X-Request-Id': input.requestId,
      };
      if (this.apiKey) {
        headers.Authorization = `Bearer ${this.apiKey}`;
      }

      const upstream = await this.fetchImpl(`${this.runnerUrl}/execute`, {
        method: 'POST',
        headers,
        signal: controller.signal,
        body: JSON.stringify({
          requestId: input.requestId,
          language: 'python',
          version: '3.11',
          sourceCode: input.sourceCode,
          limits: input.limits,
          tests: input.testCases.map((tc) => ({
            id: tc.id,
            input: tc.inputPayload,
            expected: tc.expectedOutcome,
          })),
        }),
      });

      if (!upstream.ok) {
        return {
          ok: false,
          status: 'ERROR',
          mode: 'sandbox',
          isSimulation: false,
          validatedBy: 'none',
          missionCompleted: false,
          message: `Isolated Python runner returned HTTP ${upstream.status}.`,
          limits: input.limits,
          outputTruncated: false,
          summary: {
            totalTests: input.testCases.length,
            passedTests: 0,
            failedTests: input.testCases.length,
          },
          testResults: [],
        };
      }

      const rawJson = (await upstream.json()) as {
        timedOut?: boolean;
        results?: Array<{
          testCaseId?: string;
          passed?: boolean;
          message?: string;
          stdout?: string;
          stderr?: string;
          durationMs?: number;
        }>;
      };

      if (rawJson.timedOut) {
        return {
          ok: false,
          status: 'TIMEOUT',
          mode: 'sandbox',
          isSimulation: false,
          validatedBy: 'test_runner',
          missionCompleted: false,
          message: `Execution timed out after ${input.limits.timeoutMs} ms limit.`,
          limits: input.limits,
          outputTruncated: false,
          summary: {
            totalTests: input.testCases.length,
            passedTests: 0,
            failedTests: input.testCases.length,
          },
          testResults: [],
        };
      }

      const byId = new Map((rawJson.results ?? []).map((r) => [String(r.testCaseId ?? ''), r]));
      let anyTruncated = false;

      const testResults: PythonTestCaseResult[] = input.testCases.map((tc) => {
        const res = byId.get(tc.id);
        const passed = Boolean(res?.passed === true);
        const out = truncateUtf8(String(res?.stdout ?? ''), input.limits.maxOutputBytes);
        const err = truncateUtf8(String(res?.stderr ?? ''), input.limits.maxOutputBytes);
        const msg = truncateUtf8(
          String(res?.message ?? (passed ? 'Test passed.' : 'Test failed.')),
          512
        );
        if (out.truncated || err.truncated || msg.truncated) {
          anyTruncated = true;
        }
        return {
          testCaseId: tc.id,
          name: tc.visibility === 'hidden' ? 'Hidden Validation Case' : tc.name,
          passed,
          message: msg.value,
          stdout: out.value,
          stderr: err.value,
          durationMs: Math.max(0, Number(res?.durationMs ?? 0)),
        };
      });

      const passedTests = testResults.filter((r) => r.passed).length;
      const totalTests = testResults.length;
      const allPassed = totalTests > 0 && passedTests === totalTests;

      const response: PythonExecutionResponse = {
        ok: true,
        status: allPassed ? 'PASSED' : 'FAILED',
        mode: 'sandbox',
        isSimulation: false,
        validatedBy: 'test_runner',
        missionCompleted: false,
        message: allPassed
          ? 'All isolated sandbox test cases passed.'
          : `${passedTests} of ${totalTests} test cases passed.`,
        limits: input.limits,
        outputTruncated: anyTruncated,
        summary: {
          totalTests,
          passedTests,
          failedTests: totalTests - passedTests,
        },
        testResults,
      };

      response.missionCompleted = isMissionEligibleForCompletion(response, input.testCases.length);
      return response;
    } catch (err: unknown) {
      const isAbort = err instanceof Error && err.name === 'AbortError';
      return {
        ok: false,
        status: isAbort ? 'TIMEOUT' : 'ERROR',
        mode: 'sandbox',
        isSimulation: false,
        validatedBy: 'none',
        missionCompleted: false,
        message: isAbort
          ? `Isolated Python runner timed out after ${networkTimeoutMs} ms.`
          : 'Unable to reach isolated Python runner service.',
        limits: input.limits,
        outputTruncated: false,
        summary: {
          totalTests: input.testCases.length,
          passedTests: 0,
          failedTests: input.testCases.length,
        },
        testResults: [],
      };
    } finally {
      clearTimeout(timer);
    }
  }
}
