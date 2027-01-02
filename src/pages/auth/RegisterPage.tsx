import { useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { Mail, Lock, User, Heart, Stethoscope, AlertCircle, Eye, EyeOff, ArrowLeft, ArrowRight, CheckCircle2 } from 'lucide-react';
import { supabase } from '../../lib/supabase';
import { formatAuthError } from '../../lib/utils';

export default function RegisterPage() {
    const [searchParams] = useSearchParams();
    const roleParam = searchParams.get('role');
    const initialRole = roleParam === 'doctor' || roleParam === 'patient' ? roleParam : null;
    const [step, setStep] = useState(1);
    const [userType, setUserType] = useState<'patient' | 'doctor' | null>(initialRole);
    const [isLoading, setIsLoading] = useState(false);
    const [error, setError] = useState<string | null>(null);
    const [showPassword, setShowPassword] = useState(false);
    const [acceptedConsent, setAcceptedConsent] = useState(false);
    const [registeredEmail, setRegisteredEmail] = useState<string | null>(null);

    const [formData, setFormData] = useState({
        fullName: '',
        email: '',
        password: '',
        phone: '',
        dob: '',
        gender: '',
        bloodGroup: '',
        allergies: '',
        emergencyName: '',
        emergencyPhone: '',
        specialization: '',
        license: '',
        experience: '',
        education: '',
        clinicName: '',
        clinicAddress: '',
        consultationFee: '',
    });

    const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
        setFormData({ ...formData, [e.target.name]: e.target.value });
        if (error) setError(null);
    };

    const handleSubmit = async (e: React.FormEvent) => {
        e.preventDefault();
        if (!userType) return;

        setIsLoading(true);
        setError(null);

        try {
            const metadata: Record<string, unknown> = {
                full_name: formData.fullName,
                role: userType,
            };

            if (userType === 'patient') {
                metadata.date_of_birth = formData.dob || null;
                metadata.gender = formData.gender || null;
                metadata.blood_group = formData.bloodGroup || null;
                metadata.phone = formData.phone || null;
                if (formData.emergencyName || formData.emergencyPhone) {
                    metadata.emergency_contact = {
                        name: formData.emergencyName || '',
                        phone: formData.emergencyPhone || '',
                    };
                }
                if (formData.allergies) {
                    metadata.allergies = formData.allergies.split(',').map(s => s.trim()).filter(Boolean);
                }
            } else if (userType === 'doctor') {
                metadata.specialization = formData.specialization || null;
                metadata.license_number = formData.license || null;
                metadata.experience_years = formData.experience || null;
                metadata.hospital_clinic = formData.clinicName || null;
                metadata.clinic_address = formData.clinicAddress || null;
                metadata.education = formData.education || null;
                metadata.consultation_fee = formData.consultationFee || null;
            }

            const { error: signUpError } = await supabase.auth.signUp({
                email: formData.email,
                password: formData.password,
                options: {
                    data: metadata,
                    emailRedirectTo: `${window.location.origin}/verify-email`
                }
            });

            if (signUpError) throw signUpError;

            setRegisteredEmail(formData.email);
        } catch (err: unknown) {
            setError(formatAuthError(err, 'An error occurred during registration'));
        } finally {
            setIsLoading(false);
        }
    };

    const handleGoogleLogin = async () => {
        setIsLoading(true);
        setError(null);

        try {
            const { error: oauthError } = await supabase.auth.signInWithOAuth({
                provider: 'google',
                options: {
                    redirectTo: `${window.location.origin}/login`,
                },
            });
            if (oauthError) setError(oauthError.message);
        } catch (err: unknown) {
            setError(formatAuthError(err, 'Failed to sign in with Google'));
        } finally {
            setIsLoading(false);
        }
    };

    const renderGoogleOption = () => (
        <>
            <div className="relative my-6">
                <div className="absolute inset-0 flex items-center">
                    <div className="w-full border-t border-gray-200" />
                </div>
                <div className="relative flex justify-center text-sm">
                    <span className="px-4 bg-white text-gray-400 font-medium">or</span>
                </div>
            </div>

            <button
                type="button"
                onClick={handleGoogleLogin}
                disabled={isLoading}
                className="w-full py-3.5 px-4 bg-white border-2 border-gray-100 text-gray-700 font-bold rounded-2xl hover:bg-gray-50 hover:border-gray-200 transition-all flex items-center justify-center gap-3 disabled:opacity-50 disabled:cursor-not-allowed"
            >
                <svg className="w-5 h-5" viewBox="0 0 24 24" aria-hidden="true">
                    <path
                        d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z"
                        fill="#4285F4"
                    />
                    <path
                        d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z"
                        fill="#34A853"
                    />
                    <path
                        d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z"
                        fill="#FBBC05"
                    />
                    <path
                        d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z"
                        fill="#EA4335"
                    />
                </svg>
                Continue with Google
            </button>
        </>
    );

    const totalSteps = 3;

    if (registeredEmail) {
        return (
            <div className="min-h-[calc(100vh-64px)] flex items-center justify-center bg-gradient-to-br from-primary-50 via-white to-secondary-50 py-12 px-4">
                <div className="w-full max-w-md bg-white rounded-3xl shadow-2xl shadow-gray-200/60 border border-gray-100 p-8 sm:p-10 text-center space-y-6">
                    <div className="w-16 h-16 bg-primary-50 border border-primary-100 rounded-2xl flex items-center justify-center mx-auto text-primary-600">
                        <Mail className="w-8 h-8" />
                    </div>
                    <div>
                        <h1 className="text-2xl font-bold text-gray-900">Check Your Email</h1>
                        <p className="text-sm text-gray-600 mt-2 leading-relaxed">
                            We sent a verification link to <strong>{registeredEmail}</strong>. Click the confirmation link in your email inbox to verify your email address.
                        </p>
                    </div>
                    <Link
                        to="/login"
                        className="w-full py-3.5 px-6 bg-primary-600 hover:bg-primary-700 text-white font-bold rounded-2xl transition-all inline-flex items-center justify-center gap-2"
                    >
                        Go to Sign In
                        <ArrowRight className="w-4 h-4" />
                    </Link>
                </div>
            </div>
        );
    }

    if (!userType) {
        return (
            <div className="min-h-[calc(100vh-64px)] flex items-center justify-center bg-gradient-to-br from-primary-50 via-white to-secondary-50 py-12 px-4">
                <div className="relative w-full max-w-lg">
                    <div className="bg-white rounded-3xl shadow-2xl shadow-gray-200/60 border border-gray-100 p-8 sm:p-10">
                        <div className="text-center mb-8">
                            <div className="inline-flex items-center gap-2 mb-4">
                                <div className="w-10 h-10 rounded-xl bg-gradient-to-br from-primary-500 to-primary-700 flex items-center justify-center shadow-lg shadow-primary-500/25"><Heart className="w-5 h-5 text-white" /></div>
                                <span className="text-2xl font-bold text-gray-900 tracking-tight">IASO<span className="text-primary-600">Med</span></span>
                            </div>
                            <h1 className="text-2xl font-bold text-gray-900">Create Your Account</h1>
                            <p className="mt-1 text-gray-500">Choose how you want to use IASO Med</p>
                        </div>

                        {error && (
                            <div className="mb-6 p-4 bg-red-50 border border-red-100 rounded-xl flex items-start gap-3 text-red-600 text-sm font-medium">
                                <AlertCircle className="w-5 h-5 shrink-0" />
                                <p>{error}</p>
                            </div>
                        )}

                        <div className="grid gap-4">
                            <button
                                onClick={() => setUserType('patient')}
                                className="group flex items-start gap-4 p-5 border-2 border-gray-100 rounded-2xl hover:border-primary-300 hover:bg-primary-50/30 transition-all text-left"
                            >
                                <div className="w-12 h-12 rounded-xl bg-primary-50 group-hover:bg-primary-100 flex items-center justify-center flex-shrink-0 transition-colors">
                                    <User className="w-6 h-6 text-primary-600" />
                                </div>
                                <div>
                                    <h3 className="font-semibold text-gray-900 text-lg">I'm a Patient</h3>
                                    <p className="text-sm text-gray-500 mt-0.5">Upload reports, get AI analysis, and book appointments</p>
                                </div>
                            </button>

                            <button
                                onClick={() => setUserType('doctor')}
                                className="group flex items-start gap-4 p-5 border-2 border-gray-200 rounded-2xl hover:border-primary-300 hover:bg-primary-50/30 transition-all text-left"
                            >
                                <div className="w-12 h-12 rounded-xl bg-primary-50 group-hover:bg-primary-100 flex items-center justify-center flex-shrink-0 transition-colors">
                                    <Stethoscope className="w-6 h-6 text-primary-600" />
                                </div>
                                <div>
                                    <h3 className="font-semibold text-gray-900 text-lg">I'm a Doctor</h3>
                                    <p className="text-sm text-gray-500 mt-0.5">Manage practice, review reports, and see patients</p>
                                </div>
                            </button>
                        </div>

                        {renderGoogleOption()}

                        <p className="mt-8 text-center text-sm text-gray-600">
                            Already have an account? <Link to="/login" className="font-semibold text-primary-600 hover:text-primary-700">Sign in</Link>
                        </p>
                    </div>
                </div>
            </div>
        );
    }

    const renderPatientStep = () => {
        switch (step) {
            case 1:
                return (
                    <div className="space-y-4">
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Full Name</label>
                            <div className="relative">
                                <User className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                <input type="text" name="fullName" required value={formData.fullName} onChange={handleChange} placeholder="John Doe" className="w-full pl-11 pr-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                        </div>
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Email Address</label>
                            <div className="relative">
                                <Mail className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                <input type="email" name="email" required value={formData.email} onChange={handleChange} placeholder="john@example.com" className="w-full pl-11 pr-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                        </div>
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Password</label>
                            <div className="relative">
                                <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                <input type={showPassword ? 'text' : 'password'} name="password" required value={formData.password} onChange={handleChange} placeholder="••••••••" className="w-full pl-11 pr-11 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                                <button type="button" onClick={() => setShowPassword(!showPassword)} className="absolute right-3.5 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600">
                                    {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
                                </button>
                            </div>
                        </div>
                    </div>
                );
            case 2:
                return (
                    <div className="space-y-4">
                        <div className="grid grid-cols-2 gap-4">
                            <div className="space-y-2">
                                <label className="text-sm font-bold text-gray-700 ml-1">Date of Birth</label>
                                <input type="date" name="dob" required value={formData.dob} onChange={handleChange} className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                            <div className="space-y-2">
                                <label className="text-sm font-bold text-gray-700 ml-1">Gender</label>
                                <select name="gender" required value={formData.gender} onChange={handleChange} className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium">
                                    <option value="">Select</option>
                                    <option value="male">Male</option>
                                    <option value="female">Female</option>
                                    <option value="other">Other</option>
                                </select>
                            </div>
                        </div>
                        <div className="grid grid-cols-2 gap-4">
                            <div className="space-y-2">
                                <label className="text-sm font-bold text-gray-700 ml-1">Blood Group</label>
                                <select name="bloodGroup" value={formData.bloodGroup} onChange={handleChange} className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium">
                                    <option value="">Select</option>
                                    {['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'].map(g => <option key={g} value={g}>{g}</option>)}
                                </select>
                            </div>
                            <div className="space-y-2">
                                <label className="text-sm font-bold text-gray-700 ml-1">Phone</label>
                                <input type="tel" name="phone" value={formData.phone} onChange={handleChange} placeholder="+1..." className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                        </div>
                    </div>
                );
            case 3:
                return (
                    <div className="space-y-4">
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Emergency Name</label>
                            <input type="text" name="emergencyName" required value={formData.emergencyName} onChange={handleChange} placeholder="Contact Name" className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                        </div>
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Emergency Phone</label>
                            <input type="tel" name="emergencyPhone" required value={formData.emergencyPhone} onChange={handleChange} placeholder="+1..." className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                        </div>
                    </div>
                );
            default: return null;
        }
    };

    const renderDoctorStep = () => {
        switch (step) {
            case 1:
                return (
                    <div className="space-y-4">
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Professional Name</label>
                            <div className="relative">
                                <User className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                <input type="text" name="fullName" required value={formData.fullName} onChange={handleChange} placeholder="Dr. Jane Smith" className="w-full pl-11 pr-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                        </div>
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Email</label>
                            <div className="relative">
                                <Mail className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                <input type="email" name="email" required value={formData.email} onChange={handleChange} placeholder="doctor@example.com" className="w-full pl-11 pr-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                        </div>
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Password</label>
                            <div className="relative">
                                <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-400" />
                                <input type={showPassword ? 'text' : 'password'} name="password" required value={formData.password} onChange={handleChange} placeholder="••••••••" className="w-full pl-11 pr-11 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                                <button type="button" onClick={() => setShowPassword(!showPassword)} className="absolute right-3.5 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600">
                                    {showPassword ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
                                </button>
                            </div>
                        </div>
                    </div>
                );
            case 2:
                return (
                    <div className="space-y-4">
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Specialization</label>
                            <input type="text" name="specialization" required value={formData.specialization} onChange={handleChange} placeholder="Cardiology" className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                        </div>
                        <div className="grid grid-cols-2 gap-4">
                            <div className="space-y-2">
                                <label className="text-sm font-bold text-gray-700 ml-1">License No.</label>
                                <input type="text" name="license" required value={formData.license} onChange={handleChange} placeholder="MD-123456" className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                            <div className="space-y-2">
                                <label className="text-sm font-bold text-gray-700 ml-1">Years Exp.</label>
                                <input type="number" name="experience" required value={formData.experience} onChange={handleChange} placeholder="10" className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                            </div>
                        </div>
                    </div>
                );
            case 3:
                return (
                    <div className="space-y-4">
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Hospital / Clinic</label>
                            <input type="text" name="clinicName" required value={formData.clinicName} onChange={handleChange} placeholder="City Medical" className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                        </div>
                        <div className="space-y-2">
                            <label className="text-sm font-bold text-gray-700 ml-1">Clinic Address</label>
                            <textarea name="clinicAddress" required value={formData.clinicAddress} onChange={handleChange} rows={2} placeholder="Address here..." className="w-full px-4 py-3 bg-white border-2 border-gray-100 rounded-xl focus:border-primary-500 focus:outline-none transition-all font-medium" />
                        </div>
                    </div>
                );
            default: return null;
        }
    };

    const stepLabels = userType === 'patient'
        ? ['Account', 'General', 'Finalize']
        : ['Account', 'Credentials', 'Practice'];

    return (
        <div className="min-h-[calc(100vh-64px)] flex items-center justify-center bg-gray-50 py-12 px-4">
            <div className="relative w-full max-w-md">
                <div className="bg-white rounded-3xl shadow-xl border border-gray-100 p-8">
                    <div className="flex items-center justify-between mb-4">
                        <button
                            type="button"
                            onClick={() => {
                                setUserType(null);
                                setStep(1);
                                setError(null);
                            }}
                            className="inline-flex items-center gap-1.5 text-xs font-bold text-gray-500 hover:text-primary-600 transition-colors"
                        >
                            <ArrowLeft className="w-3.5 h-3.5" />
                            Change Role
                        </button>
                        <Link to="/login" className="text-xs font-bold text-primary-600 hover:text-primary-700">
                            Sign in
                        </Link>
                    </div>
                    <div className="text-center mb-6">
                        <Link to="/" className="inline-flex items-center gap-2">
                            <div className="w-10 h-10 rounded-xl bg-primary-600 flex items-center justify-center shadow-lg"><Heart className="w-5 h-5 text-white" /></div>
                            <span className="text-2xl font-bold text-gray-900 tracking-tight">IASO<span className="text-primary-600">Med</span></span>
                        </Link>
                        <h1 className="mt-4 text-2xl font-bold text-gray-900">{userType === 'patient' ? 'Patient Join' : 'Doctor Join'}</h1>
                    </div>

                    <div className="flex gap-2 mb-8">
                        {stepLabels.map((l, i) => (
                            <div key={l} className="flex-1">
                                <div className={`h-1.5 rounded-full ${i + 1 <= step ? 'bg-primary-500' : 'bg-gray-200'}`} />
                                <p className={`text-[10px] mt-1 font-bold uppercase tracking-wider ${i + 1 <= step ? 'text-primary-600' : 'text-gray-400'}`}>{l}</p>
                            </div>
                        ))}
                    </div>

                    {error && (
                        <div className="mb-6 p-4 bg-red-50 border border-red-100 rounded-xl flex items-start gap-3 text-red-600 text-sm font-medium">
                            <AlertCircle className="w-5 h-5 shrink-0" />
                            <p>{error}</p>
                        </div>
                    )}

                    <form onSubmit={step === totalSteps ? handleSubmit : (e) => { e.preventDefault(); setStep(step + 1); }}>
                        {userType === 'patient' ? renderPatientStep() : renderDoctorStep()}

                        {step === totalSteps && (
                            <label className="mt-6 flex items-start gap-2.5 text-xs text-gray-600 cursor-pointer select-none">
                                <input
                                    type="checkbox"
                                    required
                                    checked={acceptedConsent}
                                    onChange={(e) => setAcceptedConsent(e.target.checked)}
                                    className="mt-0.5 w-4 h-4 rounded border-gray-300 text-primary-600 focus:ring-primary-500"
                                />
                                <span>
                                    I agree to the{' '}
                                    <Link to="/terms" className="font-semibold text-primary-600 hover:underline">Terms of Service</Link>
                                    {' '}and{' '}
                                    <Link to="/privacy" className="font-semibold text-primary-600 hover:underline">Privacy Policy</Link>
                                    {' '}(DPDP health data consent), and understand IASO Med AI is not medical advice.
                                </span>
                            </label>
                        )}

                        <div className="flex gap-3 mt-8">
                            {step > 1 && (
                                <button type="button" onClick={() => setStep(step - 1)} className="px-6 py-3 border-2 border-gray-100 rounded-xl font-bold text-gray-500 hover:bg-gray-50 transition-all flex items-center gap-2">
                                    <ArrowLeft className="w-4 h-4" />
                                </button>
                            )}
                            <button
                                type="submit"
                                disabled={isLoading}
                                className="flex-1 py-3 bg-primary-600 text-white font-bold rounded-xl shadow-lg shadow-primary-500/20 hover:bg-primary-700 transition-all flex items-center justify-center gap-2"
                            >
                                {isLoading ? 'Please wait...' : step === totalSteps ? 'Complete Signup' : 'Next Step'}
                                {!isLoading && (step === totalSteps ? <CheckCircle2 className="w-5 h-5" /> : <ArrowRight className="w-5 h-5" />)}
                            </button>
                        </div>
                    </form>

                    {renderGoogleOption()}

                    <p className="mt-6 text-center text-sm text-gray-600">
                        Already have an account?{' '}
                        <Link to="/login" className="font-semibold text-primary-600 hover:text-primary-700">Sign in</Link>
                    </p>
                </div>
            </div>
        </div>
    );
}
