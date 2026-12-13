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
