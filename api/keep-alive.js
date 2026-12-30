// Vercel Serverless Function: Daily Supabase Keep-Alive Ping
// Called automatically by Vercel Cron (see vercel.json "crons")
export default async function handler(req, res) {
    if (req.method !== 'GET') {
        return res.status(405).json({ error: 'Method not allowed' });
    }

    // Optional protection if CRON_SECRET is set in Vercel env vars
    if (process.env.CRON_SECRET) {
        const authHeader = req.headers.authorization;
        if (authHeader !== `Bearer ${process.env.CRON_SECRET}`) {
            return res.status(401).json({ error: 'Unauthorized' });
        }
    }

    const supabaseUrl = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL;
    const supabaseKey = process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY;

    if (!supabaseUrl || !supabaseKey) {
        return res.status(500).json({ error: 'Missing Supabase environment variables.' });
    }

    try {
        // Lightweight health check — keeps Supabase free-tier active without exposing user data
        const response = await fetch(`${supabaseUrl}/auth/v1/health`, {
            method: 'GET',
            headers: {
                apikey: supabaseKey,
                Authorization: `Bearer ${supabaseKey}`,
            },
        });

        if (!response.ok) {
            return res.status(502).json({
                ok: false,
                supabaseStatus: response.status,
            });
        }

        return res.status(200).json({
            ok: true,
            supabaseStatus: response.status,
            checkedAt: new Date().toISOString(),
        });
    } catch (error) {
        return res.status(500).json({
            ok: false,
            error: 'Supabase ping failed',
            message: error instanceof Error ? error.message : 'Unknown error',
        });
    }
}
