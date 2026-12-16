import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import { GoogleGenAI } from "@google/genai";

admin.initializeApp();
const db = admin.firestore();

const MAX_CODE_BYTES = 4096;
const DAILY_MENTOR_LIMIT = 10;
const DAILY_RUNNER_LIMIT = 60;

/**
 * Hosted Python Runner Proxy (Developer Mode).
 * Validates auth, input bounds, and rate limits; loads hidden tests from Firestore;
 * calls an external sandboxed runner (Judge0 / Piston) configured via PYTHON_RUNNER_URL.
 * Never executes arbitrary player code inside Cloud Functions or fakes test results.
 */
export const submitDeveloperCode = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in as Guest or Google user before submitting code.");
  }

  const uid = request.auth.uid;
  const missionId = String(request.data?.missionId ?? "").trim();
  const language = String(request.data?.language ?? "").trim().toLowerCase();
  const code = String(request.data?.code ?? "");

  if (!missionId || missionId.length > 40) {
    throw new HttpsError("invalid-argument", "Valid missionId is required.");
  }
  if (language !== "python") {
    throw new HttpsError("invalid-argument", "Only Python is supported in MVP Developer Mode.");
  }
  if (!code || Buffer.byteLength(code, "utf8") > MAX_CODE_BYTES) {
    throw new HttpsError("invalid-argument", "Source code is empty or exceeds 4 KB limit.");
  }

  const runnerUrl = process.env.PYTHON_RUNNER_URL;
  if (!runnerUrl || runnerUrl.includes("example.com")) {
    return {
      status: "runner_not_configured",
      passed: false,
      message: "Developer Mode Python runner is not configured yet on this Firebase project. Use Beginner Mode offline or deploy a sandboxed Judge0/Piston runner and set PYTHON_RUNNER_URL."
    };
  }

  // Enforce per-user daily execution quota
  const todayKey = new Date().toISOString().slice(0, 10);
  const quotaRef = db.doc(`users/${uid}/quotas/${todayKey}`);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(quotaRef);
    const runs = Number(snap.data()?.runnerCalls ?? 0);
    if (runs >= DAILY_RUNNER_LIMIT) {
      throw new HttpsError("resource-exhausted", "Daily Developer Mode run limit reached. Try again tomorrow.");
    }
    tx.set(quotaRef, { runnerCalls: runs + 1 }, { merge: true });
  });

  // Load server-only hidden tests
  const hiddenSnap = await db.doc(`hiddenTests/${missionId}`).get();
  if (!hiddenSnap.exists) {
    throw new HttpsError("not-found", "Server hidden tests not found for this mission.");
  }

  const hiddenTests = hiddenSnap.data()?.hiddenCases ?? [];

  // Forward to external sandboxed runner with strict CPU/memory/output limits
  const response = await fetch(`${runnerUrl.replace(/\/$/, "")}/execute`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...(process.env.PYTHON_RUNNER_API_KEY
        ? { Authorization: `Bearer ${process.env.PYTHON_RUNNER_API_KEY}` }
        : {})
    },
    body: JSON.stringify({
      language: "python",
      version: "3.11",
      source: code,
      tests: hiddenTests,
      limits: {
        cpuTimeSeconds: 2,
        memoryMb: 128,
        maxProcesses: 1,
        maxOutputBytes: 4096,
        networkDisabled: true
      }
    })
  });

  if (!response.ok) {
    throw new HttpsError("unavailable", "Code runner service temporarily unavailable.");
  }

  const runnerResult = (await response.json()) as {
    passed: boolean;
    results: Array<{ name: string; passed: boolean; message: string }>;
  };

  return {
    status: "evaluated",
    passed: Boolean(runnerResult.passed),
    results: (runnerResult.results ?? []).map((r) => ({
      name: String(r.name ?? "Test"),
      passed: Boolean(r.passed),
      message: String(r.message ?? "").slice(0, 240)
    }))
  };
});

/**
 * NOVA AI Mentor: Hint | Explain | Debug (no free-form chat in MVP).
 * Enforces kill switch, daily quota, input cap, and solution-leak guard.
 */
export const novaMentor = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  if (process.env.NOVA_MENTOR_ENABLED === "false") {
    throw new HttpsError("unavailable", "NOVA AI Mentor is temporarily disabled.");
  }

  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey || apiKey === "MY_GEMINI_API_KEY") {
    throw new HttpsError("failed-precondition", "GEMINI_API_KEY is not configured in Cloud Function secrets.");
  }

  const uid = request.auth.uid;
  const action = String(request.data?.action ?? "hint").toLowerCase();
  if (!["hint", "explain", "debug"].includes(action)) {
    throw new HttpsError("invalid-argument", "Action must be hint, explain, or debug.");
  }

  const concept = String(request.data?.concept ?? "sequence").slice(0, 40);
  const mode = String(request.data?.mode ?? "beginner").slice(0, 20);
  const goal = String(request.data?.goal ?? "").slice(0, 300);
  const playerCode = String(request.data?.playerCode ?? "").slice(0, 1200);
  const errorText = String(request.data?.errorText ?? "").slice(0, 300);

  const todayKey = new Date().toISOString().slice(0, 10);
  const quotaRef = db.doc(`users/${uid}/quotas/${todayKey}`);
  let remaining = DAILY_MENTOR_LIMIT;

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(quotaRef);
    const used = Number(snap.data()?.mentorCalls ?? 0);
    if (used >= DAILY_MENTOR_LIMIT) {
      throw new HttpsError("resource-exhausted", "Daily NOVA mentor quota reached.");
    }
    remaining = DAILY_MENTOR_LIMIT - (used + 1);
    tx.set(quotaRef, { mentorCalls: used + 1 }, { merge: true });
  });

  const ai = new GoogleGenAI({ apiKey });
  const systemInstruction = [
    "You are NOVA, a friendly coding mentor inside a game.",
    `Learner mode: ${mode}. Concept: ${concept}.`,
    "Give ONE short helpful reply (max 3 sentences). Do NOT write the full solution.",
    "Use simple words. Never claim the code passed or failed; the game's tests decide that."
  ].join(" ");

  const prompt = [
    `Action: ${action}`,
    `Goal: ${goal}`,
    playerCode ? `Player code/blocks:\n${playerCode}` : "",
    errorText ? `Error output: ${errorText}` : ""
  ]
    .filter(Boolean)
    .join("\n\n");

  const result = await ai.models.generateContent({
    model: "gemini-2.5-flash",
    contents: prompt,
    config: {
      systemInstruction,
      maxOutputTokens: 160,
      temperature: 0.4
    }
  });

  const reply = (result.text ?? "").trim();

  // Basic solution-leak guard for Mission 1
  if (
    reply.toLowerCase().includes("move_forward()\nmove_forward()\nmove_forward()\npress_switch()") ||
    reply.toLowerCase().includes("def solve(robot):\n    robot.move_forward")
  ) {
    return {
      reply: "Check how many tiles lie between Bot-01 and the Floor Switch, then finish with press_switch().",
      remainingToday: remaining
    };
  }

  return {
    reply,
    remainingToday: remaining
  };
});
