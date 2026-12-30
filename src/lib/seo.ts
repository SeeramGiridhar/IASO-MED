export interface RouteSeoMeta {
    path: string;
    title: string;
    description: string;
    robots?: string;
}

export const SITE_ORIGIN = 'https://iaso-med.vercel.app';

export const PUBLIC_SEO_ROUTES: RouteSeoMeta[] = [
    {
        path: '/',
        title: 'IASO Med | Understand Your Medical Reports with AI',
        description:
            'IASO Med uses multimodal AI to explain blood tests, lab panels, and clinical reports in plain language and connect you with verified specialists.',
    },
    {
        path: '/help',
        title: 'Help Center & FAQs | IASO Med',
        description:
            'Get answers on uploading medical lab reports, reading AI biomarker explanations, booking doctor appointments, and protecting your health data.',
    },
    {
        path: '/guide/how-to-read-a-lab-report',
        title: 'How to Read a Lab Report: Units, Ranges & Flags | IASO Med',
        description:
            'Learn how to read a medical lab report step by step. Understand test units, reference ranges, high/low flags, and common blood test abbreviations with a sample report.',
    },
    {
        path: '/privacy',
        title: 'Privacy Policy | IASO Med',
        description:
            'Read how IASO Med protects Protected Health Information (PHI) with AES-256 encryption, PostgreSQL Row-Level Security, and expiring signed report links.',
    },
    {
        path: '/terms',
        title: 'Terms of Service & Medical Disclaimer | IASO Med',
        description:
            'Review IASO Med terms of service, patient and clinician responsibilities, and our medical AI educational disclaimer.',
    },
    {
        path: '/hipaa',
        title: 'HIPAA Compliance & Security Architecture | IASO Med',
        description:
            'Explore IASO Med administrative, physical, and technical safeguards designed for HIPAA-ready healthcare data privacy and security.',
    },
];

const EXTRA_ROUTE_META: RouteSeoMeta[] = [
    {
        path: '/login',
        title: 'Sign In | IASO Med',
        description: 'Sign in to your IASO Med patient, doctor, or admin account.',
        robots: 'noindex, nofollow',
    },
    {
        path: '/register',
        title: 'Create Free Account | IASO Med',
        description: 'Create a free IASO Med patient or healthcare provider account.',
    },
    {
        path: '/forgot-password',
        title: 'Reset Password | IASO Med',
        description: 'Reset your IASO Med account password.',
        robots: 'noindex, nofollow',
    },
    {
        path: '/reset-password',
        title: 'Set New Password | IASO Med',
        description: 'Choose a new password for your IASO Med account.',
        robots: 'noindex, nofollow',
    },
    {
        path: '/verify-email',
        title: 'Email Verification | IASO Med',
        description: 'Confirm your email address for IASO Med.',
        robots: 'noindex, nofollow',
    },
];

export const NOT_FOUND_META: RouteSeoMeta = {
    path: '/404',
    title: 'Page Not Found (404) | IASO Med',
    description: 'The requested page could not be found on IASO Med.',
    robots: 'noindex, nofollow',
};

export function getSeoMetaForPath(pathname: string): RouteSeoMeta {
    const normalized = pathname.length > 1 ? pathname.replace(/\/+$/, '') : '/';
    const publicMatch = PUBLIC_SEO_ROUTES.find((r) => r.path === normalized);
    if (publicMatch) return publicMatch;

    const extraMatch = EXTRA_ROUTE_META.find((r) => r.path === normalized);
    if (extraMatch) return extraMatch;

    if (
        normalized.startsWith('/patient') ||
        normalized.startsWith('/doctor') ||
        normalized.startsWith('/admin')
    ) {
        return {
            path: normalized,
            title: 'Portal | IASO Med',
            description: 'IASO Med secure healthcare portal.',
            robots: 'noindex, nofollow',
        };
    }

    return NOT_FOUND_META;
}

export function getCanonicalUrl(path: string): string {
    const normalized = path.length > 1 ? path.replace(/\/+$/, '') : '/';
    return normalized === '/' ? `${SITE_ORIGIN}/` : `${SITE_ORIGIN}${normalized}`;
}
