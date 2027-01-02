// Shared helper for verifying Supabase JWT Bearer tokens on Vercel API routes.

const AUTH_TIMEOUT_MS = 5000;

export async function verifySupabaseAuth(req) {
    const authHeader = typeof req.headers?.authorization === 'string' ? req.headers.authorization.trim() : '';
    const token = /^Bearer\s+/i.test(authHeader) ? authHeader.replace(/^Bearer\s+/i, '').trim() : '';

    if (!token) {
        return { ok: false, status: 401, error: 'Authentication required. Please sign in.' };
    }

    const rawUrl = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL;
    const supabaseUrl = rawUrl ? rawUrl.replace(/\/+$/, '') : '';
    const supabaseKey = process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY;

    if (!supabaseUrl || !supabaseKey) {
        return { ok: false, status: 500, error: 'Server-side Supabase configuration is missing.' };
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), AUTH_TIMEOUT_MS);

    try {
        const userRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
            headers: {
                apikey: supabaseKey,
                Authorization: `Bearer ${token}`,
            },
            signal: controller.signal,
        });

        if (userRes.status >= 500) {
            return { ok: false, status: 503, error: 'Authentication service is temporarily unavailable. Please try again.' };
        }

        if (!userRes.ok) {
            return { ok: false, status: 401, error: 'Invalid or expired session token.' };
        }

        const user = await userRes.json().catch(() => null);
        return { ok: true, status: 200, user };
    } catch (err) {
        if (err && err.name === 'AbortError') {
            return { ok: false, status: 503, error: 'Authentication check timed out. Please try again.' };
        }
        return { ok: false, status: 401, error: 'Unable to verify user session.' };
    } finally {
        clearTimeout(timer);
    }
}
