import { z } from 'zod';
import { MetricType, CreateMetricInput, CreateMetricInputGeneric, MetricConfig, MetricTypeConfigMap } from './metrics';

// Define metric categories
export const METRIC_CATEGORIES = [
  'Health', 'Fitness', 'Mood', 'Sleep', 'Nutrition', 'Habits', 
  'Productivity', 'Finance', 'Social', 'Learning', 'Work', 'Personal'
] as const;

export type MetricCategory = typeof METRIC_CATEGORIES[number];

// Generic template interface
export interface MetricTemplate<T extends MetricType = MetricType> {
  id: string;
  name: string;
  description: string;
  category: MetricCategory;
  type: T;
  config: MetricTypeConfigMap[T];
  icon?: string;
  color: string;
  tags: string[];
  isPopular: boolean;
  usageCount: number;
}

// Union type for all templates
export type AnyMetricTemplate = MetricTemplate<MetricType>;

// Predefined metric templates
export const METRIC_TEMPLATES: AnyMetricTemplate[] = [
  // Health templates
  {
    id: 'weight-tracking',
    name: 'Weight Tracking',
    description: 'Track daily weight measurements',
    category: 'Health',
    type: 'NUMBER',
    config: {
      unit: 'kg',
      precision: 1,
      min: 20,
      max: 300,
      displayFormat: 'decimal' as const,
      allowNegative: false
    },
    icon: 'scale',
    color: '#10B981',
    tags: ['weight', 'health', 'body'],
    isPopular: true,
    usageCount: 1250
  },
  {
    id: 'blood-pressure',
    name: 'Blood Pressure',
    description: 'Monitor systolic/diastolic blood pressure',
    category: 'Health',
    type: 'TEXT',
    config: {
      maxLength: 20,
      minLength: 0,
      multiline: false,
      allowEmpty: true,
      inputType: 'text' as const,
      placeholder: '120/80',
      validation: {
        pattern: '^\\d{2,3}/\\d{2,3}$',
        patternMessage: 'Enter as systolic/diastolic (e.g., 120/80)'
      }
    },
    icon: 'heart',
    color: '#EF4444',
    tags: ['blood', 'pressure', 'cardiovascular'],
    isPopular: true,
    usageCount: 890
  },
  {
    id: 'water-intake',
    name: 'Water Intake',
    description: 'Track daily water consumption',
    category: 'Health',
    type: 'NUMBER',
    config: {
      unit: 'ml',
      precision: 0,
      min: 0,
      max: 5000,
      step: 250,
      defaultValue: 0,
      allowNegative: false,
      displayFormat: 'integer' as const
    },
    icon: 'droplet',
    color: '#3B82F6',
    tags: ['water', 'hydration', 'health'],
    isPopular: true,
    usageCount: 2100
  },

  // Fitness templates
  {
    id: 'workout-duration',
    name: 'Workout Duration',
    description: 'Track exercise session length',
    category: 'Fitness',
    type: 'DURATION',
    config: {
      unit: 'minutes' as const,
      precision: 'minutes' as const,
      format: 'time' as const,
      min: 0,
      max: 300,
      allowZero: false,
      inputStyle: 'stepper' as const
    },
    icon: 'timer',
    color: '#F59E0B',
    tags: ['workout', 'exercise', 'duration'],
    isPopular: true,
    usageCount: 1500
  },
  {
    id: 'steps-count',
    name: 'Daily Steps',
    description: 'Track daily step count',
    category: 'Fitness',
    type: 'NUMBER',
    config: {
      unit: 'steps',
      precision: 0,
      min: 0,
      max: 50000,
      step: 500,
      displayFormat: 'integer' as const,
      allowNegative: false
    },
    icon: 'footprints',
    color: '#8B5CF6',
    tags: ['steps', 'walking', 'fitness'],
    isPopular: true,
    usageCount: 3200
  },
  {
    id: 'workout-intensity',
    name: 'Workout Intensity',
    description: 'Rate workout intensity on a scale',
    category: 'Fitness',
    type: 'SCALE',
    config: {
      min: 1,
      max: 10,
      step: 1,
      labels: {
        min: 'Light',
        max: 'Intense',
        middle: 'Moderate'
      },
      showNumbers: true,
      showLabels: true,
      orientation: 'horizontal' as const
    },
    icon: 'zap',
    color: '#EF4444',
    tags: ['intensity', 'workout', 'effort'],
    isPopular: false,
    usageCount: 650
  },

  // Mood templates
  {
    id: 'mood-rating',
    name: 'Mood Rating',
    description: 'Track daily mood on a 1-10 scale',
    category: 'Mood',
    type: 'SCALE',
    config: {
      min: 1,
      max: 10,
      step: 1,
      labels: {
        min: 'Poor',
        max: 'Excellent',
        middle: 'Neutral'
      },
      showNumbers: true,
      showLabels: true,
      orientation: 'horizontal' as const
    },
    icon: 'smile',
    color: '#F59E0B',
    tags: ['mood', 'emotion', 'wellbeing'],
    isPopular: true,
    usageCount: 2800
  },
  {
    id: 'stress-level',
    name: 'Stress Level',
    description: 'Monitor daily stress levels',
    category: 'Mood',
    type: 'SCALE',
    config: {
      min: 1,
      max: 5,
      step: 1,
      labels: {
        min: 'Relaxed',
        max: 'Very Stressed'
      },
      showNumbers: false,
      showLabels: true,
      orientation: 'horizontal' as const
    },
    icon: 'brain',
    color: '#DC2626',
    tags: ['stress', 'anxiety', 'mental-health'],
    isPopular: true,
    usageCount: 1800
  },
  {
    id: 'gratitude-note',
    name: 'Gratitude Note',
    description: 'Daily gratitude journaling',
    category: 'Mood',
    type: 'TEXT',
    config: {
      maxLength: 500,
      minLength: 10,
      multiline: true,
      placeholder: 'What are you grateful for today?',
      allowEmpty: false,
      inputType: 'text' as const
    },
    icon: 'heart-handshake',
    color: '#EC4899',
    tags: ['gratitude', 'journal', 'positivity'],
    isPopular: false,
    usageCount: 420
  },

  // Sleep templates
  {
    id: 'sleep-duration',
    name: 'Sleep Duration',
    description: 'Track nightly sleep duration',
    category: 'Sleep',
    type: 'DURATION',
    config: {
      unit: 'hours' as const,
      precision: 'minutes' as const,
      format: 'time' as const,
      min: 0,
      max: 16,
      allowZero: false,
      inputStyle: 'time-picker' as const
    },
    icon: 'moon',
    color: '#6366F1',
    tags: ['sleep', 'rest', 'recovery'],
    isPopular: true,
    usageCount: 2200
  },
  {
    id: 'sleep-quality',
    name: 'Sleep Quality',
    description: 'Rate sleep quality on a scale',
    category: 'Sleep',
    type: 'SCALE',
    config: {
      min: 1,
      max: 5,
      step: 1,
      labels: {
        min: 'Poor',
        max: 'Excellent'
      },
      showNumbers: false,
      showLabels: true,
      orientation: 'horizontal' as const
    },
    icon: 'bed',
    color: '#4F46E5',
    tags: ['sleep', 'quality', 'rest'],
    isPopular: true,
    usageCount: 1600
  },

  // Habits templates
  {
    id: 'habit-completed',
    name: 'Habit Completed',
    description: 'Track daily habit completion',
    category: 'Habits',
    type: 'BOOLEAN',
    config: {
      labels: {
        true: 'Completed',
        false: 'Missed'
      },
      displayStyle: 'checkbox' as const,
      defaultValue: false,
      allowNull: false
    },
    icon: 'check-circle',
    color: '#059669',
    tags: ['habit', 'completion', 'tracking'],
    isPopular: true,
    usageCount: 3500
  },
  {
    id: 'meditation-duration',
    name: 'Meditation Duration',
    description: 'Track daily meditation time',
    category: 'Habits',
    type: 'DURATION',
    config: {
      unit: 'minutes' as const,
      precision: 'minutes' as const,
      format: 'decimal' as const,
      min: 0,
      max: 120,
      allowZero: true,
      inputStyle: 'stepper' as const
    },
    icon: 'lotus',
    color: '#7C3AED',
    tags: ['meditation', 'mindfulness', 'wellness'],
    isPopular: true,
    usageCount: 980
  },

  // Productivity templates
  {
    id: 'focus-time',
    name: 'Focus Time',
    description: 'Track deep work sessions',
    category: 'Productivity',
    type: 'DURATION',
    config: {
      unit: 'minutes' as const,
      precision: 'minutes' as const,
      format: 'time' as const,
      min: 0,
      max: 480,
      allowZero: true,
      inputStyle: 'stepper' as const
    },
    icon: 'target',
    color: '#DC2626',
    tags: ['focus', 'productivity', 'work'],
    isPopular: false,
    usageCount: 750
  },
  {
    id: 'tasks-completed',
    name: 'Tasks Completed',
    description: 'Count daily completed tasks',
    category: 'Productivity',
    type: 'NUMBER',
    config: {
      unit: 'tasks',
      precision: 0,
      min: 0,
      max: 50,
      step: 1,
      displayFormat: 'integer' as const,
      allowNegative: false
    },
    icon: 'list-checks',
    color: '#059669',
    tags: ['tasks', 'productivity', 'completion'],
    isPopular: false,
    usageCount: 1200
  },

  // Nutrition templates
  {
    id: 'calorie-intake',
    name: 'Calorie Intake',
    description: 'Track daily caloric consumption',
    category: 'Nutrition',
    type: 'NUMBER',
    config: {
      unit: 'kcal',
      precision: 0,
      min: 0,
      max: 5000,
      step: 50,
      displayFormat: 'integer' as const,
      allowNegative: false
    },
    icon: 'apple',
    color: '#F59E0B',
    tags: ['calories', 'nutrition', 'diet'],
    isPopular: true,
    usageCount: 1850
  }
];

