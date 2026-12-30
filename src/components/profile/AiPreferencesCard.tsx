import { useState } from 'react';
import { Languages, CheckCircle2, AlertCircle, Loader2 } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { LANGUAGE_OPTIONS, type PreferredLanguage } from '../../lib/utils';

interface AiPreferencesCardProps {
    userId: string;
    className?: string;
}

export default function AiPreferencesCard({ userId, className = '' }: AiPreferencesCardProps) {
    const { user, refreshUser } = useAuth();
    const currentLang = user?.preferredLanguage || 'en';
    const [savingLang, setSavingLang] = useState<PreferredLanguage | null>(null);
    const [status, setStatus] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

    const handleSelectLanguage = async (lang: PreferredLanguage) => {
        if (lang === currentLang || savingLang) return;
        setSavingLang(lang);
        setStatus(null);

        try {
            const { error } = await supabase
                .from('profiles')
                .update({
                    preferred_language: lang,
                    updated_at: new Date().toISOString(),
                })
                .eq('id', userId);

            if (error) throw error;

            if (typeof window !== 'undefined') {
                window.localStorage.setItem('iaso_preferred_language', lang);
            }
            await refreshUser();
            const chosen = LANGUAGE_OPTIONS.find((opt) => opt.value === lang);
            setStatus({ type: 'success', text: `AI language set to ${chosen?.label || lang}.` });
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : 'Failed to save AI language preference.';
            setStatus({ type: 'error', text: msg });
        } finally {
            setSavingLang(null);
        }
    };

    return (
        <section className={`bg-white rounded-3xl border border-gray-100 p-8 shadow-sm ${className}`}>
            <div className="flex flex-wrap items-center justify-between gap-3 mb-6 pb-4 border-b border-gray-50">
                <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-teal-50 flex items-center justify-center text-teal-600">
                        <Languages className="w-5 h-5" />
                    </div>
                    <div>
                        <h3 className="text-xl font-bold text-gray-900">AI Report &amp; Chatbot Language</h3>
                        <p className="text-xs text-gray-500 mt-0.5">
                            Choose the default language for IASO AI chat replies and new report summaries.
                        </p>
                    </div>
                </div>

                {status && (
                    <span
                        className={`inline-flex items-center gap-1.5 text-xs font-semibold px-3 py-1.5 rounded-xl border ${
                            status.type === 'success'
                                ? 'bg-green-50 text-green-700 border-green-100'
                                : 'bg-red-50 text-red-600 border-red-100'
                        }`}
                    >
                        {status.type === 'success' ? (
                            <CheckCircle2 className="w-3.5 h-3.5" />
                        ) : (
                            <AlertCircle className="w-3.5 h-3.5" />
                        )}
                        {status.text}
                    </span>
                )}
            </div>

            <div className="grid sm:grid-cols-2 gap-3">
                {LANGUAGE_OPTIONS.map((opt) => {
                    const active = opt.value === currentLang;
                    const busy = savingLang === opt.value;
                    return (
                        <button
                            key={opt.value}
                            type="button"
                            disabled={!!savingLang}
                            onClick={() => handleSelectLanguage(opt.value)}
                            className={`text-left p-4 rounded-2xl border transition-all flex items-center justify-between gap-3 ${
                                active
                                    ? 'bg-primary-50/70 border-primary-300 ring-1 ring-primary-200'
                                    : 'bg-gray-50 border-gray-100 hover:bg-gray-100/80'
                            }`}
                        >
                            <div>
                                <p className={`text-sm font-bold ${active ? 'text-primary-800' : 'text-gray-900'}`}>
                                    {opt.label}
                                </p>
                                <p className="text-xs text-gray-500 mt-0.5">{opt.hint}</p>
                            </div>
                            {busy ? (
                                <Loader2 className="w-4 h-4 animate-spin text-primary-600 shrink-0" />
                            ) : (
                                <span
                                    className={`w-4 h-4 rounded-full border-2 shrink-0 ${
                                        active ? 'border-primary-600 bg-primary-600' : 'border-gray-300 bg-white'
                                    }`}
                                />
                            )}
                        </button>
                    );
                })}
            </div>
        </section>
    );
}
