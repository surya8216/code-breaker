import {
  truncateUtf8,
  type AdapterExecutionInput,
  type PythonExecutionResponse,
  type PythonRunnerAdapter,
  type PythonTestCaseResult,
} from './types.ts';

/**
 * Safe Development Simulation Adapter.
 * Uses predefined sample outputs keyed by testCaseId — NEVER executes Python code,
 * NEVER runs in production, and NEVER marks a mission as completed.
 */
export class SimulationPythonRunnerAdapter implements PythonRunnerAdapter {
  public readonly mode = 'simulation' as const;

  public async execute(input: AdapterExecutionInput): Promise<PythonExecutionResponse> {
    const normalizedCode = input.sourceCode.toLowerCase();
    let anyTruncated = false;

    const testResults: PythonTestCaseResult[] = input.testCases.map((tc) => {
      const matched = tc.simulationSample.matchSubstrings.every((token) =>
        normalizedCode.includes(token.toLowerCase())
      );

      const rawStdout = matched
        ? tc.simulationSample.passedStdout
        : tc.simulationSample.failedStdout;
      const out = truncateUtf8(rawStdout, input.limits.maxOutputBytes);
      if (out.truncated) {
        anyTruncated = true;
      }

      return {
        testCaseId: tc.id,
        name: tc.visibility === 'hidden' ? 'Hidden Validation Case (Simulated)' : tc.name,
        passed: matched,
        message: matched
          ? '[SIMULATION] Predefined sample tokens matched via substring check only. Python syntax was NOT validated and no Python code was executed.'
          : `[SIMULATION] ${tc.simulationSample.failedMessage} (Sample token check only — Python syntax was NOT validated and no code ran.)`,
        stdout: out.value,
        stderr: '',
        durationMs: 5,
      };
    });

    const passedTests = testResults.filter((r) => r.passed).length;
    const totalTests = testResults.length;
    const allSimulatedPassed = totalTests > 0 && passedTests === totalTests;

    return {
      ok: true,
      status: allSimulatedPassed ? 'SIMULATION_PASSED' : 'SIMULATION_FAILED',
      mode: 'simulation',
      isSimulation: true,
      validatedBy: 'simulation',
      // Crucial invariant: simulation outputs NEVER count as real mission completion.
      missionCompleted: false,
      simulationLabel: 'DEVELOPMENT SIMULATION ONLY — SAMPLE TOKEN MATCH (NOT PYTHON EXECUTION OR SYNTAX CHECK)',
      message: allSimulatedPassed
        ? 'Development simulation matched predefined sample tokens only. This does NOT validate Python syntax, execute Python code, or complete the mission.'
        : 'Development simulation did not match predefined sample tokens. No Python syntax check or real execution occurred; mission remains incomplete.',
      limits: input.limits,
      outputTruncated: anyTruncated,
      summary: {
        totalTests,
        passedTests,
        failedTests: totalTests - passedTests,
      },
      testResults,
    };
  }
}
