import { useState, useEffect, useCallback } from 'react';
import { User, Phone, Heart, Shield, LogOut, ChevronRight, Loader2, Pencil, Save, X, CheckCircle2, AlertCircle } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { calculateAge, DEFAULT_NOTIFICATION_PREFS, parseNotificationPrefs, type NotificationPrefs } from '../../lib/utils';
import AvatarUpload from '../../components/profile/AvatarUpload';
import ChangePasswordCard from '../../components/profile/ChangePasswordCard';
import PatternLockCard from '../../components/profile/PatternLockCard';
import AiPreferencesCard from '../../components/profile/AiPreferencesCard';
import MedicalDataExportCard from '../../components/profile/MedicalDataExportCard';
import AccountControlsCard from '../../components/profile/AccountControlsCard';
import NotificationPreferencesCard from '../../components/profile/NotificationPreferencesCard';

interface PatientData {
    name: string;
    email: string;
    phone: string;
    avatarUrl: string | null;
    rawDob: string;
    dob: string;
    gender: string;
    bloodGroup: string;
    allergies: string[];
    medicalHistory: string;
    emergencyContact: { name?: string; phone?: string } | null;
    notifications: NotificationPrefs;
}

const BLOOD_GROUPS = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const GENDERS = ['Male', 'Female', 'Other', 'Prefer not to say'];

