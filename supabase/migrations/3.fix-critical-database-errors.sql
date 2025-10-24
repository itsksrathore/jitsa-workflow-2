-- =====================================================
-- COMPLETE DATABASE FIX - All Critical Errors
-- =====================================================
-- This fixes:
-- 1. Infinite recursion in projects RLS
-- 2. Missing columns in payments and messages
-- 3. Foreign key ambiguity in project_shares
-- 4. Messages RLS issues
-- =====================================================

-- =====================================================
-- STEP 1: DISABLE RLS TEMPORARILY
-- =====================================================
ALTER TABLE IF EXISTS public.projects DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.messages DISABLE ROW LEVEL SECURITY;

-- =====================================================
-- STEP 2: DROP ALL EXISTING POLICIES
-- =====================================================
DO $$
DECLARE
  pol RECORD;
BEGIN
  -- Drop all policies on projects table
  FOR pol IN 
    SELECT policyname 
    FROM pg_policies 
    WHERE schemaname = 'public' AND tablename = 'projects'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.projects', pol.policyname);
  END LOOP;
  
  -- Drop all policies on messages table
  FOR pol IN 
    SELECT policyname 
    FROM pg_policies 
    WHERE schemaname = 'public' AND tablename = 'messages'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.messages', pol.policyname);
  END LOOP;
END $$;

-- =====================================================
-- STEP 3: CREATE HELPER FUNCTIONS
-- =====================================================

-- Create admin check function (SECURITY DEFINER to avoid recursion)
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

-- =====================================================
-- STEP 4: ADD MISSING COLUMNS TO TABLES
-- =====================================================

-- Add missing columns to payments table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'payments' 
    AND column_name = 'payer_id'
  ) THEN
    ALTER TABLE public.payments ADD COLUMN payer_id uuid REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_payments_payer_id ON public.payments(payer_id);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'payments' 
    AND column_name = 'recipient_id'
  ) THEN
    ALTER TABLE public.payments ADD COLUMN recipient_id uuid REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_payments_recipient_id ON public.payments(recipient_id);
  END IF;
END $$;

-- Add missing columns to messages table
DO $$
BEGIN
  -- Add recipient_id column (CRITICAL - used in RLS policies)
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'recipient_id'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN recipient_id uuid REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_messages_recipient_id ON public.messages(recipient_id);
  END IF;

  -- Add sender_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'sender_id'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN sender_id uuid REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_messages_sender_id ON public.messages(sender_id);
  END IF;

  -- Add is_read column (primary one used in queries)
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'is_read'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN is_read boolean DEFAULT false NOT NULL;
    CREATE INDEX IF NOT EXISTS idx_messages_is_read ON public.messages(is_read);
    CREATE INDEX IF NOT EXISTS idx_messages_is_read_sender ON public.messages(is_read, sender_id);
  END IF;
  
  -- Add read_status for compatibility
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'read_status'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN read_status boolean DEFAULT false NOT NULL;
    CREATE INDEX IF NOT EXISTS idx_messages_read_status ON public.messages(read_status);
  END IF;
END $$;

-- =====================================================
-- STEP 5: FIX PROJECT_SHARES FOREIGN KEYS - RESOLVE AMBIGUITY
-- =====================================================
DO $$
DECLARE
  constraint_record RECORD;
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'project_shares'
  ) THEN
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
    
    -- Recreate ONLY the essential foreign key with explicit naming
    -- This ensures only ONE relationship exists between project_shares and projects
    ALTER TABLE public.project_shares
      ADD CONSTRAINT fk_project_shares_project_id
      FOREIGN KEY (project_id)
      REFERENCES public.projects(id)
      ON DELETE CASCADE;
      
    -- Add shared_by foreign key to profiles (not auth.users to avoid conflicts)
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
    END IF;
  END IF;
END $$;

-- =====================================================
-- STEP 6: CREATE SIMPLE, NON-RECURSIVE RLS POLICIES
-- =====================================================

-- Re-enable RLS on projects
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;

-- Create SIMPLE policies (no subqueries, no recursion)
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

-- =====================================================
-- STEP 7: CREATE SIMPLE MESSAGES RLS POLICIES
-- =====================================================

-- Re-enable RLS on messages
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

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

-- =====================================================
-- DONE! All critical database errors fixed
-- =====================================================

SELECT 'Database fixes applied successfully!' as status;
