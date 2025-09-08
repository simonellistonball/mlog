import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Textarea } from '@/components/ui/textarea';
import { Form, FormControl, FormDescription, FormField, FormItem, FormLabel, FormMessage } from '@/components/ui/form';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { useCreateMetric, useMetricTemplates } from '@/hooks/useMetrics';
import { ArrowLeft, Save, Sparkles, Settings } from 'lucide-react';
import { showToast } from '@/utils/toast';
import type { MetricType, MetricConfig, MetricTemplate } from '@/types';

const createMetricSchema = z.object({
  name: z.string()
    .min(1, 'Metric name is required')
    .min(2, 'Metric name must be at least 2 characters')
    .max(50, 'Metric name must be less than 50 characters'),
  description: z.string().max(200, 'Description must be less than 200 characters').optional(),
  type: z.enum(['COUNTER', 'SCALE', 'TIME', 'BOOLEAN', 'TEXT', 'CHECKLIST']),
  category: z.string().min(1, 'Category is required'),
  icon: z.string().min(1, 'Icon is required'),
  color: z.string().min(1, 'Color is required'),
  config: z.object({
    min: z.number().optional(),
    max: z.number().optional(),
    step: z.number().optional(),
    unit: z.string().optional(),
    format: z.enum(['duration', 'timestamp']).optional(),
    options: z.array(z.object({
      id: z.string(),
      label: z.string(),
      value: z.any(),
      order: z.number(),
    })).optional(),
    defaultValue: z.any().optional(),
    required: z.boolean().optional(),
  }),
  useTemplate: z.boolean(),
  selectedTemplate: z.string().optional(),
});

type CreateMetricFormData = z.infer<typeof createMetricSchema>;

const METRIC_TYPES: { value: MetricType; label: string; description: string; icon: string }[] = [
  { value: 'COUNTER', label: 'Counter', description: 'Simple counting (steps, glasses of water)', icon: '🔢' },
  { value: 'SCALE', label: 'Scale', description: 'Rating from min to max (mood 1-10)', icon: '📊' },
  { value: 'TIME', label: 'Time', description: 'Duration or timestamp tracking', icon: '⏱️' },
  { value: 'BOOLEAN', label: 'Yes/No', description: 'Simple true/false tracking', icon: '✅' },
  { value: 'TEXT', label: 'Text', description: 'Journal entries or notes', icon: '📝' },
  { value: 'CHECKLIST', label: 'Checklist', description: 'Multiple choice options', icon: '☑️' },
];

const CATEGORIES = [
  'Health', 'Fitness', 'Nutrition', 'Productivity', 'Finance', 'Lifestyle', 'Custom'
];

const COLORS = [
  '#3b82f6', '#ef4444', '#10b981', '#f59e0b', '#8b5cf6', 
  '#06b6d4', '#f97316', '#84cc16', '#ec4899', '#6b7280'
];

const ICONS = ['📊', '💪', '🏃', '💧', '😴', '🍎', '💰', '📚', '🎯', '⭐'];

