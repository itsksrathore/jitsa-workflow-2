-- ============================================
-- DATABASE SCHEMA FIX SCRIPT - COMPLETE & VERIFIED
-- Run this ENTIRE script in Supabase SQL Editor
-- ============================================

-- IMPORTANT: This script will run in proper sequence
-- 1. First create all tables and columns
-- 2. Then create indexes
-- 3. Then create helper functions
-- 4. Finally create RLS policies

-- ============================================
-- PART 1: CREATE/UPDATE ALL TABLES & COLUMNS
-- ============================================

-- 1.1 PROJECTS TABLE - Add all missing columns
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS rotation integer DEFAULT 0;
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS client_id uuid;
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS editor_id uuid;
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS created_by uuid;

-- Add constraints for projects
DO $$
BEGIN
    -- Add client_id foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_projects_client_id' 
        AND table_name = 'projects'
    ) THEN
        ALTER TABLE public.projects 
        ADD CONSTRAINT fk_projects_client_id 
        FOREIGN KEY (client_id) REFERENCES public.clients(id) ON DELETE SET NULL;
    END IF;
    
    -- Add editor_id foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_projects_editor_id' 
        AND table_name = 'projects'
    ) THEN
        ALTER TABLE public.projects 
        ADD CONSTRAINT fk_projects_editor_id 
        FOREIGN KEY (editor_id) REFERENCES public.editors(id) ON DELETE SET NULL;
    END IF;
    
    -- Add created_by foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_projects_created_by' 
        AND table_name = 'projects'
    ) THEN
        ALTER TABLE public.projects 
        ADD CONSTRAINT fk_projects_created_by 
        FOREIGN KEY (created_by) REFERENCES public.profiles(id) ON DELETE SET NULL;
    END IF;
END $$;

-- 1.2 TRANSACTIONS TABLE - Add all missing columns
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS transaction_date timestamp with time zone DEFAULT now();
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS transaction_type text DEFAULT 'income';
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS category text;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS description text;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS project_id uuid;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS editor_id uuid;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS client_id uuid;

-- Add constraints for transactions
DO $$
BEGIN
    -- Add project_id foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_transactions_project_id' 
        AND table_name = 'transactions'
    ) THEN
        ALTER TABLE public.transactions 
        ADD CONSTRAINT fk_transactions_project_id 
        FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE SET NULL;
    END IF;
    
    -- Add editor_id foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_transactions_editor_id' 
        AND table_name = 'transactions'
    ) THEN
        ALTER TABLE public.transactions 
        ADD CONSTRAINT fk_transactions_editor_id 
        FOREIGN KEY (editor_id) REFERENCES public.editors(id) ON DELETE SET NULL;
    END IF;
    
    -- Add client_id foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_transactions_client_id' 
        AND table_name = 'transactions'
    ) THEN
        ALTER TABLE public.transactions 
        ADD CONSTRAINT fk_transactions_client_id 
        FOREIGN KEY (client_id) REFERENCES public.clients(id) ON DELETE SET NULL;
    END IF;
END $$;

-- 1.3 EDITORS TABLE - Add user_id column
ALTER TABLE public.editors ADD COLUMN IF NOT EXISTS user_id uuid;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_editors_user_id' 
        AND table_name = 'editors'
    ) THEN
        ALTER TABLE public.editors 
        ADD CONSTRAINT fk_editors_user_id 
        FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE SET NULL;
    END IF;
    
    -- Add unique constraint if not exists
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'editors_user_id_unique' 
        AND table_name = 'editors'
    ) THEN
        ALTER TABLE public.editors 
        ADD CONSTRAINT editors_user_id_unique UNIQUE (user_id);
    END IF;
END $$;

-- 1.4 CLIENTS TABLE - Add user_id column
ALTER TABLE public.clients ADD COLUMN IF NOT EXISTS user_id uuid;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_clients_user_id' 
        AND table_name = 'clients'
    ) THEN
        ALTER TABLE public.clients 
        ADD CONSTRAINT fk_clients_user_id 
        FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE SET NULL;
    END IF;
    
    -- Add unique constraint if not exists
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'clients_user_id_unique' 
        AND table_name = 'clients'
    ) THEN
        ALTER TABLE public.clients 
        ADD CONSTRAINT clients_user_id_unique UNIQUE (user_id);
    END IF;
