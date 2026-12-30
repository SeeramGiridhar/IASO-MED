import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ShieldCheck, AlertCircle, LogOut, Loader2 } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import PatternGrid from './PatternGrid';
import { MIN_PATTERN_NODES } from '../../lib/patternLock';

export default function PatternLockGate() {
    const { user, unlockWithPattern, logout } = useAuth();
    const navigate = useNavigate();
    const [status, setStatus] = useState<'idle' | 'error' | 'success'>('idle');
    const [isVerifying, setIsVerifying] = useState(false);
    const [error, setError] = useState<string | null>(null);

    const handleComplete = async (nodes: number[]) => {
        setError(null);
        setIsVerifying(true);
        try {
            const ok = await unlockWithPattern(nodes);
            if (!ok) {
                setStatus('error');
                setError('Incorrect security pattern. Please try again.');
                setTimeout(() => setStatus('idle'), 700);
                return;
            }
            setStatus('success');
        } catch {
            setStatus('error');
            setError('Unable to verify pattern right now. Please try again.');
        } finally {
            setIsVerifying(false);
        }
    };

    const handleForgotPattern = async () => {
        await logout();
        navigate('/forgot-password');
    };

    return (
        <div className="min-h-[calc(100vh-64px)] flex items-center justify-center bg-gray-50 px-4 py-12">
            <div className="w-full max-w-md bg-white rounded-3xl border border-gray-100 shadow-xl p-8 text-center">
                <div className="w-14 h-14 mx-auto mb-4 rounded-2xl bg-primary-50 flex items-center justify-center text-primary-600">
                    <ShieldCheck className="w-7 h-7" />
                </div>

                <h1 className="text-2xl font-bold text-gray-900">Enter Security Pattern</h1>
                <p className="text-sm text-gray-500 mt-1 mb-6">
                    Signed in as <span className="font-semibold text-gray-700">{user?.name || user?.email}</span>. Draw your 3x3 pattern to unlock your health workspace.
                </p>

                {error && (
                    <div className="mb-5 p-3.5 bg-red-50 border border-red-100 rounded-xl flex items-center justify-center gap-2 text-xs font-medium text-red-600">
                        <AlertCircle className="w-4 h-4 shrink-0" />
                        <p>{error}</p>
                    </div>
                )}

                {isVerifying && (
                    <div className="mb-4 flex items-center justify-center gap-2 text-xs font-semibold text-primary-600">
                        <Loader2 className="w-4 h-4 animate-spin" />
                        Verifying pattern...
                    </div>
                )}

                <PatternGrid
                    disabled={isVerifying}
                    status={status}
                    onComplete={handleComplete}
                    onTooShort={() => {
                        setStatus('error');
                        setError(`Connect at least ${MIN_PATTERN_NODES} dots.`);
                        setTimeout(() => setStatus('idle'), 600);
                    }}
                />

                <div className="mt-6 pt-5 border-t border-gray-100 flex flex-col sm:flex-row items-center justify-center gap-3">
                    <button
                        type="button"
                        onClick={handleForgotPattern}
                        className="text-xs font-bold text-primary-600 hover:text-primary-700"
                    >
                        Forgot pattern? Reset via Email
                    </button>
                    <span className="hidden sm:inline text-gray-300">•</span>
                    <button
                        type="button"
                        onClick={logout}
                        className="inline-flex items-center gap-1.5 text-xs font-semibold text-gray-500 hover:text-red-600"
                    >
                        <LogOut className="w-3.5 h-3.5" />
                        Sign Out
                    </button>
                </div>
            </div>
        </div>
    );
}
