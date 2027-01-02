import { lazy, type ComponentType } from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { Analytics } from '@vercel/analytics/react';
import { SpeedInsights } from '@vercel/speed-insights/react';
import { AuthProvider } from './context/AuthContext';
import ProtectedRoute from './components/auth/ProtectedRoute';
import Layout from './components/layout/Layout';

// Reload once if a lazy chunk 404s after a new deployment replaces hashed assets
// eslint-disable-next-line @typescript-eslint/no-explicit-any
function lazyWithRetry<T extends ComponentType<any>>(
  importer: () => Promise<{ default: T }>
) {
  return lazy(async () => {
    try {
      const mod = await importer();
      sessionStorage.removeItem('iaso_chunk_retried');
      return mod;
    } catch (err) {
      const hasRetried = sessionStorage.getItem('iaso_chunk_retried') === '1';
      if (!hasRetried && typeof window !== 'undefined') {
        sessionStorage.setItem('iaso_chunk_retried', '1');
        window.location.reload();
        return new Promise<{ default: T }>(() => {});
      }
      throw err;
    }
  });
}

// Lazy-load every route for optimal bundle size
const LandingPage = lazyWithRetry(() => import('./pages/LandingPage'));
const LoginPage = lazyWithRetry(() => import('./pages/auth/LoginPage'));
const RegisterPage = lazyWithRetry(() => import('./pages/auth/RegisterPage'));
const ForgotPasswordPage = lazyWithRetry(() => import('./pages/auth/ForgotPasswordPage'));
const ResetPasswordPage = lazyWithRetry(() => import('./pages/auth/ResetPasswordPage'));
const EmailVerifiedPage = lazyWithRetry(() => import('./pages/auth/EmailVerifiedPage'));
const HelpCenterPage = lazyWithRetry(() => import('./pages/public/HelpCenterPage'));
const LabReportGuidePage = lazyWithRetry(() => import('./pages/public/LabReportGuidePage'));
const PrivacyPolicyPage = lazyWithRetry(() => import('./pages/public/PrivacyPolicyPage'));
const TermsOfServicePage = lazyWithRetry(() => import('./pages/public/TermsOfServicePage'));
const HipaaCompliancePage = lazyWithRetry(() => import('./pages/public/HipaaCompliancePage'));
const NotFoundPage = lazyWithRetry(() => import('./pages/public/NotFoundPage'));
const PatientDashboard = lazyWithRetry(() => import('./pages/patient/PatientDashboard'));
const ReportUpload = lazyWithRetry(() => import('./pages/patient/ReportUpload'));
const ReportList = lazyWithRetry(() => import('./pages/patient/ReportList'));
const ReportAnalysis = lazyWithRetry(() => import('./pages/patient/ReportAnalysis'));
const HealthTrendsPage = lazyWithRetry(() => import('./pages/patient/HealthTrendsPage'));
const DoctorSearch = lazyWithRetry(() => import('./pages/patient/DoctorSearch'));
const AppointmentBooking = lazyWithRetry(() => import('./pages/patient/AppointmentBooking'));
const PatientProfile = lazyWithRetry(() => import('./pages/patient/PatientProfile'));
const DoctorDashboard = lazyWithRetry(() => import('./pages/doctor/DoctorDashboard'));
const DoctorReportsReview = lazyWithRetry(() => import('./pages/doctor/PatientReportsReview'));
const DoctorSchedule = lazyWithRetry(() => import('./pages/doctor/DoctorSchedule'));
const DoctorProfile = lazyWithRetry(() => import('./pages/doctor/DoctorProfile'));
const DoctorVerifications = lazyWithRetry(() => import('./pages/admin/DoctorVerifications'));
const MessagesPage = lazyWithRetry(() => import('./pages/shared/MessagesPage'));

