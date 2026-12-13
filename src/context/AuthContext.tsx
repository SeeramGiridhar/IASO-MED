/* eslint-disable react-refresh/only-export-components */
import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { supabase } from '../lib/supabase';
import { normalizePreferredLanguage, type PreferredLanguage } from '../lib/utils';
import type { User as SupabaseUser } from '@supabase/supabase-js';

type UserRole = 'patient' | 'doctor' | 'admin';

interface User {
    id: string;
    name: string;
    email: string;
    role: UserRole;
    avatarUrl?: string;
    preferredLanguage: PreferredLanguage;
}

interface AuthContextType {
    user: User | null;
    isAuthenticated: boolean;
    isLoading: boolean;
    logout: () => Promise<void>;
    logoutAllDevices: () => Promise<void>;
    refreshUser: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const [user, setUser] = useState<User | null>(null);
    const [isLoading, setIsLoading] = useState(true);

    const mapUser = useCallback(async (supabaseUser: SupabaseUser) => {
        const metaRole = (supabaseUser.user_metadata?.role as UserRole) || 'patient';
        const metaName = supabaseUser.user_metadata?.full_name || supabaseUser.email?.split('@')[0] || 'User';

        // Read authoritative role & profile metadata from public.profiles (allows DB-promoted admins)
        let dbRole: UserRole = metaRole;
        let dbName: string = metaName;
        let dbAvatarUrl: string | undefined;
        let dbLanguage: PreferredLanguage = 'en';
        try {
            const { data: profile } = await supabase
                .from('profiles')
                .select('role, full_name, avatar_url, preferred_language')
                .eq('id', supabaseUser.id)
                .maybeSingle();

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
        } catch {
            // Fall back cleanly to user_metadata if profile fetch fails transiently
        }

        if (typeof window !== 'undefined') {
            window.localStorage.setItem('iaso_preferred_language', dbLanguage);
        }

        setUser({
            id: supabaseUser.id,
            name: dbName,
            email: supabaseUser.email || '',
            role: dbRole,
            avatarUrl: dbAvatarUrl,
            preferredLanguage: dbLanguage,
        });
    }, []);

    useEffect(() => {
        let isMounted = true;
        let requestSeq = 0;

        const syncSession = (supabaseUser: SupabaseUser | null) => {
            const seq = ++requestSeq;
            if (!isMounted) return;
            if (!supabaseUser) {
                setUser(null);
                setIsLoading(false);
                return;
            }

            // Defer profile lookup so PostgREST doesn't call getSession() inside GoTrue's auth lock
            setTimeout(() => {
                if (!isMounted || seq !== requestSeq) return;
                void mapUser(supabaseUser).finally(() => {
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
        const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
            syncSession(session?.user ?? null);
        });

        return () => {
            isMounted = false;
            requestSeq++;
            subscription.unsubscribe();
        };
    }, [mapUser]);

    const logout = async () => {
        await supabase.auth.signOut();
        setUser(null);
    };

    const logoutAllDevices = async () => {
        await supabase.auth.signOut({ scope: 'global' });
        setUser(null);
    };

    const refreshUser = useCallback(async () => {
        const { data: { session } } = await supabase.auth.getSession();
        if (session?.user) {
            await mapUser(session.user);
        }
    }, [mapUser]);

    return (
        <AuthContext.Provider value={{ user, isAuthenticated: !!user, isLoading, logout, logoutAllDevices, refreshUser }}>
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