END $$;

-- 1.5 PROJECT_SHARES TABLE - Create if not exists with minimal columns
CREATE TABLE IF NOT EXISTS public.project_shares (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);

-- Add ALL missing columns separately to handle existing tables
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS shared_with_email text;
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS shared_by uuid;
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS access_level text DEFAULT 'view';
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS expires_at timestamp with time zone;

-- Update existing rows to have default values
UPDATE public.project_shares SET shared_with_email = 'unknown@example.com' WHERE shared_with_email IS NULL;
UPDATE public.project_shares SET access_level = 'view' WHERE access_level IS NULL;

-- Now make shared_with_email NOT NULL after ensuring it has values
DO $$
BEGIN
    -- Make shared_with_email NOT NULL
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'project_shares' 
        AND column_name = 'shared_with_email' 
        AND is_nullable = 'YES'
    ) THEN
        ALTER TABLE public.project_shares ALTER COLUMN shared_with_email SET NOT NULL;
    END IF;
    
    -- Make project_id NOT NULL
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'project_shares' 
        AND column_name = 'project_id' 
        AND is_nullable = 'YES'
    ) THEN
        ALTER TABLE public.project_shares ALTER COLUMN project_id SET NOT NULL;
    END IF;
END $$;

-- Add constraints to project_shares (only after all columns exist)
DO $$
BEGIN
    -- Add project_id foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_project_shares_project_id' 
        AND table_name = 'project_shares'
    ) THEN
        ALTER TABLE public.project_shares 
        ADD CONSTRAINT fk_project_shares_project_id 
        FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE CASCADE;
    END IF;
    
    -- Add shared_by foreign key
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'fk_project_shares_shared_by' 
        AND table_name = 'project_shares'
    ) THEN
        ALTER TABLE public.project_shares 
        ADD CONSTRAINT fk_project_shares_shared_by 
        FOREIGN KEY (shared_by) REFERENCES public.profiles(id) ON DELETE CASCADE;
    END IF;
    
    -- Add access_level check constraint (only after column exists)
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'chk_project_shares_access_level' 
        AND table_name = 'project_shares'
    ) THEN
        ALTER TABLE public.project_shares 
        ADD CONSTRAINT chk_project_shares_access_level 
        CHECK (access_level IN ('view', 'comment', 'edit'));
    END IF;
    
    -- Add unique constraint (only after shared_with_email column exists)
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'project_shares_project_email_unique' 
        AND table_name = 'project_shares'
    ) THEN
        ALTER TABLE public.project_shares 
        ADD CONSTRAINT project_shares_project_email_unique 
        UNIQUE (project_id, shared_with_email);
    END IF;
END $$;

-- Enable RLS on project_shares
ALTER TABLE public.project_shares ENABLE ROW LEVEL SECURITY;

-- ============================================
-- PART 2: CREATE INDEXES FOR PERFORMANCE
-- ============================================

CREATE INDEX IF NOT EXISTS idx_transactions_editor_id ON public.transactions(editor_id);
CREATE INDEX IF NOT EXISTS idx_transactions_client_id ON public.transactions(client_id);
CREATE INDEX IF NOT EXISTS idx_transactions_project_id ON public.transactions(project_id);
CREATE INDEX IF NOT EXISTS idx_transactions_date ON public.transactions(transaction_date);
CREATE INDEX IF NOT EXISTS idx_transactions_created_by ON public.transactions(created_by);
CREATE INDEX IF NOT EXISTS idx_projects_created_by ON public.projects(created_by);
CREATE INDEX IF NOT EXISTS idx_projects_editor_id ON public.projects(editor_id);
CREATE INDEX IF NOT EXISTS idx_projects_client_id ON public.projects(client_id);
CREATE INDEX IF NOT EXISTS idx_editors_user_id ON public.editors(user_id);
CREATE INDEX IF NOT EXISTS idx_clients_user_id ON public.clients(user_id);
CREATE INDEX IF NOT EXISTS idx_project_shares_project_id ON public.project_shares(project_id);
CREATE INDEX IF NOT EXISTS idx_project_shares_email ON public.project_shares(shared_with_email);

