import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { useMetrics } from '@/hooks/useMetrics';
import { useCreateEntry } from '@/hooks/useEntries';
import { QuickActionGrid } from './QuickActionGrid';
import { VoiceInput } from './VoiceInput';
import { ManualEntry } from './ManualEntry';
import { showToast } from '@/utils/toast';
import { getDeviceId } from '@/utils/device';
import type { Entry, Metric } from '@/types';
import type { GuestEntry, GuestMetric } from '@/services/guestMetricsService';

interface QuickLogInterfaceProps {
  onEntryCreated?: (entry: Entry | GuestEntry) => void;
}

export function QuickLogInterface({ onEntryCreated }: QuickLogInterfaceProps) {
  const [activeMode, setActiveMode] = useState<'grid' | 'voice' | 'manual'>('grid');
  const { data: metrics = [] } = useMetrics();
  const createEntryMutation = useCreateEntry();

  // Type-safe metrics array (cast to have both types)
  const typedMetrics = metrics as (Metric | GuestMetric)[];

  const handleQuickLog = async (metricId: string, value: any) => {
    try {
      const entry = await createEntryMutation.mutateAsync({
        metricId,
        value,
        loggedAt: new Date(),
        deviceId: getDeviceId(),
      });
      
      onEntryCreated?.(entry);
      
      // Show success feedback
      showToast('Entry logged successfully!', 'success');
      
      // Haptic feedback if available
      if ('vibrate' in navigator) {
        navigator.vibrate(50);
      }
    } catch (error) {
      showToast('Failed to log entry', 'error');
    }
  };

  return (
    <Card className="shadow-soft border-muted/50">
      <div className="p-6">
        <div className="flex gap-1 mb-8 bg-muted/30 rounded-lg p-1">
          <Button
            variant={activeMode === 'grid' ? 'default' : 'ghost'}
            onClick={() => setActiveMode('grid')}
            className="flex-1 h-10 data-[state=active]:shadow-sm"
            size="sm"
          >
            <svg className="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M13 10V3L4 14h7v7l9-11h-7z" />
            </svg>
            Quick Actions
          </Button>
          <Button
            variant={activeMode === 'voice' ? 'default' : 'ghost'}
            onClick={() => setActiveMode('voice')}
            className="flex-1 h-10 data-[state=active]:shadow-sm"
            size="sm"
          >
            <svg className="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z" />
            </svg>
            Voice
          </Button>
          <Button
            variant={activeMode === 'manual' ? 'default' : 'ghost'}
            onClick={() => setActiveMode('manual')}
            className="flex-1 h-10 data-[state=active]:shadow-sm"
            size="sm"
          >
            <svg className="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
            </svg>
            Manual
          </Button>
        </div>

        <div className="animate-fade-in">
          {activeMode === 'grid' && (
            <QuickActionGrid metrics={typedMetrics} onQuickLog={handleQuickLog} />
          )}
          
          {activeMode === 'voice' && (
            <VoiceInput onEntryParsed={handleQuickLog} />
          )}
          
          {activeMode === 'manual' && (
            <ManualEntry metrics={typedMetrics} onEntryCreated={handleQuickLog} />
          )}
        </div>
      </div>
    </Card>
  );
}