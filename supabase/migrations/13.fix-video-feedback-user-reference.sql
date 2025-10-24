-- =====================================================
-- FIX VIDEO FEEDBACK USER REFERENCE - Run this in Supabase SQL Editor
-- =====================================================
-- This script fixes the user_id foreign key reference in video_feedback table

-- STEP 1: Check current foreign key constraints
SELECT 
  tc.constraint_name, 
  tc.table_name, 
  kcu.column_name, 
  ccu.table_name AS foreign_table_name,
  ccu.column_name AS foreign_column_name 
FROM 
  information_schema.table_constraints AS tc 
  JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
    AND tc.table_schema = kcu.table_schema
  JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
    AND ccu.table_schema = tc.table_schema
WHERE tc.constraint_type = 'FOREIGN KEY' 
  AND tc.table_name = 'video_feedback';

-- STEP 2: Drop existing foreign key constraint on user_id if it exists
DO $$
DECLARE
  constraint_record RECORD;
BEGIN
  FOR constraint_record IN
    SELECT constraint_name
    FROM information_schema.table_constraints
    WHERE table_schema = 'public'
    AND table_name = 'video_feedback'
    AND constraint_type = 'FOREIGN KEY'
    AND constraint_name LIKE '%user_id%'
  LOOP
    EXECUTE format('ALTER TABLE public.video_feedback DROP CONSTRAINT IF EXISTS %I', constraint_record.constraint_name);
    RAISE NOTICE 'Dropped constraint: %', constraint_record.constraint_name;
  END LOOP;
END $$;

-- STEP 3: Add proper foreign key constraint to profiles table
DO $$
BEGIN
  -- Check if profiles table exists
  IF EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'profiles'
  ) THEN
    -- Add foreign key constraint to profiles table
    ALTER TABLE public.video_feedback 
    ADD CONSTRAINT fk_video_feedback_user_id 
    FOREIGN KEY (user_id) 
    REFERENCES public.profiles(id) 
    ON DELETE CASCADE;
    
    RAISE NOTICE 'Added foreign key constraint to profiles table';
  ELSE
    RAISE NOTICE 'Profiles table does not exist, skipping foreign key constraint';
  END IF;
END $$;

-- STEP 4: Update any existing feedback records to use profiles.id instead of auth.users.id
DO $$
BEGIN
  -- Check if we have any feedback records with user_id that don't exist in profiles
  IF EXISTS (
    SELECT 1 FROM public.video_feedback vf
    WHERE NOT EXISTS (
      SELECT 1 FROM public.profiles p 
      WHERE p.id = vf.user_id
    )
  ) THEN
    RAISE NOTICE 'Found feedback records with user_id not in profiles table';
    
    -- Try to match auth.users.id to profiles.id
    UPDATE public.video_feedback 
    SET user_id = p.id
    FROM public.profiles p
    JOIN auth.users u ON u.id = p.id
    WHERE video_feedback.user_id = u.id
    AND NOT EXISTS (
      SELECT 1 FROM public.profiles p2 
      WHERE p2.id = video_feedback.user_id
    );
    
    RAISE NOTICE 'Updated feedback records to use profiles.id';
  ELSE
    RAISE NOTICE 'All feedback records already have valid profiles.id references';
  END IF;
END $$;

-- STEP 5: Test the relationship
SELECT 
  'Video feedback user reference fix completed!' as status,
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.table_constraints
    WHERE table_schema = 'public' 
    AND table_name = 'video_feedback'
    AND constraint_name = 'fk_video_feedback_user_id'
  ) THEN 'Foreign key constraint exists' ELSE 'Foreign key constraint missing' END as constraint_status,
  CASE WHEN EXISTS (
    SELECT 1 FROM public.video_feedback vf
    JOIN public.profiles p ON p.id = vf.user_id
    LIMIT 1
  ) THEN 'User references are valid' ELSE 'User references need fixing' END as reference_status;

-- STEP 6: Show sample feedback with user information
SELECT 
  vf.id,
  vf.comment_text,
  vf.timestamp_seconds,
  vf.created_at,
  p.full_name as user_name,
  p.email as user_email,
  p.user_category
FROM public.video_feedback vf
LEFT JOIN public.profiles p ON p.id = vf.user_id
ORDER BY vf.created_at DESC
LIMIT 5;
