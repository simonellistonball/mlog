import z from 'zod';
import {
  CreateMetricInput,
  MetricType,
  UpdateMetricInput,
  METRIC_TYPES,
} from '../../src/services/metrics';
import { durationMetricConfigSchema } from '../../dist/schemas/metrics';

/**
 * Factory for creating metric test data
 */
export class MetricFactory {
  private static counter = 0;

  static reset() {
    this.counter = 0;
  }

  /**
   * Create a valid NUMBER metric
   */
  static createValidNumberMetric(
    overrides: Partial<CreateMetricInput<'NUMBER'>> = {}
  ): CreateMetricInput<'NUMBER'> {
    this.counter++;
    return {
      name: `Test Number Metric ${this.counter}`,
      type: 'NUMBER' as const,
      config: {
        min: 0,
        max: 100,
        unit: 'kg',
        precision: 2,
        allowNegative: false,
        displayFormat: 'decimal' as const,
      },
      category: 'health',
      icon: 'scale',
      color: '#3B82F6',
      ...overrides,
    };
  }

  /**
   * Create a valid SCALE metric
   */
  static createValidScaleMetric(
    overrides: Partial<CreateMetricInput<'SCALE'>> = {}
  ): CreateMetricInput<'SCALE'> {
    this.counter++;
    return {
      name: `Test Scale Metric ${this.counter}`,
      type: 'SCALE' as const,
      config: {
        min: 1,
        max: 10,
        step: 1,
        labels: { min: 'Low', max: 'High' },
        showNumbers: true,
        showLabels: true,
        orientation: 'horizontal' as const,
      },
      category: 'mood',
      icon: 'slider',
      color: '#10B981',
      ...overrides,
    };
  }

  /**
   * Create a valid BOOLEAN metric
   */
  static createValidBooleanMetric(
    overrides: Partial<CreateMetricInput<'BOOLEAN'>> = {}
  ): CreateMetricInput<'BOOLEAN'> {
    this.counter++;
    return {
      name: `Test Boolean Metric ${this.counter}`,
      type: 'BOOLEAN' as const,
      config: {
        labels: {
          true: 'Yes',
          false: 'No',
        },
        displayStyle: 'checkbox' as const,
        allowNull: false,
      },
      category: 'habits',
      icon: 'check-circle',
      color: '#F59E0B',
      ...overrides,
    };
  }

  /**
   * Create a valid TEXT metric
   */
  static createValidTextMetric(
    overrides: Partial<CreateMetricInput<'TEXT'>> = {}
  ): CreateMetricInput<'TEXT'> {
    this.counter++;
    return {
      name: `Test Text Metric ${this.counter}`,
      type: 'TEXT' as const,
      config: {
        maxLength: 500,
        minLength: 0,
        multiline: true,
        allowEmpty: true,
        inputType: 'text' as const,
        placeholder: 'Enter your notes here...',
      },
      category: 'journal',
      icon: 'file-text',
      color: '#8B5CF6',
      ...overrides,
    };
  }

  /**
   * Create a valid CHOICE metric
   */
  static createValidChoiceMetric(
    overrides: Partial<CreateMetricInput<'CHOICE'>> = {}
  ): CreateMetricInput<'CHOICE'> {
    this.counter++;
    return {
      name: `Test Choice Metric ${this.counter}`,
      type: 'CHOICE' as const,
      config: {
        options: [
          { value: 'option-a', label: 'Option A' },
          { value: 'option-b', label: 'Option B' },
          { value: 'option-c', label: 'Option C' },
        ],
        allowMultiple: false,
        displayStyle: 'radio' as const,
        allowOther: false,
        searchable: false,
      },
      category: 'activity',
      icon: 'list',
      color: '#EF4444',
      ...overrides,
    };
  }
  /**
   * Create a valid DURATION metric
   */
  static createValidDurationMetric(
    overrides: Partial<CreateMetricInput<'DURATION'>> = {}
  ): CreateMetricInput<'DURATION'> {
    this.counter++;
    return {
      name: `Test Duration Metric ${this.counter}`,
      type: 'DURATION' as const,
      config: {
        unit: 'minutes' as const,
        precision: 'minutes' as const,
        format: 'time' as const,
        max: 1440, // 24 hours in minutes
        allowZero: true,
        inputStyle: 'stepper' as const,
      },
      category: 'productivity',
      icon: 'clock',
      color: '#06B6D4',
      ...overrides,
    };
  }

  /**
   * Create a valid PHOTO metric (currently not supported, fallback to text)
   */
  static createValidPhotoMetric(
    overrides: Partial<CreateMetricInput<'TEXT'>> = {}
  ): CreateMetricInput<'TEXT'> {
    this.counter++;
    return {
      name: `Test Photo Metric ${this.counter}`,
      type: 'TEXT' as const, // Fallback since PHOTO not in METRIC_TYPES
      config: {
        maxLength: 1000,
        minLength: 0,
        multiline: false,
        allowEmpty: true,
        inputType: 'text' as const,
        placeholder: 'Photo description...',
      },
      category: 'photos',
      icon: 'camera',
      color: '#6366F1',
      ...overrides,
    };
  }

  /**
   * Create an invalid metric with missing required fields
   */
  static createInvalidMetricMissingFields(): Partial<CreateMetricInput> {
    return {
      // Missing name and type
      config: {},
    };
  }

  /**
   * Create an invalid metric with wrong type
   */
  static createInvalidMetricWrongType(): any {
    return {
      name: 'Invalid Type Metric',
      type: 'INVALID_TYPE' as any,
      config: {},
    };
  }

