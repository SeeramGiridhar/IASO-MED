import { Link } from 'react-router-dom';
import { FileQuestion, ArrowLeft, HelpCircle } from 'lucide-react';

export default function NotFoundPage() {
    return (
        <div className="min-h-[75vh] flex items-center justify-center bg-gray-50 px-4 py-16">
            <div className="max-w-md w-full bg-white rounded-3xl border border-gray-200 p-8 sm:p-10 text-center shadow-sm">
                <div className="w-16 h-16 rounded-2xl bg-primary-50 text-primary-700 flex items-center justify-center mx-auto mb-6">
                    <FileQuestion className="w-8 h-8" />
                </div>
                <p className="text-xs font-extrabold uppercase tracking-widest text-primary-700 mb-2">Error 404</p>
                <h1 className="text-3xl font-extrabold text-gray-900 tracking-tight">Page Not Found</h1>
                <p className="text-sm text-gray-600 mt-3 leading-relaxed">
                    The page you requested does not exist or may have moved. You can return to the homepage or browse our Help Center.
                </p>

                <div className="mt-8 flex flex-col sm:flex-row gap-3 justify-center">
                    <Link
                        to="/"
                        className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-primary-600 hover:bg-primary-700 text-white text-sm font-bold rounded-2xl transition-colors"
                    >
                        <ArrowLeft className="w-4 h-4" />
                        Back to Home
                    </Link>
                    <Link
                        to="/help"
                        className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-gray-100 hover:bg-gray-200 text-gray-800 text-sm font-bold rounded-2xl transition-colors"
                    >
                        <HelpCircle className="w-4 h-4" />
                        Help Center
                    </Link>
                </div>
            </div>
        </div>
    );
}
