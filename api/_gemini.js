// Shared Gemini API caller with strict timeouts and automatic model fallback.

const RETRYABLE_STATUSES = new Set([404, 429, 500, 502, 503, 504]);

// Speed-first order for short chat replies; gemini-2.5-flash is deprecated (auto-routes to 3.5-flash-lite).
export const CHAT_MODELS = ['gemini-3.5-flash-lite', 'gemini-3.5-flash', 'gemini-2.5-flash-lite'];

// Accuracy-first order for multimodal report extraction, falling back to faster clusters on 503/timeout.
export const ANALYZE_MODELS = ['gemini-3.5-flash', 'gemini-3.5-flash-lite', 'gemini-2.5-flash-lite'];

function buildGenerationConfig(model, baseConfig, useMinimalThinking) {
    const config = { ...(baseConfig || {}) };
    if (model.startsWith('gemini-3.')) {
        // Gemini 3.5+ deprecated sampling params (temperature/topP/topK); omitting avoids 400 errors.
        delete config.temperature;
        delete config.topP;
        delete config.topK;
        // Gemini 3.x uses thinkingConfig.thinkingLevel (passing thinkingBudget with thinkingLevel returns 400).
        if (useMinimalThinking) {
            config.thinkingConfig = { thinkingLevel: 'MINIMAL' };
        }
    }
    return config;
}

function extractResponseText(data) {
    const parts = data?.candidates?.[0]?.content?.parts;
    if (!Array.isArray(parts)) return '';
    // Skip internal reasoning parts ({ thought: true }) emitted by thinking models.
    return parts
        .filter((part) => part && part.thought !== true && typeof part.text === 'string')
        .map((part) => part.text)
        .join('')
        .trim();
}

export async function generateWithFallback({
    apiKey,
    models,
    payload,
    useMinimalThinking = false,
    perAttemptTimeoutMs = 7000,
    totalTimeoutMs = 16000,
}) {
    const deadline = Date.now() + totalTimeoutMs;
    let lastStatus = 503;
    let lastError = 'IASO AI is temporarily busy. Please try again in a few seconds.';

    for (let i = 0; i < models.length; i++) {
        const model = models[i];
        const remainingMs = deadline - Date.now();
        // Skip extra fallbacks if there isn't enough time budget left for a useful request.
        if (i > 0 && remainingMs < 2000) {
            break;
        }

        const attemptTimeout = Math.max(1000, Math.min(perAttemptTimeoutMs, remainingMs));
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), attemptTimeout);

        const body = {
            ...payload,
            generationConfig: buildGenerationConfig(model, payload.generationConfig, useMinimalThinking),
        };

        try {
            const response = await fetch(
                `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
                {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                        'X-goog-api-key': apiKey,
                    },
                    body: JSON.stringify(body),
                    signal: controller.signal,
                }
            );

            if (response.ok) {
                const data = await response.json();
                const text = extractResponseText(data);
                if (text.length > 0) {
                    return { ok: true, status: 200, text, model };
                }
                lastStatus = 502;
                lastError = 'Empty response from AI model.';
                continue;
            }

            const errData = await response.json().catch(() => ({}));
            const apiMessage = errData?.error?.message || `Gemini API failed (HTTP ${response.status})`;
            lastStatus = response.status;
            lastError = apiMessage;

            if (!RETRYABLE_STATUSES.has(response.status)) {
                return { ok: false, status: response.status, error: apiMessage, retryable: false };
            }
        } catch (err) {
            if (err && err.name === 'AbortError') {
                lastStatus = 504;
                lastError = 'AI request timed out while waiting for a response.';
            } else {
                lastStatus = 503;
                lastError = err?.message || 'Unable to reach AI service.';
            }
        } finally {
            clearTimeout(timer);
        }
    }

    const isTransient = RETRYABLE_STATUSES.has(lastStatus) || lastStatus === 502;
    return {
        ok: false,
        status: isTransient ? 503 : lastStatus,
        error: isTransient
            ? 'IASO AI is temporarily busy. Please try again in a few seconds.'
            : lastError,
        retryable: isTransient,
    };
}
