import { createClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || 'https://dfwmhnwhepwtrbfrfdje.supabase.co';
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY || 'sb_publishable_UtW6L0TeoWlHOEGMX3grsQ_Jej-5Twx';

export interface AuthCallbackInfo {
    status: 'callback' | 'error' | 'none';
    kind: 'signup' | 'recovery' | 'unknown';
    error: string | null;
    hasTokenOrCode: boolean;
}

function detectAuthCallback(): AuthCallbackInfo {
    if (typeof window === 'undefined') {
        return { status: 'none', kind: 'unknown', error: null, hasTokenOrCode: false };
    }

    const hashParams = new URLSearchParams(window.location.hash.replace(/^#/, ''));
    const searchParams = new URLSearchParams(window.location.search);
    const authType = hashParams.get('type') || searchParams.get('type');
    const authError =
        hashParams.get('error_description') ||
        searchParams.get('error_description') ||
        hashParams.get('error') ||
        searchParams.get('error');

    const hasTokenOrCode = Boolean(
        hashParams.get('access_token') ||
        searchParams.get('code') ||
        searchParams.get('token_hash')
    );

    const pathname = window.location.pathname;
    const isRecoveryPath = pathname.endsWith('/reset-password');
    const kind: AuthCallbackInfo['kind'] =
        authType === 'recovery' || isRecoveryPath
            ? 'recovery'
            : authType === 'signup' || authType === 'email' || pathname.endsWith('/verify-email')
                ? 'signup'
                : 'unknown';

    if (authError) {
        return {
            status: 'error',
            kind,
            error: authError.replace(/\+/g, ' '),
            hasTokenOrCode,
        };
    }

    if (hasTokenOrCode) {
        return {
            status: 'callback',
            kind,
            error: null,
            hasTokenOrCode: true,
        };
    }

    return { status: 'none', kind: 'unknown', error: null, hasTokenOrCode: false };
}

const initialCallback = detectAuthCallback();

export let initialEmailVerification: AuthCallbackInfo =
    initialCallback.kind === 'signup'
        ? initialCallback
        : { status: 'none', kind: 'unknown', error: null, hasTokenOrCode: false };

export let initialPasswordRecovery: AuthCallbackInfo =
    initialCallback.kind === 'recovery'
        ? initialCallback
        : { status: 'none', kind: 'unknown', error: null, hasTokenOrCode: false };

export function clearInitialEmailVerification() {
    initialEmailVerification = { status: 'none', kind: 'unknown', error: null, hasTokenOrCode: false };
}

export function clearInitialPasswordRecovery() {
    initialPasswordRecovery = { status: 'none', kind: 'unknown', error: null, hasTokenOrCode: false };
}

export const supabase = createClient(supabaseUrl, supabaseAnonKey);
