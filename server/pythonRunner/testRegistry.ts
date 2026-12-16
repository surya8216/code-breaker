import type { PredefinedTestCase } from './types.ts';

/**
 * Server-side registry of predefined test-case identifiers.
 * Clients submit ONLY testCaseIds (never arbitrary test code or expected answers).
 * Hidden test details remain strictly on the server.
 */
const PREDEFINED_TEST_CASES: Record<string, PredefinedTestCase> = {
  m01_tc_visible_reach_switch: {
    id: 'm01_tc_visible_reach_switch',
    missionId: 'm01_robot_route',
    name: 'Reach Floor Switch & Activate',
    visibility: 'visible',
    description: 'Bot-01 starts at (0, 1) facing east with the floor switch at (3, 1).',
    inputPayload: {
      gridWidth: 5,
      gridHeight: 3,
      start: [0, 1],
      startDir: 'east',
      switchPos: [3, 1],
      blocked: [
        [1, 0],
        [2, 2],
      ],
      requirePress: true,
    },
    expectedOutcome: {
      finalPos: [3, 1],
      switchPressed: true,
    },
    simulationSample: {
      matchSubstrings: ['move_forward', 'press_switch'],
      passedStdout: '[SIMULATION] Bot-01 moved 3 steps east to (3, 1) and pressed Floor Switch.',
      failedStdout: '[SIMULATION] Bot-01 did not reach (3, 1) and press Floor Switch.',
      failedMessage: 'Sample check failed: include both move_forward and press_switch calls.',
    },
  },
  m01_tc_hidden_offset_switch: {
    id: 'm01_tc_hidden_offset_switch',
    missionId: 'm01_robot_route',
    name: 'Dynamic Switch Offset Check',
    visibility: 'hidden',
    description: 'Verifies solution works when switch coordinates are provided dynamically.',
    inputPayload: {
      gridWidth: 5,
      gridHeight: 3,
      start: [0, 1],
      startDir: 'east',
      switchPos: [4, 1],
      blocked: [
        [1, 0],
        [2, 2],
      ],
      requirePress: true,
    },
    expectedOutcome: {
      finalPos: [4, 1],
      switchPressed: true,
    },
    simulationSample: {
      matchSubstrings: ['def solve', 'press_switch'],
      passedStdout: '[SIMULATION] Bot-01 dynamically navigated to (4, 1) and pressed switch.',
      failedStdout: '[SIMULATION] Dynamic offset check sample failed.',
      failedMessage: 'Sample check failed: define solve(robot) and call press_switch().',
    },
  },
};

export function resolveTestCases(
  testCaseIds: string[],
  missionId?: string
): { valid: true; testCases: PredefinedTestCase[] } | { valid: false; error: string } {
  if (!Array.isArray(testCaseIds) || testCaseIds.length === 0) {
    return { valid: false, error: 'At least one predefined testCaseId is required.' };
  }
  if (testCaseIds.length > 10) {
    return { valid: false, error: 'Maximum 10 testCaseIds allowed per request.' };
  }

  const seen = new Set<string>();
  const resolved: PredefinedTestCase[] = [];

  for (const rawId of testCaseIds) {
    if (typeof rawId !== 'string' || !/^[a-z0-9_]{3,64}$/.test(rawId)) {
      return { valid: false, error: 'Invalid testCaseId format.' };
    }
    if (seen.has(rawId)) {
      continue;
    }
    seen.add(rawId);

    const found = PREDEFINED_TEST_CASES[rawId];
    if (!found) {
      return { valid: false, error: `Unknown testCaseId: ${rawId}` };
    }
    if (missionId && found.missionId !== missionId) {
      return {
        valid: false,
        error: `Test case '${rawId}' does not belong to mission '${missionId}'.`,
      };
    }
    resolved.push(found);
  }

  return { valid: true, testCases: resolved };
}

export function listPublicTestCaseMetadata(): Array<{
  id: string;
  missionId: string;
  name: string;
  visibility: 'visible' | 'hidden';
}> {
  return Object.values(PREDEFINED_TEST_CASES).map((tc) => ({
    id: tc.id,
    missionId: tc.missionId,
    name: tc.visibility === 'hidden' ? 'Hidden Validation Case' : tc.name,
    visibility: tc.visibility,
  }));
}
