import test from 'node:test';
import assert from 'node:assert/strict';
import chatHandler from '../api/chat.js';
import analyzeHandler from '../api/analyze.js';
import keepAliveHandler from '../api/keep-alive.js';
import { CHAT_MODELS, ANALYZE_MODELS, generateWithFallback } from '../api/_gemini.js';

function createMockRes() {
  const headers = {};
  const res = {
    statusCode: 200,
    headers,
    body: undefined,
    setHeader(key, value) {
      headers[key.toLowerCase()] = value;
    },
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
  return res;
}

function withEnv(vars, fn) {
  const saved = {};
  for (const [k, v] of Object.entries(vars)) {
    saved[k] = process.env[k];
    if (v === undefined) delete process.env[k];
    else process.env[k] = v;
  }
  return Promise.resolve()
    .then(fn)
    .finally(() => {
      for (const [k, v] of Object.entries(saved)) {
        if (v === undefined) delete process.env[k];
        else process.env[k] = v;
      }
    });
}

function mockFetch(impl) {
  const original = globalThis.fetch;
  globalThis.fetch = impl;
  return () => {
    globalThis.fetch = original;
  };
}

test('POST /api/chat rejects non-POST methods with 405 and no-store header', async () => {
  const res = createMockRes();
  await chatHandler({ method: 'GET', headers: {} }, res);
  assert.equal(res.statusCode, 405);
  assert.equal(res.headers['cache-control'], 'no-store');
});

test('POST /api/chat rejects missing auth token with 401 before calling Gemini', async () => {
  let called = false;
  const restore = mockFetch(async () => {
    called = true;
    throw new Error('should not fetch');
  });
  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const res = createMockRes();
        await chatHandler({ method: 'POST', headers: {}, body: { message: 'hi' } }, res);
        assert.equal(res.statusCode, 401);
        assert.equal(called, false);
      }
    );
  } finally {
    restore();
  }
});

test('POST /api/chat rejects empty/non-object body with 400 after valid auth', async () => {
  const restore = mockFetch(async (url) => {
    if (String(url).includes('/auth/v1/user')) {
      return new Response(JSON.stringify({ id: 'u1' }), { status: 200 });
    }
    throw new Error(`Unexpected URL: ${url}`);
  });
  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const res1 = createMockRes();
        await chatHandler(
          { method: 'POST', headers: { authorization: 'Bearer valid-jwt' }, body: null },
          res1
        );
        assert.equal(res1.statusCode, 400);

        const res2 = createMockRes();
        await chatHandler(
          { method: 'POST', headers: { authorization: 'Bearer valid-jwt' }, body: { message: '   ' } },
          res2
        );
        assert.equal(res2.statusCode, 400);
      }
    );
  } finally {
    restore();
  }
});

test('POST /api/chat falls back from 503 primary model to next model and sends minimal thinking only on 3.x', async () => {
  const calls = [];
  const restore = mockFetch(async (url, opts) => {
    const u = String(url);
    if (u.includes('/auth/v1/user')) {
      return new Response(JSON.stringify({ id: 'u1' }), { status: 200 });
    }
    calls.push({ url: u, body: JSON.parse(opts.body) });
    if (u.includes('gemini-3.5-flash-lite')) {
      return new Response(
        JSON.stringify({ error: { message: 'This model is currently experiencing high demand.' } }),
        { status: 503 }
      );
    }
    if (u.includes('gemini-3.5-flash')) {
      return new Response(
        JSON.stringify({ error: { message: 'Rate limited' } }),
        { status: 429 }
      );
    }
    if (u.includes('gemini-2.5-flash-lite')) {
      return new Response(
        JSON.stringify({
          candidates: [{ content: { parts: [{ text: '**Drink water** and rest. Consult a doctor.' }] } }],
        }),
        { status: 200 }
      );
    }
    throw new Error(`Unexpected URL: ${u}`);
  });

  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const res = createMockRes();
        await chatHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: {
              message: 'x'.repeat(2500),
              history: 'h'.repeat(5000),
              preferredLanguage: 'te-en',
            },
          },
          res
        );
        assert.equal(res.statusCode, 200);
        assert.equal(res.body.text, 'Drink water and rest. Consult a doctor.');
        assert.equal(calls.length, 3);
        // Check order matches CHAT_MODELS
        assert.ok(calls[0].url.includes(CHAT_MODELS[0]));
        assert.ok(calls[1].url.includes(CHAT_MODELS[1]));
        assert.ok(calls[2].url.includes(CHAT_MODELS[2]));
        // thinkingConfig.thinkingLevel must be present on 3.x and omitted on 2.5
        assert.deepEqual(calls[0].body.generationConfig.thinkingConfig, { thinkingLevel: 'MINIMAL' });
        assert.deepEqual(calls[1].body.generationConfig.thinkingConfig, { thinkingLevel: 'MINIMAL' });
        assert.equal(calls[2].body.generationConfig.thinkingConfig, undefined);
        // Deprecated temperature must be omitted on 3.x and preserved on 2.5
        assert.equal(calls[0].body.generationConfig.temperature, undefined);
        assert.equal(calls[1].body.generationConfig.temperature, undefined);
        assert.equal(calls[2].body.generationConfig.temperature, 0.4);
        // maxOutputTokens raised to avoid truncating Telugu/Hindi Unicode replies
        assert.equal(calls[0].body.generationConfig.maxOutputTokens, 512);
        // Message and history lengths must be capped
        assert.ok(calls[0].body.contents[0].parts[0].text.length < 6200);
      }
    );
  } finally {
    restore();
  }
});

