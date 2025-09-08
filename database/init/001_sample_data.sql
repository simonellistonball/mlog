-- Sample seed data for mLog development
-- Created: 2025-07-27

-- Sample users
INSERT INTO users (id, email, password_hash, email_verified, subscription_tier, timezone, preferences) VALUES
-- Password: 'password123' hashed with bcrypt
('550e8400-e29b-41d4-a716-446655440001', 'demo@mlog.app', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', true, 'FREE', 'UTC', '{"theme": "light", "notifications": true}'),
('550e8400-e29b-41d4-a716-446655440002', 'pro@mlog.app', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', true, 'PRO', 'America/New_York', '{"theme": "dark", "notifications": false}'),
('550e8400-e29b-41d4-a716-446655440003', 'team@mlog.app', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', true, 'TEAM', 'Europe/London', '{"theme": "auto", "notifications": true}');

-- Sample metrics for demo user
INSERT INTO metrics (id, user_id, name, type, config, category, icon, color, sort_order) VALUES
-- Health metrics
('660e8400-e29b-41d4-a716-446655440001', '550e8400-e29b-41d4-a716-446655440001', 'Weight', 'NUMBER', '{"unit": "kg", "decimal_places": 1, "min": 30, "max": 300}', 'Health', 'scale', '#10B981', 1),
('660e8400-e29b-41d4-a716-446655440002', '550e8400-e29b-41d4-a716-446655440001', 'Mood', 'SCALE', '{"min": 1, "max": 10, "labels": {"1": "Terrible", "5": "Neutral", "10": "Amazing"}}', 'Mental Health', 'smile', '#3B82F6', 2),
('660e8400-e29b-41d4-a716-446655440003', '550e8400-e29b-41d4-a716-446655440001', 'Exercise', 'BOOLEAN', '{"true_label": "Yes", "false_label": "No"}', 'Health', 'activity', '#EF4444', 3),
('660e8400-e29b-41d4-a716-446655440004', '550e8400-e29b-41d4-a716-446655440001', 'Sleep Hours', 'DURATION', '{"unit": "hours", "decimal_places": 1}', 'Health', 'moon', '#8B5CF6', 4),
('660e8400-e29b-41d4-a716-446655440005', '550e8400-e29b-41d4-a716-446655440001', 'Water Intake', 'NUMBER', '{"unit": "glasses", "min": 0, "max": 20}', 'Health', 'droplet', '#06B6D4', 5),

-- Productivity metrics
('660e8400-e29b-41d4-a716-446655440006', '550e8400-e29b-41d4-a716-446655440001', 'Focus Level', 'SCALE', '{"min": 1, "max": 5, "labels": {"1": "Very Distracted", "3": "Normal", "5": "Deep Focus"}}', 'Productivity', 'target', '#F59E0B', 6),
('660e8400-e29b-41d4-a716-446655440007', '550e8400-e29b-41d4-a716-446655440001', 'Meditation', 'DURATION', '{"unit": "minutes"}', 'Mental Health', 'brain', '#EC4899', 7),
('660e8400-e29b-41d4-a716-446655440008', '550e8400-e29b-41d4-a716-446655440001', 'Daily Highlight', 'TEXT', '{"max_length": 500, "placeholder": "What was the highlight of your day?"}', 'Journal', 'star', '#F97316', 8);

-- Sample entries for the past week
INSERT INTO entries (id, user_id, metric_id, value, logged_at, device_id, tags, notes) VALUES
-- Weight entries
('770e8400-e29b-41d4-a716-446655440001', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440001', '75.2', NOW() - INTERVAL '7 days', 'demo-device-1', '{"morning"}', 'Weighed after morning routine'),
('770e8400-e29b-41d4-a716-446655440002', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440001', '75.0', NOW() - INTERVAL '6 days', 'demo-device-1', '{"morning"}', NULL),
('770e8400-e29b-41d4-a716-446655440003', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440001', '74.8', NOW() - INTERVAL '5 days', 'demo-device-1', '{"morning"}', NULL),

-- Mood entries
('770e8400-e29b-41d4-a716-446655440010', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440002', '7', NOW() - INTERVAL '7 days', 'demo-device-1', '{"evening"}', 'Good day overall'),
('770e8400-e29b-41d4-a716-446655440011', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440002', '8', NOW() - INTERVAL '6 days', 'demo-device-1', '{"evening"}', 'Great progress on project'),
('770e8400-e29b-41d4-a716-446655440012', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440002', '6', NOW() - INTERVAL '5 days', 'demo-device-1', '{"evening"}', 'Stressful day at work'),

-- Exercise entries
('770e8400-e29b-41d4-a716-446655440020', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440003', 'true', NOW() - INTERVAL '7 days', 'demo-device-1', '{"gym", "strength"}', '45 min strength training'),
('770e8400-e29b-41d4-a716-446655440021', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440003', 'false', NOW() - INTERVAL '6 days', 'demo-device-1', '{}', 'Rest day'),
('770e8400-e29b-41d4-a716-446655440022', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440003', 'true', NOW() - INTERVAL '5 days', 'demo-device-1', '{"cardio", "running"}', '30 min run in the park'),

-- Sleep entries
('770e8400-e29b-41d4-a716-446655440030', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440004', '7.5', NOW() - INTERVAL '7 days', 'demo-device-1', '{"good_quality"}', 'Slept well'),
('770e8400-e29b-41d4-a716-446655440031', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440004', '6.0', NOW() - INTERVAL '6 days', 'demo-device-1', '{"restless"}', 'Woke up a few times'),
('770e8400-e29b-41d4-a716-446655440032', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440004', '8.0', NOW() - INTERVAL '5 days', 'demo-device-1', '{"weekend", "good_quality"}', 'Weekend sleep-in'),

-- Daily highlights
('770e8400-e29b-41d4-a716-446655440040', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440008', '"Had a great video call with the team and we solved a complex technical challenge together."', NOW() - INTERVAL '7 days', 'demo-device-1', '{"work", "teamwork"}', NULL),
('770e8400-e29b-41d4-a716-446655440041', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440008', '"Discovered a new coffee shop downtown with amazing pastries."', NOW() - INTERVAL '6 days', 'demo-device-1', '{"food", "discovery"}', NULL),
('770e8400-e29b-41d4-a716-446655440042', '550e8400-e29b-41d4-a716-446655440001', '660e8400-e29b-41d4-a716-446655440008', '"Had a long phone call with an old friend I hadn''t spoken to in months."', NOW() - INTERVAL '5 days', 'demo-device-1', '{"friends", "connection"}', NULL);

-- Sample sync state for demo devices
INSERT INTO sync_state (user_id, device_id, last_sync_version, device_name, device_type, app_version) VALUES
('550e8400-e29b-41d4-a716-446655440001', 'demo-device-1', 1000, 'iPhone 15 Pro', 'mobile', '1.0.0'),
('550e8400-e29b-41d4-a716-446655440001', 'demo-device-2', 950, 'MacBook Pro', 'desktop', '1.0.0'),
('550e8400-e29b-41d4-a716-446655440002', 'pro-device-1', 500, 'iPad Pro', 'tablet', '1.0.0');

-- Update sequences to avoid conflicts
SELECT setval('entries_sync_version_seq', 1100);