// Template service
export class MetricTemplateService {
  /**
   * Get all available templates
   */
  getTemplates(options?: {
    category?: MetricCategory;
    type?: MetricType;
    popularOnly?: boolean;
    search?: string;
    limit?: number;
    offset?: number;
  }): {
    templates: MetricTemplate[];
    total: number;
    hasMore: boolean;
  } {
    let filtered = [...METRIC_TEMPLATES];

    // Apply filters
    if (options?.category) {
      filtered = filtered.filter(t => t.category === options.category);
    }

    if (options?.type) {
      filtered = filtered.filter(t => t.type === options.type);
    }

    if (options?.popularOnly) {
      filtered = filtered.filter(t => t.isPopular);
    }

    if (options?.search) {
      const searchLower = options.search.toLowerCase();
      filtered = filtered.filter(t => 
        t.name.toLowerCase().includes(searchLower) ||
        t.description.toLowerCase().includes(searchLower) ||
        t.tags.some(tag => tag.toLowerCase().includes(searchLower))
      );
    }

    // Sort by usage count (popular first)
    filtered.sort((a, b) => b.usageCount - a.usageCount);

    const total = filtered.length;
    const limit = options?.limit || 50;
    const offset = options?.offset || 0;

    const paginated = filtered.slice(offset, offset + limit);
    const hasMore = offset + limit < total;

    return { templates: paginated, total, hasMore };
  }

