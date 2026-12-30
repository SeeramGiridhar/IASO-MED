import { useEffect, useState } from 'react';
import { Lock, Eye, EyeOff, CheckCircle2, AlertCircle, Loader2, Shield, Mail, KeyRound, RefreshCw } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { formatAuthError } from '../../lib/utils';

interface ChangePasswordCardProps {
    email?: string;
    className?: string;
}

const RESEND_COOLDOWN_SECONDS = 60;

export default function ChangePasswordCard({ email, className = '' }: ChangePasswordCardProps) {
    const { user } = useAuth();
    const accountEmail = (email || user?.email || '').trim();

    const [otpSent, setOtpSent] = useState(false);
    const [cooldown, setCooldown] = useState(0);
    const [otp, setOtp] = useState('');
    const [newPassword, setNewPassword] = useState('');
    const [confirmPassword, setConfirmPassword] = useState('');
    const [showPasswords, setShowPasswords] = useState({ next: false, confirm: false });
    const [isSendingOtp, setIsSendingOtp] = useState(false);
    const [isSubmitting, setIsSubmitting] = useState(false);
    const [error, setError] = useState<string | null>(null);
    const [info, setInfo] = useState<string | null>(null);
    const [success, setSuccess] = useState<string | null>(null);

    useEffect(() => {
        if (cooldown <= 0) return;
        const timer = window.setInterval(() => {
            setCooldown((prev) => (prev <= 1 ? 0 : prev - 1));
        }, 1000);
        return () => window.clearInterval(timer);
    }, [cooldown]);

    const handleSendOtp = async () => {
        setError(null);
        setInfo(null);
        setSuccess(null);

        if (!accountEmail) {
            setError('Unable to determine your account email. Please sign in again.');
            return;
        }

        setIsSendingOtp(true);
        try {
            const { error: otpError } = await supabase.auth.signInWithOtp({
                email: accountEmail,
                options: {
                    shouldCreateUser: false,
                },
            });

            if (otpError) throw otpError;

            setOtpSent(true);
            setCooldown(RESEND_COOLDOWN_SECONDS);
            setInfo(`Verification OTP sent to ${accountEmail}. Check your inbox (and spam folder), then enter the code below.`);
        } catch (err: unknown) {
            setError(formatAuthError(err, 'Failed to send OTP to your email. Please try again.'));
        } finally {
            setIsSendingOtp(false);
        }
    };

    const handleSubmit = async (e: React.FormEvent) => {
        e.preventDefault();
        setError(null);
        setSuccess(null);

        const cleanOtp = otp.trim();

        if (!accountEmail) {
            setError('Unable to determine your account email. Please sign in again.');
            return;
        }
        if (cleanOtp.length < 6) {
            setError('Please enter the verification OTP sent to your email.');
            return;
        }
        if (newPassword.length < 8) {
            setError('New password must be at least 8 characters.');
            return;
        }
        if (newPassword !== confirmPassword) {
            setError('New passwords do not match.');
            return;
        }

        setIsSubmitting(true);
        try {
            const { error: verifyError } = await supabase.auth.verifyOtp({
                email: accountEmail,
                token: cleanOtp,
                type: 'email',
            });

            if (verifyError) {
                const normalized = verifyError.message.toLowerCase();
                if (normalized.includes('expired') || normalized.includes('invalid') || normalized.includes('token')) {
                    setError('Invalid or expired OTP code. Please check your Gmail and try again.');
                    return;
                }
                throw verifyError;
            }

            const { error: updateError } = await supabase.auth.updateUser({
                password: newPassword,
            });

            if (updateError) throw updateError;

            setOtp('');
            setNewPassword('');
            setConfirmPassword('');
            setOtpSent(false);
            setCooldown(0);
            setInfo(null);
            setShowPasswords({ next: false, confirm: false });
            setSuccess('OTP verified and password updated successfully!');
        } catch (err: unknown) {
            setError(formatAuthError(err, 'Failed to verify OTP or update password. Please try again.'));
        } finally {
            setIsSubmitting(false);
        }
    };

    const passwordFields = [
        {
            id: 'new-password',
            key: 'next' as const,
            label: 'New Password',
            value: newPassword,
            onChange: setNewPassword,
            placeholder: 'At least 8 characters',
        },
        {
            id: 'confirm-new-password',
            key: 'confirm' as const,
            label: 'Confirm New Password',
            value: confirmPassword,
            onChange: setConfirmPassword,
            placeholder: 'Re-enter new password',
        },
    ];

    return (
        <section
            id="security"
            className={`bg-white rounded-3xl border border-gray-100 p-8 shadow-sm ${className}`}
        >
            <div className="flex flex-wrap items-center justify-between gap-4 mb-6 pb-4 border-b border-gray-50">
                <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center text-primary-600">
                        <Shield className="w-5 h-5" />
                    </div>
                    <div>
                        <h3 className="text-xl font-bold text-gray-900">Account Security &amp; Password</h3>
                        <p className="text-xs text-gray-500 mt-0.5">
                            Verify your identity with a Gmail OTP before setting a new password.
                        </p>
                    </div>
                </div>

                {accountEmail && (
                    <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-gray-50 border border-gray-100 text-xs font-semibold text-gray-600">
                        <Mail className="w-3.5 h-3.5 text-primary-600" />
                        {accountEmail}
                    </span>
                )}
            </div>

            {error && (
                <div className="mb-5 p-4 bg-red-50 border border-red-100 rounded-xl flex items-start gap-3 text-red-600 text-sm font-medium">
                    <AlertCircle className="w-5 h-5 shrink-0 mt-0.5" />
                    <p>{error}</p>
                </div>
            )}

            {info && (
                <div className="mb-5 p-4 bg-blue-50 border border-blue-100 rounded-xl flex items-start gap-3 text-blue-800 text-sm font-medium">
                    <Mail className="w-5 h-5 shrink-0 mt-0.5 text-blue-600" />
                    <p>{info}</p>
                </div>
            )}

            {success && (
                <div className="mb-5 p-4 bg-green-50 border border-green-100 rounded-xl flex items-start gap-3 text-green-700 text-sm font-medium">
                    <CheckCircle2 className="w-5 h-5 shrink-0 mt-0.5 text-green-600" />
                    <p>{success}</p>
                </div>
            )}

            {!otpSent ? (
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-5 bg-gray-50 rounded-2xl border border-gray-100">
                    <div>
                        <p className="text-sm font-bold text-gray-900">Change Password via Email OTP</p>
                        <p className="text-xs text-gray-500 mt-1">
                            We will send a one-time verification code to <span className="font-semibold text-gray-700">{accountEmail || 'your email'}</span>.
                        </p>
                    </div>
                    <button
                        type="button"
                        onClick={handleSendOtp}
                        disabled={isSendingOtp || !accountEmail}
                        className="inline-flex items-center justify-center gap-2 px-5 py-3 bg-primary-600 hover:bg-primary-700 text-white text-sm font-bold rounded-xl shadow-md shadow-primary-500/20 transition-all disabled:opacity-60 shrink-0"
                    >
                        {isSendingOtp ? (
                            <>
                                <Loader2 className="w-4 h-4 animate-spin" />
                                Sending OTP...
                            </>
                        ) : (
                            <>
                                <Mail className="w-4 h-4" />
                                Send OTP to Gmail
                            </>
                        )}
                    </button>
                </div>
            ) : (
                <form onSubmit={handleSubmit} className="space-y-4">
                    <div className="grid sm:grid-cols-3 gap-4">
                        <div className="space-y-1.5">
                            <label
                                htmlFor="email-otp"
                                className="block text-xs font-bold text-gray-600 uppercase tracking-wider"
                            >
                                Gmail OTP Code
                            </label>
                            <div className="relative">
                                <KeyRound className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
                                <input
                                    id="email-otp"
                                    type="text"
                                    inputMode="numeric"
                                    autoComplete="one-time-code"
                                    required
                                    value={otp}
                                    onChange={(e) => {
                                        setOtp(e.target.value);
                                        if (error) setError(null);
                                        if (success) setSuccess(null);
                                    }}
                                    placeholder="Enter OTP from Gmail"
                                    className="w-full pl-10 pr-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-semibold tracking-wider focus:bg-white focus:border-primary-500 focus:outline-none transition-all"
                                />
                            </div>
                        </div>

                        {passwordFields.map((field) => {
                            const visible = showPasswords[field.key];
                            return (
                                <div key={field.id} className="space-y-1.5">
                                    <label
                                        htmlFor={field.id}
                                        className="block text-xs font-bold text-gray-600 uppercase tracking-wider"
                                    >
                                        {field.label}
                                    </label>
                                    <div className="relative">
                                        <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
                                        <input
                                            id={field.id}
                                            type={visible ? 'text' : 'password'}
                                            required
                                            minLength={8}
                                            autoComplete="new-password"
                                            value={field.value}
                                            onChange={(e) => {
                                                field.onChange(e.target.value);
                                                if (error) setError(null);
                                                if (success) setSuccess(null);
                                            }}
                                            placeholder={field.placeholder}
                                            className="w-full pl-10 pr-10 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none transition-all"
                                        />
                                        <button
                                            type="button"
                                            aria-label={visible ? `Hide ${field.label}` : `Show ${field.label}`}
                                            onClick={() => setShowPasswords((prev) => ({ ...prev, [field.key]: !prev[field.key] }))}
                                            className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
                                        >
                                            {visible ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                                        </button>
                                    </div>
                                </div>
                            );
                        })}
                    </div>

                    <div className="pt-2 flex flex-wrap items-center justify-between gap-3">
                        <div className="flex items-center gap-3">
                            <button
                                type="button"
                                onClick={handleSendOtp}
                                disabled={isSendingOtp || cooldown > 0}
                                className="inline-flex items-center gap-1.5 px-4 py-2.5 text-xs font-bold text-primary-600 bg-primary-50 hover:bg-primary-100 rounded-xl transition-colors disabled:opacity-50"
                            >
                                <RefreshCw className={`w-3.5 h-3.5 ${isSendingOtp ? 'animate-spin' : ''}`} />
                                {cooldown > 0 ? `Resend OTP in ${cooldown}s` : 'Resend OTP'}
                            </button>
                            <button
                                type="button"
                                onClick={() => {
                                    setOtpSent(false);
                                    setOtp('');
                                    setInfo(null);
                                    setError(null);
                                }}
                                className="text-xs font-semibold text-gray-500 hover:text-gray-700"
                            >
                                Cancel
                            </button>
                        </div>

                        <button
                            type="submit"
                            disabled={isSubmitting}
                            className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-primary-600 hover:bg-primary-700 text-white text-sm font-bold rounded-xl shadow-md shadow-primary-500/20 transition-all disabled:opacity-60"
                        >
                            {isSubmitting ? (
                                <>
                                    <Loader2 className="w-4 h-4 animate-spin" />
                                    Verifying &amp; Updating...
                                </>
                            ) : (
                                'Verify OTP & Update Password'
                            )}
                        </button>
                    </div>
                </form>
            )}
        </section>
    );
}
