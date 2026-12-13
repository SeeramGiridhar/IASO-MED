import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Mail, LogOut, Trash2, AlertTriangle, CheckCircle2, AlertCircle, Loader2, MonitorSmartphone } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { formatAuthError } from '../../lib/utils';

interface AccountControlsCardProps {
    email: string;
    role: 'patient' | 'doctor' | 'admin';
    className?: string;
}

async function cleanupUserStorage(userId: string) {
    const buckets = ['avatars', 'medical-reports', 'doctor-credentials'];
    await Promise.allSettled(
        buckets.map(async (bucket) => {
            const { data: files } = await supabase.storage.from(bucket).list(userId, { limit: 100 });
            if (files && files.length > 0) {
                const paths = files.map((f) => `${userId}/${f.name}`);
                await supabase.storage.from(bucket).remove(paths);
            }
        }),
    );
}

export default function AccountControlsCard({ email, role, className = '' }: AccountControlsCardProps) {
    const { user, logout, logoutAllDevices } = useAuth();
    const navigate = useNavigate();

    const [newEmail, setNewEmail] = useState('');
    const [isUpdatingEmail, setIsUpdatingEmail] = useState(false);
    const [emailStatus, setEmailStatus] = useState<{ type: 'success' | 'error'; text: string } | null>(null);

    const [isSigningOutAll, setIsSigningOutAll] = useState(false);

    const [showDeleteConfirm, setShowDeleteConfirm] = useState(false);
    const [deletePhrase, setDeletePhrase] = useState('');
    const [isDeleting, setIsDeleting] = useState(false);
    const [dangerError, setDangerError] = useState<string | null>(null);

    const handleEmailChange = async (e: React.FormEvent) => {
        e.preventDefault();
        const trimmed = newEmail.trim().toLowerCase();
        setEmailStatus(null);

        if (!trimmed || !trimmed.includes('@')) {
            setEmailStatus({ type: 'error', text: 'Please enter a valid email address.' });
            return;
        }
        if (trimmed === email.trim().toLowerCase()) {
            setEmailStatus({ type: 'error', text: 'New email must be different from your current email.' });
            return;
        }

        setIsUpdatingEmail(true);
        try {
            const basePath = import.meta.env.BASE_URL || '/';
            const redirectTo =
                typeof window !== 'undefined' ? `${window.location.origin}${basePath}verify-email` : undefined;

            const { error } = await supabase.auth.updateUser(
                { email: trimmed },
                redirectTo ? { emailRedirectTo: redirectTo } : undefined,
            );
            if (error) throw error;

            setNewEmail('');
            setEmailStatus({
                type: 'success',
                text: `Confirmation link sent to ${trimmed} (and your current email if required). Open the link to finalize your email change.`,
            });
        } catch (err: unknown) {
            setEmailStatus({
                type: 'error',
                text: formatAuthError(err, 'Failed to request email change. Please try again.'),
            });
        } finally {
            setIsUpdatingEmail(false);
        }
    };

    const handleSignOutAll = async () => {
        setIsSigningOutAll(true);
        setDangerError(null);
        try {
            await logoutAllDevices();
            navigate('/login');
        } catch (err: unknown) {
            setDangerError(formatAuthError(err, 'Unable to sign out from all devices.'));
        } finally {
            setIsSigningOutAll(false);
        }
    };

    const handleDeleteAccount = async (e: React.FormEvent) => {
        e.preventDefault();
        if (!user || deletePhrase.trim() !== 'DELETE') return;

        setIsDeleting(true);
        setDangerError(null);
        try {
            await cleanupUserStorage(user.id);
            const { error } = await supabase.rpc('delete_own_account');
            if (error) throw error;

            await logout().catch(() => undefined);
            navigate('/');
        } catch (err: unknown) {
            setDangerError(
                err instanceof Error ? err.message : 'Unable to delete account right now. Please try again.',
            );
        } finally {
            setIsDeleting(false);
        }
    };

    return (
        <section className={`bg-white rounded-3xl border border-gray-100 p-8 shadow-sm space-y-8 ${className}`}>
            {/* 1. Email Address Change */}
            <div>
                <div className="flex items-center gap-3 mb-4 pb-3 border-b border-gray-50">
                    <div className="w-10 h-10 rounded-xl bg-blue-50 flex items-center justify-center text-blue-600">
                        <Mail className="w-5 h-5" />
                    </div>
                    <div>
                        <h3 className="text-lg font-bold text-gray-900">Login Email Address</h3>
                        <p className="text-xs text-gray-500">
                            Current email: <span className="font-semibold text-gray-700">{email}</span>
                        </p>
                    </div>
                </div>

                {emailStatus && (
                    <div
                        className={`mb-4 p-4 rounded-xl flex items-start gap-3 text-sm font-medium border ${
                            emailStatus.type === 'success'
                                ? 'bg-green-50 border-green-100 text-green-700'
                                : 'bg-red-50 border-red-100 text-red-600'
                        }`}
                    >
                        {emailStatus.type === 'success' ? (
                            <CheckCircle2 className="w-5 h-5 shrink-0 text-green-600" />
                        ) : (
                            <AlertCircle className="w-5 h-5 shrink-0" />
                        )}
                        <p>{emailStatus.text}</p>
                    </div>
                )}

                <form onSubmit={handleEmailChange} className="flex flex-col sm:flex-row gap-3">
                    <input
                        type="email"
                        required
                        aria-label="New email address"
                        value={newEmail}
                        onChange={(e) => {
                            setNewEmail(e.target.value);
                            if (emailStatus) setEmailStatus(null);
                        }}
                        placeholder="Enter new Gmail / email address"
                        className="flex-1 px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                    />
                    <button
                        type="submit"
                        disabled={isUpdatingEmail}
                        className="inline-flex items-center justify-center gap-2 px-5 py-3 bg-gray-900 hover:bg-primary-600 text-white text-sm font-bold rounded-xl transition-colors disabled:opacity-60 shrink-0"
                    >
                        {isUpdatingEmail ? <Loader2 className="w-4 h-4 animate-spin" /> : <Mail className="w-4 h-4" />}
                        Update Email
                    </button>
                </form>
            </div>

            {/* 2. Sign Out from All Devices */}
            <div className="pt-6 border-t border-gray-100 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                <div className="flex items-start gap-3">
                    <div className="w-10 h-10 rounded-xl bg-gray-100 flex items-center justify-center text-gray-700 shrink-0">
                        <MonitorSmartphone className="w-5 h-5" />
                    </div>
                    <div>
                        <h4 className="text-sm font-bold text-gray-900">Sign Out from All Devices</h4>
                        <p className="text-xs text-gray-500 mt-0.5">
                            End every active IASO Med session across phones, tablets, and shared computers.
                        </p>
                    </div>
                </div>
                <button
                    type="button"
                    onClick={handleSignOutAll}
                    disabled={isSigningOutAll}
                    className="inline-flex items-center justify-center gap-2 px-5 py-2.5 border border-gray-200 hover:border-gray-300 hover:bg-gray-50 text-gray-800 text-xs font-bold rounded-xl transition-all shrink-0 disabled:opacity-60"
                >
                    {isSigningOutAll ? <Loader2 className="w-4 h-4 animate-spin" /> : <LogOut className="w-4 h-4" />}
                    Sign Out Everywhere
                </button>
            </div>

            {/* 3. Danger Zone: Delete Account */}
            {role !== 'admin' && (
                <div className="pt-6 border-t border-red-100">
                    {dangerError && (
                        <div className="mb-4 p-4 bg-red-50 border border-red-100 rounded-xl flex items-start gap-3 text-red-600 text-sm font-medium">
                            <AlertCircle className="w-5 h-5 shrink-0" />
                            <p>{dangerError}</p>
                        </div>
                    )}

                    <div className="p-5 bg-red-50/60 border border-red-100 rounded-2xl">
                        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                            <div className="flex items-start gap-3">
                                <AlertTriangle className="w-5 h-5 text-red-600 shrink-0 mt-0.5" />
                                <div>
                                    <h4 className="text-sm font-bold text-red-900">Delete Account &amp; Erase Data</h4>
                                    <p className="text-xs text-red-700 mt-0.5">
                                        Permanently removes your profile, uploaded files, health records, and appointments. This cannot be undone.
                                    </p>
                                </div>
                            </div>

                            {!showDeleteConfirm && (
                                <button
                                    type="button"
                                    onClick={() => setShowDeleteConfirm(true)}
                                    className="inline-flex items-center justify-center gap-2 px-4 py-2.5 bg-white border border-red-200 text-red-600 hover:bg-red-600 hover:text-white text-xs font-bold rounded-xl transition-colors shrink-0"
                                >
                                    <Trash2 className="w-4 h-4" />
                                    Delete Account
                                </button>
                            )}
                        </div>

                        {showDeleteConfirm && (
                            <form onSubmit={handleDeleteAccount} className="mt-4 pt-4 border-t border-red-200/70 space-y-3">
                                <label htmlFor="confirm-delete-phrase" className="block text-xs font-bold text-red-900">
                                    Type <span className="font-mono bg-white px-1.5 py-0.5 rounded border border-red-200">DELETE</span> to permanently erase your account:
                                </label>
                                <div className="flex flex-col sm:flex-row gap-3">
                                    <input
                                        id="confirm-delete-phrase"
                                        type="text"
                                        value={deletePhrase}
                                        onChange={(e) => setDeletePhrase(e.target.value)}
                                        placeholder="Type DELETE"
                                        className="flex-1 px-4 py-2.5 bg-white border border-red-200 rounded-xl text-sm font-semibold text-red-900 focus:outline-none focus:border-red-500"
                                    />
                                    <button
                                        type="submit"
                                        disabled={deletePhrase.trim() !== 'DELETE' || isDeleting}
                                        className="inline-flex items-center justify-center gap-2 px-5 py-2.5 bg-red-600 hover:bg-red-700 text-white text-xs font-bold rounded-xl transition-colors disabled:opacity-50"
                                    >
                                        {isDeleting ? <Loader2 className="w-4 h-4 animate-spin" /> : <Trash2 className="w-4 h-4" />}
                                        Confirm Permanent Delete
                                    </button>
                                    <button
                                        type="button"
                                        onClick={() => {
                                            setShowDeleteConfirm(false);
                                            setDeletePhrase('');
                                            setDangerError(null);
                                        }}
                                        className="px-4 py-2.5 text-xs font-bold text-gray-600 hover:text-gray-800"
                                    >
                                        Cancel
                                    </button>
                                </div>
                            </form>
                        )}
                    </div>
                </div>
            )}
        </section>
    );
}
