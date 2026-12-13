import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';

export function cn(...inputs: ClassValue[]) {
    return twMerge(clsx(inputs));
}

export function getHomeRouteForRole(role?: 'patient' | 'doctor' | 'admin'): string {
    if (role === 'admin') return '/admin/verifications';
    if (role === 'doctor') return '/doctor/dashboard';
    return '/patient/dashboard';
}

export function formatAuthError(err: unknown, fallback: string): string {
    const raw = err instanceof Error ? err.message : fallback;
    const normalized = raw.toLowerCase();
    if (normalized.includes('failed to fetch') || normalized.includes('networkerror') || normalized.includes('load failed')) {
        return 'Unable to reach the authentication service right now. Please check your internet connection or wait 30 seconds and try again.';
    }
    if (normalized.includes('rate limit')) {
        return 'Too many email requests in a short time. Please wait a few minutes and try again.';
    }
    return raw || fallback;
}

export type PreferredLanguage = 'en' | 'te-en' | 'te' | 'hi';

export const LANGUAGE_OPTIONS: ReadonlyArray<{ value: PreferredLanguage; label: string; hint: string }> = [
    { value: 'en', label: 'English', hint: 'Clear everyday English' },
    { value: 'te-en', label: 'Teluglish', hint: 'Telugu written in English letters' },
    { value: 'te', label: 'Telugu (తెలుగు)', hint: 'తెలుగు script' },
    { value: 'hi', label: 'Hindi (हिन्दी)', hint: 'हिन्दी script' },
];

export function normalizePreferredLanguage(value?: string | null): PreferredLanguage {
    if (value === 'te' || value === 'hi' || value === 'te-en' || value === 'en') {
        return value;
    }
    return 'en';
}

export function calculateAge(dob?: string | null): string {
    if (!dob) return '--';
    const parsed = new Date(dob);
    if (Number.isNaN(parsed.getTime())) return '--';

    const today = new Date();
    let age = today.getFullYear() - parsed.getFullYear();
    const monthDiff = today.getMonth() - parsed.getMonth();
    if (monthDiff < 0 || (monthDiff === 0 && today.getDate() < parsed.getDate())) {
        age--;
    }
    return age >= 0 && age < 130 ? String(age) : '--';
}

export interface NotificationPrefs {
    email_reports: boolean;
    email_appointments: boolean;
    push_alerts: boolean;
}

export const DEFAULT_NOTIFICATION_PREFS: NotificationPrefs = {
    email_reports: true,
    email_appointments: true,
    push_alerts: false,
};

export function parseNotificationPrefs(raw: unknown): NotificationPrefs {
    if (!raw || typeof raw !== 'object') return DEFAULT_NOTIFICATION_PREFS;
    const obj = raw as Record<string, unknown>;
    return {
        email_reports: typeof obj.email_reports === 'boolean' ? obj.email_reports : true,
        email_appointments: typeof obj.email_appointments === 'boolean' ? obj.email_appointments : true,
        push_alerts: typeof obj.push_alerts === 'boolean' ? obj.push_alerts : false,
    };
}


