-- =====================================================
-- FIX CLIENT AND EDITOR VISIBILITY LOGIC
-- =====================================================
-- Problem: Users are seeing their own contact records where
-- someone else added them, not the reciprocal user's profile
--
-- Solution: Show reciprocal relationships but only for
-- actual user profiles (user_id IS NOT NULL), not contact records
-- =====================================================

-- =====================================================
-- FIX CLIENTS TABLE RLS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Users can view own and created clients" ON public.clients;

-- Updated policy: Show created clients + reciprocal client profiles
CREATE POLICY "Users can view own and created clients"
  ON public.clients FOR SELECT
  USING (
    -- User viewing clients they created/added
    auth.uid() = created_by
    
    -- Admins can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- Reciprocal: If someone (who is a client) added me as their editor,
    -- I should see THEIR client profile (not a contact record about them)
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.relationship_type = 'editor'
      AND ur.related_user_id = auth.uid()  -- I am the editor
      AND ur.status = 'active'
      AND clients.user_id = ur.initiator_user_id  -- Show the client's profile
      AND clients.user_id IS NOT NULL  -- Only show actual user profiles
    )
  );

-- =====================================================
-- FIX EDITORS TABLE RLS POLICIES  
-- =====================================================

DROP POLICY IF EXISTS "Users can view own and created editors" ON public.editors;

-- Updated policy: Show created editors + reciprocal editor profiles
CREATE POLICY "Users can view own and created editors"
  ON public.editors FOR SELECT
  USING (
    -- User viewing editors they created/added
    auth.uid() = created_by
    
    -- Admins can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- Reciprocal: If someone (who is an editor) added me as their client,
    -- I should see THEIR editor profile (not a contact record about them)
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.relationship_type = 'client'
      AND ur.related_user_id = auth.uid()  -- I am the client
      AND ur.status = 'active'
      AND editors.user_id = ur.initiator_user_id  -- Show the editor's profile
      AND editors.user_id IS NOT NULL  -- Only show actual user profiles
    )
  );

-- =====================================================
-- CREATE VIEWS FOR RECIPROCAL ACCESS
-- =====================================================
-- Instead of mixing records in the same table, create separate views
-- that show reciprocal relationships

-- View: My connected clients
-- Shows both clients I added AND users who added me as their editor
CREATE OR REPLACE VIEW public.my_connected_clients AS
SELECT DISTINCT
  c.id,
  c.user_id,
  c.name,
  c.email,
  c.phone,
  c.company,
  c.company_name,
  c.employment_type,
  c.is_active,
  c.created_at,
  c.updated_at,
  c.created_by,
  
  -- Indicate the relationship type
  CASE 
    WHEN c.created_by = auth.uid() THEN 'direct'
    ELSE 'reciprocal'
  END as connection_type,
  
  -- For reciprocal, show who added me
  CASE
    WHEN c.created_by != auth.uid() THEN c.created_by
    ELSE NULL
  END as connected_through
  
FROM public.clients c
WHERE
  -- Clients I directly added
  c.created_by = auth.uid()
  
  -- OR users who added me as their editor (reciprocal)
  OR EXISTS (
    SELECT 1 FROM public.user_relationships ur
    WHERE ur.relationship_type = 'editor'
    AND ur.initiator_user_id = c.user_id  -- The client user added me
    AND ur.related_user_id = auth.uid()   -- I am the editor
    AND ur.status = 'active'
    AND c.user_id IS NOT NULL  -- Only show actual user profiles, not contact records
  );

-- View: My connected editors  
-- Shows both editors I added AND users who added me as their client
CREATE OR REPLACE VIEW public.my_connected_editors AS
SELECT DISTINCT
  e.id,
  e.user_id,
  e.name,
  e.email,
  e.phone,
  e.specialty,
  e.employment_type,
  e.hourly_rate,
  e.monthly_salary,
  e.is_active,
  e.created_at,
  e.updated_at,
  e.created_by,
  
  -- Indicate the relationship type
  CASE 
    WHEN e.created_by = auth.uid() THEN 'direct'
    ELSE 'reciprocal'
  END as connection_type,
  
  -- For reciprocal, show who added me
  CASE
    WHEN e.created_by != auth.uid() THEN e.created_by
    ELSE NULL
  END as connected_through
  
FROM public.editors e
WHERE
  -- Editors I directly added
  e.created_by = auth.uid()
  
  -- OR users who added me as their client (reciprocal)
  OR EXISTS (
    SELECT 1 FROM public.user_relationships ur
    WHERE ur.relationship_type = 'client'
    AND ur.initiator_user_id = e.user_id  -- The editor user added me
    AND ur.related_user_id = auth.uid()   -- I am the client
    AND ur.status = 'active'
    AND e.user_id IS NOT NULL  -- Only show actual user profiles, not contact records
  );

-- =====================================================
-- ADD COMMENTS
-- =====================================================

COMMENT ON VIEW public.my_connected_clients IS 'Shows clients I added plus users who added me as their editor (reciprocal relationship)';
COMMENT ON VIEW public.my_connected_editors IS 'Shows editors I added plus users who added me as their client (reciprocal relationship)';

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '✅ Client/Editor visibility fixed!';
  RAISE NOTICE '📋 Users will only see clients/editors they added';
  RAISE NOTICE '👀 Use my_connected_clients and my_connected_editors views for reciprocal relationships';
END $$;

