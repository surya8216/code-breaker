import crypto from 'node:crypto';
import type { Request } from 'express';

const EPHEMERAL_FALLBACK_SECRET = crypto.randomBytes(32).toString('hex');

export interface AuthenticatedCaller {
  uid: string;
  authType: 'guest_session' | 'service_token';
}

function getSigningSecret(): string {
  const configured = (process.env.SESSION_SECRET ?? '').trim();
  return configured.length >= 16 ? configured : EPHEMERAL_FALLBACK_SECRET;
}

function safeEqualText(a: string, b: string): boolean {
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Issues a short-lived HMAC-SHA256 signed guest session token for preview/testing.
 * Stored in memory on clients (never hardcoded).
 */
export function issueGuestSessionToken(ttlSeconds = 3600): {
  token: string;
  uid: string;
  expiresAt: string;
} {
  const uid = `guest_${crypto.randomUUID()}`;
  const exp = Date.now() + ttlSeconds * 1000;
  const payload = Buffer.from(JSON.stringify({ uid, authType: 'guest_session', exp }), 'utf8').toString('base64url');
  const sig = crypto.createHmac('sha256', getSigningSecret()).update(payload).digest('base64url');
  return {
    token: `${payload}.${sig}`,
    uid,
    expiresAt: new Date(exp).toISOString(),
  };
}

export function verifyBearerAuth(req: Request): AuthenticatedCaller | null {
  const authHeader = req.header('authorization') ?? '';
  if (!authHeader.toLowerCase().startsWith('bearer ')) {
    return null;
  }
  const token = authHeader.slice(7).trim();
  if (!token || token.length > 1024) {
    return null;
  }

  // Optional pre-shared backend client token (only active when explicitly set in env)
  const configuredClientToken = (process.env.PYTHON_RUNNER_CLIENT_TOKEN ?? '').trim();
  if (configuredClientToken && safeEqualText(token, configuredClientToken)) {
    return { uid: 'service_client', authType: 'service_token' };
  }

  const parts = token.split('.');
  if (parts.length !== 2) return null;
  const [payloadB64, sigB64] = parts;
  if (!payloadB64 || !sigB64) return null;

  const expectedSig = crypto
    .createHmac('sha256', getSigningSecret())
    .update(payloadB64)
    .digest('base64url');

  if (!safeEqualText(sigB64, expectedSig)) {
    return null;
  }

  try {
    const parsed = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8')) as {
      uid?: unknown;
      authType?: unknown;
      exp?: unknown;
    };
    if (
      typeof parsed.uid !== 'string' ||
      !parsed.uid ||
      parsed.authType !== 'guest_session' ||
      typeof parsed.exp !== 'number' ||
      Date.now() > parsed.exp
    ) {
      return null;
    }
    return { uid: parsed.uid, authType: 'guest_session' };
  } catch {
    return null;
  }
}
