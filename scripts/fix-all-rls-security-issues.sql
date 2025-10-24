-- ============================================================================
-- COMPREHENSIVE RLS SECURITY FIX
-- ============================================================================
-- This fixes all critical security issues identified in security audit
-- Run this in Lovable Cloud SQL Editor (Cloud tab > Database > Query)
-- ============================================================================

BEGIN;

-- ============================================================================
-- STEP 1: CREATE SECURITY DEFINER FUNCTIONS (if not exist)
-- ============================================================================

-- Function to check if user owns a project
CREATE OR REPLACE FUNCTION public.user_owns_project(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.projects
    WHERE id = _project_id
      AND creator_id = _user_id
  );
$$;

-- Function to check if user is assigned to project (editor/client)
CREATE OR REPLACE FUNCTION public.user_assigned_to_project(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.projects p
    WHERE p.id = _project_id
    AND (
      p.editor_id IN (SELECT id FROM public.editors WHERE user_id = _user_id)
      OR p.client_id IN (SELECT id FROM public.clients WHERE user_id = _user_id)
    )
  );
$$;

-- Function to check if user has shared access
CREATE OR REPLACE FUNCTION public.user_has_shared_access(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.project_shares
    WHERE shared_with_user_id = _user_id
      AND project_id = _project_id
      AND is_active = true
  );
$$;

-- Function to check if user has role
CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role app_role)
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
      AND role = _role
  );
$$;

-- ============================================================================
-- STEP 2: FIX VIDEO_VERSIONS TABLE RLS POLICIES
-- ============================================================================

-- Drop existing video_versions policies
DROP POLICY IF EXISTS "Users can view project versions" ON public.video_versions;
DROP POLICY IF EXISTS "Admins can manage versions" ON public.video_versions;
DROP POLICY IF EXISTS "users_select_video_versions" ON public.video_versions;
DROP POLICY IF EXISTS "users_insert_video_versions" ON public.video_versions;
DROP POLICY IF EXISTS "users_update_video_versions" ON public.video_versions;
DROP POLICY IF EXISTS "users_delete_video_versions" ON public.video_versions;

-- Create proper video_versions policies
CREATE POLICY "Users can view versions of accessible projects"
  ON public.video_versions FOR SELECT
  TO authenticated
  USING (
    public.user_owns_project(auth.uid(), project_id)
    OR public.user_assigned_to_project(auth.uid(), project_id)
    OR public.user_has_shared_access(auth.uid(), project_id)
  );

CREATE POLICY "Users can insert versions for their projects"
  ON public.video_versions FOR INSERT
  TO authenticated
  WITH CHECK (
    public.user_owns_project(auth.uid(), project_id)
    OR public.user_assigned_to_project(auth.uid(), project_id)
  );

CREATE POLICY "Users can update versions of their projects"
  ON public.video_versions FOR UPDATE
  TO authenticated
  USING (
    public.user_owns_project(auth.uid(), project_id)
  );

CREATE POLICY "Users can delete versions of their projects"
  ON public.video_versions FOR DELETE
  TO authenticated
  USING (
    public.user_owns_project(auth.uid(), project_id)
  );

-- ============================================================================
-- STEP 3: FIX OVERLY PERMISSIVE POLICIES - CRITICAL SECURITY ISSUE
-- ============================================================================

-- ========== EDITORS TABLE ==========
DROP POLICY IF EXISTS "Everyone can view editors" ON public.editors;
DROP POLICY IF EXISTS "Everyone can insert editors" ON public.editors;
DROP POLICY IF EXISTS "Everyone can update editors" ON public.editors;
DROP POLICY IF EXISTS "Users can view editors assigned to their projects" ON public.editors;
DROP POLICY IF EXISTS "Users can insert editors for themselves" ON public.editors;
DROP POLICY IF EXISTS "Users can update their own editor profile" ON public.editors;

-- Users can only view editors assigned to their projects
CREATE POLICY "Users can view editors assigned to their projects"
  ON public.editors FOR SELECT
  TO authenticated
  USING (
    user_id = auth.uid()
    OR public.has_role(auth.uid(), 'admin')
    OR EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.editor_id = editors.id
      AND p.creator_id = auth.uid()
    )
  );

-- Users can insert editors for themselves
CREATE POLICY "Users can insert editors for themselves"
  ON public.editors FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid() OR public.has_role(auth.uid(), 'admin'));

