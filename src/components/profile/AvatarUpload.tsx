import { useRef, useState } from 'react';
import { Camera, Loader2 } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';

interface AvatarUploadProps {
    userId: string;
    name: string;
    avatarUrl?: string | null;
    initials: string;
    variant?: 'patient' | 'doctor';
    onUploaded: (url: string) => void;
    onError?: (message: string) => void;
}

const ALLOWED_TYPES = ['image/jpeg', 'image/png', 'image/webp'];
const MAX_BYTES = 2 * 1024 * 1024;

export default function AvatarUpload({
    userId,
    name,
    avatarUrl,
    initials,
    variant = 'patient',
    onUploaded,
    onError,
}: AvatarUploadProps) {
    const { refreshUser } = useAuth();
    const fileInputRef = useRef<HTMLInputElement>(null);
    const [isUploading, setIsUploading] = useState(false);

    const handleFileChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
        const file = e.target.files?.[0];
        e.target.value = '';
        if (!file) return;

        if (!ALLOWED_TYPES.includes(file.type)) {
            onError?.('Please choose a JPG, PNG, or WebP image.');
            return;
        }
        if (file.size > MAX_BYTES) {
            onError?.('Profile photo must be smaller than 2 MB.');
            return;
        }

        setIsUploading(true);
        try {
            const ext = file.name.split('.').pop()?.toLowerCase() || 'jpg';
            const path = `${userId}/avatar-${Date.now()}.${ext}`;

            const { error: uploadErr } = await supabase.storage
                .from('avatars')
                .upload(path, file, { upsert: true, contentType: file.type });

            if (uploadErr) throw uploadErr;

            const { data: urlData } = supabase.storage.from('avatars').getPublicUrl(path);
            const publicUrl = urlData.publicUrl;

            const { error: profileErr } = await supabase
                .from('profiles')
                .update({
                    avatar_url: publicUrl,
                    updated_at: new Date().toISOString(),
                })
                .eq('id', userId);

            if (profileErr) throw profileErr;

            onUploaded(publicUrl);
            await refreshUser();
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : 'Failed to upload profile photo.';
            onError?.(msg);
        } finally {
            setIsUploading(false);
        }
    };

    const isDoctor = variant === 'doctor';

    return (
        <div className={`relative inline-block ${isDoctor ? 'mb-8' : 'mb-6'}`}>
            <input
                ref={fileInputRef}
                type="file"
                accept="image/png,image/jpeg,image/webp"
                onChange={handleFileChange}
                className="hidden"
                aria-label="Upload profile photo"
            />

            {isDoctor ? (
                <div className="w-40 h-40 rounded-[2.5rem] bg-gradient-to-br from-primary-500 to-primary-800 p-1 shadow-2xl shadow-primary-500/30">
                    <div className="w-full h-full rounded-[2.3rem] bg-white flex items-center justify-center overflow-hidden">
                        {avatarUrl ? (
                            <img src={avatarUrl} className="w-full h-full object-cover" alt={name} />
                        ) : (
                            <span className="text-5xl font-black text-primary-600 bg-primary-50 w-full h-full flex items-center justify-center">
                                {initials}
                            </span>
                        )}
                    </div>
                </div>
            ) : (
                <div className="w-32 h-32 rounded-3xl bg-gradient-to-br from-primary-400 to-primary-600 flex items-center justify-center text-white text-4xl font-extrabold shadow-xl shadow-primary-500/25 overflow-hidden">
                    {avatarUrl ? (
                        <img src={avatarUrl} className="w-full h-full object-cover" alt={name} />
                    ) : (
                        <span>{initials}</span>
                    )}
                </div>
            )}

            <button
                type="button"
                onClick={() => fileInputRef.current?.click()}
                disabled={isUploading}
                title="Change profile photo"
                aria-label="Change profile photo"
                className={
                    isDoctor
                        ? 'absolute -bottom-2 -right-2 w-12 h-12 bg-primary-600 text-white border-4 border-white rounded-2xl shadow-xl flex items-center justify-center hover:bg-primary-700 transition-all hover:scale-110 disabled:opacity-60'
                        : 'absolute -bottom-2 -right-2 p-3 bg-white border border-gray-100 rounded-2xl text-primary-600 shadow-lg hover:bg-gray-50 transition-all disabled:opacity-60'
                }
            >
                {isUploading ? <Loader2 className="w-5 h-5 animate-spin" /> : <Camera className="w-5 h-5" />}
            </button>
        </div>
    );
}
