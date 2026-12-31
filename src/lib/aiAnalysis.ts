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

/**
 * Analyzes a medical report file via the server-side /api/analyze endpoint.
 */
export async function analyzeMedicalReport(
    file: File,
    preferredLanguage: PreferredLanguage = 'en',
): Promise<AnalysisResult> {
    const base64Image = await fileToBase64(file);
    const base64Data = base64Image.split(',')[1];
    const mimeType = file.type || 'image/jpeg';

    const { data: { session } } = await supabase.auth.getSession();
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    if (session?.access_token) {
        headers.Authorization = `Bearer ${session.access_token}`;
    }

    const apiRes = await fetch('/api/analyze', {
        method: 'POST',
        headers,
        body: JSON.stringify({ base64Data, mimeType, preferredLanguage })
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
}

function fileToBase64(file: File): Promise<string> {
    return new Promise((resolve, reject) => {
        const reader = new FileReader();
        reader.readAsDataURL(file);
        reader.onload = () => resolve(reader.result as string);
        reader.onerror = (error) => reject(error);
    });
}