-- Users can update their own editor profile
CREATE POLICY "Users can update their own editor profile"
  ON public.editors FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid() OR public.has_role(auth.uid(), 'admin'));

-- ========== CLIENTS TABLE ==========
DROP POLICY IF EXISTS "Everyone can view clients" ON public.clients;
DROP POLICY IF EXISTS "Everyone can insert clients" ON public.clients;
DROP POLICY IF EXISTS "Everyone can update clients" ON public.clients;
DROP POLICY IF EXISTS "Users can view clients assigned to their projects" ON public.clients;
DROP POLICY IF EXISTS "Users can insert clients for themselves" ON public.clients;
DROP POLICY IF EXISTS "Users can update their own client profile" ON public.clients;

-- Users can only view clients assigned to their projects
CREATE POLICY "Users can view clients assigned to their projects"
  ON public.clients FOR SELECT
  TO authenticated
  USING (
    user_id = auth.uid()
    OR public.has_role(auth.uid(), 'admin')
    OR EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.client_id = clients.id
      AND p.creator_id = auth.uid()
    )
  );

-- Users can insert clients for themselves
CREATE POLICY "Users can insert clients for themselves"
  ON public.clients FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid() OR public.has_role(auth.uid(), 'admin'));

-- Users can update their own client profile
CREATE POLICY "Users can update their own client profile"
  ON public.clients FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid() OR public.has_role(auth.uid(), 'admin'));

-- ========== PROJECTS TABLE ==========
DROP POLICY IF EXISTS "Everyone can view projects" ON public.projects;
DROP POLICY IF EXISTS "Users can view their own projects" ON public.projects;
DROP POLICY IF EXISTS "Users can view assigned projects" ON public.projects;
DROP POLICY IF EXISTS "Users can view projects via access table" ON public.projects;
DROP POLICY IF EXISTS "Users can view projects via sharing" ON public.projects;

-- Users can only view their own projects or projects they're assigned to
CREATE POLICY "Users can view their own projects"
  ON public.projects FOR SELECT
  TO authenticated
  USING (auth.uid() = creator_id);

CREATE POLICY "Users can view assigned projects"
  ON public.projects FOR SELECT
  TO authenticated
  USING (public.user_assigned_to_project(auth.uid(), id));

CREATE POLICY "Users can view shared projects"
  ON public.projects FOR SELECT
  TO authenticated
  USING (public.user_has_shared_access(auth.uid(), id));

-- ========== INVOICES TABLE ==========
DROP POLICY IF EXISTS "Everyone can view invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can view their project invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can insert invoices for their projects" ON public.invoices;
DROP POLICY IF EXISTS "Users can update their project invoices" ON public.invoices;

-- Users can only view invoices for their own projects
CREATE POLICY "Users can view their project invoices"
  ON public.invoices FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = invoices.project_id
      AND (
        p.creator_id = auth.uid()
        OR public.user_assigned_to_project(auth.uid(), p.id)
      )
    )
  );

CREATE POLICY "Users can insert invoices for their projects"
  ON public.invoices FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
      AND p.creator_id = auth.uid()
    )
  );

CREATE POLICY "Users can update their project invoices"
  ON public.invoices FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = project_id
      AND p.creator_id = auth.uid()
    )
  );

-- ========== TRANSACTIONS TABLE ==========
DROP POLICY IF EXISTS "Everyone can view transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can view their invoice transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can insert transactions for their invoices" ON public.transactions;

-- Users can only view transactions for their invoices
CREATE POLICY "Users can view their invoice transactions"
  ON public.transactions FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.invoices i
      JOIN public.projects p ON p.id = i.project_id
      WHERE i.id = transactions.invoice_id
      AND (
        p.creator_id = auth.uid()
        OR public.user_assigned_to_project(auth.uid(), p.id)
      )
    )
  );

CREATE POLICY "Users can insert transactions for their invoices"
  ON public.transactions FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.invoices i
      JOIN public.projects p ON p.id = i.project_id
      WHERE i.id = invoice_id
      AND p.creator_id = auth.uid()
    )
  );

-- ============================================================================
-- STEP 4: REMOVE DANGEROUS ROLE COLUMN FROM PROFILES TABLE
-- ============================================================================

