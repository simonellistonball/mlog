import { z } from 'zod';

// Base metric types
export const METRIC_TYPES = [
  'NUMBER',
  'SCALE',
  'BOOLEAN',
  'TEXT',
  'DURATION',
  'CHOICE',
] as const;
export type MetricType = (typeof METRIC_TYPES)[number];

// Common validation patterns
const positiveNumber = z.number().min(0);
const nonEmptyString = z.string().min(1).trim();

// NUMBER metric configuration
export const numberMetricConfigSchema = z
  .object({
    unit: z.string().max(20).optional(), // e.g., "kg", "lbs", "USD", "%"
    precision: z.number().int().min(0).max(10).optional().default(2), // decimal places
    min: z.number().optional(), // minimum allowed value
    max: z.number().optional(), // maximum allowed value
    step: z.number().positive().optional(), // increment step
    defaultValue: z.number().optional(),
    allowNegative: z.boolean().optional().default(true),
    displayFormat: z
      .enum(['decimal', 'integer', 'currency', 'percentage'])
      .optional()
      .default('decimal'),
  })
  .refine(data => data.min == null || data.max == null || data.min <= data.max, {
    message: 'Minimum value must be less than or equal to maximum value',
  })
  .refine(
    data => data.defaultValue == null || data.min == null || data.defaultValue >= data.min,
    { message: 'Default value must be greater than or equal to minimum value' }
  )
  .refine(
    data => data.defaultValue == null || data.max == null || data.defaultValue <= data.max,
    { message: 'Default value must be less than or equal to maximum value' }
  );

// SCALE metric configuration (like 1-10 rating)
export const scaleMetricConfigSchema = z
  .object({
    min: z.number().int().default(1),
    max: z.number().int().default(10),
    step: z.number().positive().optional().default(1),
    labels: z
      .object({
        min: z.string().optional(), // label for minimum value (e.g., "Poor")
        max: z.string().optional(), // label for maximum value (e.g., "Excellent")
        middle: z.string().optional(), // label for middle value
      })
      .optional(),
    defaultValue: z.number().int().optional(),
    showNumbers: z.boolean().optional().default(true),
    showLabels: z.boolean().optional().default(true),
    orientation: z
      .enum(['horizontal', 'vertical'])
      .optional()
      .default('horizontal'),
  })
  .refine(data => data.min < data.max, {
    message: 'Minimum value must be less than maximum value',
  })
  .refine(data => data.max - data.min >= data.step, {
    message: 'Range must be at least as large as the step size',
  })
  .refine(
    data =>
      !data.defaultValue ||
      (data.defaultValue >= data.min && data.defaultValue <= data.max),
    { message: 'Default value must be within the specified range' }
  );

// BOOLEAN metric configuration
export const booleanMetricConfigSchema = z.object({
  labels: z
    .object({
      true: z.string().default('Yes'),
      false: z.string().default('No'),
    })
    .optional(),
  defaultValue: z.boolean().optional(),
  displayStyle: z
    .enum(['checkbox', 'toggle', 'radio', 'buttons'])
    .default('checkbox'),
  allowNull: z.boolean().optional().default(false), // Allow "not set" state
});

// TEXT metric configuration
export const textMetricConfigSchema = z
  .object({
    maxLength: z.number().int().min(1).max(10000).optional().default(500),
    minLength: z.number().int().min(0).optional().default(0),
    multiline: z.boolean().optional().default(false),
    placeholder: z.string().optional(),
    defaultValue: z.string().optional(),
    allowEmpty: z.boolean().optional().default(true),
    validation: z
      .object({
        pattern: z.string().optional(), // regex pattern
        patternMessage: z.string().optional(), // custom error message for pattern
      })
      .optional(),
    inputType: z
      .enum(['text', 'email', 'url', 'phone'])
      .optional()
      .default('text'),
  })
  .refine(data => data.minLength <= data.maxLength, {
    message: 'Minimum length must be less than or equal to maximum length',
  })
  .refine(
    data => !data.defaultValue || data.defaultValue.length <= data.maxLength,
    { message: 'Default value exceeds maximum length' }
  )
  .refine(
    data => !data.defaultValue || data.defaultValue.length >= data.minLength,
    { message: 'Default value is below minimum length' }
  );