test('POST /api/chat returns friendly 503 when all models fail or time out', async () => {
  const restore = mockFetch(async (url) => {
    if (String(url).includes('/auth/v1/user')) {
      return new Response(JSON.stringify({ id: 'u1' }), { status: 200 });
    }
    return new Response(JSON.stringify({ error: { message: 'Overloaded' } }), { status: 503 });
  });

  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const res = createMockRes();
        await chatHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: { message: 'hello' },
          },
          res
        );
        assert.equal(res.statusCode, 503);
        assert.equal(res.body.retryable, true);
        assert.match(res.body.error, /temporarily busy/i);
      }
    );
  } finally {
    restore();
  }
});

test('generateWithFallback aborts stalled model and falls back cleanly', async () => {
  const calledModels = [];
  const restore = mockFetch(async (url, opts) => {
    const u = String(url);
    calledModels.push(u);
    if (u.includes('m1')) {
      return new Promise((_, reject) => {
        opts.signal.addEventListener('abort', () => {
          const err = new Error('Aborted');
          err.name = 'AbortError';
          reject(err);
        });
      });
    }
    return new Response(
      JSON.stringify({ candidates: [{ content: { parts: [{ text: 'ok from m2' }] } }] }),
      { status: 200 }
    );
  });

  try {
    const result = await generateWithFallback({
      apiKey: 'k',
      models: ['m1', 'm2'],
      payload: { contents: [{ parts: [{ text: 'hi' }] }], generationConfig: {} },
      perAttemptTimeoutMs: 1000,
      totalTimeoutMs: 4000,
    });
    assert.equal(result.ok, true);
    assert.equal(result.text, 'ok from m2');
    assert.equal(result.model, 'm2');
    assert.equal(calledModels.length, 2);
  } finally {
    restore();
  }
});

test('POST /api/analyze enforces auth, parses JSON cleanly, and returns 502 on invalid JSON', async () => {
  let analyzeMode = 'valid';
  const calls = [];
  const restore = mockFetch(async (url, opts) => {
    const u = String(url);
    if (u.includes('/auth/v1/user')) {
      return new Response(JSON.stringify({ id: 'u1' }), { status: 200 });
    }
    calls.push({ url: u, body: JSON.parse(opts.body) });
    const text =
      analyzeMode === 'valid'
        ? JSON.stringify({
            summary: 'Normal CBC report.',
            keyFindings: ['All values within range'],
            recommendations: ['Consult your doctor.'],
            markers: [],
            severity: 'normal',
          })
        : 'not valid json at all';
    return new Response(
      JSON.stringify({ candidates: [{ content: { parts: [{ text }] } }] }),
      { status: 200 }
    );
  });

  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const resUnauth = createMockRes();
        await analyzeHandler({ method: 'POST', headers: {}, body: { base64Data: 'abc' } }, resUnauth);
        assert.equal(resUnauth.statusCode, 401);

        const resOk = createMockRes();
        await analyzeHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: { base64Data: 'YWJj', mimeType: 'image/png' },
          },
          resOk
        );
        assert.equal(resOk.statusCode, 200);
        assert.equal(resOk.body.severity, 'normal');
        assert.ok(calls[0].url.includes(ANALYZE_MODELS[0]));
        assert.equal(calls[0].body.generationConfig.responseMimeType, 'application/json');

        analyzeMode = 'invalid';
        const resBadJson = createMockRes();
        await analyzeHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: { base64Data: 'YWJj', mimeType: 'image/png' },
          },
          resBadJson
        );
        assert.equal(resBadJson.statusCode, 502);
      }
    );
  } finally {
    restore();
  }
});

