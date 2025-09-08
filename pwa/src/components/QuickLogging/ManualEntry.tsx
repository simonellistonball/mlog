import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { RadioGroup, RadioGroupItem } from '@/components/ui/radio-group';
import type { Metric } from '@/types';
import type { GuestMetric } from '@/services/guestMetricsService';

interface ManualEntryProps {
  metrics: (Metric | GuestMetric)[];
  onEntryCreated: (metricId: string, value: any) => void;
}

export function ManualEntry({ metrics, onEntryCreated }: ManualEntryProps) {
  const [selectedMetric, setSelectedMetric] = useState<Metric | GuestMetric | null>(null);
  const [value, setValue] = useState<any>('');
  const [note, setNote] = useState('');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedMetric || value === '') return;

    onEntryCreated(selectedMetric.id, value);
    
    // Reset form
    setValue('');
    setNote('');
  };

  const renderValueInput = () => {
    if (!selectedMetric) return null;

    switch (selectedMetric.type) {
      case 'COUNTER':
      case 'SCALE':
        return (
          <div>
            <Label htmlFor="value">Value</Label>
            <Input
              id="value"
              type="number"
              value={value}
              onChange={(e) => setValue(Number(e.target.value))}
              min={selectedMetric.config.min}
              max={selectedMetric.config.max}
              step={selectedMetric.config.step || 1}
              placeholder={`Enter value${selectedMetric.config.unit ? ` (${selectedMetric.config.unit})` : ''}`}
            />
          </div>
        );

      case 'BOOLEAN':
        return (
          <div className="grid grid-cols-2 gap-3">
            <Button
              type="button"
              variant={value === true ? 'default' : 'outline'}
              onClick={() => setValue(true)}
              className="h-11"
            >
              <svg className="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M5 13l4 4L19 7" />
              </svg>
              Yes
            </Button>
            <Button
              type="button"
              variant={value === false ? 'default' : 'outline'}
              onClick={() => setValue(false)}
              className="h-11"
            >
              <svg className="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
              </svg>
              No
            </Button>
          </div>
        );

      case 'TEXT':
        return (
          <div>
            <Label htmlFor="value">Text</Label>
            <Textarea
              id="value"
              value={value}
              onChange={(e) => setValue(e.target.value)}
              placeholder="Enter text..."
              className="min-h-[100px]"
            />
          </div>
        );

      case 'TIME':
        return (
          <div>
            <Label htmlFor="value">Time</Label>
            <Input
              id="value"
              type="datetime-local"
              value={value}
              onChange={(e) => setValue(e.target.value)}
            />
          </div>
        );

      case 'CHECKLIST':
        return (
          <div className="space-y-2">
            <Label>Select Option</Label>
            <RadioGroup
              value={value}
              onValueChange={setValue}
            >
              {selectedMetric.config.options?.map((option) => (
                <div key={option.id} className="flex items-center space-x-2">
                  <RadioGroupItem value={option.value} id={option.id} />
                  <Label htmlFor={option.id} className="font-normal cursor-pointer">
                    {option.label}
                  </Label>
                </div>
              ))}
            </RadioGroup>
          </div>
        );

      default:
        return null;
    }
  };

  return (
    <form onSubmit={handleSubmit} className="space-y-4">
      <div className="space-y-2">
        <Label htmlFor="metric">Select Metric</Label>
        <Select
          value={selectedMetric?.id || ''}
          onValueChange={(value) => {
            const metric = metrics.find(m => m.id === value);
            setSelectedMetric(metric || null);
            setValue('');
          }}
        >
          <SelectTrigger>
            <SelectValue placeholder="Choose a metric..." />
          </SelectTrigger>
          <SelectContent>
            {metrics.map((metric) => (
              <SelectItem key={metric.id} value={metric.id}>
                {metric.icon} {metric.name}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      {selectedMetric && (
        <>
          {renderValueInput()}

          <div>
            <Label htmlFor="note">Note (optional)</Label>
            <Input
              id="note"
              type="text"
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="Add a note..."
            />
          </div>

          <Button
            type="submit"
            className="w-full h-11 text-base font-medium"
            disabled={value === ''}
          >
            <svg className="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 4v16m8-8H4" />
            </svg>
            Log Entry
          </Button>
        </>
      )}
    </form>
  );
}