  /**
   * Get template by ID
   */
  getTemplate(id: string): MetricTemplate | null {
    return METRIC_TEMPLATES.find(t => t.id === id) || null;
  }

  /**
   * Get templates by category
   */
  getTemplatesByCategory(): Record<MetricCategory, MetricTemplate[]> {
    const categorized = {} as Record<MetricCategory, MetricTemplate[]>;
    
    METRIC_CATEGORIES.forEach(category => {
      categorized[category] = METRIC_TEMPLATES.filter(t => t.category === category);
    });

    return categorized;
  }

  /**
   * Get popular templates
   */
  getPopularTemplates(limit: number = 10): MetricTemplate[] {
    return METRIC_TEMPLATES
      .filter(t => t.isPopular)
      .sort((a, b) => b.usageCount - a.usageCount)
      .slice(0, limit);
  }

  /**
   * Convert template to metric creation input
   */
  templateToMetricInput(templateId: string, customName?: string): CreateMetricInputGeneric | null {
    const template = this.getTemplate(templateId);
    if (!template) return null;

    return {
      name: customName || template.name,
      type: template.type,
      config: { ...template.config },
      category: template.category,
      icon: template.icon,
      color: template.color,
      isTemplate: false, // This creates a user metric, not a template
      sortOrder: 0
    };
  }