// DURATION metric configuration
export const durationMetricConfigSchema = z
  .object({
    unit: z.enum(['seconds', 'minutes', 'hours', 'days']).default('minutes'),
    precision: z
      .enum(['seconds', 'minutes', 'hours'])
      .optional()
      .default('minutes'),
    format: z.enum(['decimal', 'time', 'compact']).default('time'), // 1.5, 1:30, 1h 30m
    min: z.number().min(0).optional(), // minimum duration in the specified unit
    max: z.number().positive().optional(), // maximum duration in the specified unit
    defaultValue: z.number().min(0).optional(),
    allowZero: z.boolean().optional().default(true),
    inputStyle: z
      .enum(['slider', 'stepper', 'time-picker', 'text'])
      .default('stepper'),
  })
  .refine(data => data.min == null || data.max == null || data.min <= data.max, {
    message: 'Minimum duration must be less than or equal to maximum duration',
  })
  .refine(
    data => data.defaultValue == null || data.min == null || data.defaultValue >= data.min,
    {
      message:
        'Default value must be greater than or equal to minimum duration',
    }
  )
  .refine(
    data => data.defaultValue == null || data.max == null || data.defaultValue <= data.max,
    { message: 'Default value must be less than or equal to maximum duration' }
  );

// CHOICE metric configuration
export const choiceMetricConfigSchema = z
  .object({
    options: z
      .array(
        z.object({
          value: z.string().min(1), // unique identifier
          label: z.string().min(1).optional(), // display text
          description: z.string().optional(), // additional info
          color: z
            .string()
            .regex(/^#[0-9A-Fa-f]{6}$/)
            .optional(), // hex color
          order: z.number().int().min(0).optional(), // display order
        })
      )
      .min(1, 'At least one option is required'),
    allowMultiple: z.boolean().optional().default(false),
    maxSelections: z.number().int().min(1).optional(), // only if allowMultiple is true
    defaultValue: z.union([z.string(), z.array(z.string())]).optional(),
    displayStyle: z
      .enum(['dropdown', 'radio', 'checkbox', 'buttons', 'chips'])
      .default('dropdown'),
    allowOther: z.boolean().optional().default(false), // allow custom "Other" option
    otherLabel: z.string().optional().default('Other'),
    searchable: z.boolean().optional().default(false), // for large option lists
  })
  .refine(
    data => {
      // Ensure option values are unique
      const values = data.options.map(opt => opt.value);
      return new Set(values).size === values.length;
    },
    { message: 'Option values must be unique' }
  )
  .refine(
    data => {
      // Validate maxSelections
      if (data.allowMultiple && data.maxSelections) {
        return data.maxSelections <= data.options.length;
      }
      return true;
    },
    {
      message:
        'Maximum selections cannot exceed the number of available options',
    }
  )
  .refine(
    data => {
      // Validate defaultValue format
      if (data.defaultValue) {
        if (data.allowMultiple) {
          if (Array.isArray(data.defaultValue)) {
            // Check if all values exist in options
            const optionValues = data.options.map(opt => opt.value);
            return data.defaultValue.every(val => optionValues.includes(val));
          }
          return false; // Should be array for multiple selection
        } else {
          if (typeof data.defaultValue === 'string') {
            // Check if value exists in options
            return data.options.some(opt => opt.value === data.defaultValue);
          }
          return false; // Should be string for single selection
        }
      }
      return true;
    },
    { message: 'Default value must match available options' }
  );

// Configuration schema map for each metric type
export const metricConfigSchemas = {
  NUMBER: numberMetricConfigSchema,
  SCALE: scaleMetricConfigSchema,
  BOOLEAN: booleanMetricConfigSchema,
  TEXT: textMetricConfigSchema,
  DURATION: durationMetricConfigSchema,
  CHOICE: choiceMetricConfigSchema,
} as const;

// Value validation schemas for each metric type
export const numberValueSchema = z.number();
export const scaleValueSchema = z.number().int();
export const booleanValueSchema = z.boolean();
export const textValueSchema = z.string();
export const durationValueSchema = z.number().min(0);
export const choiceValueSchema = z.union([z.string(), z.array(z.string())]);

export const metricValueSchemas = {
  NUMBER: numberValueSchema,
  SCALE: scaleValueSchema,
  BOOLEAN: booleanValueSchema,
  TEXT: textValueSchema,
  DURATION: durationValueSchema,
  CHOICE: choiceValueSchema,
} as const;

// Type-specific validation service
export class MetricTypeValidationService {
  /**
   * Validate metric configuration for a specific type
   */
  validateConfig(
    type: MetricType,
    config: any
  ): { isValid: boolean; errors?: string[]; validatedConfig?: any } {
    try {
      const schema = metricConfigSchemas[type];
      const validatedConfig = schema.parse(config);
      return { isValid: true, validatedConfig };
    } catch (error) {
      if (error instanceof z.ZodError) {
        const errors = error.issues.map(
          (e: any) => `${e.path.join('.')}: ${e.message}`
        );
        return { isValid: false, errors };
      }
      return { isValid: false, errors: ['Invalid configuration'] };
    }
  }

  /**
   * Validate entry value for a specific metric type and config
   */
  validateValue(
    type: MetricType,
    value: any,
    config?: any
  ): { isValid: boolean; errors?: string[]; normalizedValue?: any } {
    try {
      // First validate the basic type
      const baseSchema = metricValueSchemas[type];
      let normalizedValue = baseSchema.parse(value);

      // Then apply type-specific validation with config
      const configValidation = this.validateValueWithConfig(
        type,
        normalizedValue,
        config
      );
      if (!configValidation.isValid) {
        return configValidation;
      }

      return { isValid: true, normalizedValue };
    } catch (error) {
      if (error instanceof z.ZodError) {
        const errors = error.issues.map((e: any) => e.message);
        return { isValid: false, errors };
      }
      return {
        isValid: false,
        errors: [`Invalid ${type.toLowerCase()} value`],
      };
    }
  }

  /**
   * Apply config-specific validation to a value
   */
  private validateValueWithConfig(
    type: MetricType,
    value: any,
    config?: any
  ): { isValid: boolean; errors?: string[] } {
    if (!config) return { isValid: true };

    const errors: string[] = [];

    switch (type) {
      case 'NUMBER':
        if (config.min !== undefined && value < config.min) {
          errors.push(`Value must be at least ${config.min}`);
        }
        if (config.max !== undefined && value > config.max) {
          errors.push(`Value must be at most ${config.max}`);
        }
        if (!config.allowNegative && value < 0) {
          errors.push('Negative values are not allowed');
        }
        break;

      case 'SCALE':
        if (value < config.min || value > config.max) {
          errors.push(`Value must be between ${config.min} and ${config.max}`);
        }
        break;

      case 'TEXT':
        if (config.minLength && value.length < config.minLength) {
          errors.push(`Text must be at least ${config.minLength} characters`);
        }
        if (config.maxLength && value.length > config.maxLength) {
          errors.push(`Text must be at most ${config.maxLength} characters`);
        }
        if (!config.allowEmpty && value.length === 0) {
          errors.push('Text cannot be empty');
        }
        if (config.validation?.pattern) {
          const regex = new RegExp(config.validation.pattern);
          if (!regex.test(value)) {
            errors.push(
              config.validation.patternMessage || 'Text format is invalid'
            );
          }
        }
        break;

      case 'DURATION':
        if (config.min !== undefined && value < config.min) {
          errors.push(`Duration must be at least ${config.min} ${config.unit}`);
        }
        if (config.max !== undefined && value > config.max) {
          errors.push(`Duration must be at most ${config.max} ${config.unit}`);
        }
        if (!config.allowZero && value === 0) {
          errors.push('Duration cannot be zero');
        }
        break;

      case 'CHOICE':
        const optionValues = config.options?.map((opt: any) => opt.value) || [];

        if (config.allowMultiple) {
          if (!Array.isArray(value)) {
            errors.push('Multiple choice values must be an array');
            break;
          }

          // Check if all values exist in options
          const invalidValues = value.filter(
            (v: string) => !optionValues.includes(v)
          );
          if (invalidValues.length > 0) {
            errors.push(`Invalid choice values: ${invalidValues.join(', ')}`);
          }

          // Check max selections
          if (config.maxSelections && value.length > config.maxSelections) {
            errors.push(
              `Cannot select more than ${config.maxSelections} options`
            );
          }
        } else {
          if (Array.isArray(value)) {
            errors.push('Single choice value cannot be an array');
            break;
          }

          if (!optionValues.includes(value)) {
            errors.push(`Invalid choice value: ${value}`);
          }
        }
        break;
    }

    return {
      isValid: errors.length === 0,
      errors: errors.length > 0 ? errors : undefined,
    };
  }

  /**
   * Get default configuration for a metric type
   */
  getDefaultConfig(type: MetricType): any {
    const schema = metricConfigSchemas[type];
    try {
      return schema.parse({});
    } catch {
      // Return minimal valid config
      switch (type) {
        case 'NUMBER':
          return {
            precision: 2,
            allowNegative: true,
            displayFormat: 'decimal',
          };
        case 'SCALE':
          return {
            min: 1,
            max: 10,
            step: 1,
            showNumbers: true,
            orientation: 'horizontal',
          };
        case 'BOOLEAN':
          return {
            labels: { true: 'Yes', false: 'No' },
            displayStyle: 'checkbox',
            allowNull: false,
          };
        case 'TEXT':
          return {
            maxLength: 500,
            minLength: 0,
            multiline: false,
            allowEmpty: true,
            inputType: 'text',
          };
        case 'DURATION':
          return {
            unit: 'minutes',
            precision: 'minutes',
            format: 'time',
            allowZero: true,
            inputStyle: 'stepper',
          };
        case 'CHOICE':
          return {
            options: [],
            allowMultiple: false,
            displayStyle: 'dropdown',
            allowOther: false,
            searchable: false,
          };
        default:
          return {};
      }
    }
  }

  /**
   * Convert value between different units (for NUMBER and DURATION types)
   */
  convertValue(
    type: MetricType,
    value: number,
    fromUnit: string,
    toUnit: string
  ): number {
    if (type === 'DURATION') {
      return this.convertDuration(value, fromUnit, toUnit);
    }
    // For other types, no conversion is needed
    return value;
  }

  /**
   * Convert duration between units
   */
  private convertDuration(
    value: number,
    fromUnit: string,
    toUnit: string
  ): number {
    const toSeconds: Record<string, number> = {
      seconds: 1,
      minutes: 60,
      hours: 3600,
      days: 86400,
    };

    if (fromUnit === toUnit) return value;

    const fromMultiplier = toSeconds[fromUnit];
    const toMultiplier = toSeconds[toUnit];

    if (!fromMultiplier || !toMultiplier) {
      throw new Error(`Invalid duration unit: ${fromUnit} or ${toUnit}`);
    }

    // Convert to seconds first, then to target unit
    const seconds = value * fromMultiplier;
    return seconds / toMultiplier;
  }

  /**
   * Get human-readable description of a metric type
   */
  getTypeDescription(type: MetricType): string {
    const descriptions = {
      NUMBER:
        'Numeric values with optional units, ranges, and precision settings',
      SCALE: 'Rating scales with defined minimum and maximum values',
      BOOLEAN: 'True/false values with customizable labels and display styles',
      TEXT: 'Text input with length validation and format checking',
      DURATION: 'Time duration values with unit conversion and formatting',
      CHOICE: 'Single or multiple choice selections from predefined options',
    };

    return descriptions[type];
  }

  /**
   * Get validation rules summary for a metric type
   */
  getValidationRules(type: MetricType, config?: any): string[] {
    const rules: string[] = [];

    switch (type) {
      case 'NUMBER':
        if (config?.min !== undefined) rules.push(`Minimum: ${config.min}`);
        if (config?.max !== undefined) rules.push(`Maximum: ${config.max}`);
        if (config?.unit) rules.push(`Unit: ${config.unit}`);
        if (!config?.allowNegative) rules.push('Negative values not allowed');
        break;

      case 'SCALE':
        rules.push(`Range: ${config?.min || 1} to ${config?.max || 10}`);
        if (config?.step && config.step !== 1)
          rules.push(`Step: ${config.step}`);
        break;

      case 'TEXT':
        if (config?.minLength)
          rules.push(`Minimum length: ${config.minLength}`);
        if (config?.maxLength)
          rules.push(`Maximum length: ${config.maxLength}`);
        if (!config?.allowEmpty) rules.push('Cannot be empty');
        if (config?.validation?.pattern)
          rules.push('Must match required format');
        break;

      case 'DURATION':
        if (config?.min !== undefined)
          rules.push(`Minimum: ${config.min} ${config.unit}`);
        if (config?.max !== undefined)
          rules.push(`Maximum: ${config.max} ${config.unit}`);
        if (!config?.allowZero) rules.push('Cannot be zero');
        break;

      case 'CHOICE':
        const optionCount = config?.options?.length || 0;
        rules.push(
          `${optionCount} option${optionCount !== 1 ? 's' : ''} available`
        );
        if (config?.allowMultiple) {
          rules.push('Multiple selections allowed');
          if (config.maxSelections)
            rules.push(`Maximum selections: ${config.maxSelections}`);
        } else {
          rules.push('Single selection only');
        }
        break;
    }

    return rules;
  }
}

// Global metric type validation service instance
export const metricTypeValidationService = new MetricTypeValidationService();
