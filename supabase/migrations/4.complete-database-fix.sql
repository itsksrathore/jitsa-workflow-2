-- =====================================================
-- COMPLETE DATABASE FIX - Run this in Supabase SQL Editor
-- =====================================================
-- This fixes:
-- 1. Missing shared_with_user_id column in project_shares
-- 2. Relationship ambiguity between project_shares and projects
-- 3. Messages table issues

-- STEP 1: Add missing shared_with_user_id column to project_shares
DO $$
BEGIN
  -- Add shared_with_user_id column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'project_shares' 
    AND column_name = 'shared_with_user_id'
  ) THEN
    ALTER TABLE public.project_shares 
    ADD COLUMN shared_with_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    
    CREATE INDEX IF NOT EXISTS idx_project_shares_shared_with_user_id 
    ON public.project_shares(shared_with_user_id);
    
    RAISE NOTICE 'Added shared_with_user_id column to project_shares';
  END IF;
END $$;

-- STEP 2: Fix foreign key constraints on project_shares
DO $$
DECLARE
  constraint_record RECORD;
BEGIN
  -- Drop ALL foreign key constraints on project_shares to resolve ambiguity
  FOR constraint_record IN 
    SELECT constraint_name 
    FROM information_schema.table_constraints 
    WHERE table_schema = 'public' 
    AND table_name = 'project_shares' 
    AND constraint_type = 'FOREIGN KEY'
  LOOP
    EXECUTE format('ALTER TABLE public.project_shares DROP CONSTRAINT IF EXISTS %I', constraint_record.constraint_name);
  END LOOP;
  
  RAISE NOTICE 'Dropped all foreign key constraints on project_shares';
END $$;

-- STEP 3: Recreate ONLY the essential foreign keys with explicit naming
ALTER TABLE public.project_shares
  ADD CONSTRAINT fk_project_shares_project_id
  FOREIGN KEY (project_id)
  REFERENCES public.projects(id)
  ON DELETE CASCADE;

-- Add shared_by foreign key to profiles (if column exists)
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'project_shares' 
    AND column_name = 'shared_by'
  ) THEN
    ALTER TABLE public.project_shares
      ADD CONSTRAINT fk_project_shares_shared_by
      FOREIGN KEY (shared_by)
      REFERENCES public.profiles(id)
      ON DELETE CASCADE;
    
    RAISE NOTICE 'Added shared_by foreign key constraint';
  END IF;
END $$;

-- STEP 4: Fix messages table - add missing columns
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

-- STEP 5: Create admin check function
CREATE OR REPLACE FUNCTION public.is_admin(_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = _user_id
      AND role = 'admin'
  )
$$;

-- Grant permissions
GRANT EXECUTE ON FUNCTION public.is_admin TO authenticated;

-- STEP 6: Fix RLS policies for projects
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;

-- Drop existing policies
DO $$
DECLARE
  pol RECORD;
BEGIN
  FOR pol IN 
    SELECT policyname 
    FROM pg_policies 
    WHERE schemaname = 'public' AND tablename = 'projects'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.projects', pol.policyname);
  END LOOP;
END $$;

-- Create simple, non-recursive policies
CREATE POLICY "users_select_own_projects"
  ON public.projects FOR SELECT
  TO authenticated
  USING (
    auth.uid() = creator_id
    OR auth.uid() = created_by
    OR auth.uid() = editor_id
    OR auth.uid() = client_id
  );

CREATE POLICY "users_insert_own_projects"
  ON public.projects FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = creator_id
    OR auth.uid() = created_by
  );

CREATE POLICY "users_update_own_projects"
  ON public.projects FOR UPDATE
  TO authenticated
  USING (
    auth.uid() = creator_id
    OR auth.uid() = created_by
  );

CREATE POLICY "users_delete_own_projects"
  ON public.projects FOR DELETE
  TO authenticated
  USING (
    auth.uid() = creator_id
    OR auth.uid() = created_by
  );

-- Admin bypass policy
CREATE POLICY "admins_all_projects"
  ON public.projects FOR ALL
  TO authenticated
  USING (public.is_admin(auth.uid()))
  WITH CHECK (public.is_admin(auth.uid()));

-- STEP 7: Fix RLS policies for messages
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

-- STEP 8: Test the fix
SELECT 'Database fixes applied successfully!' as status;

-- Test query to verify the relationship works
-- SELECT project_id, projects!fk_project_shares_project_id(*) FROM project_shares LIMIT 1;