  /**
   * Search templates
   */
  searchTemplates(query: string, options?: {
    category?: MetricCategory;
    type?: MetricType;
    limit?: number;
  }): MetricTemplate[] {
    const searchResult = this.getTemplates({
      search: query,
      category: options?.category,
      type: options?.type,
      limit: options?.limit || 20
    });

    return searchResult.templates;
  }

  /**
   * Get template statistics
   */
  getTemplateStats(): {
    totalTemplates: number;
    categoryCounts: Record<MetricCategory, number>;
    typeCounts: Record<MetricType, number>;
    popularCount: number;
  } {
    const categoryCounts = {} as Record<MetricCategory, number>;
    const typeCounts = {} as Record<MetricType, number>;

    METRIC_CATEGORIES.forEach(cat => categoryCounts[cat] = 0);
    
    let popularCount = 0;

    METRIC_TEMPLATES.forEach(template => {
      categoryCounts[template.category]++;
      typeCounts[template.type] = (typeCounts[template.type] || 0) + 1;
      if (template.isPopular) popularCount++;
    });

    return {
      totalTemplates: METRIC_TEMPLATES.length,
      categoryCounts,
      typeCounts,
      popularCount
    };
  }

  /**
   * Get recommended templates based on user's existing metrics
   */
  getRecommendedTemplates(userMetricTypes: MetricType[], userCategories: MetricCategory[]): MetricTemplate[] {
    // Simple recommendation logic - suggest popular templates from categories user hasn't explored
    const unexploredCategories = METRIC_CATEGORIES.filter(cat => !userCategories.includes(cat));
    
    return METRIC_TEMPLATES
      .filter(t => 
        t.isPopular && 
        (unexploredCategories.includes(t.category) || !userMetricTypes.includes(t.type))
      )
      .sort((a, b) => b.usageCount - a.usageCount)
      .slice(0, 5);
  }

  /**
   * Increment template usage count (would be stored in database in real app)
   */
  incrementUsageCount(templateId: string): void {
    const template = METRIC_TEMPLATES.find(t => t.id === templateId);
    if (template) {
      template.usageCount++;
    }
  }
}

// Global template service instance
export const metricTemplateService = new MetricTemplateService();

// Validation schemas
export const templateQuerySchema = z.object({
  category: z.enum(METRIC_CATEGORIES).optional(),
  type: z.enum(['NUMBER', 'SCALE', 'BOOLEAN', 'TEXT', 'DURATION', 'CHOICE']).optional(),
  popularOnly: z.boolean().optional().default(false),
  search: z.string().optional(),
  limit: z.number().int().min(1).max(100).optional().default(50),
  offset: z.number().int().min(0).optional().default(0),
});

export const instantiateTemplateSchema = z.object({
  templateId: z.string().min(1),
  name: z.string().min(1).max(255).optional(),
});