-- ============================================
-- PART 3: CREATE SECURITY DEFINER FUNCTIONS
-- ============================================

-- Function to check if user is transaction owner
CREATE OR REPLACE FUNCTION public.is_transaction_owner(transaction_row public.transactions, user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT transaction_row.created_by = user_id;
$$;

-- Function to check if user is editor of transaction
CREATE OR REPLACE FUNCTION public.is_transaction_editor(transaction_row public.transactions, user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.editors 
        WHERE id = transaction_row.editor_id 
        AND user_id = user_id
    );
$$;

-- Function to check if user is client of transaction
CREATE OR REPLACE FUNCTION public.is_transaction_client(transaction_row public.transactions, user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.clients 
        WHERE id = transaction_row.client_id 
        AND user_id = user_id
    );
$$;

-- Function to check if user owns project of transaction
CREATE OR REPLACE FUNCTION public.is_transaction_project_owner(transaction_row public.transactions, user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = transaction_row.project_id 
        AND created_by = user_id
    );
$$;

-- Function to get user email
CREATE OR REPLACE FUNCTION public.get_user_email(user_id uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT email FROM public.profiles WHERE id = user_id LIMIT 1;
$$;

-- ============================================
-- PART 4: CREATE/UPDATE RLS POLICIES
-- ============================================

-- 4.1 TRANSACTIONS RLS POLICIES
DROP POLICY IF EXISTS "Users can view their own transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can create their own transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can update their own transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can delete their own transactions" ON public.transactions;

CREATE POLICY "Users can view their own transactions" 
ON public.transactions FOR SELECT 
USING (
    public.is_transaction_owner(transactions.*, auth.uid()) OR
    public.is_transaction_editor(transactions.*, auth.uid()) OR
    public.is_transaction_client(transactions.*, auth.uid()) OR
    public.is_transaction_project_owner(transactions.*, auth.uid())
);

CREATE POLICY "Users can create their own transactions" 
ON public.transactions FOR INSERT 
WITH CHECK (created_by = auth.uid());

CREATE POLICY "Users can update their own transactions" 
ON public.transactions FOR UPDATE 
USING (
    public.is_transaction_owner(transactions.*, auth.uid()) OR
    public.is_transaction_editor(transactions.*, auth.uid())
);

CREATE POLICY "Users can delete their own transactions" 
ON public.transactions FOR DELETE 
USING (public.is_transaction_owner(transactions.*, auth.uid()));

-- 4.2 PROJECTS RLS POLICIES
DROP POLICY IF EXISTS "Users can view projects they created or are assigned to" ON public.projects;
DROP POLICY IF EXISTS "Users can create projects" ON public.projects;
DROP POLICY IF EXISTS "Users can update their own projects" ON public.projects;
DROP POLICY IF EXISTS "Users can delete their own projects" ON public.projects;

CREATE POLICY "Users can view projects they created or are assigned to" 
ON public.projects FOR SELECT 
USING (
    created_by = auth.uid() OR 
    EXISTS (SELECT 1 FROM public.editors WHERE id = projects.editor_id AND user_id = auth.uid()) OR 
    EXISTS (SELECT 1 FROM public.clients WHERE id = projects.client_id AND user_id = auth.uid()) OR
    EXISTS (
        SELECT 1 FROM public.project_shares 
        WHERE project_id = projects.id 
        AND shared_with_email = public.get_user_email(auth.uid())
    )
);

CREATE POLICY "Users can create projects" 
ON public.projects FOR INSERT 
WITH CHECK (created_by = auth.uid());

CREATE POLICY "Users can update their own projects" 
ON public.projects FOR UPDATE 
USING (
    created_by = auth.uid() OR 
    EXISTS (SELECT 1 FROM public.editors WHERE id = projects.editor_id AND user_id = auth.uid())
);

CREATE POLICY "Users can delete their own projects" 
ON public.projects FOR DELETE 
USING (created_by = auth.uid());

-- 4.3 EDITORS RLS POLICIES
DROP POLICY IF EXISTS "Users can view editors" ON public.editors;
DROP POLICY IF EXISTS "Users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update their own editor profile" ON public.editors;

CREATE POLICY "Users can view editors" 
ON public.editors FOR SELECT 
USING (true);

CREATE POLICY "Users can create editors" 
ON public.editors FOR INSERT 
WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update their own editor profile" 
ON public.editors FOR UPDATE 
USING (user_id = auth.uid());

-- 4.4 CLIENTS RLS POLICIES
DROP POLICY IF EXISTS "Users can view clients" ON public.clients;
DROP POLICY IF EXISTS "Users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update their own client profile" ON public.clients;

CREATE POLICY "Users can view clients" 
ON public.clients FOR SELECT 
USING (true);

CREATE POLICY "Users can create clients" 
ON public.clients FOR INSERT 
WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update their own client profile" 
ON public.clients FOR UPDATE 
USING (user_id = auth.uid());

-- 4.5 PROJECT_SHARES RLS POLICIES
DROP POLICY IF EXISTS "Users can view shares for their projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can create shares for their projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can delete shares for their projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can update shares for their projects" ON public.project_shares;

CREATE POLICY "Users can view shares for their projects" 
ON public.project_shares FOR SELECT 
USING (
    EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_shares.project_id 
        AND created_by = auth.uid()
    ) OR
    shared_with_email = public.get_user_email(auth.uid())
);

CREATE POLICY "Users can create shares for their projects" 
ON public.project_shares FOR INSERT 
WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_id 
        AND created_by = auth.uid()
    )
);

