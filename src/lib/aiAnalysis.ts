/**
 * IASO Med - AI Medical Report Analysis Service
 * Uses Google Gemini via the secure server-side endpoint (/api/analyze).
 */
import { supabase } from './supabase';
import type { PreferredLanguage } from './utils';

export interface ReportMarker {
    name: string;
    value: string;
    unit?: string;
    range?: string;
    status: 'normal' | 'warning' | 'critical';
}

export interface AnalysisResult {
    summary: string;
    keyFindings: string[];
    recommendations: string[];
    markers?: ReportMarker[];
    severity: 'normal' | 'warning' | 'critical';
}

// Vercel serverless JSON body limit is 4.5 MB; base64 adds ~33% overhead.
export const MAX_ANALYZE_FILE_BYTES = 3 * 1024 * 1024;
export const ANALYZE_TIMEOUT_MS = 45000;

/**
 * Analyzes a medical report file via the server-side /api/analyze endpoint.
 */
export async function analyzeMedicalReport(
    file: File,
    preferredLanguage: PreferredLanguage = 'en',
): Promise<AnalysisResult> {
    if (file.size > MAX_ANALYZE_FILE_BYTES) {
        const mb = (file.size / (1024 * 1024)).toFixed(1);
        throw new Error(`File size (${mb} MB) exceeds the 3.0 MB AI analysis limit. Please upload a smaller image or PDF.`);
    }

    const base64Image = await fileToBase64(file);
    const base64Data = base64Image.split(',')[1];
    const lowerName = file.name.toLowerCase();
    const mimeType = file.type && file.type !== 'application/octet-stream'
        ? file.type
        : lowerName.endsWith('.pdf')
            ? 'application/pdf'
            : lowerName.endsWith('.png')
                ? 'image/png'
                : lowerName.endsWith('.webp')
                    ? 'image/webp'
                    : 'image/jpeg';

    const { data: { session } } = await supabase.auth.getSession();
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    if (session?.access_token) {
        headers.Authorization = `Bearer ${session.access_token}`;
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), ANALYZE_TIMEOUT_MS);

    try {
        const apiRes = await fetch('/api/analyze', {
            method: 'POST',
            headers,
            body: JSON.stringify({ base64Data, mimeType, preferredLanguage }),
            signal: controller.signal,
        });

        if (!apiRes.ok) {
            const errPayload = await apiRes.json().catch(() => ({}));
            throw new Error(errPayload.error || 'AI analysis service is unavailable on this host.');
        }

        const result = await apiRes.json();
        if (!result?.summary) {
            throw new Error('Invalid response received from AI analysis service.');
        }

        return result as AnalysisResult;
    } catch (err: unknown) {
        if (err instanceof Error && err.name === 'AbortError') {
            throw new Error('AI analysis timed out. Please try again in a few seconds.');
        }
        throw err;
    } finally {
        clearTimeout(timer);
    }
}

function fileToBase64(file: File): Promise<string> {
    return new Promise((resolve, reject) => {
        const reader = new FileReader();
        reader.readAsDataURL(file);
        reader.onload = () => resolve(reader.result as string);
        reader.onerror = (error) => reject(error);
    });
}
