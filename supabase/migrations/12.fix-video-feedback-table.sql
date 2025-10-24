-- =====================================================
-- FIX VIDEO FEEDBACK TABLE - Run this in Supabase SQL Editor
-- =====================================================
-- This script ensures the video_feedback table exists with proper structure

-- STEP 1: Check if video_feedback table exists and create if missing
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback'
  ) THEN
    CREATE TABLE public.video_feedback (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      version_id UUID NOT NULL REFERENCES public.video_versions(id) ON DELETE CASCADE,
      user_id UUID NOT NULL,
      comment_text TEXT NOT NULL,
      timestamp_seconds INTEGER,
      is_resolved BOOLEAN NOT NULL DEFAULT FALSE,
      created_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW()
    );
    
    RAISE NOTICE 'Created video_feedback table';
  ELSE
    RAISE NOTICE 'video_feedback table already exists';
  END IF;
END $$;

-- STEP 2: Add missing columns if they don't exist
DO $$
BEGIN
  -- Add comment_text column if missing (some migrations use 'comment')
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback' 
    AND column_name = 'comment_text'
  ) THEN
    -- Check if 'comment' column exists and rename it
    IF EXISTS (
      SELECT 1 FROM information_schema.columns 
      WHERE table_schema = 'public' 
      AND table_name = 'video_feedback' 
      AND column_name = 'comment'
    ) THEN
      ALTER TABLE public.video_feedback RENAME COLUMN comment TO comment_text;
      RAISE NOTICE 'Renamed comment column to comment_text';
    ELSE
      ALTER TABLE public.video_feedback ADD COLUMN comment_text TEXT NOT NULL DEFAULT '';
      RAISE NOTICE 'Added comment_text column to video_feedback';
    END IF;
  END IF;

  -- Add timestamp_seconds column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback' 
    AND column_name = 'timestamp_seconds'
  ) THEN
    ALTER TABLE public.video_feedback ADD COLUMN timestamp_seconds INTEGER;
    RAISE NOTICE 'Added timestamp_seconds column to video_feedback';
  END IF;

  -- Add is_resolved column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback' 
    AND column_name = 'is_resolved'
  ) THEN
    ALTER TABLE public.video_feedback ADD COLUMN is_resolved BOOLEAN NOT NULL DEFAULT FALSE;
    RAISE NOTICE 'Added is_resolved column to video_feedback';
  END IF;

  -- Add created_at column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback' 
    AND column_name = 'created_at'
  ) THEN
    ALTER TABLE public.video_feedback ADD COLUMN created_at TIMESTAMPTZ DEFAULT NOW();
    RAISE NOTICE 'Added created_at column to video_feedback';
  END IF;

  -- Add updated_at column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback' 
    AND column_name = 'updated_at'
  ) THEN
    ALTER TABLE public.video_feedback ADD COLUMN updated_at TIMESTAMPTZ DEFAULT NOW();
    RAISE NOTICE 'Added updated_at column to video_feedback';
  END IF;
END $$;

-- STEP 3: Create indexes if they don't exist
DO $$
BEGIN
  -- Index on version_id
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_feedback' 
    AND indexname = 'idx_video_feedback_version_id'
  ) THEN
    CREATE INDEX idx_video_feedback_version_id ON public.video_feedback(version_id);
    RAISE NOTICE 'Created index on version_id';
  END IF;

  -- Index on user_id
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_feedback' 
    AND indexname = 'idx_video_feedback_user_id'
  ) THEN
    CREATE INDEX idx_video_feedback_user_id ON public.video_feedback(user_id);
    RAISE NOTICE 'Created index on user_id';
  END IF;

  -- Index on timestamp_seconds
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_feedback' 
    AND indexname = 'idx_video_feedback_timestamp'
  ) THEN
    CREATE INDEX idx_video_feedback_timestamp ON public.video_feedback(timestamp_seconds);
    RAISE NOTICE 'Created index on timestamp_seconds';
  END IF;
END $$;

-- STEP 4: Enable RLS and create policies
ALTER TABLE public.video_feedback ENABLE ROW LEVEL SECURITY;

-- Drop existing policies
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
  END LOOP;
END $$;

-- Create comprehensive policies for video_feedback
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

CREATE POLICY "Users can update their own feedback"
  ON public.video_feedback FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can delete their own feedback"
  ON public.video_feedback FOR DELETE
  TO authenticated
  USING (user_id = auth.uid());

-- STEP 5: Create trigger for updated_at
DO $$
BEGIN
  -- Drop existing trigger if it exists
  DROP TRIGGER IF EXISTS trg_video_feedback_updated_at ON public.video_feedback;
  
  -- Create the trigger
  CREATE TRIGGER trg_video_feedback_updated_at
    BEFORE UPDATE ON public.video_feedback
    FOR EACH ROW
    EXECUTE FUNCTION public.update_updated_at_column();
    
  RAISE NOTICE 'Created updated_at trigger for video_feedback';
END $$;

-- STEP 6: Test the table structure
SELECT 
  'Video feedback table fix completed!' as status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'video_feedback'
  ) THEN 'video_feedback table exists' ELSE 'video_feedback table missing' END as table_status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_feedback' AND column_name = 'comment_text'
  ) THEN 'comment_text column exists' ELSE 'comment_text column missing' END as comment_text_status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_feedback' AND column_name = 'timestamp_seconds'
  ) THEN 'timestamp_seconds column exists' ELSE 'timestamp_seconds column missing' END as timestamp_status;

-- Show final table structure
SELECT 
  column_name, 
  data_type, 
  is_nullable,
  column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'video_feedback'
ORDER BY ordinal_position;