  /**
   * Create a batch of metrics
   */
  static createMetricBatch(
    count: number,
    type?: MetricType
  ): CreateMetricInput[] {
    const metrics: CreateMetricInput[] = [];
    const types = type ? [type] : METRIC_TYPES;

    for (let i = 0; i < count; i++) {
      const selectedType = types[i % types.length];
      switch (selectedType) {
        case 'NUMBER':
          metrics.push(this.createValidNumberMetric());
          break;
        case 'SCALE':
          metrics.push(this.createValidScaleMetric());
          break;
        case 'BOOLEAN':
          metrics.push(this.createValidBooleanMetric());
          break;
        case 'TEXT':
          metrics.push(this.createValidTextMetric());
          break;
        case 'CHOICE':
          metrics.push(this.createValidChoiceMetric());
          break;
        case 'DURATION':
          metrics.push(this.createValidDurationMetric());
          break;
      }
    }
    return metrics;
  }
}

/**
 * Test cases for metric validation
 */
export const MetricValidationTestCases = {
  // Invalid NUMBER metric configs
  invalidNumberConfigs: [
    {
      name: 'Min greater than max',
      config: { min: 100, max: 0 },
      expectedError: 'Minimum value must be less than or equal to maximum value',
    },
    {
      name: 'Min equals max (invalid range)',
      config: { min: 100, max: 0 },
      expectedError: 'Minimum value must be less than or equal to maximum value',
    },
    {
      name: 'Negative precision',
      config: { precision: -1 },
      expectedError: 'Number must be greater than or equal to 0',
    },
  ],

  // Invalid SCALE metric configs
  invalidScaleConfigs: [
    {
      name: 'Max less than min',
      config: { min: 10, max: 5 },
      expectedError: 'Minimum value must be less than maximum value',
    },
    {
      name: 'Invalid step - zero',
      config: { min: 1, max: 10, step: 0 },
      expectedError: 'Number must be greater than 0',
    },
    {
      name: 'Invalid step - negative',
      config: { min: 1, max: 10, step: -1 },
      expectedError: 'Number must be greater than 0',
    },
  ],

  // Invalid CHOICE metric configs
  invalidChoiceConfigs: [
    {
      name: 'Empty options',
      config: { options: [] },
      expectedError: 'At least one option is required',
    },
    {
      name: 'Missing options',
      config: {},
      expectedError: 'Required',
    },
  ],

  // Invalid TEXT metric configs
  invalidTextConfigs: [
    {
      name: 'Negative max length',
      config: { maxLength: -1 },
      expectedError: 'Number must be greater than or equal to 1',
    },
    {
      name: 'Zero max length',
      config: { maxLength: 0 },
      expectedError: 'Number must be greater than or equal to 1',
    },
  ],

  // Invalid DURATION configs
  invalidDurationConfigs: [
    {
      name: 'Negative max duration',
      config: { max: -3600 },
      expectedError: 'Number must be greater than 0',
    },
    {
      name: 'Invalid format',
      config: { format: 'invalid' },
      expectedError: 'Invalid enum value',
    },
  ],
};

/**
 * Edge case metric data
 */
export const MetricEdgeCases = {
  // Maximum length names
  maxLengthName: 'a'.repeat(255),

  // Unicode and special characters
  unicodeName: '测试指标 🎯 Ñoñó',

  // Very long description
  longDescription: 'This is a very long description. '.repeat(100),

  // Special characters in names
  specialCharNames: [
    'Metric with "quotes"',
    "Metric with 'apostrophe'",
    'Metric with <script>alert("xss")</script>',
    'Metric with \\backslash',
    'Metric with /forward/slash',
    'Metric with null\x00character',
  ],

  // Extreme numeric values
  extremeNumberConfigs: [
    { min: -Number.MAX_SAFE_INTEGER, max: Number.MAX_SAFE_INTEGER },
    { min: 0, max: 0.0000001 },
    { precision: 10 },
  ],

  // Large choice options
  manyChoiceOptions: Array.from({ length: 100 }, (_, i) => ({
    label: `Option ${i + 1}`,
    value: `option-${i + 1}`,
  })),

  // Invalid colors
  invalidColors: [
    'red', // Not hex
    '#FFF', // Too short
    '#GGGGGG', // Invalid hex
    'rgb(255,0,0)', // RGB format
    '#3B82F6AA', // With alpha
  ],

  // Valid colors
  validColors: ['#000000', '#FFFFFF', '#3B82F6', '#10b981', '#f59e0b'],
};

/**
 * Metric update scenarios
 */
export const MetricUpdateScenarios = {
  // Partial updates
  updateName: { name: 'Updated Metric Name' } as UpdateMetricInput,
  updateCategory: { category: 'updated-category' } as UpdateMetricInput,
  updateIcon: { icon: 'updated-icon' } as UpdateMetricInput,
  updateColor: { color: '#FF0000' } as UpdateMetricInput,
  deactivate: { isActive: false } as UpdateMetricInput,
  activate: { isActive: true } as UpdateMetricInput,

  // Config updates
  updateNumberConfig: {
    config: {
      min: -100,
      max: 100,
      unit: 'cm',
      precision: 1,
    },
  } as UpdateMetricInput,

  // Multiple field updates
  multipleFields: {
    name: 'Completely Updated Metric',
    category: 'new-category',
    icon: 'new-icon',
    color: '#00FF00',
  } as UpdateMetricInput,
};
