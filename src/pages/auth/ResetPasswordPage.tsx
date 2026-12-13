import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Lock, Heart, AlertCircle, CheckCircle2, Loader2, Eye, EyeOff, ArrowRight } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { clearInitialPasswordRecovery, initialPasswordRecovery, supabase } from '../../lib/supabase';
import PatternSetupBox from '../../components/auth/PatternSetupBox';

export default function ResetPasswordPage() {
    const { user, isAuthenticated, isLoading } = useAuth();
    const [password, setPassword] = useState('');
    const [confirmPassword, setConfirmPassword] = useState('');
    const [showPassword, setShowPassword] = useState(false);
    const [isSubmitting, setIsSubmitting] = useState(false);
    const [error, setError] = useState<string | null>(initialPasswordRecovery.error);
    const [resetUserId, setResetUserId] = useState<string | null>(null);
    const [patternSaved, setPatternSaved] = useState(false);
    const [updated, setUpdated] = useState(false);
    const [recoveryEventSeen, setRecoveryEventSeen] = useState(false);

    useEffect(() => {
        const { data: { subscription } } = supabase.auth.onAuthStateChange((event) => {
            if (event === 'PASSWORD_RECOVERY') {
                setRecoveryEventSeen(true);
            }
        });
        return () => {
            subscription.unsubscribe();
            clearInitialPasswordRecovery();
        };
    }, []);

    const hasValidRecoverySession =
        !updated &&
        initialPasswordRecovery.status !== 'error' &&
        (recoveryEventSeen || (initialPasswordRecovery.status === 'callback' && isAuthenticated));

    const handleSubmit = async (e: React.FormEvent) => {
        e.preventDefault();
        setError(null);

        if (password.length < 8) {
            setError('Password must be at least 8 characters.');
            return;
        }
        if (password !== confirmPassword) {
            setError('Passwords do not match.');
            return;
        }

        setIsSubmitting(true);
        try {
            const { data: updateData, error: updateError } = await supabase.auth.updateUser({ password });
            if (updateError) throw updateError;
            const uid = updateData.user?.id || user?.id || null;
            if (uid) {
                setResetUserId(uid);
            } else {
                await supabase.auth.signOut();
                setUpdated(true);
            }
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : 'Failed to update password.';
            setError(msg);
        } finally {
            setIsSubmitting(false);
        }
    };

    const finishReset = async (disableOldPattern = false) => {
        if (disableOldPattern) {
            try {
                await supabase.rpc('disable_security_pattern');
            } catch {
                // Ignore if no pattern was previously set
            }
        }
        await supabase.auth.signOut();
        setUpdated(true);
    };

    return (
        <div className="min-h-[calc(100vh-64px)] flex items-center justify-center bg-gray-50 py-12 px-4">
            <div className="relative w-full max-w-md">
                <div className="bg-white rounded-3xl shadow-xl border border-gray-100 p-8 sm:p-10">
                    <div className="text-center mb-8">
                        <Link to="/" className="inline-flex items-center gap-2">
                            <div className="w-10 h-10 rounded-xl bg-primary-600 flex items-center justify-center shadow-lg">
                                <Heart className="w-5 h-5 text-white" />
                            </div>
                            <span className="text-2xl font-bold text-gray-900 tracking-tight">
                                IASO<span className="text-primary-600">Med</span>
                            </span>
                        </Link>
                        <h1 className="mt-4 text-2xl font-bold text-gray-900">Set New Password</h1>
                        <p className="mt-1 text-sm text-gray-500">
                            Choose a strong new password for your IASO Med account.
                        </p>
                    </div>

                    {updated ? (
                        <div className="text-center space-y-6">
                            <div className="p-5 bg-green-50 border border-green-100 rounded-2xl flex flex-col items-center gap-2 text-green-800">
                                <CheckCircle2 className="w-8 h-8 text-green-600" />
                                <p className="font-bold text-sm">
                                    {patternSaved
                                        ? 'Password and 3x3 security pattern updated!'
                                        : 'Password updated successfully!'}
                                </p>
                                <p className="text-xs text-green-700 leading-relaxed">
                                    {patternSaved
                                        ? 'Sign in with your new password, then draw your new 3x3 pattern to unlock.'
                                        : 'Please sign in using your new password.'}
                                </p>
                            </div>
                            <Link
                                to="/login"
                                className="inline-flex items-center justify-center gap-2 w-full py-3.5 bg-primary-600 text-white font-bold rounded-2xl hover:bg-primary-700 transition-all"
                            >
                                Sign In with New Password
                                <ArrowRight className="w-4 h-4" />
                            </Link>
                        </div>
                    ) : resetUserId ? (
                        <div className="space-y-5">
                            <div className="p-4 bg-green-50 border border-green-100 rounded-2xl flex items-center gap-3 text-green-800 text-xs font-semibold">
                                <CheckCircle2 className="w-5 h-5 text-green-600 shrink-0" />
                                <span>Password updated! Set up an optional 3x3 security pattern below, or skip to Sign In.</span>
                            </div>

                            <PatternSetupBox
                                userId={resetUserId}
                                onSuccess={async () => {
                                    setPatternSaved(true);
                                    await finishReset(false);
                                }}
                                onCancel={() => { void finishReset(false); }}
                                cancelLabel="Skip & Sign In"
                            />

                            <div className="text-center pt-2 border-t border-gray-100">
                                <button
                                    type="button"
                                    onClick={() => { void finishReset(true); }}
                                    className="text-xs font-semibold text-gray-500 hover:text-red-600"
                                >
                                    Disable previous pattern lock &amp; Sign In
                                </button>
                            </div>
                        </div>
                    ) : initialPasswordRecovery.status === 'callback' && isLoading && !recoveryEventSeen ? (
                        <div className="py-8 flex flex-col items-center">
                            <Loader2 className="w-10 h-10 text-primary-600 animate-spin mb-4" />
                            <p className="text-sm font-medium text-gray-600">Validating recovery link...</p>
                        </div>
                    ) : !hasValidRecoverySession ? (
                        <div className="text-center space-y-6">
                            <div className="p-5 bg-red-50 border border-red-100 rounded-2xl flex flex-col items-center gap-2 text-red-700">
                                <AlertCircle className="w-8 h-8 text-red-600" />
                                <p className="font-bold text-sm">Recovery Link Invalid or Expired</p>
                                <p className="text-xs text-red-600 leading-relaxed">
                                    {error || 'Please request a fresh password reset link to continue.'}
                                </p>
                            </div>
                            <Link
                                to="/forgot-password"
                                className="inline-flex items-center justify-center gap-2 w-full py-3.5 bg-primary-600 text-white font-bold rounded-2xl hover:bg-primary-700 transition-all"
                            >
                                Request New Reset Link
                                <ArrowRight className="w-4 h-4" />
                            </Link>
                        </div>
                    ) : (
                        <form onSubmit={handleSubmit} className="space-y-5">
                            {error && (
                                <div className="p-4 bg-red-50 border border-red-100 rounded-xl flex items-start gap-3 text-red-600 text-sm font-medium">
                                    <AlertCircle className="w-5 h-5 shrink-0" />
                                    <p>{error}</p>
                                </div>
                            )}

                            <div className="space-y-2">
                                <label htmlFor="new-password" className="text-sm font-bold text-gray-700 ml-1">
                                    New Password
                                </label>
                                <div className="relative">
                                    <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                    <input
                                        id="new-password"
                                        type={showPassword ? 'text' : 'password'}
                                        required
                                        minLength={8}
                                        value={password}
                                        onChange={(e) => {
                                            setPassword(e.target.value);
                                            if (error) setError(null);
                                        }}
                                        placeholder="At least 8 characters"
                                        className="w-full pl-11 pr-11 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium"
                                    />
                                    <button
                                        type="button"
                                        aria-label={showPassword ? 'Hide password' : 'Show password'}
                                        onClick={() => setShowPassword(!showPassword)}
                                        className="absolute right-3.5 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
                                    >
                                        {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
                                    </button>
                                </div>
                            </div>

                            <div className="space-y-2">
                                <label htmlFor="confirm-password" className="text-sm font-bold text-gray-700 ml-1">
                                    Confirm New Password
                                </label>
                                <div className="relative">
                                    <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                    <input
                                        id="confirm-password"
                                        type={showPassword ? 'text' : 'password'}
                                        required
                                        minLength={8}
                                        value={confirmPassword}
                                        onChange={(e) => {
                                            setConfirmPassword(e.target.value);
                                            if (error) setError(null);
                                        }}
                                        placeholder="Re-enter new password"
                                        className="w-full pl-11 pr-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium"
                                    />
                                </div>
                            </div>

                            <button
                                type="submit"
                                disabled={isSubmitting}
                                className="w-full py-4 bg-primary-600 text-white font-bold rounded-2xl shadow-xl shadow-primary-500/20 hover:bg-primary-700 transition-all flex items-center justify-center gap-2 disabled:opacity-50"
                            >
                                {isSubmitting ? (
                                    <>
                                        <Loader2 className="w-5 h-5 animate-spin" />
                                        Updating Password...
                                    </>
                                ) : (
                                    'Update Password'
                                )}
                            </button>
                        </form>
                    )}
                </div>
            </div>
        </div>
    );
}
