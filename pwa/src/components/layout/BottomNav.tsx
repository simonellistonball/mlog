
import { Link, useLocation } from 'react-router-dom';
import { BarChart3, Settings, Plus } from 'lucide-react';
import { useAuth } from '@/providers/AuthProvider';

export function BottomNav() {
  const { user } = useAuth();
  const location = useLocation();

  // Show different nav items based on authentication status
  const navItems = user ? [
    { path: '/dashboard', label: 'Dashboard', icon: BarChart3 },
    { path: '/log', label: 'Log', icon: Plus },
    { path: '/metrics', label: 'Metrics', icon: Settings },
  ] : [
    { path: '/log', label: 'Log', icon: Plus },
    { path: '/metrics', label: 'Metrics', icon: Settings },
  ];

  return (
    <nav className="fixed bottom-0 left-0 right-0 bg-card border-t">
      <div className="flex items-center justify-around h-16">
        {navItems.map((item) => (
          <Link
            key={item.path}
            to={item.path}
            className={`flex flex-col items-center justify-center space-y-1 px-3 py-2 transition-colors ${
              location.pathname === item.path
                ? 'text-primary'
                : 'text-muted-foreground'
            }`}
          >
            <item.icon className="w-5 h-5" />
            <span className="text-xs">{item.label}</span>
          </Link>
        ))}
      </div>
    </nav>
  );
}