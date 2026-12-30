import { lazy, Suspense, useState, useEffect, useRef } from 'react';
import { Outlet, useLocation, useNavigate } from 'react-router-dom';
import { MessageCircle } from 'lucide-react';
import Navbar from './Navbar';
import Footer from './Footer';
import { initialEmailVerification, initialPasswordRecovery } from '../../lib/supabase';
import { getCanonicalUrl, getSeoMetaForPath } from '../../lib/seo';

const ChatBot = lazy(() => import('../chat/ChatBot'));

export default function Layout() {
    const [isChatLoaded, setIsChatLoaded] = useState(false);
    const location = useLocation();
    const navigate = useNavigate();
    const handledVerificationRedirect = useRef(false);

    useEffect(() => {
        const meta = getSeoMetaForPath(location.pathname);
        document.title = meta.title;

        const descEl = document.querySelector('meta[name="description"]');
        if (descEl) {
            descEl.setAttribute('content', meta.description);
        }

        const canonicalHref = getCanonicalUrl(location.pathname);
        let canonicalEl = document.querySelector('link[rel="canonical"]');
        if (!canonicalEl) {
            canonicalEl = document.createElement('link');
            canonicalEl.setAttribute('rel', 'canonical');
            document.head.appendChild(canonicalEl);
        }
        canonicalEl.setAttribute('href', canonicalHref);
    }, [location.pathname]);

    useEffect(() => {
        if (handledVerificationRedirect.current) return;
        if (initialEmailVerification.status !== 'none' && location.pathname !== '/verify-email') {
            handledVerificationRedirect.current = true;
            navigate('/verify-email', { replace: true });
        } else if (initialPasswordRecovery.status !== 'none' && location.pathname !== '/reset-password') {
            handledVerificationRedirect.current = true;
            navigate('/reset-password', { replace: true });
        }
    }, [location.pathname, navigate]);

    useEffect(() => {
        if (location.hash && /^#[A-Za-z_][\w-]*$/.test(location.hash)) {
            const targetId = location.hash.slice(1);
            let attempts = 0;
            const tryScroll = () => {
                const el = document.getElementById(targetId);
                if (el) {
                    el.scrollIntoView({ behavior: 'smooth' });
                } else if (attempts < 10) {
                    attempts++;
                    setTimeout(tryScroll, 80);
                }
            };
            tryScroll();
        } else {
            window.scrollTo(0, 0);
        }
    }, [location.pathname, location.hash]);

    useEffect(() => {
        const handleOpenChat = () => setIsChatLoaded(true);
        window.addEventListener('open-iaso-chat', handleOpenChat);
        return () => window.removeEventListener('open-iaso-chat', handleOpenChat);
    }, []);

    return (
        <div className="min-h-screen flex flex-col bg-gray-50">
            <Navbar />
            <main className="flex-1 pt-16">
                <Outlet />
            </main>
            <Footer />
            {isChatLoaded ? (
                <Suspense fallback={null}>
                    <ChatBot initialOpen />
                </Suspense>
            ) : (
                <div className="fixed bottom-6 right-6 z-40">
                    <button
                        onClick={() => setIsChatLoaded(true)}
                        className="w-14 h-14 bg-gradient-to-tr from-primary-600 to-primary-500 rounded-full flex items-center justify-center text-white shadow-2xl shadow-primary-900/40 ring-4 ring-white/80 hover:shadow-primary-500/50 transition-all hover:scale-105 cursor-pointer"
                        aria-label="Open Health Assistant"
                        title="Chat with IASO AI"
                    >
                        <MessageCircle className="w-6 h-6" />
                    </button>
                </div>
            )}
        </div>
    );
}
