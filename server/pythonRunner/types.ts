/**
 * Server-side types and completion integrity guards for CODE BREAKER's Python Runner foundation.
 * Pure TypeScript types/functions compatible with Node 22 native type stripping.
 */

export type RunnerMode = 'sandbox' | 'simulation' | 'unconfigured';

export type ExecutionStatus =
  | 'PASSED'
  | 'FAILED'
  | 'RUNNER_NOT_CONFIGURED'
  | 'SIMULATION_PASSED'
  | 'SIMULATION_FAILED'
  | 'TIMEOUT'
  | 'ERROR';

export interface ExecutionLimits {
  timeoutMs: number;
  memoryLimitMb: number;
  maxProcesses: number;
  maxOutputBytes: number;
  networkAccess: false;
  filesystemMode: 'readonly_tmp';
}

export interface PredefinedTestCase {
  id: string;
  missionId: string;
  name: string;
  visibility: 'visible' | 'hidden';
  description: string;
  inputPayload: Record<string, unknown>;
  expectedOutcome: Record<string, unknown>;
  /** Used strictly by opt-in development simulation mode (never marks missions complete). */
  simulationSample: {
    matchSubstrings: string[];
    passedStdout: string;
    failedStdout: string;
    failedMessage: string;
  };
}

export interface PythonTestCaseResult {
  testCaseId: string;
  name: string;
  passed: boolean;
  message: string;
  stdout: string;
  stderr: string;
  durationMs: number;
}

export interface PythonExecutionResponse {
  ok: boolean;
  status: ExecutionStatus;
  mode: RunnerMode;
  isSimulation: boolean;
  validatedBy: 'test_runner' | 'simulation' | 'none';
  missionCompleted: boolean;
  message: string;
  simulationLabel?: string;
  limits: ExecutionLimits;
  outputTruncated: boolean;
  summary: {
    totalTests: number;
    passedTests: number;
    failedTests: number;
  };
  testResults: PythonTestCaseResult[];
}

export interface AdapterExecutionInput {
  requestId: string;
  userId: string;
  missionId: string;
  sourceCode: string;
  testCases: PredefinedTestCase[];
  limits: ExecutionLimits;
}

export interface PythonRunnerAdapter {
  readonly mode: RunnerMode;
  execute(input: AdapterExecutionInput): Promise<PythonExecutionResponse>;
}

/**
 * Authoritative mission completion rule:
 * A mission can ONLY be marked completed when real (non-simulation) test cases
 * were executed by the isolated test runner and ALL requested test cases passed.
 * AI mentor replies or simulation outputs can NEVER satisfy this check.
 */
export function isMissionEligibleForCompletion(
  response: PythonExecutionResponse,
  expectedTestCount: number
): boolean {
  if (response.isSimulation) return false;
  if (response.mode !== 'sandbox') return false;
  if (response.validatedBy !== 'test_runner') return false;
  if (response.status !== 'PASSED') return false;
  if (expectedTestCount <= 0) return false;
  if (response.summary.totalTests !== expectedTestCount) return false;
  if (response.summary.passedTests !== expectedTestCount) return false;
  if (response.testResults.length !== expectedTestCount) return false;
  return response.testResults.every((tc) => tc.passed === true);
}

/**
 * Truncates text safely to a maximum UTF-8 byte length so oversized stdout/stderr
 * cannot bloat responses or memory.
 */
export function truncateUtf8(text: string, maxBytes: number): { value: string; truncated: boolean } {
  const raw = String(text ?? '');
  const buf = Buffer.from(raw, 'utf8');
  if (buf.byteLength <= maxBytes) {
    return { value: raw, truncated: false };
  }
  const sliced = buf.subarray(0, Math.max(0, maxBytes)).toString('utf8');
  return {
    value: `${sliced}\n...[output truncated at ${maxBytes} bytes]`,
    truncated: true,
  };
}
