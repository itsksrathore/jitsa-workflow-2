-- =====================================================
-- CREATE CONVERSATIONS FOR EXISTING PROJECTS
-- =====================================================
-- This ensures every project has a conversation for chat

-- STEP 1: Create conversations for projects that don't have them
INSERT INTO public.conversations (project_id)
SELECT p.id
FROM public.projects p
WHERE NOT EXISTS (
  SELECT 1 FROM public.conversations c 
  WHERE c.project_id = p.id
);

-- STEP 2: Show summary
SELECT 
  'Conversations created:' as info,
  COUNT(*) as total_conversations
FROM public.conversations;

-- STEP 3: Show projects without conversations (should be 0)
SELECT 
  'Projects without conversations:' as info,
  COUNT(*) as count
FROM public.projects p
WHERE NOT EXISTS (
  SELECT 1 FROM public.conversations c 
  WHERE c.project_id = p.id
);

-- =====================================================
-- FIX MESSAGES TABLE FOREIGN KEY RELATIONSHIPS
-- =====================================================
-- This fixes the foreign key relationship issues

-- STEP 1: Check current messages table structure
SELECT 
  'Current messages table columns:' as info,
  column_name,
  data_type,
  is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'messages'
ORDER BY ordinal_position;

-- STEP 2: Check foreign key constraints
SELECT 
  'Foreign key constraints:' as info,
  tc.constraint_name,
  tc.table_name,
  kcu.column_name,
  ccu.table_name AS foreign_table_name,
  ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
  ON tc.constraint_name = kcu.constraint_name
  AND tc.table_schema = kcu.table_schema
JOIN information_schema.constraint_column_usage AS ccu
  ON ccu.constraint_name = tc.constraint_name
  AND ccu.table_schema = tc.table_schema
WHERE tc.constraint_type = 'FOREIGN KEY'
AND tc.table_name = 'messages';

-- STEP 3: Drop existing foreign key if it exists
DO $$
BEGIN
  -- Drop the existing foreign key constraint
  IF EXISTS (
    SELECT 1 FROM information_schema.table_constraints 
    WHERE constraint_name = 'messages_sender_id_fkey'
    AND table_name = 'messages'
  ) THEN
    ALTER TABLE public.messages DROP CONSTRAINT messages_sender_id_fkey;
    RAISE NOTICE 'Dropped existing messages_sender_id_fkey constraint';
  END IF;
END $$;

-- STEP 4: Add new foreign key constraint to profiles table
ALTER TABLE public.messages 
ADD CONSTRAINT messages_sender_id_fkey 
FOREIGN KEY (sender_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

-- STEP 5: Verify the fix
SELECT 
  'Fixed foreign key constraints:' as info,
  tc.constraint_name,
  tc.table_name,
  kcu.column_name,
  ccu.table_name AS foreign_table_name,
  ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
  ON tc.constraint_name = kcu.constraint_name
  AND tc.table_schema = kcu.table_schema
JOIN information_schema.constraint_column_usage AS ccu
  ON ccu.constraint_name = tc.constraint_name
  AND ccu.table_schema = tc.table_schema
WHERE tc.constraint_type = 'FOREIGN KEY'
AND tc.table_name = 'messages';

-- =====================================================
-- CREATE CONVERSATIONS FOR EXISTING PROJECTS
-- =====================================================
-- This ensures every project has a conversation for chat

-- STEP 1: Create conversations for projects that don't have them
INSERT INTO public.conversations (project_id)
SELECT p.id
FROM public.projects p
WHERE NOT EXISTS (
  SELECT 1 FROM public.conversations c 
  WHERE c.project_id = p.id
);

-- STEP 2: Show summary
SELECT 
  'Conversations created:' as info,
  COUNT(*) as total_conversations
FROM public.conversations;

-- STEP 3: Show projects without conversations (should be 0)
SELECT 
  'Projects without conversations:' as info,
  COUNT(*) as count
FROM public.projects p
WHERE NOT EXISTS (
  SELECT 1 FROM public.conversations c 
  WHERE c.project_id = p.id
);