-- Drop the role column from profiles table if it exists
-- This prevents privilege escalation attacks
DO $$ 
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'profiles' 
    AND column_name = 'role'
  ) THEN
    -- First, ensure all role data is in user_roles table
    INSERT INTO public.user_roles (user_id, role)
    SELECT id, role::text
    FROM public.profiles
    WHERE role IS NOT NULL
    ON CONFLICT (user_id, role) DO NOTHING;
    
    -- Now safe to drop the column
    ALTER TABLE public.profiles DROP COLUMN role;
    
    RAISE NOTICE '✅ Removed dangerous role column from profiles table';
  ELSE
    RAISE NOTICE '✓ Role column already removed from profiles table';
  END IF;
END $$;

-- ============================================================================
-- STEP 5: ENSURE USER_ROLES TABLE HAS PROPER RLS
-- ============================================================================

-- Drop existing user_roles policies
DROP POLICY IF EXISTS "Users can view their own roles" ON public.user_roles;
DROP POLICY IF EXISTS "Admins can view all roles" ON public.user_roles;
DROP POLICY IF EXISTS "Admins can manage roles" ON public.user_roles;

-- Users can view their own roles
CREATE POLICY "Users can view their own roles"
  ON public.user_roles FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- Admins can view all roles
CREATE POLICY "Admins can view all roles"
  ON public.user_roles FOR SELECT
  TO authenticated
  USING (public.has_role(auth.uid(), 'admin'));

-- Only admins can insert/update/delete roles
CREATE POLICY "Admins can insert roles"
  ON public.user_roles FOR INSERT
  TO authenticated
  WITH CHECK (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can update roles"
  ON public.user_roles FOR UPDATE
  TO authenticated
  USING (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can delete roles"
  ON public.user_roles FOR DELETE
  TO authenticated
  USING (public.has_role(auth.uid(), 'admin'));

-- ============================================================================
-- STEP 6: ADD MISSING COLUMNS TO video_versions IF NEEDED
-- ============================================================================

-- Ensure creator_id column exists for tracking who created the version
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'video_versions' 
    AND column_name = 'creator_id'
  ) THEN
    ALTER TABLE public.video_versions 
    ADD COLUMN creator_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;
    
    -- Populate creator_id from projects table
    UPDATE public.video_versions vv
    SET creator_id = p.creator_id
    FROM public.projects p
    WHERE vv.project_id = p.id AND vv.creator_id IS NULL;
    
    RAISE NOTICE '✅ Added creator_id column to video_versions';
  END IF;
END $$;

-- ============================================================================
-- VERIFICATION QUERIES (Run these to verify the fix)
-- ============================================================================

-- Count of policies per table
DO $$ 
DECLARE
  table_name text;
  policy_count int;
BEGIN
  RAISE NOTICE '============================================';
  RAISE NOTICE 'RLS POLICY VERIFICATION';
  RAISE NOTICE '============================================';
  
  FOR table_name IN 
    SELECT tablename 
    FROM pg_tables 
    WHERE schemaname = 'public' 
    AND tablename IN ('projects', 'video_versions', 'editors', 'clients', 'invoices', 'transactions', 'user_roles')
    ORDER BY tablename
  LOOP
    SELECT COUNT(*) INTO policy_count
    FROM pg_policies
    WHERE schemaname = 'public'
    AND tablename = table_name;
    
    RAISE NOTICE '% - % policies', table_name, policy_count;
  END LOOP;
  
  RAISE NOTICE '============================================';
END $$;

COMMIT;

-- ============================================================================
-- SUCCESS MESSAGE
-- ============================================================================
DO $$ 
BEGIN
  RAISE NOTICE '';
  RAISE NOTICE '✅ ============================================';
  RAISE NOTICE '✅ RLS SECURITY FIXES APPLIED SUCCESSFULLY';
  RAISE NOTICE '✅ ============================================';
  RAISE NOTICE '';
  RAISE NOTICE 'Fixed Issues:';
  RAISE NOTICE '  ✓ Video versions RLS policies fixed';
  RAISE NOTICE '  ✓ Overly permissive policies restricted';
  RAISE NOTICE '  ✓ Dangerous role column removed from profiles';
  RAISE NOTICE '  ✓ Proper access control for editors/clients';
  RAISE NOTICE '  ✓ Invoice and transaction access restricted';
  RAISE NOTICE '  ✓ User roles table secured';
  RAISE NOTICE '';
  RAISE NOTICE '⚠️  IMPORTANT: Test all functionality after applying this fix';
  RAISE NOTICE '';
END $$;
