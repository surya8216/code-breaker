import 'dotenv/config';
import express, { type NextFunction, type Request, type Response } from 'express';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { issueGuestSessionToken, verifyBearerAuth } from './server/pythonRunner/auth.ts';
import { InMemoryRateLimiter } from './server/pythonRunner/rateLimiter.ts';
import { PythonExecutionService } from './server/pythonRunner/service.ts';
import { listPublicTestCaseMetadata } from './server/pythonRunner/testRegistry.ts';

export interface CreateServerOptions {
  env?: NodeJS.ProcessEnv;
  fetchImpl?: typeof fetch;
  serveFrontend?: boolean;
}

export async function createApp(options: CreateServerOptions = {}) {
  const env = options.env ?? process.env;
  const app = express();
  app.set('trust proxy', 1);

  const runnerService = new PythonExecutionService(env, options.fetchImpl ?? fetch);
  const executeLimiter = new InMemoryRateLimiter(60_000, 20);
  const dailyExecuteLimiter = new InMemoryRateLimiter(86_400_000, 200);
  const sessionLimiter = new InMemoryRateLimiter(60_000, 30);

  // Strict 32 KB JSON body limit before route handlers run
  app.use(express.json({ limit: '32kb' }));

  // Handle oversized / malformed JSON cleanly
  app.use((err: unknown, _req: Request, res: Response, next: NextFunction) => {
    if (err && typeof err === 'object' && 'type' in err) {
      const errType = (err as { type?: string }).type;
      if (errType === 'entity.too.large') {
        res.status(413).json({
          ok: false,
          status: 'PAYLOAD_TOO_LARGE',
          message: 'Request body exceeds 32 KB limit.',
          missionCompleted: false,
        });
        return;
      }
      if (errType === 'entity.parse.failed') {
        res.status(400).json({
          ok: false,
          status: 'INVALID_JSON',
          message: 'Malformed JSON request body.',
          missionCompleted: false,
        });
        return;
      }
    }
    next(err);
  });

  // Issue a short-lived signed guest token (stored in memory by client, never hardcoded)
  app.post('/api/auth/session', (req: Request, res: Response) => {
    const clientIp = req.ip || 'unknown';
    const rate = sessionLimiter.check(clientIp);
    if (!rate.allowed) {
      res.setHeader('Retry-After', String(rate.retryAfterSeconds));
      res.status(429).json({
        ok: false,
        status: 'RATE_LIMITED',
        message: 'Too many session requests. Try again shortly.',
      });
      return;
    }

    const session = issueGuestSessionToken();
    res.status(200).json({
      ok: true,
      token: session.token,
      uid: session.uid,
      expiresAt: session.expiresAt,
    });
  });

  // Public non-sensitive runner status & available test-case IDs (never exposes secrets/URLs)
  app.get('/api/python/status', (_req: Request, res: Response) => {
    res.status(200).json({
      ok: true,
      ...runnerService.getPublicStatus(),
      availableTestCases: listPublicTestCaseMetadata(),
    });
  });

  // Authoritative Python execution endpoint (proxies to isolated sandbox or simulation)
  app.post('/api/python/execute', async (req: Request, res: Response) => {
    const caller = verifyBearerAuth(req);
    if (!caller) {
      res.status(401).json({
        ok: false,
        status: 'UNAUTHORIZED',
        message: 'Valid Bearer authentication token is required.',
        missionCompleted: false,
      });
      return;
    }

    const perMinute = executeLimiter.check(`min:${caller.uid}`);
    if (!perMinute.allowed) {
      res.setHeader('Retry-After', String(perMinute.retryAfterSeconds));
      res.status(429).json({
        ok: false,
        status: 'RATE_LIMITED',
        message: 'Execution rate limit exceeded (max 20 runs/minute).',
        missionCompleted: false,
      });
      return;
    }

    const perDay = dailyExecuteLimiter.check(`day:${caller.uid}`);
    if (!perDay.allowed) {
      res.setHeader('Retry-After', String(perDay.retryAfterSeconds));
      res.status(429).json({
        ok: false,
        status: 'DAILY_QUOTA_EXCEEDED',
        message: 'Daily Python execution quota exceeded.',
        missionCompleted: false,
      });
      return;
    }

    const body = (req.body && typeof req.body === 'object' ? req.body : {}) as Record<string, unknown>;
    const result = await runnerService.execute({
      userId: caller.uid,
      missionId: body.missionId,
      sourceCode: body.sourceCode,
      testCaseIds: body.testCaseIds,
      simulationMode: body.simulationMode,
    });

    res.status(result.httpStatus).json(result.body);
  });

  if (options.serveFrontend !== false) {
    if (env.NODE_ENV === 'production') {
      const distDir = path.resolve(process.cwd(), 'dist');
      if (fs.existsSync(distDir)) {
        app.use(express.static(distDir));
        app.get('/{*splat}', (_req, res) => {
          res.sendFile(path.join(distDir, 'index.html'));
        });
      }
    } else {
      const { createServer: createViteServer } = await import('vite');
      const vite = await createViteServer({
        server: { middlewareMode: true },
        appType: 'spa',
      });
      app.use(vite.middlewares);
    }
  }

  return app;
}

const isMainEntry =
  typeof process.argv[1] === 'string' &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href;

if (isMainEntry) {
  const port = Number(process.env.PORT || 3000);
  createApp()
    .then((app) => {
      app.listen(port, '0.0.0.0', () => {
        console.log(`CODE BREAKER server listening on http://0.0.0.0:${port}`);
      });
    })
    .catch((err) => {
      console.error('Failed to start server:', err);
      process.exit(1);
    });
}
