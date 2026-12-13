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
    if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    const apiKey = process.env.GEMINI_API_KEY || process.env.VITE_GEMINI_API_KEY;

    if (!apiKey) {
        return res.status(500).json({ error: 'Server-side GEMINI_API_KEY is not configured.' });
    }

    try {
        const { message, history, preferredLanguage } = req.body;

        if (!message) {
            return res.status(400).json({ error: 'Message is required' });
        }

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

        const fullPrompt = `${history ? `${history}\n` : ''}User: ${message}\nAssistant:`;

        const response = await fetch('https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'X-goog-api-key': apiKey
            },
            body: JSON.stringify({
                systemInstruction: {
                    parts: [{ text: systemPrompt }]
                },
                contents: [{
                    parts: [{ text: fullPrompt }]
                }],
                generationConfig: {
                    temperature: 0.4
                }
            })
        });

        if (!response.ok) {
            const errData = await response.json().catch(() => ({}));
            return res.status(response.status).json({ error: errData.error?.message || 'Gemini API failed' });
        }

        const data = await response.json();
        const rawText = data.candidates?.[0]?.content?.parts?.[0]?.text;

        if (!rawText) {
            return res.status(500).json({ error: 'Empty response from Gemini' });
        }

        return res.status(200).json({ text: cleanChatText(rawText) });
    } catch (err) {
        console.error('Server-side chat error:', err);
        return res.status(500).json({ error: err.message || 'Internal server error during chat' });
    }
}