test('GET /api/keep-alive sets no-store and returns 200/502 properly', async () => {
  let status = 200;
  const restore = mockFetch(async () => new Response('ok', { status }));
  try {
    await withEnv(
      {
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
        CRON_SECRET: 'cron-secret',
      },
      async () => {
        const resUnauth = createMockRes();
        await keepAliveHandler({ method: 'GET', headers: {} }, resUnauth);
        assert.equal(resUnauth.statusCode, 401);
        assert.equal(resUnauth.headers['cache-control'], 'no-store');

        const resOk = createMockRes();
        await keepAliveHandler(
          { method: 'GET', headers: { authorization: 'Bearer cron-secret' } },
          resOk
        );
        assert.equal(resOk.statusCode, 200);
        assert.equal(resOk.body.ok, true);

        status = 500;
        const resDown = createMockRes();
        await keepAliveHandler(
          { method: 'GET', headers: { authorization: 'Bearer cron-secret' } },
          resDown
        );
        assert.equal(resDown.statusCode, 502);
        assert.equal(resDown.body.ok, false);
      }
    );
  } finally {
    restore();
  }
});

test('POST /api/chat skips thought parts, parses string JSON body, trims history on newline, and handles lowercase bearer', async () => {
  let capturedPrompt = '';
  const restore = mockFetch(async (url, opts) => {
    const u = String(url);
    if (u.includes('/auth/v1/user')) {
      assert.equal(u, 'https://example.supabase.co/auth/v1/user');
      return new Response(JSON.stringify({ id: 'u1' }), { status: 200 });
    }
    const body = JSON.parse(opts.body);
    capturedPrompt = body.contents[0].parts[0].text;
    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [
                { thought: true, text: 'Internal reasoning should never leak.' },
                { text: 'Normal answer.' },
              ],
            },
          },
        ],
      }),
      { status: 200 }
    );
  });

  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co/',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const lines = Array.from({ length: 120 }, (_, i) => `User: LINE_${i}_` + 'a'.repeat(40));
        const res = createMockRes();
        await chatHandler(
          {
            method: 'POST',
            headers: { authorization: 'bearer valid-jwt' },
            body: JSON.stringify({
              message: 'What is CBC?',
              history: lines.join('\n'),
              preferredLanguage: 'te',
            }),
          },
          res
        );
        assert.equal(res.statusCode, 200);
        assert.equal(res.body.text, 'Normal answer.');
        // First kept history line must start cleanly with "User: LINE_", never mid-word
        assert.match(capturedPrompt, /^User: LINE_\d+_/);
      }
    );
  } finally {
    restore();
  }
});

test('POST /api/chat returns 503 (not 401) when Supabase Auth returns 5xx', async () => {
  const restore = mockFetch(async () => new Response('outage', { status: 503 }));
  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const res = createMockRes();
        await chatHandler(
          { method: 'POST', headers: { authorization: 'Bearer valid-jwt' }, body: { message: 'hi' } },
          res
        );
        assert.equal(res.statusCode, 503);
      }
    );
  } finally {
    restore();
  }
});

test('POST /api/analyze strips data URL prefix, validates MIME/size, and rejects JSON without summary', async () => {
  let capturedInline = null;
  let returnEmptySummary = false;
  const restore = mockFetch(async (url, opts) => {
    const u = String(url);
    if (u.includes('/auth/v1/user')) {
      return new Response(JSON.stringify({ id: 'u1' }), { status: 200 });
    }
    const body = JSON.parse(opts.body);
    capturedInline = body.contents[0].parts[1].inlineData;
    assert.equal(body.generationConfig.temperature, undefined);
    const payload = returnEmptySummary ? { markers: [] } : { summary: 'Valid summary.', severity: 'unknown' };
    return new Response(
      JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(payload) }] } }] }),
      { status: 200 }
    );
  });

  try {
    await withEnv(
      {
        GEMINI_API_KEY: 'test-key',
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      },
      async () => {
        const resBadMime = createMockRes();
        await analyzeHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: { base64Data: 'YWJj', mimeType: 'application/zip' },
          },
          resBadMime
        );
        assert.equal(resBadMime.statusCode, 400);

        const resTooBig = createMockRes();
        await analyzeHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: { base64Data: 'A'.repeat(4_500_000), mimeType: 'image/jpeg' },
          },
          resTooBig
        );
        assert.equal(resTooBig.statusCode, 413);

        const resDataUrl = createMockRes();
        await analyzeHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: JSON.stringify({ base64Data: 'data:image/png;base64,YWJj' }),
          },
          resDataUrl
        );
        assert.equal(resDataUrl.statusCode, 200);
        assert.equal(capturedInline.mimeType, 'image/png');
        assert.equal(capturedInline.data, 'YWJj');
        assert.equal(resDataUrl.body.severity, 'normal');

        returnEmptySummary = true;
        const resEmpty = createMockRes();
        await analyzeHandler(
          {
            method: 'POST',
            headers: { authorization: 'Bearer valid-jwt' },
            body: { base64Data: 'YWJj', mimeType: 'image/png' },
          },
          resEmpty
        );
        assert.equal(resEmpty.statusCode, 502);
      }
    );
  } finally {
    restore();
  }
});
