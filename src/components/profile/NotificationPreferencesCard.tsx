import { useState } from 'react';
import { Bell, CheckCircle2, AlertCircle, Loader2 } from 'lucide-react';
import { supabase } from '../../lib/supabase';
import type { NotificationPrefs } from '../../lib/utils';

interface NotificationPreferencesCardProps {
    userId: string;
    value: NotificationPrefs;
    onChange: (next: NotificationPrefs) => void;
    className?: string;
}

const OPTIONS: ReadonlyArray<{
    key: keyof NotificationPrefs;
    label: string;
    desc: string;
}> = [
    {
        key: 'email_reports',
        label: 'Report & Analysis Emails',
        desc: 'Receive report summaries and doctor review updates via email',
    },
    {
        key: 'email_appointments',
        label: 'Appointment Reminders',
        desc: 'Get booking confirmations and schedule reminders via email',
    },
    {
        key: 'push_alerts',
        label: 'Device & Browser Alerts',
        desc: 'Enable quick notifications for new messages and updates',
    },
];

export default function NotificationPreferencesCard({
    userId,
    value,
    onChange,
    className = '',
}: NotificationPreferencesCardProps) {
    const [savingKey, setSavingKey] = useState<keyof NotificationPrefs | null>(null);
    const [status, setStatus] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

    const handleToggle = async (key: keyof NotificationPrefs) => {
        const previous = value;
        const next: NotificationPrefs = { ...value, [key]: !value[key] };

        onChange(next);
        setSavingKey(key);
        setStatus(null);

        try {
            const { error } = await supabase
                .from('profiles')
                .update({
                    notification_preferences: next,
                    updated_at: new Date().toISOString(),
                })
                .eq('id', userId);

            if (error) throw error;
            setStatus({ type: 'success', text: 'Notification preferences saved.' });
        } catch (err: unknown) {
            onChange(previous);
            const msg = err instanceof Error ? err.message : 'Failed to save notification preferences.';
            setStatus({ type: 'error', text: msg });
        } finally {
            setSavingKey(null);
        }
    };

    return (
        <section className={`bg-white rounded-3xl border border-gray-100 p-8 shadow-sm ${className}`}>
            <div className="flex flex-wrap items-center justify-between gap-3 mb-6 pb-4 border-b border-gray-50">
                <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-amber-50 flex items-center justify-center text-amber-600">
                        <Bell className="w-5 h-5" />
                    </div>
                    <div>
                        <h3 className="text-xl font-bold text-gray-900">Notifications</h3>
                        <p className="text-xs text-gray-500 mt-0.5">Choose which emails and alerts you want to receive.</p>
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

            <div className="space-y-3">
                {OPTIONS.map((opt) => {
                    const enabled = value[opt.key];
                    const busy = savingKey === opt.key;
                    return (
                        <button
                            key={opt.key}
                            type="button"
                            role="switch"
                            aria-checked={enabled}
                            disabled={busy}
                            onClick={() => handleToggle(opt.key)}
                            className="w-full text-left flex items-center justify-between gap-4 p-4 hover:bg-gray-50 rounded-2xl transition-all border border-transparent hover:border-gray-100 disabled:opacity-70"
                        >
                            <div>
                                <p className="font-semibold text-gray-900 text-sm">{opt.label}</p>
                                <p className="text-xs text-gray-500 mt-0.5">{opt.desc}</p>
                            </div>
                            <div className="flex items-center gap-2 shrink-0">
                                {busy && <Loader2 className="w-3.5 h-3.5 animate-spin text-primary-600" />}
                                <div
                                    className={`w-12 h-6 rounded-full relative transition-colors ${
                                        enabled ? 'bg-primary-500' : 'bg-gray-200'
                                    }`}
                                >
                                    <div
                                        className={`absolute top-1 w-4 h-4 bg-white rounded-full shadow-sm transition-all ${
                                            enabled ? 'left-7' : 'left-1'
                                        }`}
                                    />
                                </div>
                            </div>
                        </button>
                    );
                })}
            </div>
        </section>
    );
}
