import { useState } from 'react';
import { Grid3X3, Lock, CheckCircle2, AlertCircle, Trash2, Pencil, Loader2 } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { hashPattern, MIN_PATTERN_NODES } from '../../lib/patternLock';
import PatternGrid from '../auth/PatternGrid';
import PatternSetupBox from '../auth/PatternSetupBox';

interface PatternLockCardProps {
    className?: string;
}

export default function PatternLockCard({ className = '' }: PatternLockCardProps) {
    const { user, patternEnabled, setPatternLockStatus, lockWithPattern } = useAuth();
    const [mode, setMode] = useState<'view' | 'setup' | 'verify-change' | 'verify-disable'>('view');
    const [gridStatus, setGridStatus] = useState<'idle' | 'error' | 'success'>('idle');
    const [isBusy, setIsBusy] = useState(false);
    const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

    if (!user) return null;

    const handleVerifyCurrent = async (nodes: number[]) => {
        setFeedback(null);
        setIsBusy(true);
        try {
            const hash = await hashPattern(user.id, nodes);
            const { data: isValid, error: verifyErr } = await supabase.rpc('verify_security_pattern', {
                p_hash: hash,
            });
            if (verifyErr || !isValid) {
                setGridStatus('error');
                setFeedback({ type: 'error', text: 'Current pattern did not match. Try again.' });
                setTimeout(() => setGridStatus('idle'), 700);
                return;
            }

            if (mode === 'verify-change') {
                setGridStatus('idle');
                setMode('setup');
                return;
            }

            if (mode === 'verify-disable') {
                const { error: disableErr } = await supabase.rpc('disable_security_pattern');
                if (disableErr) throw disableErr;
                setPatternLockStatus(false);
                setMode('view');
                setFeedback({ type: 'success', text: '3x3 pattern lock disabled.' });
            }
        } catch (err: unknown) {
            setGridStatus('error');
            setFeedback({
                type: 'error',
                text: err instanceof Error ? err.message : 'Unable to update pattern lock.',
            });
        } finally {
            setIsBusy(false);
        }
    };

    return (
        <section className={`bg-white rounded-3xl border border-gray-100 p-8 shadow-sm ${className}`}>
            <div className="flex flex-wrap items-center justify-between gap-3 mb-6 pb-4 border-b border-gray-50">
                <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-teal-50 flex items-center justify-center text-teal-600">
                        <Grid3X3 className="w-5 h-5" />
                    </div>
                    <div>
                        <h3 className="text-xl font-bold text-gray-900">3x3 Security Pattern Lock</h3>
                        <p className="text-xs text-gray-500 mt-0.5">
                            Protect your health dashboard and reports with a quick draw-to-unlock pattern.
                        </p>
                    </div>
                </div>

                <span
                    className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold border ${
                        patternEnabled
                            ? 'bg-green-50 text-green-700 border-green-200'
                            : 'bg-gray-50 text-gray-500 border-gray-200'
                    }`}
                >
                    {patternEnabled ? 'Enabled' : 'Not Set'}
                </span>
            </div>

            {feedback && (
                <div
                    className={`mb-5 p-4 rounded-xl flex items-start gap-3 text-sm font-medium border ${
                        feedback.type === 'success'
                            ? 'bg-green-50 border-green-100 text-green-700'
                            : 'bg-red-50 border-red-100 text-red-600'
                    }`}
                >
                    {feedback.type === 'success' ? (
                        <CheckCircle2 className="w-5 h-5 shrink-0 text-green-600" />
                    ) : (
                        <AlertCircle className="w-5 h-5 shrink-0" />
                    )}
                    <p>{feedback.text}</p>
                </div>
            )}

            {mode === 'view' && (
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-5 bg-gray-50 rounded-2xl border border-gray-100">
                    <div>
                        <p className="text-sm font-bold text-gray-900">
                            {patternEnabled ? 'Pattern lock is protecting your session' : 'No security pattern set yet'}
                        </p>
                        <p className="text-xs text-gray-500 mt-1">
                            {patternEnabled
                                ? 'New logins and browser sessions require your 3x3 pattern before opening health records.'
                                : 'Set up a phone-style 3x3 dot pattern for extra privacy on this device.'}
                        </p>
                    </div>

                    <div className="flex flex-wrap gap-2.5 shrink-0">
                        {!patternEnabled ? (
                            <button
                                type="button"
                                onClick={() => {
                                    setFeedback(null);
                                    setMode('setup');
                                }}
                                className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary-600 hover:bg-primary-700 text-white text-xs font-bold rounded-xl shadow-md shadow-primary-500/20 transition-all"
                            >
                                <Grid3X3 className="w-4 h-4" />
                                Set Up Pattern
                            </button>
                        ) : (
                            <>
                                <button
                                    type="button"
                                    onClick={lockWithPattern}
                                    className="inline-flex items-center gap-1.5 px-4 py-2.5 bg-gray-900 hover:bg-primary-600 text-white text-xs font-bold rounded-xl transition-colors"
                                >
                                    <Lock className="w-3.5 h-3.5" />
                                    Lock Screen Now
                                </button>
                                <button
                                    type="button"
                                    onClick={() => {
                                        setFeedback(null);
                                        setGridStatus('idle');
                                        setMode('verify-change');
                                    }}
                                    className="inline-flex items-center gap-1.5 px-4 py-2.5 bg-white border border-gray-200 hover:bg-gray-100 text-gray-700 text-xs font-bold rounded-xl transition-colors"
                                >
                                    <Pencil className="w-3.5 h-3.5" />
                                    Change
                                </button>
                                <button
                                    type="button"
                                    onClick={() => {
                                        setFeedback(null);
                                        setGridStatus('idle');
                                        setMode('verify-disable');
                                    }}
                                    className="inline-flex items-center gap-1.5 px-4 py-2.5 bg-white border border-red-200 hover:bg-red-50 text-red-600 text-xs font-bold rounded-xl transition-colors"
                                >
                                    <Trash2 className="w-3.5 h-3.5" />
                                    Disable
                                </button>
                            </>
                        )}
                    </div>
                </div>
            )}

            {mode === 'setup' && (
                <div className="p-6 bg-gray-50 rounded-2xl border border-gray-100">
                    <PatternSetupBox
                        userId={user.id}
                        onSuccess={() => {
                            setPatternLockStatus(true);
                            setMode('view');
                            setFeedback({ type: 'success', text: '3x3 security pattern saved and enabled!' });
                        }}
                        onCancel={() => setMode('view')}
                    />
                </div>
            )}

            {(mode === 'verify-change' || mode === 'verify-disable') && (
                <div className="p-6 bg-gray-50 rounded-2xl border border-gray-100 space-y-4 text-center">
                    <div>
                        <p className="text-sm font-bold text-gray-900">
                            {mode === 'verify-change'
                                ? 'Draw Current Pattern to Change It'
                                : 'Draw Current Pattern to Disable Lock'}
                        </p>
                        <p className="text-xs text-gray-500 mt-0.5">Verify your existing pattern first.</p>
                    </div>

                    {isBusy && (
                        <div className="flex items-center justify-center gap-2 text-xs font-semibold text-primary-600">
                            <Loader2 className="w-4 h-4 animate-spin" />
                            Checking pattern...
                        </div>
                    )}

                    <PatternGrid
                        disabled={isBusy}
                        status={gridStatus}
                        onComplete={handleVerifyCurrent}
                        onTooShort={() => {
                            setGridStatus('error');
                            setFeedback({ type: 'error', text: `Connect at least ${MIN_PATTERN_NODES} dots.` });
                            setTimeout(() => setGridStatus('idle'), 600);
                        }}
                    />

                    <button
                        type="button"
                        onClick={() => {
                            setMode('view');
                            setFeedback(null);
                        }}
                        className="text-xs font-semibold text-gray-500 hover:text-gray-700"
                    >
                        Cancel
                    </button>
                </div>
            )}
        </section>
    );
}
