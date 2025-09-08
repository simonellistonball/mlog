import { useState, useMemo } from 'react';
import { Button } from '@/components/ui/button';
import { Plus } from 'lucide-react';
import type { Metric } from '@/types';
import type { GuestMetric } from '@/services/guestMetricsService';

interface QuickActionGridProps {
  metrics: (Metric | GuestMetric)[];
  onQuickLog: (metricId: string, value: any) => void;
}

export function QuickActionGrid({ metrics, onQuickLog }: QuickActionGridProps) {
  const [favoriteMetrics] = useState<string[]>([]);
  const [, setShowCustomizeModal] = useState(false);

  const quickActions = useMemo(() => {
    // Get favorite metrics or first 6 metrics
    const favMetrics = metrics.filter(m => favoriteMetrics.includes(m.id) || m.isFavorite);
    const displayMetrics = favMetrics.length > 0 ? favMetrics : metrics.slice(0, 6);
    
    return displayMetrics.slice(0, 6).map(metric => ({
      id: metric.id,
      name: metric.name,
      icon: metric.icon || '📊',
      color: metric.color || '#3b82f6',
      defaultValue: getDefaultValue(metric),
    }));
  }, [metrics, favoriteMetrics]);

  function getDefaultValue(metric: Metric | GuestMetric): any {
    switch (metric.type) {
      case 'COUNTER':
        return 1;
      case 'BOOLEAN':
        return true;
      case 'SCALE':
        return metric.config.defaultValue || ((metric.config.min || 0) + (metric.config.max || 10)) / 2;
      case 'TIME':
        return new Date();
      case 'TEXT':
        return '';
      case 'CHECKLIST':
        return metric.config.options?.[0]?.value || null;
      default:
        return null;
    }
  }

  return (
    <div className="grid grid-cols-2 gap-3">
      {quickActions.map((action) => (
        <Button
          key={action.id}
          variant="outline"
          className="h-20 flex flex-col gap-2 border-2 hover:border-primary transition-colors"
          style={{ borderColor: action.color }}
          onClick={() => onQuickLog(action.id, action.defaultValue)}
        >
          <span className="text-2xl">{action.icon}</span>
          <span className="text-sm font-medium">{action.name}</span>
        </Button>
      ))}
      
      {quickActions.length < 6 && (
        <Button
          variant="outline"
          className="h-20 flex flex-col gap-2 border-dashed"
          onClick={() => setShowCustomizeModal(true)}
        >
          <Plus className="w-6 h-6" />
          <span className="text-sm">Add Action</span>
        </Button>
      )}
    </div>
  );
}