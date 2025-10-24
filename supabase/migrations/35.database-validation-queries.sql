-- Migration: Database Structure Validation Queries
-- Description: Queries to check database structure and validate fixes
-- Date: 2025-10-21

-- ==============================================
-- 1. TABLE STRUCTURE CHECKS
-- ==============================================

-- Check notifications table structure
-- SELECT column_name, data_type, is_nullable
-- FROM information_schema.columns 
-- WHERE table_name = 'notifications' 
-- ORDER BY ordinal_position;

-- Check video_versions table structure
-- SELECT column_name, data_type, is_nullable
-- FROM information_schema.columns 
-- WHERE table_name = 'video_versions' 
-- ORDER BY ordinal_position;

-- Check video_feedback table structure
-- SELECT column_name, data_type, is_nullable
-- FROM information_schema.columns 
-- WHERE table_name = 'video_feedback' 
-- ORDER BY ordinal_position;

-- ==============================================
-- 2. RLS POLICY CHECKS
-- ==============================================

-- Check RLS policies on project_shares table
-- SELECT 
--   schemaname,
--   tablename,
--   policyname,
--   permissive,
--   roles,
--   cmd,
--   qual,
--   with_check
-- FROM pg_policies 
-- WHERE tablename = 'project_shares';

-- Check RLS policies on project_access_requests table
-- SELECT 
--   schemaname,
--   tablename,
--   policyname,
--   permissive,
--   roles,
--   cmd,
--   qual,
--   with_check
-- FROM pg_policies 
-- WHERE tablename = 'project_access_requests';

-- ==============================================
-- 3. FUNCTION CHECKS
-- ==============================================

-- Check if user_owns_project function exists
-- SELECT 
--   proname,
--   prosrc
-- FROM pg_proc 
-- WHERE proname = 'user_owns_project';

-- Check if user_has_project_access function exists
-- SELECT 
--   proname,
--   prosrc
-- FROM pg_proc 
-- WHERE proname = 'user_has_project_access';

-- Check if get_user_email function exists
-- SELECT 
--   proname,
--   prosrc
-- FROM pg_proc 
-- WHERE proname = 'get_user_email';

-- ==============================================
-- 4. DATA VALIDATION QUERIES
-- ==============================================

-- Check if there are any active share tokens
-- SELECT 
--   id,
--   share_token,
--   project_id,
--   is_active,
--   access_level,
--   created_at,
--   expires_at
-- FROM project_shares 
-- WHERE is_active = true
-- ORDER BY created_at DESC
-- LIMIT 5;

-- Test share token query structure
-- SELECT 
--   ps.*,
--   p.id,
--   p.title,
--   p.description,
--   p.status,
--   p.deadline,
--   p.created_at,
--   p.updated_at,
--   p.project_type,
--   p.creator_id,
--   p.created_by
-- FROM project_shares ps
-- INNER JOIN projects p ON ps.project_id = p.id
-- WHERE ps.share_token = 'your-test-token-here'
-- AND ps.is_active = true;

-- ==============================================
-- 5. INDEX CHECKS
-- ==============================================

-- Check if required indexes exist
-- SELECT 
--   indexname,
--   tablename,
--   indexdef
-- FROM pg_indexes 
-- WHERE tablename IN ('project_shares', 'project_chat_members', 'conversations')
-- ORDER BY tablename, indexname;

-- ==============================================
-- 6. TRIGGER CHECKS
-- ==============================================

-- Check if triggers exist
-- SELECT 
--   trigger_name, 
--   event_manipulation, 
--   event_object_table, 
--   action_statement
-- FROM information_schema.triggers 
-- WHERE event_object_table IN ('projects', 'project_access_requests')
-- ORDER BY event_object_table, trigger_name;

-- ==============================================
-- 7. TEST DATA CLEANUP
-- ==============================================

-- Clean up test data (uncomment when needed)
-- DELETE FROM project_access_requests WHERE share_token LIKE 'test-token-%';
-- DELETE FROM project_share_access_logs WHERE user_agent LIKE '%test%';

-- ==============================================
-- 8. PERFORMANCE MONITORING QUERIES
-- ==============================================

-- Check table sizes
-- SELECT 
--   schemaname,
--   tablename,
--   pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size
-- FROM pg_tables 
-- WHERE schemaname = 'public'
-- ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;

-- Check slow queries (if pg_stat_statements is enabled)
-- SELECT 
--   query,
--   calls,
--   total_time,
--   mean_time,
--   rows
-- FROM pg_stat_statements 
-- ORDER BY mean_time DESC 
-- LIMIT 10;
