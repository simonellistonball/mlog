# Metrics & Custom Tracking - Feature PRD

## Overview
The Metrics system is the foundation that allows users to track anything. It provides both pre-built templates for common use cases and a flexible framework for creating custom metrics tailored to individual needs.

## User Stories

### As a user, I want to:
1. Start tracking common metrics instantly without setup
2. Create custom metrics for my unique needs
3. Define how I want to input data (slider, number, yes/no, etc.)
4. Set goals and targets for my metrics
5. Organize metrics into meaningful categories
6. Share metric templates with others
7. Import metrics from other apps

## Feature Requirements

### 1. Pre-built Metric Templates

#### 1.1 Health & Wellness
- **Sleep:** Duration, quality (1-10), sleep/wake times
- **Water:** Glasses, ml, oz, with daily goal
- **Weight:** kg/lbs with trend visualization
- **Mood:** Scale (1-10), emoji selection, or tags
- **Energy:** Morning/afternoon/evening levels
- **Symptoms:** Pain level, location, triggers
- **Medications:** Name, dosage, time, adherence

#### 1.2 Fitness & Activity
- **Exercise:** Type, duration, intensity, calories
- **Steps:** Daily count with goal tracking
- **Running:** Distance, pace, route, heart rate
- **Strength:** Exercises, sets, reps, weight
- **Yoga/Meditation:** Duration, type, feeling after
- **Sports:** Game stats, performance metrics

#### 1.3 Nutrition
- **Meals:** Photo, description, satisfaction
- **Calories:** Daily intake with macro breakdown
- **Caffeine:** Cups, mg, time of day
- **Alcohol:** Units, type, occasions
- **Vitamins:** Type, dosage, compliance

#### 1.4 Productivity
- **Focus Time:** Deep work sessions, distractions
- **Tasks:** Completed, priority, time spent
- **Meetings:** Duration, productivity rating
- **Screen Time:** By app/website category
- **Learning:** Study time, pages read, courses

#### 1.5 Finance
- **Expenses:** Amount, category, payment method
- **Income:** Source, amount, frequency
- **Savings:** Daily/weekly/monthly amounts
- **Investments:** Portfolio value, contributions

#### 1.6 Lifestyle
- **Social:** Time with friends/family, quality
- **Hobbies:** Time spent, progress, enjoyment
- **Travel:** Places, experiences, ratings
- **Gratitude:** Daily entries, themes
- **Goals:** Progress on personal objectives

### 2. Custom Metric Builder

#### 2.1 Basic Properties
- **Name:** User-defined metric name
- **Icon:** Choose from library or upload
- **Color:** Theme selection for visual identity
- **Category:** Assign to existing or create new
- **Description:** Optional helper text
- **Privacy:** Public/Private/Shared settings

#### 2.2 Data Types
- **Numeric:**
  - Integer or decimal
  - Min/max bounds
  - Units (custom or preset)
  - Increment buttons
- **Scale:**
  - 1-5 stars
  - 1-10 slider
  - Custom range
  - Labels for values
- **Boolean:**
  - Yes/No
  - Done/Not Done
  - Custom labels
- **Multiple Choice:**
  - Single select
  - Multi-select
  - Custom options
- **Text:**
  - Short text
  - Long text
  - Rich text with formatting
- **Duration:**
  - Hours:Minutes
  - Start/stop timer
  - Manual entry
- **Location:**
  - Current location
  - Place picker
  - Address entry
- **Photo:**
  - Single/multiple
  - With captions
  - Drawing overlay

#### 2.3 Advanced Properties
- **Formulas:**
  - Calculate from other metrics
  - Running averages
  - Ratios and percentages
  - Custom expressions
- **Automation:**
  - Import from devices/apps
  - API webhooks
  - IFTTT/Zapier support
  - Scheduled entries
- **Validation:**
  - Required fields
  - Conditional logic
  - Range checking
  - Duplicate prevention

### 3. Goals & Targets

#### 3.1 Goal Types
- **Daily:** Hit target each day
- **Weekly:** Cumulative weekly target
- **Monthly:** Monthly achievement
- **Streak:** Consecutive days
- **Average:** Maintain average over period
- **Milestone:** One-time achievement

#### 3.2 Goal Features
- **Reminders:** Smart notifications for goal progress
- **Visualizations:** Progress bars, charts, calendars
- **Celebrations:** Animations for achievements
- **Adjustments:** Easy goal modification
- **History:** Past goal performance

### 4. Metric Organization

#### 4.1 Categories
- Default categories (Health, Fitness, etc.)
- Custom category creation
- Nested subcategories
- Color coding
- Icon assignment

#### 4.2 Collections
- Group related metrics
- Quick log multiple metrics
- Shared themes
- Template saving

#### 4.3 Tags
- Flexible tagging system
- Auto-complete
- Tag analytics
- Cross-metric filtering

### 5. Sharing & Community

#### 5.1 Template Marketplace
- Browse community templates
- Rate and review
- One-click import
- Creator attribution
- Curated collections

#### 5.2 Sharing Features
- Share metric setup via link
- Export/import JSON
- QR code sharing
- Social media templates

## Technical Specifications

### Data Model

#### Metric Definition
```json
{
  "metric_id": "uuid",
  "user_id": "uuid",
  "name": "string",
  "type": "enum",
  "config": {
    "dataType": "numeric|scale|boolean|choice|text|duration|location|photo",
    "properties": {},
    "validation": {},
    "display": {}
  },
  "category_id": "uuid",
  "tags": ["strings"],
  "is_template": "boolean",
  "created_at": "timestamp",
  "updated_at": "timestamp"
}
```

#### Metric Value
```json
{
  "entry_id": "uuid",
  "metric_id": "uuid",
  "user_id": "uuid",
  "value": "mixed",
  "metadata": {
    "location": {},
    "device": {},
    "notes": "string"
  },
  "logged_at": "timestamp",
  "created_at": "timestamp"
}
```

### API Endpoints
```
GET /api/v1/metrics/templates
POST /api/v1/metrics
PUT /api/v1/metrics/{id}
DELETE /api/v1/metrics/{id}
GET /api/v1/metrics/categories
POST /api/v1/metrics/import
GET /api/v1/metrics/marketplace
```

## UI/UX Specifications

### Metric Creation Flow
1. Choose template or "Create Custom"
2. Select data type
3. Configure properties
4. Set goals (optional)
5. Assign category/tags
6. Preview and save

### Metric Management
- Grid and list views
- Drag to reorder
- Bulk actions
- Archive vs delete
- Version history

## Success Metrics
- Template usage: 70% start with templates
- Custom metrics: Average 3 per user
- Goal completion: 60% achievement rate
- Template sharing: 20% of power users share
- Metric retention: 80% still active after 30 days

## Privacy & Compliance
- No default sharing without consent
- Sensitive data encryption
- HIPAA compliance ready
- Export all data feature
- Right to deletion

## Launch Strategy
1. Phase 1: Core templates + basic custom
2. Phase 2: Advanced data types + formulas
3. Phase 3: Marketplace + sharing
4. Phase 4: Automation + integrations