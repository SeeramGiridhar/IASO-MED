import { verifySupabaseAuth } from './_auth.js';
import { CHAT_MODELS, generateWithFallback } from './_gemini.js';

const MAX_MESSAGE_CHARS = 2000;
const MAX_HISTORY_CHARS = 4000;

function parseRequestBody(rawBody) {
    if (typeof rawBody === 'string') {
        try {
            const parsed = JSON.parse(rawBody);
            return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : {};
        } catch {
            return {};
        }
    }
    return rawBody && typeof rawBody === 'object' && !Array.isArray(rawBody) ? rawBody : {};
}

function trimHistoryCleanly(rawHistory, maxChars) {
    if (rawHistory.length <= maxChars) return rawHistory;
    const tail = rawHistory.slice(-maxChars);
    const firstNewline = tail.indexOf('\n');
    // Drop the partial leading line so Gemini never sees a cut-off sentence fragment.
    return firstNewline >= 0 ? tail.slice(firstNewline + 1).trim() : tail;
}

function cleanChatText(text) {
    return text
        .replace(/^#{1,6}\s+/gm, '')
        .replace(/^\s*[-*]\s+/gm, '• ')
        .replace(/\*\*([^*]+)\*\*/g, '$1')
        .replace(/__([^_]+)__/g, '$1')
        .replace(/\*([^\s*][^*\n]*?[^\s*]|\S)\*/g, '$1')
        .replace(/`([^`]+)`/g, '$1')
        .replace(/\n{3,}/g, '\n\n')
        .trim();
}

// Vercel Serverless Function: Secure Server-Side Health Assistant Chat
export default async function handler(req, res) {
    res.setHeader('Cache-Control', 'no-store');

    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    const apiKey = process.env.GEMINI_API_KEY;
    if (!apiKey) {
        return res.status(500).json({ error: 'Server-side GEMINI_API_KEY is not configured.' });
    }

    // Verify Supabase JWT Bearer token before invoking Gemini (matches /api/analyze)
    const auth = await verifySupabaseAuth(req);
    if (!auth.ok) {
        return res.status(auth.status).json({ error: auth.error });
    }

    try {
        const body = parseRequestBody(req.body);
        const message = typeof body.message === 'string' ? body.message.trim() : '';
        const rawHistory = typeof body.history === 'string' ? body.history.trim() : '';
        const preferredLanguage = typeof body.preferredLanguage === 'string' ? body.preferredLanguage : 'en';

        if (!message) {
            return res.status(400).json({ error: 'Message is required' });
        }

        const safeMessage = message.slice(0, MAX_MESSAGE_CHARS);
        const safeHistory = trimHistoryCleanly(rawHistory, MAX_HISTORY_CHARS);

        const languageInstructions = {
            en: 'Reply in simple, everyday English that is easy to scan on a small phone/chat window.',
            'te-en': 'Reply in simple Teluglish (Telugu language written naturally in English letters, mixed with easy English medical terms).',
            te: 'Reply in clear, simple Telugu script (తెలుగు) using everyday words patients can understand.',
            hi: 'Reply in clear, simple Hindi script (हिन्दी) using everyday words patients can understand.',
        };
        const langRule = languageInstructions[preferredLanguage] || languageInstructions.en;

        const systemPrompt = [
            'You are IASO AI, a friendly health assistant on IASO Med.',
            langRule,
            'Keep every reply SHORT (about 40-80 words, max 3-5 short lines or up to 3 brief bullet points).',
            'Never write long essays or 4+ numbered questions at once. Ask at most 1-2 quick follow-up questions if more context is needed.',
            'When relevant, share 1-2 simple care tips or when to seek urgent medical care.',
            'Use plain text only: do NOT use **bold**, *italics*, # headings, or markdown code formatting.',
            'End with a brief 1-line note reminding the user to consult a doctor for medical advice.'
        ].join(' ');

        const fullPrompt = `${safeHistory ? `${safeHistory}\n` : ''}User: ${safeMessage}\nAssistant:`;

        const result = await generateWithFallback({
            apiKey,
            models: CHAT_MODELS,
            useMinimalThinking: true,
            perAttemptTimeoutMs: 5500,
            totalTimeoutMs: 14000,
            payload: {
                systemInstruction: {
                    parts: [{ text: systemPrompt }],
                },
                contents: [{
                    parts: [{ text: fullPrompt }],
                }],
                generationConfig: {
                    // Stripped automatically for gemini-3.x; kept for gemini-2.5 fallback.
                    temperature: 0.4,
                    // 512 avoids mid-sentence truncation on Telugu/Hindi Unicode replies.
                    maxOutputTokens: 512,
                },
            },
        });

        if (!result.ok) {
            return res.status(result.status).json({
                error: result.error,
                retryable: Boolean(result.retryable),
            });
        }

        return res.status(200).json({ text: cleanChatText(result.text) });
    } catch (err) {
        console.error('Server-side chat error:', err);
        return res.status(500).json({ error: 'Internal server error during chat' });
    }
}
