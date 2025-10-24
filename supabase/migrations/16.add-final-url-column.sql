-- =====================================================
-- ADD FINAL_URL COLUMN TO VIDEO_VERSIONS - Run this in Supabase SQL Editor
-- =====================================================
-- This script adds the final_url column to video_versions table

-- STEP 1: Add final_url column if it doesn't exist
DO $$
BEGIN
  -- Add final_url column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'final_url'
  ) THEN
    ALTER TABLE public.video_versions 
    ADD COLUMN final_url TEXT;
    
    RAISE NOTICE 'Added final_url column to video_versions';
  ELSE
    RAISE NOTICE 'final_url column already exists in video_versions';
  END IF;
END $$;

-- STEP 2: Add preview_url column if it doesn't exist (for consistency)
DO $$
BEGIN
  -- Add preview_url column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'preview_url'
  ) THEN
    ALTER TABLE public.video_versions 
    ADD COLUMN preview_url TEXT;
    
    RAISE NOTICE 'Added preview_url column to video_versions';
  ELSE
    RAISE NOTICE 'preview_url column already exists in video_versions';
  END IF;
END $$;

-- STEP 3: Add file_url column if it doesn't exist (for backward compatibility)
DO $$
BEGIN
  -- Add file_url column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'file_url'
  ) THEN
    ALTER TABLE public.video_versions 
    ADD COLUMN file_url TEXT;
    
    RAISE NOTICE 'Added file_url column to video_versions';
  ELSE
    RAISE NOTICE 'file_url column already exists in video_versions';
  END IF;
END $$;

-- STEP 4: Show current video_versions structure
SELECT 
  column_name, 
  data_type, 
  is_nullable,
  column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'video_versions'
ORDER BY ordinal_position;

-- STEP 5: Test the columns exist
SELECT 
  'final_url column exists' as status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_versions' AND column_name = 'final_url'
  ) THEN 'YES' ELSE 'NO' END as final_url_exists,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_versions' AND column_name = 'preview_url'
  ) THEN 'YES' ELSE 'NO' END as preview_url_exists,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'video_versions' AND column_name = 'file_url'
  ) THEN 'YES' ELSE 'NO' END as file_url_exists;
