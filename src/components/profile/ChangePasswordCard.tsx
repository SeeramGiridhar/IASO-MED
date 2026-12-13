import { useState } from 'react';
import { Lock, Eye, EyeOff, CheckCircle2, AlertCircle, Loader2, Shield } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { formatAuthError } from '../../lib/utils';

interface ChangePasswordCardProps {
    email?: string;
    className?: string;
}

export default function ChangePasswordCard({ email, className = '' }: ChangePasswordCardProps) {
    const { user } = useAuth();
    const accountEmail = (email || user?.email || '').trim();

    const [currentPassword, setCurrentPassword] = useState('');
    const [newPassword, setNewPassword] = useState('');
    const [confirmPassword, setConfirmPassword] = useState('');
    const [showPasswords, setShowPasswords] = useState({
        current: false,
        next: false,
        confirm: false,
    });
    const [isSubmitting, setIsSubmitting] = useState(false);
    const [error, setError] = useState<string | null>(null);
    const [success, setSuccess] = useState<string | null>(null);

    const toggleVisibility = (field: 'current' | 'next' | 'confirm') => {
        setShowPasswords((prev) => ({ ...prev, [field]: !prev[field] }));
    };

    const handleSubmit = async (e: React.FormEvent) => {
        e.preventDefault();
        setError(null);
        setSuccess(null);

        if (!accountEmail) {
            setError('Unable to determine your account email. Please sign in again.');
            return;
        }
        if (!currentPassword) {
            setError('Please enter your current password.');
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
        if (newPassword === currentPassword) {
            setError('New password must be different from your current password.');
            return;
        }

        setIsSubmitting(true);
        try {
            const { error: verifyError } = await supabase.auth.signInWithPassword({
                email: accountEmail,
                password: currentPassword,
            });

            if (verifyError) {
                const normalized = verifyError.message.toLowerCase();
                if (normalized.includes('invalid login credentials')) {
                    setError('Current password is incorrect.');
                    return;
                }
                throw verifyError;
            }

            const { error: updateError } = await supabase.auth.updateUser({
                password: newPassword,
            });

            if (updateError) throw updateError;

            setCurrentPassword('');
            setNewPassword('');
            setConfirmPassword('');
            setShowPasswords({ current: false, next: false, confirm: false });
            setSuccess('Password updated successfully!');
        } catch (err: unknown) {
            setError(formatAuthError(err, 'Failed to update password. Please try again.'));
        } finally {
            setIsSubmitting(false);
        }
    };

    const fields = [
        {
            id: 'current-password',
            key: 'current' as const,
            label: 'Current Password',
            value: currentPassword,
            onChange: setCurrentPassword,
            placeholder: 'Enter current password',
            autoComplete: 'current-password',
            minLength: undefined,
        },
        {
            id: 'new-password',
            key: 'next' as const,
            label: 'New Password',
            value: newPassword,
            onChange: setNewPassword,
            placeholder: 'At least 8 characters',
            autoComplete: 'new-password',
            minLength: 8,
        },
        {
            id: 'confirm-new-password',
            key: 'confirm' as const,
            label: 'Confirm New Password',
            value: confirmPassword,
            onChange: setConfirmPassword,
            placeholder: 'Re-enter new password',
            autoComplete: 'new-password',
            minLength: 8,
        },
    ];

    return (
        <section
            id="security"
            className={`bg-white rounded-3xl border border-gray-100 p-8 shadow-sm ${className}`}
        >
            <div className="flex items-center gap-3 mb-6 pb-4 border-b border-gray-50">
                <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center text-primary-600">
                    <Shield className="w-5 h-5" />
                </div>
                <div>
                    <h3 className="text-xl font-bold text-gray-900">Account Security &amp; Password</h3>
                    <p className="text-xs text-gray-500 mt-0.5">Update your password to keep your account secure.</p>
                </div>
            </div>

            {error && (
                <div className="mb-5 p-4 bg-red-50 border border-red-100 rounded-xl flex items-start gap-3 text-red-600 text-sm font-medium">
                    <AlertCircle className="w-5 h-5 shrink-0 mt-0.5" />
                    <p>{error}</p>
                </div>
            )}

            {success && (
                <div className="mb-5 p-4 bg-green-50 border border-green-100 rounded-xl flex items-start gap-3 text-green-700 text-sm font-medium">
                    <CheckCircle2 className="w-5 h-5 shrink-0 mt-0.5 text-green-600" />
                    <p>{success}</p>
                </div>
            )}

            <form onSubmit={handleSubmit} className="space-y-4">
                <div className="grid sm:grid-cols-3 gap-4">
                    {fields.map((field) => {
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
                                        minLength={field.minLength}
                                        autoComplete={field.autoComplete}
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
                                        onClick={() => toggleVisibility(field.key)}
                                        className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
                                    >
                                        {visible ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                                    </button>
                                </div>
                            </div>
                        );
                    })}
                </div>

                <div className="pt-2 flex justify-end">
                    <button
                        type="submit"
                        disabled={isSubmitting}
                        className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-primary-600 hover:bg-primary-700 text-white text-sm font-bold rounded-xl shadow-md shadow-primary-500/20 transition-all disabled:opacity-60"
                    >
                        {isSubmitting ? (
                            <>
                                <Loader2 className="w-4 h-4 animate-spin" />
                                Updating...
                            </>
                        ) : (
                            'Change Password'
                        )}
                    </button>
                </div>
            </form>
        </section>
    );
}