export default function PatientProfile() {
    const { user, logout, refreshUser, isLoading: authLoading } = useAuth();
    const [isLoading, setIsLoading] = useState(true);
    const [hasLoaded, setHasLoaded] = useState(false);

    const [profile, setProfile] = useState<PatientData>({
        name: user?.name || 'Awaiting Setup',
        email: user?.email || '',
        phone: '',
        avatarUrl: user?.avatarUrl || null,
        rawDob: '',
        dob: 'Not provided',
        gender: 'Not specified',
        bloodGroup: 'Not set',
        allergies: [],
        medicalHistory: '',
        emergencyContact: null,
        notifications: DEFAULT_NOTIFICATION_PREFS,
    });

    const [isEditing, setIsEditing] = useState(false);
    const [isSaving, setIsSaving] = useState(false);
    const [saveMessage, setSaveMessage] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
    const [avatarMessage, setAvatarMessage] = useState<string | null>(null);

    const [editForm, setEditForm] = useState({
        name: '',
        phone: '',
        dob: '',
        gender: '',
        bloodGroup: '',
        allergiesText: '',
        medicalHistory: '',
        emergencyName: '',
        emergencyPhone: '',
    });

    const populateEditForm = (data: PatientData) => {
        setEditForm({
            name: data.name === 'Awaiting Setup' ? '' : data.name,
            phone: data.phone,
            dob: data.rawDob,
            gender: data.gender === 'Not specified' ? '' : data.gender,
            bloodGroup: data.bloodGroup === 'Not set' ? '' : data.bloodGroup,
            allergiesText: data.allergies.join(', '),
            medicalHistory: data.medicalHistory,
            emergencyName: data.emergencyContact?.name || '',
            emergencyPhone: data.emergencyContact?.phone || '',
        });
    };

    const fetchPatientData = useCallback(async () => {
        if (authLoading) return;
        if (!user) {
            setIsLoading(false);
            setHasLoaded(true);
            return;
        }
        setIsLoading(true);
        try {
            const [{ data: patientRecord }, { data: profileRecord }] = await Promise.all([
                supabase
                    .from('patients')
                    .select('date_of_birth, gender, blood_group, allergies, medical_history, emergency_contact')
                    .eq('id', user.id)
                    .maybeSingle(),
                supabase
                    .from('profiles')
                    .select('full_name, email, phone, avatar_url, notification_preferences')
                    .eq('id', user.id)
                    .maybeSingle(),
            ]);

            const rawDob = patientRecord?.date_of_birth || user.dateOfBirth || '';
            const nextData: PatientData = {
                name: profileRecord?.full_name || user.name || 'Patient',
                email: profileRecord?.email || user.email || '',
                phone: profileRecord?.phone || user.phone || '',
                avatarUrl: profileRecord?.avatar_url || null,
                rawDob,
                dob: rawDob ? new Date(rawDob).toLocaleDateString() : 'Not provided',
                gender: patientRecord?.gender || 'Not specified',
                bloodGroup: patientRecord?.blood_group || 'Not set',
                allergies: Array.isArray(patientRecord?.allergies) ? patientRecord.allergies : [],
                medicalHistory: patientRecord?.medical_history || '',
                emergencyContact: patientRecord?.emergency_contact || null,
                notifications: parseNotificationPrefs(profileRecord?.notification_preferences),
            };

            setProfile(nextData);
            populateEditForm(nextData);
        } catch (err) {
            console.error('Error fetching patient profile:', err);
        } finally {
            setIsLoading(false);
            setHasLoaded(true);
        }
    }, [user, authLoading]);

    useEffect(() => {
        fetchPatientData();
    }, [fetchPatientData]);

    const handleSaveProfile = async (e: React.FormEvent) => {
        e.preventDefault();
        if (!user) return;

        const cleanName = editForm.name.trim();
        if (!cleanName) {
            setSaveMessage({ type: 'error', text: 'Full Name is required.' });
            return;
        }

        setIsSaving(true);
        setSaveMessage(null);
        try {
            const allergies = editForm.allergiesText
                .split(',')
                .map((item) => item.trim())
                .filter(Boolean);

            const emergencyContact =
                editForm.emergencyName.trim() || editForm.emergencyPhone.trim()
                    ? {
                        name: editForm.emergencyName.trim(),
                        phone: editForm.emergencyPhone.trim(),
                    }
                    : null;

            const [{ error: profileErr }, { error: patientErr }] = await Promise.all([
                supabase
                    .from('profiles')
                    .update({
                        full_name: cleanName,
                        phone: editForm.phone.trim() || null,
                        updated_at: new Date().toISOString(),
                    })
                    .eq('id', user.id),
                supabase
                    .from('patients')
                    .upsert(
                        {
                            id: user.id,
                            date_of_birth: editForm.dob || null,
                            gender: editForm.gender || null,
                            blood_group: editForm.bloodGroup || null,
                            allergies,
                            medical_history: editForm.medicalHistory.trim() || null,
                            emergency_contact: emergencyContact,
                        },
                        { onConflict: 'id' },
                    ),
            ]);

            if (profileErr) throw profileErr;
            if (patientErr) throw patientErr;

            setIsEditing(false);
            setSaveMessage({ type: 'success', text: 'Profile and health details saved successfully.' });
            await fetchPatientData();
            await refreshUser();
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : 'Failed to save profile changes.';
            setSaveMessage({ type: 'error', text: msg });
        } finally {
            setIsSaving(false);
        }
    };

    if (isLoading && !hasLoaded) {
        return (
            <div className="min-h-[60vh] flex items-center justify-center">
                <Loader2 className="w-10 h-10 text-primary-500 animate-spin" />
            </div>
        );
    }

    const computedAge = calculateAge(profile.rawDob);
    const shortId = user?.id ? `#IA-${user.id.slice(0, 6).toUpperCase()}` : '#IA-PATIENT';

    return (
        <div className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 py-8 lg:py-12">
            <div className="flex flex-col lg:flex-row gap-8">
                {/* Left Column: Profile Card */}
                <div className="lg:w-1/3">
                    <div className="bg-white rounded-3xl border border-gray-100 p-8 shadow-sm text-center">
                        {user && (
                            <AvatarUpload
                                userId={user.id}
                                name={profile.name}
                                avatarUrl={profile.avatarUrl}
                                initials={profile.name.substring(0, 2).toUpperCase()}
                                variant="patient"
                                onUploaded={(url) => {
                                    setProfile((prev) => ({ ...prev, avatarUrl: url }));
                                    setAvatarMessage('Profile photo updated.');
                                }}
                                onError={(msg) => setAvatarMessage(msg)}
                            />
                        )}

                        {avatarMessage && (
                            <p className="text-xs font-semibold text-primary-700 bg-primary-50 px-3 py-1.5 rounded-xl mb-4">
                                {avatarMessage}
                            </p>
                        )}

                        <h2 className="text-2xl font-bold text-gray-900 mb-1">{profile.name}</h2>
                        <p className="text-gray-500 text-sm font-medium mb-6 uppercase tracking-wider">Patient ID: {shortId}</p>

                        <div className="grid grid-cols-3 gap-2 py-6 border-y border-gray-50 mb-8">
                            <div>
                                <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-1">Blood</p>
                                <p className="text-sm font-bold text-gray-900">{profile.bloodGroup}</p>
                            </div>
                            <div className="border-x border-gray-50">
                                <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-1">Gender</p>
                                <p className="text-sm font-bold text-gray-900">{profile.gender}</p>
                            </div>
                            <div>
                                <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-1">Age</p>
                                <p className="text-sm font-bold text-gray-900">{computedAge === '--' ? '--' : `${computedAge} Yrs`}</p>
                            </div>
                        </div>

                        <div className="space-y-2">
                            <button
                                type="button"
                                onClick={() => document.getElementById('security')?.scrollIntoView({ behavior: 'smooth' })}
                                className="w-full flex items-center justify-between p-4 bg-gray-50 rounded-2xl text-gray-700 hover:bg-gray-100 transition-all group"
                            >
                                <div className="flex items-center gap-3">
                                    <Shield className="w-5 h-5 text-primary-500" />
                                    <span className="text-sm font-semibold">Privacy &amp; Security</span>
                                </div>
                                <ChevronRight className="w-4 h-4 text-gray-400 group-hover:translate-x-1 transition-transform" />
                            </button>
                            <button
                                onClick={logout}
                                className="w-full flex items-center gap-3 p-4 text-red-600 font-semibold hover:bg-red-50 rounded-2xl transition-all"
                            >
                                <LogOut className="w-5 h-5" />
                                <span className="text-sm">Logout</span>
                            </button>
                        </div>
                    </div>
                </div>

                {/* Right Column: Detailed Info & Settings */}
                <div className="lg:w-2/3 space-y-6">
                    {/* Personal & Health Information */}
                    <div className="bg-white rounded-3xl border border-gray-100 p-8 shadow-sm">
                        <div className="flex flex-wrap items-center justify-between gap-4 mb-6 pb-4 border-b border-gray-50">
                            <div className="flex items-center gap-3">
                                <User className="w-6 h-6 text-primary-600" />
                                <h3 className="text-xl font-bold text-gray-900">Personal &amp; Health Information</h3>
                            </div>
                            <button
                                type="button"
                                onClick={() => {
                                    if (isEditing) {
                                        populateEditForm(profile);
                                    }
                                    setIsEditing((prev) => !prev);
                                    setSaveMessage(null);
                                }}
                                className="inline-flex items-center gap-2 px-4 py-2 bg-gray-100 hover:bg-gray-200 text-gray-800 rounded-xl text-xs font-bold transition-colors"
                            >
                                {isEditing ? <X className="w-4 h-4" /> : <Pencil className="w-4 h-4" />}
                                {isEditing ? 'Cancel Edit' : 'Edit Profile'}
                            </button>
                        </div>

                        {saveMessage && (
                            <div
                                className={`mb-6 p-4 rounded-xl flex items-start gap-3 text-sm font-medium border ${
                                    saveMessage.type === 'success'
                                        ? 'bg-green-50 border-green-100 text-green-700'
                                        : 'bg-red-50 border-red-100 text-red-600'
                                }`}
                            >
                                {saveMessage.type === 'success' ? (
                                    <CheckCircle2 className="w-5 h-5 shrink-0 text-green-600" />
                                ) : (
                                    <AlertCircle className="w-5 h-5 shrink-0" />
                                )}
                                <p>{saveMessage.text}</p>
                            </div>
                        )}

                        {isEditing ? (
                            <form onSubmit={handleSaveProfile} className="space-y-5">
                                <div className="grid sm:grid-cols-2 gap-4">
                                    <div>
                                        <label htmlFor="patient-name" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Full Name
                                        </label>
                                        <input
                                            id="patient-name"
                                            type="text"
                                            required
                                            value={editForm.name}
                                            onChange={(e) => setEditForm({ ...editForm, name: e.target.value })}
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        />
                                    </div>
                                    <div>
                                        <label htmlFor="patient-phone" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Phone Number
                                        </label>
                                        <input
                                            id="patient-phone"
                                            type="tel"
                                            value={editForm.phone}
                                            onChange={(e) => setEditForm({ ...editForm, phone: e.target.value })}
                                            placeholder="e.g. +91 98765 43210"
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        />
                                    </div>
                                    <div>
                                        <label htmlFor="patient-dob" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Date of Birth
                                        </label>
                                        <input
                                            id="patient-dob"
                                            type="date"
                                            max={new Date().toISOString().split('T')[0]}
                                            value={editForm.dob}
                                            onChange={(e) => setEditForm({ ...editForm, dob: e.target.value })}
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        />
                                    </div>
                                    <div>
                                        <label htmlFor="patient-gender" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Gender
                                        </label>
                                        <select
                                            id="patient-gender"
                                            value={editForm.gender}
                                            onChange={(e) => setEditForm({ ...editForm, gender: e.target.value })}
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        >
                                            <option value="">Select gender</option>
                                            {GENDERS.map((g) => (
                                                <option key={g} value={g}>{g}</option>
                                            ))}
                                        </select>
                                    </div>
                                    <div>
                                        <label htmlFor="patient-blood" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Blood Group
                                        </label>
                                        <select
                                            id="patient-blood"
                                            value={editForm.bloodGroup}
                                            onChange={(e) => setEditForm({ ...editForm, bloodGroup: e.target.value })}
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        >
                                            <option value="">Select blood group</option>
                                            {BLOOD_GROUPS.map((bg) => (
                                                <option key={bg} value={bg}>{bg}</option>
                                            ))}
                                        </select>
                                    </div>
                                    <div>
                                        <label htmlFor="patient-allergies" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Allergies (comma separated)
                                        </label>
                                        <input
                                            id="patient-allergies"
                                            type="text"
                                            value={editForm.allergiesText}
                                            onChange={(e) => setEditForm({ ...editForm, allergiesText: e.target.value })}
                                            placeholder="e.g. Penicillin, Peanuts"
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        />
                                    </div>
                                </div>

                                <div>
                                    <label htmlFor="patient-history" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                        Medical History / Conditions
                                    </label>
                                    <textarea
                                        id="patient-history"
                                        rows={2}
                                        value={editForm.medicalHistory}
                                        onChange={(e) => setEditForm({ ...editForm, medicalHistory: e.target.value })}
                                        placeholder="Any chronic conditions, past surgeries, or ongoing medications..."
                                        className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                    />
                                </div>

                                <div className="grid sm:grid-cols-2 gap-4 pt-2 border-t border-gray-100">
                                    <div>
                                        <label htmlFor="emergency-name" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Emergency Contact Name
                                        </label>
                                        <input
                                            id="emergency-name"
                                            type="text"
                                            value={editForm.emergencyName}
                                            onChange={(e) => setEditForm({ ...editForm, emergencyName: e.target.value })}
                                            placeholder="Family member or guardian"
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        />
                                    </div>
                                    <div>
                                        <label htmlFor="emergency-phone" className="block text-xs font-bold text-gray-600 uppercase tracking-wider mb-1.5">
                                            Emergency Contact Phone
                                        </label>
                                        <input
                                            id="emergency-phone"
                                            type="tel"
                                            value={editForm.emergencyPhone}
                                            onChange={(e) => setEditForm({ ...editForm, emergencyPhone: e.target.value })}
                                            placeholder="e.g. +91 98765 43210"
                                            className="w-full px-4 py-3 bg-gray-50 border border-gray-200 rounded-xl text-sm font-medium focus:bg-white focus:border-primary-500 focus:outline-none"
                                        />
                                    </div>
                                </div>

                                <div className="flex justify-end">
                                    <button
                                        type="submit"
                                        disabled={isSaving}
                                        className="inline-flex items-center gap-2 px-6 py-3 bg-primary-600 hover:bg-primary-700 text-white text-sm font-bold rounded-xl shadow-md shadow-primary-500/20 transition-all disabled:opacity-60"
                                    >
                                        {isSaving ? <Loader2 className="w-4 h-4 animate-spin" /> : <Save className="w-4 h-4" />}
                                        Save Changes
                                    </button>
                                </div>
                            </form>
                        ) : (
                            <div className="grid sm:grid-cols-2 gap-6">
                                <div className="space-y-1">
                                    <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest">Full Name</p>
                                    <div className="bg-gray-50 p-4 rounded-xl text-gray-900 font-medium border border-gray-100">
                                        {profile.name}
                                    </div>
                                </div>
                                <div className="space-y-1">
                                    <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest">Email Address</p>
                                    <div className="bg-gray-50 p-4 rounded-xl text-gray-900 font-medium border border-gray-100 break-all">
                                        {profile.email}
                                    </div>
                                </div>
                                <div className="space-y-1">
                                    <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest">Phone Number</p>
                                    <div className="bg-gray-50 p-4 rounded-xl text-gray-900 font-medium border border-gray-100">
                                        {profile.phone || 'Not provided'}
                                    </div>
                                </div>
                                <div className="space-y-1">
                                    <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest">Date of Birth</p>
                                    <div className="bg-gray-50 p-4 rounded-xl text-gray-900 font-medium border border-gray-100">
                                        {profile.dob}
                                    </div>
                                </div>
                            </div>
                        )}
                    </div>

                    {/* Health Profile Summary */}
                    <div className="bg-white rounded-3xl border border-gray-100 p-8 shadow-sm">
                        <div className="flex items-center gap-3 mb-6 pb-4 border-b border-gray-50">
                            <Heart className="w-6 h-6 text-red-500" />
                            <h3 className="text-xl font-bold text-gray-900">Health Profile</h3>
                        </div>

                        <div className="space-y-6">
                            <div>
                                <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-3">Allergies</p>
                                <div className="flex flex-wrap gap-2">
                                    {profile.allergies.length > 0 ? (
                                        profile.allergies.map((allergy, i) => (
                                            <span key={i} className="px-3 py-1.5 bg-red-50 text-red-600 rounded-lg text-sm font-medium border border-red-100">
                                                {allergy}
                                            </span>
                                        ))
                                    ) : (
                                        <span className="px-3 py-1.5 bg-gray-50 text-gray-500 rounded-lg text-sm font-medium border border-gray-100">
                                            No known allergies recorded
                                        </span>
                                    )}
                                </div>
                            </div>

                            {profile.medicalHistory && (
                                <div>
                                    <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-2">Medical History</p>
                                    <p className="bg-gray-50 p-4 rounded-2xl text-sm text-gray-700 border border-gray-100">
                                        {profile.medicalHistory}
                                    </p>
                                </div>
                            )}

                            <div>
                                <p className="text-[10px] font-bold text-gray-400 uppercase tracking-widest mb-3">Emergency Contact</p>
                                <div className="bg-gray-50 p-4 rounded-2xl flex items-center gap-4 border border-gray-100">
                                    <div className="w-12 h-12 rounded-xl bg-white flex items-center justify-center text-primary-600 shadow-sm">
                                        <Phone className="w-5 h-5" />
                                    </div>
                                    <div>
                                        {profile.emergencyContact?.name || profile.emergencyContact?.phone ? (
                                            <>
                                                <p className="text-sm font-bold text-gray-900">{profile.emergencyContact?.name || 'Emergency Contact'}</p>
                                                <p className="text-xs text-gray-500">{profile.emergencyContact?.phone || 'No phone provided'}</p>
                                            </>
                                        ) : (
                                            <p className="text-sm font-bold text-gray-500">Not provided</p>
                                        )}
                                    </div>
                                </div>
                            </div>
                        </div>
                    </div>

                    <ChangePasswordCard email={profile.email} />

                    <PatternLockCard />

                    {user && (
                        <AiPreferencesCard userId={user.id} />
                    )}

                    {user && (
                        <NotificationPreferencesCard
                            userId={user.id}
                            value={profile.notifications}
                            onChange={(next) => setProfile((prev) => ({ ...prev, notifications: next }))}
                        />
                    )}

                    {user && (
                        <MedicalDataExportCard userId={user.id} profile={profile} />
                    )}

                    {user && (
                        <AccountControlsCard email={profile.email} role={user.role} />
                    )}
                </div>
            </div>
        </div>
    );
}
