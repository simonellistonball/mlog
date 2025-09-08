
import { Link, useLocation } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { useAuth } from '@/providers/AuthProvider';
import { useOffline } from '@/providers/OfflineProvider';
import { useGuestMetrics } from '@/hooks/useGuestMetrics';
import { usePWA } from '@/providers/PWAProvider';
import { BarChart3, Settings, User, Wifi, WifiOff, Download, RefreshCw, LogIn } from 'lucide-react';

export function Navbar() {
  const { user, logout } = useAuth();
  const { isOnline, syncStatus, syncNow } = useOffline();
  const { data: guestSummary } = useGuestMetrics();
  const { isInstallable, installPrompt } = usePWA();
  const location = useLocation();

  // Show different nav items based on authentication status
  const navItems = user ? [
    { path: '/dashboard', label: 'Dashboard', icon: BarChart3 },
    { path: '/metrics', label: 'Metrics', icon: Settings },
    { path: '/log', label: 'Quick Log', icon: User },
  ] : [
    { path: '/metrics', label: 'Metrics', icon: Settings },
    { path: '/log', label: 'Quick Log', icon: User },
  ];

  return (
    <nav className="border-b bg-card/95 backdrop-blur supports-[backdrop-filter]:bg-card/60 sticky top-0 z-50">
      <div className="container mx-auto px-4">
        <div className="flex items-center justify-between h-16">
          {/* Logo */}
          <Link to={user ? "/dashboard" : "/metrics"} className="flex items-center space-x-2">
            <div className="w-8 h-8 rounded-lg gradient-primary flex items-center justify-center">
              <span className="text-primary-foreground font-bold text-lg">m</span>
            </div>
            <span className="text-xl font-bold">mLog</span>
            {guestSummary && (
              <span className="ml-2 px-2 py-1 bg-blue-100 text-blue-800 text-xs rounded-full">
                {guestSummary.metricsCount + guestSummary.entriesCount} saved
              </span>
            )}
          </Link>

          {/* Navigation Links */}
          <div className="hidden md:flex items-center space-x-4">
            {navItems.map((item) => (
              <Link
                key={item.path}
                to={item.path}
                className={`flex items-center gap-2 px-4 py-2 rounded-lg text-sm font-medium transition-all ${
                  location.pathname === item.path
                    ? 'bg-primary text-primary-foreground shadow-sm'
                    : 'text-muted-foreground hover:text-foreground hover:bg-accent'
                }`}
              >
                <item.icon className="w-4 h-4" />
                {item.label}
              </Link>
            ))}
          </div>

          {/* Right Side Actions */}
          <div className="flex items-center space-x-2">
            {/* Sync Status - only show for authenticated users */}
            {user && (
              <Button
                variant="ghost"
                size="sm"
                onClick={syncNow}
                disabled={!isOnline || syncStatus === 'syncing'}
                className="hidden md:flex"
              >
                {isOnline ? (
                  <Wifi className="w-4 h-4" />
                ) : (
                  <WifiOff className="w-4 h-4" />
                )}
                {syncStatus === 'syncing' && (
                  <RefreshCw className="w-4 h-4 ml-1 animate-spin" />
                )}
              </Button>
            )}

            {/* Install PWA */}
            {isInstallable && (
              <Button variant="outline" size="sm" onClick={installPrompt}>
                <Download className="w-4 h-4 mr-2" />
                Install
              </Button>
            )}

            {user ? (
              /* Authenticated User Menu */
              <div className="flex items-center gap-3 pl-3 border-l">
              <div className="hidden sm:block text-right">
                <p className="text-sm font-medium">{user.username}</p>
                <p className="text-xs text-muted-foreground">{user.email}</p>
              </div>
              <Button 
                variant="ghost" 
                size="sm" 
                onClick={logout}
                className="hover:bg-destructive/10 hover:text-destructive"
              >
                <svg className="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1" />
                </svg>
                <span className="ml-2 hidden sm:inline">Logout</span>
              </Button>
              </div>
            ) : (
              /* Guest User Actions */
              <div className="flex items-center gap-2 pl-3 border-l">
                {guestSummary && (
                  <div className="hidden sm:block text-right">
                    <p className="text-xs text-blue-600 font-medium">
                      {guestSummary.metricsCount + guestSummary.entriesCount} items saved locally
                    </p>
                    <p className="text-xs text-muted-foreground">Create account to sync</p>
                  </div>
                )}
                <Button asChild variant="default" size="sm">
                  <Link to="/register">
                    <LogIn className="w-4 h-4 mr-2" />
                    Sign Up
                  </Link>
                </Button>
                <Button asChild variant="ghost" size="sm">
                  <Link to="/login">Login</Link>
                </Button>
              </div>
            )}
          </div>
        </div>
      </div>
    </nav>
  );
}