import { renderToString } from 'react-dom/server';
import { StaticRouter, Routes, Route } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import Layout from './components/layout/Layout';
import LandingPage from './pages/LandingPage';
import HelpCenterPage from './pages/public/HelpCenterPage';
import LabReportGuidePage from './pages/public/LabReportGuidePage';
import PrivacyPolicyPage from './pages/public/PrivacyPolicyPage';
import TermsOfServicePage from './pages/public/TermsOfServicePage';
import HipaaCompliancePage from './pages/public/HipaaCompliancePage';
import NotFoundPage from './pages/public/NotFoundPage';

export function render(url: string): string {
    return renderToString(
        <AuthProvider>
            <StaticRouter location={url}>
                <Routes>
                    <Route element={<Layout />}>
                        <Route path="/" element={<LandingPage />} />
                        <Route path="/help" element={<HelpCenterPage />} />
                        <Route path="/guide/how-to-read-a-lab-report" element={<LabReportGuidePage />} />
                        <Route path="/privacy" element={<PrivacyPolicyPage />} />
                        <Route path="/terms" element={<TermsOfServicePage />} />
                        <Route path="/hipaa" element={<HipaaCompliancePage />} />
                        <Route path="*" element={<NotFoundPage />} />
                    </Route>
                </Routes>
            </StaticRouter>
        </AuthProvider>
    );
}
