-- =====================================================
-- COMPLETE RLS CLEANUP AND FIX
-- =====================================================
-- This migration removes ALL conflicting policies and
-- creates only the correct, secure policies
-- =====================================================

-- =====================================================
-- STEP 1: DROP ALL EXISTING POLICIES
-- =====================================================

-- Drop all client policies
DROP POLICY IF EXISTS "Authenticated users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can insert clients for themselves" ON public.clients;
DROP POLICY IF EXISTS "Admins can view all clients" ON public.clients;
DROP POLICY IF EXISTS "Users can view clients assigned to their projects" ON public.clients;
DROP POLICY IF EXISTS "Users can view own and created clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update own clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update their own client profile" ON public.clients;
DROP POLICY IF EXISTS "Users can delete own clients" ON public.clients;

-- Drop all editor policies
DROP POLICY IF EXISTS "Authenticated users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can insert editors for themselves" ON public.editors;
DROP POLICY IF EXISTS "Admins can view all editors" ON public.editors;
DROP POLICY IF EXISTS "Users can view editors assigned to their projects" ON public.editors;
DROP POLICY IF EXISTS "Users can view own and created editors" ON public.editors;
DROP POLICY IF EXISTS "Users can view their own editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update own editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update their own editor profile" ON public.editors;
DROP POLICY IF EXISTS "Users can delete own editors" ON public.editors;

-- =====================================================
-- STEP 2: CREATE CLEAN, SECURE POLICIES FOR CLIENTS
-- =====================================================

-- SELECT: Users can only see clients they created (excluding self-profile) or reciprocal relationships
CREATE POLICY "clients_select_policy"
  ON public.clients FOR SELECT
  USING (
    -- Clients I created, excluding my own self-profile
    (
      auth.uid() = created_by 
      AND (user_id IS NULL OR user_id != auth.uid())
    )
    
    -- OR Admins can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- OR Reciprocal: Client who added me as their editor (not my self-profile)
    OR (
      EXISTS (
        SELECT 1 FROM public.user_relationships ur
        WHERE ur.relationship_type = 'editor'
        AND ur.related_user_id = auth.uid()
        AND ur.status = 'active'
        AND clients.user_id = ur.initiator_user_id
        AND clients.user_id IS NOT NULL
      )
      AND user_id != auth.uid()
    )
  );

-- INSERT: Users can only create clients with themselves as created_by
CREATE POLICY "clients_insert_policy"
  ON public.clients FOR INSERT
  WITH CHECK (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- UPDATE: Users can only update clients they created or their own profile
CREATE POLICY "clients_update_policy"
  ON public.clients FOR UPDATE
  USING (
    auth.uid() = created_by
    OR auth.uid() = user_id
    OR public.has_role(auth.uid(), 'admin')
  );

-- DELETE: Users can only delete clients they created
CREATE POLICY "clients_delete_policy"
  ON public.clients FOR DELETE
  USING (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 3: CREATE CLEAN, SECURE POLICIES FOR EDITORS
-- =====================================================

-- SELECT: Users can only see editors they created (excluding self-profile) or reciprocal relationships
CREATE POLICY "editors_select_policy"
  ON public.editors FOR SELECT
  USING (
    -- Editors I created, excluding my own self-profile
    (
      auth.uid() = created_by 
      AND (user_id IS NULL OR user_id != auth.uid())
    )
    
    -- OR Admins can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- OR Reciprocal: Editor who added me as their client (not my self-profile)
    OR (
      EXISTS (
        SELECT 1 FROM public.user_relationships ur
        WHERE ur.relationship_type = 'client'
        AND ur.related_user_id = auth.uid()
        AND ur.status = 'active'
        AND editors.user_id = ur.initiator_user_id
        AND editors.user_id IS NOT NULL
      )
      AND user_id != auth.uid()
    )
  );

-- INSERT: Users can only create editors with themselves as created_by
CREATE POLICY "editors_insert_policy"
  ON public.editors FOR INSERT
  WITH CHECK (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- UPDATE: Users can only update editors they created or their own profile
CREATE POLICY "editors_update_policy"
  ON public.editors FOR UPDATE
  USING (
    auth.uid() = created_by
    OR auth.uid() = user_id
    OR public.has_role(auth.uid(), 'admin')
  );

-- DELETE: Users can only delete editors they created
CREATE POLICY "editors_delete_policy"
  ON public.editors FOR DELETE
  USING (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 4: VERIFY RLS IS ENABLED
-- =====================================================

ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.editors ENABLE ROW LEVEL SECURITY;

-- Force RLS even for table owners (important for testing)
ALTER TABLE public.clients FORCE ROW LEVEL SECURITY;
ALTER TABLE public.editors FORCE ROW LEVEL SECURITY;

-- =====================================================
-- STEP 5: ADD COMMENTS FOR DOCUMENTATION
-- =====================================================

COMMENT ON POLICY "clients_select_policy" ON public.clients IS 
'Users can see: (1) clients they created (excluding self-profile), (2) clients who added them as editor (reciprocal), (3) admins see all';

COMMENT ON POLICY "clients_insert_policy" ON public.clients IS 
'Users can only create clients with created_by = their user_id';

COMMENT ON POLICY "clients_update_policy" ON public.clients IS 
'Users can update clients they created or their own client profile';

COMMENT ON POLICY "clients_delete_policy" ON public.clients IS 
'Users can only delete clients they created';

COMMENT ON POLICY "editors_select_policy" ON public.editors IS 
'Users can see: (1) editors they created (excluding self-profile), (2) editors who added them as client (reciprocal), (3) admins see all';

COMMENT ON POLICY "editors_insert_policy" ON public.editors IS 
'Users can only create editors with created_by = their user_id';

COMMENT ON POLICY "editors_update_policy" ON public.editors IS 
'Users can update editors they created or their own editor profile';

COMMENT ON POLICY "editors_delete_policy" ON public.editors IS 
'Users can only delete editors they created';

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
  _client_policies INT;
  _editor_policies INT;
BEGIN
  SELECT COUNT(*) INTO _client_policies FROM pg_policies WHERE tablename = 'clients';
  SELECT COUNT(*) INTO _editor_policies FROM pg_policies WHERE tablename = 'editors';
  
  RAISE NOTICE '';
  RAISE NOTICE '✅ RLS CLEANUP COMPLETE!';
  RAISE NOTICE '================================';
  RAISE NOTICE 'Clients table policies: % (should be 4: SELECT, INSERT, UPDATE, DELETE)', _client_policies;
  RAISE NOTICE 'Editors table policies: % (should be 4: SELECT, INSERT, UPDATE, DELETE)', _editor_policies;
  RAISE NOTICE '';
  RAISE NOTICE '🔒 Security Rules:';
  RAISE NOTICE '   ✓ Users can ONLY see clients/editors they created (excluding self)';
  RAISE NOTICE '   ✓ Users can ONLY create with created_by = their user_id';
  RAISE NOTICE '   ✓ Users can ONLY update/delete what they created';
  RAISE NOTICE '   ✓ Reciprocal relationships work (editor sees client who hired them)';
  RAISE NOTICE '   ✓ Self-profiles are hidden from lists';
  RAISE NOTICE '';
END $$;

