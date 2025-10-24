-- =====================================================
-- FIX VIDEO VERSIONS TABLE - Run this in Supabase SQL Editor
-- =====================================================
-- This script ensures the video_versions table has all required columns

-- STEP 1: Check if video_versions table exists and create if missing
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions'
  ) THEN
    CREATE TABLE public.video_versions (
      id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
      project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE,
      preview_url TEXT NOT NULL,
      version_number INTEGER NOT NULL DEFAULT 1,
      approval_status TEXT DEFAULT 'pending',
      created_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW()
    );
    
    RAISE NOTICE 'Created video_versions table';
  ELSE
    RAISE NOTICE 'video_versions table already exists';
  END IF;
END $$;

-- STEP 2: Add missing columns if they don't exist
DO $$
BEGIN
  -- Add preview_url column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'preview_url'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN preview_url TEXT;
    RAISE NOTICE 'Added preview_url column to video_versions';
  END IF;

  -- Add version_number column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'version_number'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN version_number INTEGER DEFAULT 1;
    RAISE NOTICE 'Added version_number column to video_versions';
  END IF;

  -- Add approval_status column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'approval_status'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN approval_status TEXT DEFAULT 'pending';
    RAISE NOTICE 'Added approval_status column to video_versions';
  END IF;

  -- Add project_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'project_id'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE;
    RAISE NOTICE 'Added project_id column to video_versions';
  END IF;

  -- Add created_at column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'created_at'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN created_at TIMESTAMPTZ DEFAULT NOW();
    RAISE NOTICE 'Added created_at column to video_versions';
  END IF;

  -- Add updated_at column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'updated_at'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN updated_at TIMESTAMPTZ DEFAULT NOW();
    RAISE NOTICE 'Added updated_at column to video_versions';
  END IF;
END $$;

-- STEP 3: Create indexes for performance
DO $$
BEGIN
  CREATE INDEX IF NOT EXISTS idx_video_versions_project_id ON public.video_versions(project_id);
  CREATE INDEX IF NOT EXISTS idx_video_versions_version_number ON public.video_versions(version_number);
  CREATE INDEX IF NOT EXISTS idx_video_versions_approval_status ON public.video_versions(approval_status);
  CREATE INDEX IF NOT EXISTS idx_video_versions_created_at ON public.video_versions(created_at);
  
  RAISE NOTICE 'Created indexes for video_versions table';
END $$;

-- STEP 4: Enable RLS (Row Level Security)
ALTER TABLE public.video_versions ENABLE ROW LEVEL SECURITY;

-- STEP 5: Create RLS policies
DO $$
DECLARE
  pol RECORD;
BEGIN
  -- Drop existing policies
  FOR pol IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'video_versions'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.video_versions', pol.policyname);
  END LOOP;

  -- Create policies for video_versions
  CREATE POLICY "users_select_video_versions"
    ON public.video_versions FOR SELECT
    TO authenticated
    USING (
      EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.id = video_versions.project_id
        AND (
          p.creator_id = auth.uid()
          OR p.editor_id = auth.uid()
          OR p.client_id = auth.uid()
        )
      )
    );

  CREATE POLICY "users_insert_video_versions"
    ON public.video_versions FOR INSERT
    TO authenticated
    WITH CHECK (
      EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.id = video_versions.project_id
        AND (
          p.creator_id = auth.uid()
          OR p.editor_id = auth.uid()
        )
      )
    );

  CREATE POLICY "users_update_video_versions"
    ON public.video_versions FOR UPDATE
    TO authenticated
    USING (
      EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.id = video_versions.project_id
        AND (
          p.creator_id = auth.uid()
          OR p.editor_id = auth.uid()
        )
      )
    );

  CREATE POLICY "users_delete_video_versions"
    ON public.video_versions FOR DELETE
    TO authenticated
    USING (
      EXISTS (
        SELECT 1 FROM public.projects p
        WHERE p.id = video_versions.project_id
        AND (
          p.creator_id = auth.uid()
          OR p.editor_id = auth.uid()
        )
      )
    );

  RAISE NOTICE 'Created RLS policies for video_versions table';
END $$;

-- STEP 6: Test the table structure
SELECT 'Video versions table fix completed successfully!' as status;

-- Show the table structure
SELECT 
  column_name,
  data_type,
  is_nullable,
  column_default
FROM information_schema.columns
WHERE table_schema = 'public' 
AND table_name = 'video_versions'
ORDER BY ordinal_position;
