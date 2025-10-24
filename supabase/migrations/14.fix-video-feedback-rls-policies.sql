-- =====================================================
-- FIX VIDEO FEEDBACK RLS POLICIES - Run this in Supabase SQL Editor
-- =====================================================
-- This script fixes RLS policies for video_feedback table

-- STEP 1: Check current RLS policies
SELECT 
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename = 'video_feedback'
ORDER BY policyname;

-- STEP 2: Drop all existing policies
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'video_feedback'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.video_feedback', pol.policyname);
    RAISE NOTICE 'Dropped policy: %', pol.policyname;
  END LOOP;
END $$;

-- STEP 3: Create comprehensive RLS policies

-- Policy 1: Users can view feedback for their projects
CREATE POLICY "Users can view feedback for their projects"
  ON public.video_feedback FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.video_versions vv
      JOIN public.projects p ON p.id = vv.project_id
      WHERE vv.id = video_feedback.version_id
      AND (
        p.creator_id = auth.uid() 
        OR p.editor_id = auth.uid() 
        OR p.client_id = auth.uid()
        OR EXISTS (
          SELECT 1 FROM public.project_shares ps 
          WHERE ps.project_id = p.id 
          AND ps.shared_with_user_id = auth.uid()
        )
      )
    )
  );

-- Policy 2: Users can add feedback for their projects
CREATE POLICY "Users can add feedback for their projects"
  ON public.video_feedback FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid() AND
    EXISTS (
      SELECT 1 FROM public.video_versions vv
      JOIN public.projects p ON p.id = vv.project_id
      WHERE vv.id = video_feedback.version_id
      AND (
        p.creator_id = auth.uid() 
        OR p.editor_id = auth.uid() 
        OR p.client_id = auth.uid()
        OR EXISTS (
          SELECT 1 FROM public.project_shares ps 
          WHERE ps.project_id = p.id 
          AND ps.shared_with_user_id = auth.uid()
          AND ps.access_level IN ('edit', 'comment')
        )
      )
    )
  );

-- Policy 3: Users can update their own feedback
CREATE POLICY "Users can update their own feedback"
  ON public.video_feedback FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Policy 4: Users can delete their own feedback
CREATE POLICY "Users can delete their own feedback"
  ON public.video_feedback FOR DELETE
  TO authenticated
  USING (user_id = auth.uid());

-- STEP 4: Test the policies
DO $$
DECLARE
  test_user_id UUID;
  test_version_id UUID;
  test_project_id UUID;
BEGIN
  -- Get a test user (first authenticated user)
  SELECT id INTO test_user_id FROM auth.users LIMIT 1;
  
  IF test_user_id IS NOT NULL THEN
    -- Get a test project for this user
    SELECT id INTO test_project_id FROM public.projects WHERE creator_id = test_user_id LIMIT 1;
    
    IF test_project_id IS NOT NULL THEN
      -- Get a test version for this project
      SELECT id INTO test_version_id FROM public.video_versions WHERE project_id = test_project_id LIMIT 1;
      
      IF test_version_id IS NOT NULL THEN
        RAISE NOTICE 'Test setup: user_id=%, project_id=%, version_id=%', test_user_id, test_project_id, test_version_id;
      ELSE
        RAISE NOTICE 'No video versions found for project %', test_project_id;
      END IF;
    ELSE
      RAISE NOTICE 'No projects found for user %', test_user_id;
    END IF;
  ELSE
    RAISE NOTICE 'No authenticated users found';
  END IF;
END $$;

-- STEP 5: Show final policy status
SELECT 
  'Video feedback RLS policies fix completed!' as status,
  COUNT(*) as policy_count
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename = 'video_feedback';

-- Show all policies
SELECT 
  policyname,
  permissive,
  roles,
  cmd,
  CASE 
    WHEN qual IS NOT NULL THEN 'Has USING clause'
    ELSE 'No USING clause'
  END as using_clause,
  CASE 
    WHEN with_check IS NOT NULL THEN 'Has WITH CHECK clause'
    ELSE 'No WITH CHECK clause'
  END as with_check_clause
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename = 'video_feedback'
ORDER BY policyname;
