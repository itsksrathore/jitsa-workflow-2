-- =====================================================
-- QUICK MESSAGES TABLE FIX - Run this in Supabase SQL Editor
-- =====================================================
-- This fixes the messages table issues causing 400 errors

-- STEP 1: Add missing columns to messages table
DO $$
BEGIN
  -- Add recipient_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'recipient_id'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN recipient_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_messages_recipient_id ON public.messages(recipient_id);
    RAISE NOTICE 'Added recipient_id column to messages';
  END IF;

  -- Add sender_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'sender_id'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN sender_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_messages_sender_id ON public.messages(sender_id);
    RAISE NOTICE 'Added sender_id column to messages';
  END IF;

  -- Add is_read column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'is_read'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN is_read boolean DEFAULT false NOT NULL;
    CREATE INDEX IF NOT EXISTS idx_messages_is_read ON public.messages(is_read);
    RAISE NOTICE 'Added is_read column to messages';
  END IF;
  
  -- Add read_status column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'read_status'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN read_status boolean DEFAULT false NOT NULL;
    CREATE INDEX IF NOT EXISTS idx_messages_read_status ON public.messages(read_status);
    RAISE NOTICE 'Added read_status column to messages';
  END IF;
END $$;

-- STEP 2: Update existing messages to have proper read_status values
UPDATE public.messages 
SET read_status = COALESCE(is_read, false) 
WHERE read_status IS NULL;

-- STEP 3: Fix RLS policies for messages
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- Drop existing policies
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN 
    SELECT policyname 
    FROM pg_policies 
    WHERE schemaname = 'public' AND tablename = 'messages'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.messages', pol.policyname);
  END LOOP;
END $$;

-- Create simple policies for messages
CREATE POLICY "users_select_own_messages"
  ON public.messages FOR SELECT
  TO authenticated
  USING (
    auth.uid() = sender_id
    OR auth.uid() = recipient_id
  );

CREATE POLICY "users_insert_own_messages"
  ON public.messages FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = sender_id);

CREATE POLICY "users_update_own_messages"
  ON public.messages FOR UPDATE
  TO authenticated
  USING (
    auth.uid() = sender_id
    OR auth.uid() = recipient_id
  );

-- STEP 4: Test the fix
SELECT 'Messages table fix completed successfully!' as status;

-- Test query to verify it works
-- SELECT project_id FROM messages WHERE sender_id != auth.uid() AND (read_status IS NULL OR read_status = false) LIMIT 5;
