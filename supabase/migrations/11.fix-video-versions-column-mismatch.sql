-- =====================================================
-- FIX VIDEO VERSIONS COLUMN MISMATCH
-- =====================================================
-- This script fixes the column mismatch between video_url and preview_url

-- STEP 1: Check current table structure
SELECT 
  column_name, 
  data_type, 
  is_nullable,
  column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'video_versions'
ORDER BY ordinal_position;

-- STEP 2: Handle video_url vs preview_url mismatch
DO $$
BEGIN
  -- If video_url exists but preview_url doesn't, rename video_url to preview_url
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'video_url'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'preview_url'
  ) THEN
    ALTER TABLE public.video_versions RENAME COLUMN video_url TO preview_url;
    RAISE NOTICE 'Renamed video_url column to preview_url';
  END IF;

  -- If both exist, drop video_url and keep preview_url
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'video_url'
  ) AND EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'preview_url'
  ) THEN
    ALTER TABLE public.video_versions DROP COLUMN video_url;
    RAISE NOTICE 'Dropped duplicate video_url column, keeping preview_url';
  END IF;

  -- If neither exists, create preview_url
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'preview_url'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN preview_url TEXT;
    RAISE NOTICE 'Added preview_url column to video_versions';
  END IF;
END $$;

-- STEP 3: Ensure preview_url is NOT NULL with default value
DO $$
BEGIN
  -- Update any NULL values with a default
  UPDATE public.video_versions 
  SET preview_url = 'https://example.com/default_preview.mp4' 
  WHERE preview_url IS NULL;

  -- Make the column NOT NULL
  ALTER TABLE public.video_versions ALTER COLUMN preview_url SET NOT NULL;
  RAISE NOTICE 'Set preview_url as NOT NULL';
END $$;

-- STEP 4: Ensure other required columns exist
DO $$
BEGIN
  -- Add version_number if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'version_number'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN version_number INTEGER;
    -- Set default version numbers for existing rows
    WITH numbered_versions AS (
      SELECT id, ROW_NUMBER() OVER (PARTITION BY project_id ORDER BY created_at) as rn
      FROM public.video_versions
      WHERE version_number IS NULL
    )
    UPDATE public.video_versions vv
    SET version_number = nv.rn
    FROM numbered_versions nv
    WHERE vv.id = nv.id;
    
    ALTER TABLE public.video_versions ALTER COLUMN version_number SET NOT NULL;
    RAISE NOTICE 'Added version_number column to video_versions';
  END IF;

  -- Add approval_status if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'approval_status'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN approval_status TEXT DEFAULT 'pending';
    UPDATE public.video_versions SET approval_status = 'pending' WHERE approval_status IS NULL;
    ALTER TABLE public.video_versions ALTER COLUMN approval_status SET NOT NULL;
    RAISE NOTICE 'Added approval_status column to video_versions';
  END IF;

  -- Add created_at if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'created_at'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN created_at TIMESTAMPTZ DEFAULT NOW();
    UPDATE public.video_versions SET created_at = NOW() WHERE created_at IS NULL;
    ALTER TABLE public.video_versions ALTER COLUMN created_at SET NOT NULL;
    RAISE NOTICE 'Added created_at column to video_versions';
  END IF;

  -- Add updated_at if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'updated_at'
  ) THEN
    ALTER TABLE public.video_versions ADD COLUMN updated_at TIMESTAMPTZ DEFAULT NOW();
    UPDATE public.video_versions SET updated_at = NOW() WHERE updated_at IS NULL;
    ALTER TABLE public.video_versions ALTER COLUMN updated_at SET NOT NULL;
    RAISE NOTICE 'Added updated_at column to video_versions';
  END IF;
END $$;

-- STEP 5: Create indexes if they don't exist
DO $$
BEGIN
  -- Index on project_id
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_versions' 
    AND indexname = 'idx_video_versions_project_id'
  ) THEN
    CREATE INDEX idx_video_versions_project_id ON public.video_versions(project_id);
    RAISE NOTICE 'Created index on project_id';
  END IF;

  -- Unique index on project_id + version_number
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'video_versions' 
    AND indexname = 'idx_video_versions_project_version'
  ) THEN
    CREATE UNIQUE INDEX idx_video_versions_project_version ON public.video_versions(project_id, version_number);
    RAISE NOTICE 'Created unique index on project_id + version_number';
  END IF;
END $$;

-- STEP 6: Enable RLS and create policies
ALTER TABLE public.video_versions ENABLE ROW LEVEL SECURITY;

-- Drop existing policies
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'video_versions'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.video_versions', pol.policyname);
  END LOOP;
END $$;

-- Create new policies
CREATE POLICY "users_select_video_versions"
  ON public.video_versions FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p 
      WHERE p.id = video_versions.project_id 
      AND p.creator_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.project_shares ps 
      WHERE ps.project_id = video_versions.project_id 
      AND ps.shared_with_user_id = auth.uid()
    )
  );

CREATE POLICY "users_insert_video_versions"
  ON public.video_versions FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.projects p 
      WHERE p.id = video_versions.project_id 
      AND p.creator_id = auth.uid()
    )
  );

CREATE POLICY "users_update_video_versions"
  ON public.video_versions FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p 
      WHERE p.id = video_versions.project_id 
      AND p.creator_id = auth.uid()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.projects p 
      WHERE p.id = video_versions.project_id 
      AND p.creator_id = auth.uid()
    )
  );

CREATE POLICY "users_delete_video_versions"
  ON public.video_versions FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p 
      WHERE p.id = video_versions.project_id 
      AND p.creator_id = auth.uid()
    )
  );

-- STEP 7: Final verification
SELECT 
  'Video versions table fix completed!' as status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'video_versions'
  ) THEN 'video_versions table exists' ELSE 'video_versions table missing' END as table_status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_versions' AND column_name = 'preview_url'
  ) THEN 'preview_url column exists' ELSE 'preview_url column missing' END as preview_url_status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_versions' AND column_name = 'version_number'
  ) THEN 'version_number column exists' ELSE 'version_number column missing' END as version_number_status;

-- Show final table structure
SELECT 
  column_name, 
  data_type, 
  is_nullable,
  column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'video_versions'
ORDER BY ordinal_position;