CREATE POLICY "Users can update shares for their projects" 
ON public.project_shares FOR UPDATE 
USING (
    EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_shares.project_id 
        AND created_by = auth.uid()
    )
);

CREATE POLICY "Users can delete shares for their projects" 
ON public.project_shares FOR DELETE 
USING (
    EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_shares.project_id 
        AND created_by = auth.uid()
    )
);

-- ============================================
-- PART 5: CREATE TRIGGERS
-- ============================================

CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS update_project_shares_updated_at ON public.project_shares;
CREATE TRIGGER update_project_shares_updated_at
    BEFORE UPDATE ON public.project_shares
    FOR EACH ROW
    EXECUTE FUNCTION public.update_updated_at_column();

-- ============================================
-- PART 6: VERIFICATION
-- ============================================

-- Show all columns in each table
SELECT 'TRANSACTIONS TABLE COLUMNS:' as info;
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' AND table_name = 'transactions' 
ORDER BY ordinal_position;

SELECT 'PROJECTS TABLE COLUMNS:' as info;
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' AND table_name = 'projects' 
ORDER BY ordinal_position;

SELECT 'EDITORS TABLE COLUMNS:' as info;
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' AND table_name = 'editors' 
ORDER BY ordinal_position;

SELECT 'CLIENTS TABLE COLUMNS:' as info;
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' AND table_name = 'clients' 
ORDER BY ordinal_position;

SELECT 'PROJECT_SHARES TABLE COLUMNS:' as info;
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' AND table_name = 'project_shares' 
ORDER BY ordinal_position;

-- Show all RLS policies
SELECT 'RLS POLICIES:' as info;
SELECT tablename, policyname, cmd
FROM pg_policies 
WHERE schemaname = 'public'
AND tablename IN ('transactions', 'projects', 'editors', 'clients', 'project_shares')
ORDER BY tablename, policyname;


-- Example for editors
DROP POLICY "Everyone can view editors" ON public.editors;
CREATE POLICY "Users can view their own editors"
  ON public.editors FOR SELECT
  USING (user_id = auth.uid() OR 
         EXISTS (SELECT 1 FROM public.user_roles 
                 WHERE user_id = auth.uid() AND role = 'admin'));



-- ============================================
-- ✅ MIGRATION COMPLETE!
-- All tables, columns, functions, indexes, and RLS policies are ready!
-- Check the output above to verify all columns exist
-- ============================================
