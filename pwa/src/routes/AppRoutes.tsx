import { Suspense, lazy } from 'react';
import { Routes, Route, Navigate } from 'react-router-dom';
import { useAuth } from '@/providers/AuthProvider';
import { ProtectedRoute } from './ProtectedRoute';
import { GuestAllowedRoute } from './GuestAllowedRoute';
import { MainLayout } from '@/components/layout/MainLayout';

// Lazy load pages for better performance
const LoginPage = lazy(() => import('@/pages/auth/LoginPage'));
const RegisterPage = lazy(() => import('@/pages/auth/RegisterPage'));
const DashboardPage = lazy(() => import('@/pages/dashboard/DashboardPage'));
const MetricsPage = lazy(() => import('@/pages/metrics/MetricsPage'));
const CreateMetricPage = lazy(() => import('@/pages/metrics/CreateMetricPage'));
const LoggingPage = lazy(() => import('@/pages/logging/LoggingPage'));

function LoadingSpinner() {
  return (
    <div className="flex items-center justify-center min-h-screen">
      <div className="animate-spin rounded-full h-32 w-32 border-b-2 border-primary"></div>
    </div>
  );
}

export function AppRoutes() {
  const { isAuthenticated, isLoading } = useAuth();

  if (isLoading) {
    return <LoadingSpinner />;
  }

  return (
    <Suspense fallback={<LoadingSpinner />}>
      <Routes>
        {/* Public routes */}
        <Route 
          path="/login" 
          element={
            !isAuthenticated ? <LoginPage /> : <Navigate to="/dashboard" replace />
          } 
        />
        <Route 
          path="/register" 
          element={
            !isAuthenticated ? <RegisterPage /> : <Navigate to="/dashboard" replace />
          } 
        />

        {/* Guest-allowed routes (metrics and logging) */}
        <Route element={<GuestAllowedRoute />}>
          <Route element={<MainLayout />}>
            <Route path="/metrics" element={<MetricsPage />} />
            <Route path="/log" element={<LoggingPage />} />
          </Route>
          {/* Create metric page without main layout for full-screen experience */}
          <Route path="/metrics/create" element={<CreateMetricPage />} />
        </Route>

        {/* Fully protected routes */}
        <Route element={<ProtectedRoute />}>
          <Route element={<MainLayout />}>
            <Route path="/dashboard" element={<DashboardPage />} />
          </Route>
        </Route>

        {/* Root redirect based on auth status */}
        <Route 
          path="/" 
          element={
            <Navigate to={isAuthenticated ? "/dashboard" : "/metrics"} replace />
          } 
        />

        {/* Catch all route */}
        <Route 
          path="*" 
          element={
            <Navigate to={isAuthenticated ? "/dashboard" : "/metrics"} replace />
          } 
        />
      </Routes>
    </Suspense>
  );
}