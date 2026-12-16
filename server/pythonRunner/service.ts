import crypto from 'node:crypto';
import {
  getRunnerConfigStatus,
  IsolatedSandboxPythonRunnerAdapter,
  UnconfiguredPythonRunnerAdapter,
} from './sandboxAdapter.ts';
import { SimulationPythonRunnerAdapter } from './simulationAdapter.ts';
import { resolveTestCases } from './testRegistry.ts';
import {
  isMissionEligibleForCompletion,
  type ExecutionLimits,
  type PythonExecutionResponse,
  type PythonRunnerAdapter,
} from './types.ts';

export const MAX_CODE_BYTES = 8192;

export const DEFAULT_EXECUTION_LIMITS: ExecutionLimits = {
  timeoutMs: 2000,
  memoryLimitMb: 128,
  maxProcesses: 1,
  maxOutputBytes: 4096,
  networkAccess: false,
  filesystemMode: 'readonly_tmp',
};

export interface ExecuteRequestInput {
  userId: string;
  missionId?: unknown;
  sourceCode?: unknown;
  testCaseIds?: unknown;
  simulationMode?: unknown;
}

export interface ServiceResult {
  httpStatus: number;
  body:
    | PythonExecutionResponse
    | {
        ok: false;
        status: string;
        message: string;
        missionCompleted: false;
      };
}

export class PythonExecutionService {
  private readonly env: NodeJS.ProcessEnv;
  private readonly fetchImpl: typeof fetch;

  constructor(env: NodeJS.ProcessEnv = process.env, fetchImpl: typeof fetch = fetch) {
    this.env = env;
    this.fetchImpl = fetchImpl;
  }

  public getPublicStatus(): {
    configured: boolean;
    simulationAvailable: boolean;
    limits: ExecutionLimits;
    maxCodeBytes: number;
  } {
    const cfg = getRunnerConfigStatus(this.env);
    return {
      configured: cfg.configured,
      simulationAvailable: this.env.NODE_ENV !== 'production',
      limits: DEFAULT_EXECUTION_LIMITS,
      maxCodeBytes: MAX_CODE_BYTES,
    };
  }

  public async execute(input: ExecuteRequestInput): Promise<ServiceResult> {
    if (typeof input.sourceCode !== 'string') {
      return {
        httpStatus: 400,
        body: {
          ok: false,
          status: 'INVALID_REQUEST',
          message: 'sourceCode must be a string.',
          missionCompleted: false,
        },
      };
    }

    if (input.sourceCode.trim().length === 0) {
      return {
        httpStatus: 400,
        body: {
          ok: false,
          status: 'EMPTY_SOURCE_CODE',
          message: 'Python sourceCode cannot be empty.',
          missionCompleted: false,
        },
      };
    }

    const codeBytes = Buffer.byteLength(input.sourceCode, 'utf8');
    if (codeBytes > MAX_CODE_BYTES) {
      return {
        httpStatus: 413,
        body: {
          ok: false,
          status: 'CODE_TOO_LARGE',
          message: `sourceCode exceeds the ${MAX_CODE_BYTES} byte limit (${codeBytes} bytes received).`,
          missionCompleted: false,
        },
      };
    }

    const missionId =
      typeof input.missionId === 'string' && input.missionId.trim().length > 0
        ? input.missionId.trim()
        : undefined;

    if (missionId !== undefined && !/^[a-z0-9_]{3,40}$/.test(missionId)) {
      return {
        httpStatus: 400,
        body: {
          ok: false,
          status: 'INVALID_MISSION_ID',
          message: 'Invalid missionId format.',
          missionCompleted: false,
        },
      };
    }

    const rawIds = Array.isArray(input.testCaseIds) ? input.testCaseIds : [];
    const resolved = resolveTestCases(rawIds as string[], missionId);
    if (!resolved.valid) {
      return {
        httpStatus: 400,
        body: {
          ok: false,
          status: 'INVALID_TEST_CASES',
          message: resolved.error,
          missionCompleted: false,
        },
      };
    }

    const wantsSimulation =
      input.simulationMode === true ||
      (input.simulationMode !== false && this.env.PYTHON_SIMULATION_MODE === 'true');

    if (wantsSimulation && this.env.NODE_ENV === 'production') {
      return {
        httpStatus: 403,
        body: {
          ok: false,
          status: 'SIMULATION_DISABLED_IN_PRODUCTION',
          message: 'Development simulation mode is disabled in production.',
          missionCompleted: false,
        },
      };
    }

    const adapter = this.selectAdapter(wantsSimulation);
    const result = await adapter.execute({
      requestId: crypto.randomUUID(),
      userId: input.userId,
      missionId: missionId ?? resolved.testCases[0].missionId,
      sourceCode: input.sourceCode,
      testCases: resolved.testCases,
      limits: DEFAULT_EXECUTION_LIMITS,
    });

    // Enforce completion integrity regardless of adapter output
    result.missionCompleted = isMissionEligibleForCompletion(result, resolved.testCases.length);

    const httpStatus =
      result.status === 'RUNNER_NOT_CONFIGURED'
        ? 503
        : result.status === 'ERROR'
          ? 502
          : result.status === 'TIMEOUT'
            ? 408
            : 200;

    return { httpStatus, body: result };
  }

  private selectAdapter(wantsSimulation: boolean): PythonRunnerAdapter {
    if (wantsSimulation && this.env.NODE_ENV !== 'production') {
      return new SimulationPythonRunnerAdapter();
    }
    const cfg = getRunnerConfigStatus(this.env);
    if (cfg.configured && cfg.runnerUrl) {
      return new IsolatedSandboxPythonRunnerAdapter(cfg.runnerUrl, cfg.apiKey, this.fetchImpl);
    }
    return new UnconfiguredPythonRunnerAdapter();
  }
}