export default function CreateMetricPage() {
  const navigate = useNavigate();
  const createMetric = useCreateMetric();
  const { data: templates = [] } = useMetricTemplates();
  const [step, setStep] = useState<'template' | 'type' | 'details' | 'config'>('template');
  const [selectedTemplate, setSelectedTemplate] = useState<MetricTemplate | null>(null);

  const form = useForm<CreateMetricFormData>({
    resolver: zodResolver(createMetricSchema),
    defaultValues: {
      name: '',
      description: '',
      type: 'COUNTER',
      category: 'Health',
      icon: '📊',
      color: '#3b82f6',
      config: {},
      useTemplate: false,
    },
  });

  const handleTemplateSelect = (template: MetricTemplate) => {
    setSelectedTemplate(template);
    form.setValue('name', template.name);
    form.setValue('description', template.description);
    form.setValue('type', template.type);
    form.setValue('category', template.category);
    form.setValue('icon', template.icon);
    form.setValue('color', template.color);
    form.setValue('config', template.config);
    form.setValue('useTemplate', true);
    form.setValue('selectedTemplate', template.id);
    setStep('details');
  };

  const handleCreateCustom = () => {
    form.setValue('useTemplate', false);
    setStep('type');
  };

  const handleTypeSelect = (type: MetricType) => {
    form.setValue('type', type);
    
    // Set default config based on type
    const defaultConfigs: Record<MetricType, MetricConfig> = {
      COUNTER: { defaultValue: 0, min: 0 },
      SCALE: { min: 1, max: 10, step: 1, defaultValue: 5 },
      TIME: { format: 'duration', defaultValue: 0 },
      BOOLEAN: { defaultValue: false },
      TEXT: { defaultValue: '' },
      CHECKLIST: { options: [], defaultValue: [] },
    };
    
    form.setValue('config', defaultConfigs[type]);
    setStep('details');
  };

  const handleNext = async () => {
    if (step === 'details') {
      // Validate form before proceeding to config step
      const isValid = await form.trigger(['name', 'description', 'category', 'icon', 'color']);
      if (isValid) {
        setStep('config');
      }
    }
  };

  const handleBack = () => {
    if (step === 'config') {
      setStep('details');
    } else if (step === 'details') {
      setStep(selectedTemplate ? 'template' : 'type');
    } else if (step === 'type') {
      setStep('template');
    } else {
      navigate('/metrics');
    }
  };

  const onSubmit = async (data: CreateMetricFormData) => {
    try {
      await createMetric.mutateAsync({
        name: data.name,
        description: data.description,
        type: data.type,
        category: data.category,
        icon: data.icon,
        color: data.color,
        config: data.config,
      });
      
      showToast(`Metric "${data.name}" created successfully!`, 'success');
      navigate('/metrics');
    } catch (error) {
      console.error('Failed to create metric:', error);
      showToast('Failed to create metric. Please try again.', 'error');
    }
  };

  const renderTemplateStep = () => (
    <div className="space-y-6">
      <div className="text-center">
        <h2 className="text-2xl font-bold mb-2">Choose a Starting Point</h2>
        <p className="text-muted-foreground">
          Start with a template or create a custom metric from scratch
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Card className="cursor-pointer hover:shadow-md transition-shadow" onClick={handleCreateCustom}>
          <CardContent className="flex flex-col items-center justify-center py-8">
            <Settings className="w-12 h-12 mb-4 text-primary" />
            <h3 className="text-lg font-semibold mb-2">Create Custom</h3>
            <p className="text-muted-foreground text-center text-sm">
              Build a metric tailored to your specific needs
            </p>
          </CardContent>
        </Card>

        <Card className="cursor-pointer hover:shadow-md transition-shadow">
          <CardContent className="flex flex-col items-center justify-center py-8">
            <Sparkles className="w-12 h-12 mb-4 text-primary" />
            <h3 className="text-lg font-semibold mb-2">Use Template</h3>
            <p className="text-muted-foreground text-center text-sm">
              Start with a pre-built template and customize as needed
            </p>
          </CardContent>
        </Card>
      </div>

      {templates.length > 0 && (
        <div className="space-y-4">
          <h3 className="text-lg font-semibold">Popular Templates</h3>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {templates.slice(0, 6).map((template) => (
              <Card 
                key={template.id} 
                className="cursor-pointer hover:shadow-md transition-shadow"
                onClick={() => handleTemplateSelect(template)}
              >
                <CardHeader className="pb-3">
                  <div className="flex items-center space-x-2">
                    <span className="text-2xl">{template.icon}</span>
                    <div>
                      <CardTitle className="text-sm">{template.name}</CardTitle>
                      <CardDescription className="text-xs">
                        {template.category}
                      </CardDescription>
                    </div>
                  </div>
                </CardHeader>
                <CardContent className="pt-0">
                  <p className="text-xs text-muted-foreground">
                    {template.description}
                  </p>
                </CardContent>
              </Card>
            ))}
          </div>
        </div>
      )}
    </div>
  );

  const renderTypeStep = () => (
    <div className="space-y-6">
      <div className="text-center">
        <h2 className="text-2xl font-bold mb-2">Choose Metric Type</h2>
        <p className="text-muted-foreground">
          Select how you want to track and input data
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {METRIC_TYPES.map((type) => (
          <Card 
            key={type.value} 
            className="cursor-pointer hover:shadow-md transition-shadow"
            onClick={() => handleTypeSelect(type.value)}
          >
            <CardContent className="flex items-start space-x-4 py-6">
              <span className="text-3xl">{type.icon}</span>
              <div>
                <h3 className="text-lg font-semibold mb-1">{type.label}</h3>
                <p className="text-muted-foreground text-sm">{type.description}</p>
              </div>
            </CardContent>
          </Card>
        ))}
      </div>
    </div>
  );

  const renderDetailsStep = () => (
    <div className="space-y-6">
      <div className="text-center">
        <h2 className="text-2xl font-bold mb-2">Metric Details</h2>
        <p className="text-muted-foreground">
          Give your metric a name and appearance
        </p>
      </div>

      <Form {...form}>
        <div className="space-y-6">
          <FormField
            control={form.control}
            name="name"
            render={({ field }) => (
              <FormItem>
                <FormLabel>Name</FormLabel>
                <FormControl>
                  <Input placeholder="Enter metric name..." {...field} />
                </FormControl>
                <FormDescription>
                  Choose a clear, descriptive name for your metric
                </FormDescription>
                <FormMessage />
              </FormItem>
            )}
          />

          <FormField
            control={form.control}
            name="description"
            render={({ field }) => (
              <FormItem>
                <FormLabel>Description (Optional)</FormLabel>
                <FormControl>
                  <Textarea 
                    placeholder="Add a description to help remember what this tracks..."
                    {...field} 
                  />
                </FormControl>
                <FormMessage />
              </FormItem>
            )}
          />

          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            <FormField
              control={form.control}
              name="category"
              render={({ field }) => (
                <FormItem>
                  <FormLabel>Category</FormLabel>
                  <Select onValueChange={field.onChange} defaultValue={field.value}>
                    <FormControl>
                      <SelectTrigger>
                        <SelectValue placeholder="Select category" />
                      </SelectTrigger>
                    </FormControl>
                    <SelectContent>
                      {CATEGORIES.map((category) => (
                        <SelectItem key={category} value={category}>
                          {category}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                  <FormMessage />
                </FormItem>
              )}
            />

            <FormField
              control={form.control}
              name="icon"
              render={({ field }) => (
                <FormItem>
                  <FormLabel>Icon</FormLabel>
                  <div className="grid grid-cols-5 gap-2">
                    {ICONS.map((icon) => (
                      <Button
                        key={icon}
                        type="button"
                        variant={field.value === icon ? "default" : "outline"}
                        className="aspect-square"
                        onClick={() => field.onChange(icon)}
                      >
                        {icon}
                      </Button>
                    ))}
                  </div>
                  <FormMessage />
                </FormItem>
              )}
            />
          </div>

          <FormField
            control={form.control}
            name="color"
            render={({ field }) => (
              <FormItem>
                <FormLabel>Color</FormLabel>
                <div className="flex space-x-2">
                  {COLORS.map((color) => (
                    <Button
                      key={color}
                      type="button"
                      className="w-8 h-8 rounded-full border-2"
                      style={{ 
                        backgroundColor: color,
                        borderColor: field.value === color ? '#000' : 'transparent'
                      }}
                      onClick={() => field.onChange(color)}
                    />
                  ))}
                </div>
                <FormMessage />
              </FormItem>
            )}
          />
        </div>
      </Form>
    </div>
  );

  const renderConfigStep = () => {
    const watchedType = form.watch('type');
    
    return (
      <div className="space-y-6">
        <div className="text-center">
          <h2 className="text-2xl font-bold mb-2">Configure {watchedType}</h2>
          <p className="text-muted-foreground">
            Set up specific options for your {watchedType.toLowerCase()} metric
          </p>
        </div>

        <Form {...form}>
          <div className="space-y-6">
            {watchedType === 'SCALE' && (
              <>
                <div className="grid grid-cols-3 gap-4">
                  <FormField
                    control={form.control}
                    name="config.min"
                    render={({ field }) => (
                      <FormItem>
                        <FormLabel>Minimum</FormLabel>
                        <FormControl>
                          <Input 
                            type="number" 
                            {...field}
                            onChange={(e) => field.onChange(Number(e.target.value))}
                          />
                        </FormControl>
                        <FormMessage />
                      </FormItem>
                    )}
                  />
                  <FormField
                    control={form.control}
                    name="config.max"
                    render={({ field }) => (
                      <FormItem>
                        <FormLabel>Maximum</FormLabel>
                        <FormControl>
                          <Input 
                            type="number" 
                            {...field}
                            onChange={(e) => field.onChange(Number(e.target.value))}
                          />
                        </FormControl>
                        <FormMessage />
                      </FormItem>
                    )}
                  />
                  <FormField
                    control={form.control}
                    name="config.step"
                    render={({ field }) => (
                      <FormItem>
                        <FormLabel>Step</FormLabel>
                        <FormControl>
                          <Input 
                            type="number" 
                            step="0.1"
                            {...field}
                            onChange={(e) => field.onChange(Number(e.target.value))}
                          />
                        </FormControl>
                        <FormMessage />
                      </FormItem>
                    )}
                  />
                </div>
                <FormField
                  control={form.control}
                  name="config.unit"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Unit (Optional)</FormLabel>
                      <FormControl>
                        <Input placeholder="e.g., points, stars, level..." {...field} />
                      </FormControl>
                      <FormMessage />
                    </FormItem>
                  )}
                />
              </>
            )}

            {watchedType === 'COUNTER' && (
              <>
                <FormField
                  control={form.control}
                  name="config.min"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Minimum Value</FormLabel>
                      <FormControl>
                        <Input 
                          type="number" 
                          {...field}
                          onChange={(e) => field.onChange(Number(e.target.value))}
                        />
                      </FormControl>
                      <FormMessage />
                    </FormItem>
                  )}
                />
                <FormField
                  control={form.control}
                  name="config.unit"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel>Unit (Optional)</FormLabel>
                      <FormControl>
                        <Input placeholder="e.g., steps, glasses, times..." {...field} />
                      </FormControl>
                      <FormMessage />
                    </FormItem>
                  )}
                />
              </>
            )}

            {watchedType === 'TIME' && (
              <FormField
                control={form.control}
                name="config.format"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel>Time Format</FormLabel>
                    <Select onValueChange={field.onChange} defaultValue={field.value}>
                      <FormControl>
                        <SelectTrigger>
                          <SelectValue />
                        </SelectTrigger>
                      </FormControl>
                      <SelectContent>
                        <SelectItem value="duration">Duration (e.g., 2h 30m)</SelectItem>
                        <SelectItem value="timestamp">Timestamp (e.g., 2:30 PM)</SelectItem>
                      </SelectContent>
                    </Select>
                    <FormMessage />
                  </FormItem>
                )}
              />
            )}

            {watchedType === 'CHECKLIST' && (
              <div>
                <FormLabel>Checklist Options</FormLabel>
                <p className="text-sm text-muted-foreground mb-4">
                  Add options for your checklist. Users can select multiple items.
                </p>
                <div className="space-y-2">
                  <Input placeholder="Option 1" />
                  <Input placeholder="Option 2" />
                  <Button type="button" variant="outline" size="sm">
                    Add Option
                  </Button>
                </div>
              </div>
            )}
          </div>
        </Form>
      </div>
    );
  };

  const renderCurrentStep = () => {
    switch (step) {
      case 'template':
        return renderTemplateStep();
      case 'type':
        return renderTypeStep();
      case 'details':
        return renderDetailsStep();
      case 'config':
        return renderConfigStep();
      default:
        return renderTemplateStep();
    }
  };

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <div className="bg-white border-b">
        <div className="max-w-4xl mx-auto px-4 py-4">
          <div className="flex items-center justify-between">
            <div className="flex items-center space-x-4">
              <Button variant="ghost" size="sm" onClick={handleBack}>
                <ArrowLeft className="w-4 h-4 mr-2" />
                Back
              </Button>
              <div>
                <h1 className="text-xl font-bold">Create Metric</h1>
                <p className="text-sm text-muted-foreground">
                  Step {step === 'template' ? 1 : step === 'type' ? 2 : step === 'details' ? 3 : 4} of 4
                </p>
              </div>
            </div>
            {(step === 'details' || step === 'config') && (
              <div className="flex space-x-2">
                {step === 'details' && (
                  <Button onClick={handleNext}>
                    Next
                  </Button>
                )}
                {step === 'config' && (
                  <Button 
                    onClick={form.handleSubmit(onSubmit)}
                    disabled={createMetric.isPending}
                  >
                    <Save className="w-4 h-4 mr-2" />
                    {createMetric.isPending ? 'Creating...' : 'Create Metric'}
                  </Button>
                )}
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Content */}
      <div className="max-w-4xl mx-auto px-4 py-8">
        <Card>
          <CardContent className="p-8">
            {renderCurrentStep()}
          </CardContent>
        </Card>
      </div>
    </div>
  );
}