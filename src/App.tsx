import { lazy, Suspense } from 'react';
import { BrowserRouter, Routes, Route } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import ProtectedRoute from './components/auth/ProtectedRoute';
import Layout from './components/layout/Layout';

// Lazy-load every route for optimal bundle size
const LandingPage = lazy(() => import('./pages/LandingPage'));
const LoginPage = lazy(() => import('./pages/auth/LoginPage'));
const RegisterPage = lazy(() => import('./pages/auth/RegisterPage'));
const ForgotPasswordPage = lazy(() => import('./pages/auth/ForgotPasswordPage'));
const ResetPasswordPage = lazy(() => import('./pages/auth/ResetPasswordPage'));
const EmailVerifiedPage = lazy(() => import('./pages/auth/EmailVerifiedPage'));
const HelpCenterPage = lazy(() => import('./pages/public/HelpCenterPage'));
const LabReportGuidePage = lazy(() => import('./pages/public/LabReportGuidePage'));
const PrivacyPolicyPage = lazy(() => import('./pages/public/PrivacyPolicyPage'));
const TermsOfServicePage = lazy(() => import('./pages/public/TermsOfServicePage'));
const HipaaCompliancePage = lazy(() => import('./pages/public/HipaaCompliancePage'));
const NotFoundPage = lazy(() => import('./pages/public/NotFoundPage'));
const PatientDashboard = lazy(() => import('./pages/patient/PatientDashboard'));
const ReportUpload = lazy(() => import('./pages/patient/ReportUpload'));
const ReportList = lazy(() => import('./pages/patient/ReportList'));
const ReportAnalysis = lazy(() => import('./pages/patient/ReportAnalysis'));
const HealthTrendsPage = lazy(() => import('./pages/patient/HealthTrendsPage'));
const DoctorSearch = lazy(() => import('./pages/patient/DoctorSearch'));
const AppointmentBooking = lazy(() => import('./pages/patient/AppointmentBooking'));
const PatientProfile = lazy(() => import('./pages/patient/PatientProfile'));
const DoctorDashboard = lazy(() => import('./pages/doctor/DoctorDashboard'));
const DoctorReportsReview = lazy(() => import('./pages/doctor/PatientReportsReview'));
const DoctorSchedule = lazy(() => import('./pages/doctor/DoctorSchedule'));
const DoctorProfile = lazy(() => import('./pages/doctor/DoctorProfile'));
const DoctorVerifications = lazy(() => import('./pages/admin/DoctorVerifications'));
const MessagesPage = lazy(() => import('./pages/shared/MessagesPage'));

function PageFallback() {
  return (
    <div className="min-h-[70vh] flex flex-col items-center justify-center">
      <div className="w-10 h-10 border-4 border-primary-500 border-t-transparent rounded-full animate-spin"></div>
      <p className="mt-4 text-sm font-medium text-gray-400">Loading page...</p>
    </div>
  );
}

function App() {
  return (
    <AuthProvider>
      <BrowserRouter basename={import.meta.env.BASE_URL}>
        <Suspense fallback={<PageFallback />}>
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
        </Suspense>
      </BrowserRouter>
    </AuthProvider>
  );
}

export default App;
