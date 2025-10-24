-- =====================================================
-- FIX SELF-PROFILE VISIBILITY IN CLIENTS/EDITORS
-- =====================================================
-- Problem: Users are seeing their own client/editor profiles
-- in the clients/editors list, which is confusing
--
-- Solution: Exclude self-created profiles (where user_id = created_by = auth.uid())
-- =====================================================

-- =====================================================
-- FIX CLIENTS TABLE RLS POLICY
-- =====================================================

DROP POLICY IF EXISTS "Users can view own and created clients" ON public.clients;

CREATE POLICY "Users can view own and created clients"
  ON public.clients FOR SELECT
  USING (
    -- Clients I created, but exclude my own self-profile
    (
      auth.uid() = created_by 
      AND (user_id IS NULL OR user_id != auth.uid())
    )
    
    -- Admins can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- Reciprocal: Client who added me as their editor (and it's not my self-profile)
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

-- =====================================================
-- FIX EDITORS TABLE RLS POLICY
-- =====================================================

DROP POLICY IF EXISTS "Users can view own and created editors" ON public.editors;

CREATE POLICY "Users can view own and created editors"
  ON public.editors FOR SELECT
  USING (
    -- Editors I created, but exclude my own self-profile
    (
      auth.uid() = created_by 
      AND (user_id IS NULL OR user_id != auth.uid())
    )
    
    -- Admins can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- Reciprocal: Editor who added me as their client (and it's not my self-profile)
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

-- =====================================================
-- ADD HELPER FUNCTION FOR CLARITY
-- =====================================================

CREATE OR REPLACE FUNCTION public.is_self_profile(
  _user_id UUID,
  _created_by UUID,
  _current_user UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
IMMUTABLE
AS $$
  SELECT _user_id IS NOT NULL 
    AND _created_by IS NOT NULL
    AND _user_id = _current_user 
    AND _created_by = _current_user
$$;

COMMENT ON FUNCTION public.is_self_profile IS 'Checks if a record is a user''s own self-created profile (should be hidden from lists)';

-- =====================================================
-- VERIFICATION QUERY
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '✅ Self-profile visibility fix applied!';
  RAISE NOTICE '📋 Users will NOT see their own profiles in clients/editors lists';
  RAISE NOTICE '👥 Reciprocal relationships will still work correctly';
  RAISE NOTICE '';
  RAISE NOTICE '🔍 To verify:';
  RAISE NOTICE '   - Users should only see clients/editors they added (excluding self)';
  RAISE NOTICE '   - Users should see reciprocal relationships (people who added them)';
  RAISE NOTICE '   - Users should NOT see their own profile in the list';
END $$;

