import { Outlet } from 'react-router-dom';
import { useAuth } from '@/providers/AuthProvider';

export function GuestAllowedRoute() {
  const { isLoading } = useAuth();

  if (isLoading) {
    return (
      <div className="flex items-center justify-center min-h-screen">
        <div className="animate-spin rounded-full h-32 w-32 border-b-2 border-primary"></div>
      </div>
    );
  }

  // Allow both authenticated and guest users
  return <Outlet />;
}