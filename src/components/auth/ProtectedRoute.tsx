import { Navigate, useLocation } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';
import { getHomeRouteForRole } from '../../lib/utils';
import PatternLockGate from './PatternLockGate';

interface ProtectedRouteProps {
    children: React.ReactNode;
    allowedRole?: 'patient' | 'doctor' | 'admin';
}

export default function ProtectedRoute({ children, allowedRole }: ProtectedRouteProps) {
    const { user, isAuthenticated, isLoading, isPatternLocked } = useAuth();
    const location = useLocation();

    if (isLoading) {
        return (
            <div className="min-h-screen flex items-center justify-center bg-gray-50">
                <div className="w-12 h-12 border-4 border-primary-500 border-t-transparent rounded-full animate-spin"></div>
            </div>
        );
    }

    if (!isAuthenticated) {
        return <Navigate to="/login" state={{ from: location }} replace />;
    }

    if (allowedRole && user?.role !== allowedRole) {
        return <Navigate to={getHomeRouteForRole(user?.role)} replace />;
    }

    if (isPatternLocked) {
        return <PatternLockGate />;
    }

    return <>{children}</>;
}