function App() {
  return (
    <AuthProvider>
      <BrowserRouter basename={import.meta.env.BASE_URL}>
        <Routes>
          <Route element={<Layout />}>
            {/* Public */}
              <Route path="/" element={<LandingPage />} />
              <Route path="/login" element={<LoginPage />} />
              <Route path="/register" element={<RegisterPage />} />
              <Route path="/forgot-password" element={<ForgotPasswordPage />} />
              <Route path="/reset-password" element={<ResetPasswordPage />} />
              <Route path="/verify-email" element={<EmailVerifiedPage />} />
              <Route path="/help" element={<HelpCenterPage />} />
              <Route path="/guide/how-to-read-a-lab-report" element={<LabReportGuidePage />} />
              <Route path="/privacy" element={<PrivacyPolicyPage />} />
              <Route path="/terms" element={<TermsOfServicePage />} />
              <Route path="/hipaa" element={<HipaaCompliancePage />} />

              {/* Patient Base Route Redirect */}
              <Route path="/patient" element={<Navigate to="/patient/dashboard" replace />} />

              {/* Patient Routes - Protected */}
              <Route path="/patient/dashboard" element={
                <ProtectedRoute allowedRole="patient">
                  <PatientDashboard />
                </ProtectedRoute>
              } />
              <Route path="/patient/upload" element={
                <ProtectedRoute allowedRole="patient">
                  <ReportUpload />
                </ProtectedRoute>
              } />
              <Route path="/patient/reports" element={
                <ProtectedRoute allowedRole="patient">
                  <ReportList />
                </ProtectedRoute>
              } />
              <Route path="/patient/reports/:reportId" element={
                <ProtectedRoute allowedRole="patient">
                  <ReportAnalysis />
                </ProtectedRoute>
              } />
              <Route path="/patient/trends" element={
                <ProtectedRoute allowedRole="patient">
                  <HealthTrendsPage />
                </ProtectedRoute>
              } />
              <Route path="/patient/doctors" element={
                <ProtectedRoute allowedRole="patient">
                  <DoctorSearch />
                </ProtectedRoute>
              } />
              <Route path="/patient/book/:doctorId" element={
                <ProtectedRoute allowedRole="patient">
                  <AppointmentBooking />
                </ProtectedRoute>
              } />
              <Route path="/patient/profile" element={
                <ProtectedRoute allowedRole="patient">
                  <PatientProfile />
                </ProtectedRoute>
              } />
              <Route path="/patient/messages" element={
                <ProtectedRoute allowedRole="patient">
                  <MessagesPage />
                </ProtectedRoute>
              } />
              <Route path="/patient/messages/:partnerId" element={
                <ProtectedRoute allowedRole="patient">
                  <MessagesPage />
                </ProtectedRoute>
              } />

              {/* Doctor Base Route Redirect */}
              <Route path="/doctor" element={<Navigate to="/doctor/dashboard" replace />} />

              {/* Doctor Routes - Protected */}
              <Route path="/doctor/dashboard" element={
                <ProtectedRoute allowedRole="doctor">
                  <DoctorDashboard />
                </ProtectedRoute>
              } />
              <Route path="/doctor/reports" element={
                <ProtectedRoute allowedRole="doctor">
                  <DoctorReportsReview />
                </ProtectedRoute>
              } />
              <Route path="/doctor/schedule" element={
                <ProtectedRoute allowedRole="doctor">
                  <DoctorSchedule />
                </ProtectedRoute>
              } />
              <Route path="/doctor/profile" element={
                <ProtectedRoute allowedRole="doctor">
                  <DoctorProfile />
                </ProtectedRoute>
              } />
              <Route path="/doctor/messages" element={
                <ProtectedRoute allowedRole="doctor">
                  <MessagesPage />
                </ProtectedRoute>
              } />
              <Route path="/doctor/messages/:partnerId" element={
                <ProtectedRoute allowedRole="doctor">
                  <MessagesPage />
                </ProtectedRoute>
              } />

              {/* Admin Base Route Redirect */}
              <Route path="/admin" element={<Navigate to="/admin/verifications" replace />} />

              {/* Admin Routes - Protected */}
              <Route path="/admin/verifications" element={
                <ProtectedRoute allowedRole="admin">
                  <DoctorVerifications />
                </ProtectedRoute>
              } />

              {/* 404 Catch-All */}
              <Route path="*" element={<NotFoundPage />} />
          </Route>
        </Routes>
        <Analytics />
        <SpeedInsights />
      </BrowserRouter>
    </AuthProvider>
  );
}

export default App;
