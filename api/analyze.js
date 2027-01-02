import { verifySupabaseAuth } from './_auth.js';
import { ANALYZE_MODELS, generateWithFallback } from './_gemini.js';

// Matches the 3.0 MB raw file guard on web/mobile (~4.0 MB base64 + small margin).
const MAX_BASE64_CHARS = Math.ceil(3.15 * 1024 * 1024 * (4 / 3));
const ALLOWED_SEVERITIES = new Set(['normal', 'warning', 'critical']);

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

function isAllowedMimeType(mimeType) {
    const normalized = mimeType.toLowerCase();
    return normalized === 'application/pdf' || normalized.startsWith('image/');
}

// Vercel Serverless Function: Secure Server-Side Medical Report Analysis
export default async function handler(req, res) {
    res.setHeader('Cache-Control', 'no-store');

    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    const apiKey = process.env.GEMINI_API_KEY;
    if (!apiKey) {
        return res.status(500).json({ error: 'Server-side GEMINI_API_KEY is not configured.' });
    }

    // Verify Supabase JWT Bearer token before invoking Gemini
    const auth = await verifySupabaseAuth(req);
    if (!auth.ok) {
        return res.status(auth.status).json({ error: auth.error });
    }

    try {
        const body = parseRequestBody(req.body);
        let base64Data = typeof body.base64Data === 'string' ? body.base64Data.trim() : '';
        let mimeType = typeof body.mimeType === 'string' && body.mimeType.trim() ? body.mimeType.trim() : 'image/jpeg';
        const preferredLanguage = typeof body.preferredLanguage === 'string' ? body.preferredLanguage : 'en';

        // Strip optional data URL prefix (e.g. "data:image/png;base64,...") if sent by a client.
        const dataUrlMatch = base64Data.match(/^data:([^;]+);base64,([\s\S]+)$/i);
        if (dataUrlMatch) {
            if (!body.mimeType) mimeType = dataUrlMatch[1].trim();
            base64Data = dataUrlMatch[2].trim();
        }

        if (!base64Data) {
            return res.status(400).json({ error: 'Missing image data' });
        }

        if (!isAllowedMimeType(mimeType)) {
            return res.status(400).json({ error: 'Unsupported file type. Please upload an image or PDF report.' });
        }

        if (base64Data.length > MAX_BASE64_CHARS) {
            return res.status(413).json({ error: 'File exceeds the 3.0 MB AI analysis limit. Please upload a smaller image or PDF.' });
        }

        const languageNotes = {
            en: 'Write summary, keyFindings, and recommendations in simple patient-friendly English.',
            'te-en': 'Write summary, keyFindings, and recommendations in simple Teluglish (Telugu written in English letters) while keeping JSON keys and status/severity enums in English.',
            te: 'Write summary, keyFindings, and recommendations in simple Telugu script (తెలుగు) while keeping JSON keys and status/severity enums in English.',
            hi: 'Write summary, keyFindings, and recommendations in simple Hindi script (हिन्दी) while keeping JSON keys and status/severity enums in English.',
        };
        const langInstruction = languageNotes[preferredLanguage] || languageNotes.en;

        const promptText = `You are a medical AI assistant specialized in analyzing medical reports. Your role is to:
1. Extract and interpret key medical data from report images accurately
2. Identify abnormal values and flag them
3. Provide clear, patient-friendly explanations
4. Classify overall severity: normal, warning, or critical
5. Suggest next steps (always recommend consulting a doctor)

Analyze this medical report image and provide your response in VALID JSON format with this exact structure:
{
  "summary": "Brief 2-3 sentence overview of the report",
  "keyFindings": ["Finding 1", "Finding 2"],
  "recommendations": ["Recommendation 1", "Recommendation 2"],
  "markers": [
    {
      "name": "Biomarker or Test Name",
      "value": "Measured Value",
      "unit": "Unit (e.g. mg/dL, g/dL, etc.)",
      "range": "Normal Reference Range",
      "status": "normal"
    }
  ],
  "severity": "normal"
}

IMPORTANT:
- Return ONLY valid JSON, no markdown formatting, no code fences
- Extract ONLY genuine findings and lab markers present in the image
- If quantitative test values are present, extract them into the markers array with status ("normal", "warning", or "critical")
- If no quantitative laboratory values exist (e.g. prescription, scan, notes), leave "markers": []
- In recommendations, always state that this is an AI assistive review and certified medical consultation is required
- severity must be exactly one of: "normal", "warning", or "critical"
- ${langInstruction}`;

        const result = await generateWithFallback({
            apiKey,
            models: ANALYZE_MODELS,
            useMinimalThinking: true,
            perAttemptTimeoutMs: 16000,
            totalTimeoutMs: 36000,
            payload: {
                contents: [{
                    parts: [
                        { text: promptText },
                        {
                            inlineData: {
                                mimeType,
                                data: base64Data,
                            },
                        },
                    ],
                }],
                generationConfig: {
                    temperature: 0.1,
                    responseMimeType: 'application/json',
                },
            },
        });

        if (!result.ok) {
            return res.status(result.status).json({
                error: result.error,
                retryable: Boolean(result.retryable),
            });
        }

        let jsonString = result.text.trim();
        const jsonMatch = jsonString.match(/```json\n?([\s\S]*?)\n?```/) || jsonString.match(/```\n?([\s\S]*?)\n?```/);
        if (jsonMatch) {
            jsonString = jsonMatch[1];
        }

        let parsed;
        try {
            parsed = JSON.parse(jsonString.trim());
        } catch {
            return res.status(502).json({ error: 'AI returned an unreadable report format. Please try again.' });
        }

        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed) || typeof parsed.summary !== 'string' || !parsed.summary.trim()) {
            return res.status(502).json({ error: 'AI returned an incomplete report summary. Please try again.' });
        }

        if (!ALLOWED_SEVERITIES.has(parsed.severity)) {
            parsed.severity = 'normal';
        }

        return res.status(200).json(parsed);
    } catch (err) {
        console.error('Server-side analysis error:', err);
        return res.status(500).json({ error: 'Internal server error during analysis' });
    }
}
