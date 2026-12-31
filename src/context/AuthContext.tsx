/* eslint-disable react-refresh/only-export-components */
import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { supabase } from '../lib/supabase';
import { normalizePreferredLanguage, type PreferredLanguage } from '../lib/utils';
import { hashPattern, isSessionPatternUnlocked, setSessionPatternUnlocked } from '../lib/patternLock';
import type { User as SupabaseUser } from '@supabase/supabase-js';

type UserRole = 'patient' | 'doctor' | 'admin';

interface User {
    id: string;
    name: string;
    email: string;
    role: UserRole;
    avatarUrl?: string;
    phone?: string;
    dateOfBirth?: string;
    preferredLanguage: PreferredLanguage;
}

interface AuthContextType {
    user: User | null;
    isAuthenticated: boolean;
    isLoading: boolean;
    patternEnabled: boolean;
    isPatternLocked: boolean;
    logout: () => Promise<void>;
    logoutAllDevices: () => Promise<void>;
    refreshUser: () => Promise<void>;
    unlockWithPattern: (nodes: number[]) => Promise<boolean>;
    lockWithPattern: () => void;
    setPatternLockStatus: (enabled: boolean) => void;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const [user, setUser] = useState<User | null>(null);
    const [isLoading, setIsLoading] = useState(true);
    const [patternEnabled, setPatternEnabled] = useState(false);
    const [isPatternLocked, setIsPatternLocked] = useState(false);

    const mapUser = useCallback(async (supabaseUser: SupabaseUser) => {
        const metaRole = (supabaseUser.user_metadata?.role as UserRole) || 'patient';
        const metaName = supabaseUser.user_metadata?.full_name || supabaseUser.email?.split('@')[0] || 'User';

        // Read authoritative role & profile metadata from public.profiles (allows DB-promoted admins)
        let dbRole: UserRole = metaRole;
        let dbName: string = metaName;
        let dbAvatarUrl: string | undefined;
        let dbLanguage: PreferredLanguage = 'en';
        let hasPatternLock = false;
        try {
            const [{ data: profile }, { data: patternRpc }] = await Promise.all([
                supabase
                    .from('profiles')
                    .select('role, full_name, avatar_url, preferred_language')
                    .eq('id', supabaseUser.id)
                    .maybeSingle(),
                supabase.rpc('get_pattern_lock_status'),
            ]);

            if (profile?.role === 'admin' || profile?.role === 'doctor' || profile?.role === 'patient') {
                dbRole = profile.role;
            }
            if (profile?.full_name) {
                dbName = profile.full_name;
            }
            if (profile?.avatar_url) {
                dbAvatarUrl = profile.avatar_url;
            }
            dbLanguage = normalizePreferredLanguage(profile?.preferred_language);
            hasPatternLock = Boolean(patternRpc);
        } catch {
            // Fall back cleanly to user_metadata if profile fetch fails transiently
        }

        if (typeof window !== 'undefined') {
            window.localStorage.setItem('iaso_preferred_language', dbLanguage);
        }

        setPatternEnabled(hasPatternLock);
        setIsPatternLocked(hasPatternLock && !isSessionPatternUnlocked(supabaseUser.id));

        setUser({
            id: supabaseUser.id,
            name: dbName,
            email: supabaseUser.email || '',
            role: dbRole,
            avatarUrl: dbAvatarUrl,
            phone: (supabaseUser.user_metadata?.phone as string) || undefined,
            dateOfBirth: (supabaseUser.user_metadata?.date_of_birth as string) || undefined,
            preferredLanguage: dbLanguage,
        });
    }, []);

    useEffect(() => {
        let isMounted = true;
        let requestSeq = 0;

        // Safety fallback so ProtectedRoute never hangs indefinitely on reload
        const bootSafetyTimer = setTimeout(() => {
            if (isMounted) setIsLoading(false);
        }, 6000);

        const syncSession = (supabaseUser: SupabaseUser | null) => {
            const seq = ++requestSeq;
            if (!isMounted) return;
            if (!supabaseUser) {
                setUser(null);
                setPatternEnabled(false);
                setIsPatternLocked(false);
                setIsLoading(false);
                return;
            }

            // Defer profile lookup so PostgREST doesn't call getSession() inside GoTrue's auth lock
            setTimeout(() => {
                if (!isMounted || seq !== requestSeq) return;
                const withTimeout = Promise.race([
                    mapUser(supabaseUser),
                    new Promise<void>((resolve) => setTimeout(resolve, 4500)),
                ]);
                void withTimeout.finally(() => {
                    if (isMounted && seq === requestSeq) {
                        setIsLoading(false);
                    }
                });
            }, 0);
        };

        // Check active session on mount
        supabase.auth
            .getSession()
            .then(({ data: { session } }) => {
                syncSession(session?.user ?? null);
            })
            .catch(() => {
                if (isMounted) setIsLoading(false);
            });

        // Listen for auth changes synchronously (no awaited DB calls inside callback)
        const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
            if (event === 'INITIAL_SESSION' || event === 'TOKEN_REFRESHED') return;
            syncSession(session?.user ?? null);
        });

        return () => {
            isMounted = false;
            requestSeq++;
            clearTimeout(bootSafetyTimer);
            subscription.unsubscribe();
        };
    }, [mapUser]);

    const logout = async () => {
        if (user?.id) setSessionPatternUnlocked(user.id, false);
        await supabase.auth.signOut();
        setUser(null);
        setPatternEnabled(false);
        setIsPatternLocked(false);
    };

    const logoutAllDevices = async () => {
        if (user?.id) setSessionPatternUnlocked(user.id, false);
        await supabase.auth.signOut({ scope: 'global' });
        setUser(null);
        setPatternEnabled(false);
        setIsPatternLocked(false);
    };

    const refreshUser = useCallback(async () => {
        const { data: { session } } = await supabase.auth.getSession();
        if (session?.user) {
            await mapUser(session.user);
        }
    }, [mapUser]);

    const unlockWithPattern = useCallback(async (nodes: number[]): Promise<boolean> => {
        if (!user?.id) return false;
        const hash = await hashPattern(user.id, nodes);
        const { data, error } = await supabase.rpc('verify_security_pattern', { p_hash: hash });
        if (error || !data) return false;

        setSessionPatternUnlocked(user.id, true);
        setIsPatternLocked(false);
        return true;
    }, [user?.id]);

    const lockWithPattern = useCallback(() => {
        if (!user?.id || !patternEnabled) return;
        setSessionPatternUnlocked(user.id, false);
        setIsPatternLocked(true);
    }, [user?.id, patternEnabled]);

    const setPatternLockStatus = useCallback((enabled: boolean) => {
        setPatternEnabled(enabled);
        if (user?.id) {
            setSessionPatternUnlocked(user.id, enabled);
        }
        setIsPatternLocked(false);
    }, [user?.id]);

    return (
        <AuthContext.Provider
            value={{
                user,
                isAuthenticated: !!user,
                isLoading,
                patternEnabled,
                isPatternLocked,
                logout,
                logoutAllDevices,
                refreshUser,
                unlockWithPattern,
                lockWithPattern,
                setPatternLockStatus,
            }}
        >
            {children}
        </AuthContext.Provider>
    );
};

export const useAuth = () => {
    const context = useContext(AuthContext);
    if (context === undefined) {
        throw new Error('useAuth must be used within an AuthProvider');
    }
    return context;
};
