-- =====================================================
-- ADD REPLY SUPPORT TO VIDEO FEEDBACK - Run this in Supabase SQL Editor
-- =====================================================
-- This script adds parent_id column and proper reply functionality

-- STEP 1: Add parent_id column for replies
DO $$
BEGIN
  -- Add parent_id column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback' 
    AND column_name = 'parent_id'
  ) THEN
    ALTER TABLE public.video_feedback 
    ADD COLUMN parent_id UUID REFERENCES public.video_feedback(id) ON DELETE CASCADE;
    
    RAISE NOTICE 'Added parent_id column to video_feedback';
  ELSE
    RAISE NOTICE 'parent_id column already exists in video_feedback';
  END IF;
END $$;

-- STEP 2: Create indexes for better performance
DO $$
BEGIN
  -- Index for parent_id lookups
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_feedback' 
    AND indexname = 'idx_video_feedback_parent_id'
  ) THEN
    CREATE INDEX idx_video_feedback_parent_id ON public.video_feedback(parent_id);
    RAISE NOTICE 'Created index on parent_id';
  END IF;

  -- Index for version_id + parent_id combination (for fetching top-level comments)
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_feedback' 
    AND indexname = 'idx_video_feedback_version_parent'
  ) THEN
    CREATE INDEX idx_video_feedback_version_parent ON public.video_feedback(version_id, parent_id);
    RAISE NOTICE 'Created index on version_id + parent_id';
  END IF;
END $$;

-- STEP 3: Update RLS policies to handle replies
DO $$
DECLARE
  pol RECORD;
BEGIN
  -- Drop existing policies
  FOR pol IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'video_feedback'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.video_feedback', pol.policyname);
  END LOOP;
END $$;

-- Create comprehensive policies including reply support
CREATE POLICY "Users can view feedback and replies for their projects"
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

CREATE POLICY "Users can add feedback and replies for their projects"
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

CREATE POLICY "Users can update their own feedback and replies"
  ON public.video_feedback FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can delete their own feedback and replies"
  ON public.video_feedback FOR DELETE
  TO authenticated
  USING (user_id = auth.uid());

-- STEP 4: Test the reply structure
SELECT 
  'Reply support added successfully!' as status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_feedback' AND column_name = 'parent_id'
  ) THEN 'parent_id column exists' ELSE 'parent_id column missing' END as parent_id_status,
  CASE WHEN EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' AND tablename = 'video_feedback' AND indexname = 'idx_video_feedback_parent_id'
  ) THEN 'parent_id index exists' ELSE 'parent_id index missing' END as index_status;

-- STEP 5: Show current feedback structure
SELECT 
  column_name, 
  data_type, 
  is_nullable,
  column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'video_feedback'
ORDER BY ordinal_position;
