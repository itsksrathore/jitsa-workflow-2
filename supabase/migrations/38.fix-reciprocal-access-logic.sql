-- =====================================================
-- FIX RECIPROCAL ACCESS LOGIC FOR EDITORS AND CLIENTS
-- =====================================================
-- This migration fixes the reciprocal relationship logic:
-- - If Client A adds Editor B, then Editor B should see Client A in their clients list
-- - If Editor A adds Client B, then Client B should see Editor A in their editors list
-- - If anyone assigns project to editor/client, they should see that project
-- =====================================================

-- =====================================================
-- STEP 1: UPDATE EDITORS RLS FOR RECIPROCAL ACCESS
-- =====================================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view own and created editors" ON public.editors;
DROP POLICY IF EXISTS "Users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update own editors" ON public.editors;
DROP POLICY IF EXISTS "Users can delete own editors" ON public.editors;

-- NEW: Enhanced policy with reciprocal access
CREATE POLICY "Users can view own and created editors"
  ON public.editors FOR SELECT
  USING (
    -- Editor viewing their own profile
    auth.uid() = user_id
    
    -- Creator viewing editors they added
    OR auth.uid() = created_by
    
    -- Admin can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- RECIPROCAL: If someone added me (current user) as their editor,
    -- I can see that person in my clients list (but this is editors table)
    -- So this checks if current user is related to this editor record
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.editor_id = editors.id
      AND ur.related_user_id = auth.uid()
      AND ur.status = 'active'
    )
  );

CREATE POLICY "Users can create editors"
  ON public.editors FOR INSERT
  WITH CHECK (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can update own editors"
  ON public.editors FOR UPDATE
  USING (
    auth.uid() = user_id 
    OR auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can delete own editors"
  ON public.editors FOR DELETE
  USING (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 2: UPDATE CLIENTS RLS FOR RECIPROCAL ACCESS
-- =====================================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view own and created clients" ON public.clients;
DROP POLICY IF EXISTS "Users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update own clients" ON public.clients;
DROP POLICY IF EXISTS "Users can delete own clients" ON public.clients;

-- NEW: Enhanced policy with reciprocal access
CREATE POLICY "Users can view own and created clients"
  ON public.clients FOR SELECT
  USING (
    -- Client viewing their own profile
    auth.uid() = user_id
    
    -- Creator viewing clients they added
    OR auth.uid() = created_by
    
    -- Admin can see all
    OR public.has_role(auth.uid(), 'admin')
    
    -- RECIPROCAL: If I am an editor and someone added me as their editor,
    -- I should see them in my clients list
    -- This checks: if current user is the editor in a relationship where
    -- this client is the initiator
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.client_id = clients.id
      AND ur.related_user_id = auth.uid()
      AND ur.status = 'active'
    )
    
    -- ADDITIONAL: If this client added me as their editor,
    -- I should see them in my clients list
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      JOIN public.editors e ON e.id = ur.editor_id
      WHERE e.user_id = auth.uid()
      AND ur.initiator_user_id = clients.user_id
      AND ur.status = 'active'
      AND ur.relationship_type = 'editor'
    )
  );

CREATE POLICY "Users can create clients"
  ON public.clients FOR INSERT
  WITH CHECK (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can update own clients"
  ON public.clients FOR UPDATE
  USING (
    auth.uid() = user_id 
    OR auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can delete own clients"
  ON public.clients FOR DELETE
  USING (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 3: CREATE HELPER FUNCTIONS FOR BETTER LOGIC
-- =====================================================

-- Function to check if user can see an editor
-- (either they added the editor, or they are the editor, or the editor added them as client)
CREATE OR REPLACE FUNCTION public.user_can_see_editor(_user_id UUID, _editor_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (
    -- User is the editor themselves
    EXISTS (
      SELECT 1 FROM public.editors
      WHERE id = _editor_id AND user_id = _user_id
    )
    
    -- User created this editor record
    OR EXISTS (
      SELECT 1 FROM public.editors
      WHERE id = _editor_id AND created_by = _user_id
    )
    
    -- User is in a relationship with this editor
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.editor_id = _editor_id
      AND (ur.initiator_user_id = _user_id OR ur.related_user_id = _user_id)
      AND ur.status = 'active'
    )
    
    -- User is admin
    OR public.has_role(_user_id, 'admin')
  )
$$;

-- Function to check if user can see a client
-- (either they added the client, or they are the client, or the client added them as editor)
CREATE OR REPLACE FUNCTION public.user_can_see_client(_user_id UUID, _client_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (
    -- User is the client themselves
    EXISTS (
      SELECT 1 FROM public.clients
      WHERE id = _client_id AND user_id = _user_id
    )
    
    -- User created this client record
    OR EXISTS (
      SELECT 1 FROM public.clients
      WHERE id = _client_id AND created_by = _user_id
    )
    
    -- User is in a relationship with this client
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.client_id = _client_id
      AND (ur.initiator_user_id = _user_id OR ur.related_user_id = _user_id)
      AND ur.status = 'active'
    )
    
    -- If current user is an editor and this client added them
    OR EXISTS (
      SELECT 1 FROM public.user_relationships ur
      JOIN public.editors e ON e.id = ur.editor_id
      JOIN public.clients c ON c.id = _client_id
      WHERE e.user_id = _user_id
      AND ur.initiator_user_id = c.user_id
      AND ur.status = 'active'
      AND ur.relationship_type = 'editor'
    )
    
    -- User is admin
    OR public.has_role(_user_id, 'admin')
  )
$$;

-- =====================================================
-- STEP 4: UPDATE PROJECT ACCESS FOR ASSIGNED EDITORS/CLIENTS
-- =====================================================

-- Update the project access function to include editors/clients who are assigned
CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (
    -- Direct project member (creator)
    public.user_is_project_creator(_user_id, _project_id)
    
    -- User is the assigned editor
    OR public.user_is_project_editor(_user_id, _project_id)
    
    -- User is the client
    OR public.user_is_project_client(_user_id, _project_id)
    
    -- User has shared access
    OR public.user_has_shared_access(_user_id, _project_id)
    
    -- User is assigned to project
    OR public.user_assigned_to_project(_user_id, _project_id)
    
    -- User is in project chat
    OR EXISTS (
      SELECT 1 FROM public.project_chat_members
      WHERE project_id = _project_id
      AND user_id = _user_id
      AND is_active = true
    )
    
    -- RECIPROCAL: If project creator added me as their editor/client,
    -- and then assigned me to a project, I should see it
    OR EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.user_relationships ur ON (
        ur.initiator_user_id = p.creator_id
        AND ur.related_user_id = _user_id
        AND ur.status = 'active'
      )
      WHERE p.id = _project_id
    )
    
    -- NEW: If I'm assigned as editor on this project
    OR EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.editors e ON e.id = p.editor_id
      WHERE p.id = _project_id
      AND e.user_id = _user_id
    )
    
    -- NEW: If I'm assigned as client on this project
    OR EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.clients c ON c.id = p.client_id
      WHERE p.id = _project_id
      AND c.user_id = _user_id
    )
    
    -- NEW: If I'm the assigned_editor
    OR EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.editors e ON e.id = p.assigned_editor_id
      WHERE p.id = _project_id
      AND e.user_id = _user_id
    )
  )
$$;

-- =====================================================
-- STEP 5: CREATE VIEW FOR RECIPROCAL RELATIONSHIPS
-- =====================================================

-- Create a view to easily see reciprocal relationships
CREATE OR REPLACE VIEW public.user_editor_client_relationships AS
SELECT 
  ur.id,
  ur.initiator_user_id,
  initiator.email as initiator_email,
  ur.related_user_id,
  related.email as related_email,
  ur.relationship_type,
  ur.status,
  
  -- Who is the editor and who is the client in this relationship
  CASE 
    WHEN ur.relationship_type = 'editor' THEN ur.related_user_id
    WHEN ur.relationship_type = 'client' THEN ur.initiator_user_id
  END as editor_user_id,
  
  CASE 
    WHEN ur.relationship_type = 'editor' THEN ur.initiator_user_id
    WHEN ur.relationship_type = 'client' THEN ur.related_user_id
  END as client_user_id,
  
  ur.editor_id,
  ur.client_id,
  ur.created_at,
  ur.accepted_at
  
FROM public.user_relationships ur
LEFT JOIN auth.users initiator ON initiator.id = ur.initiator_user_id
LEFT JOIN auth.users related ON related.id = ur.related_user_id
WHERE ur.status = 'active';

-- =====================================================
-- STEP 6: ADD COMMENTS FOR DOCUMENTATION
-- =====================================================

COMMENT ON TABLE public.user_relationships IS 'Stores reciprocal relationships between users (editor-client relationships)';
COMMENT ON COLUMN public.user_relationships.initiator_user_id IS 'User who initiated the relationship (e.g., client who hired an editor)';
COMMENT ON COLUMN public.user_relationships.related_user_id IS 'User who is on the receiving end (e.g., editor who was hired)';
COMMENT ON COLUMN public.user_relationships.relationship_type IS 'Type: editor (initiator hired someone as editor), client (initiator hired someone as client)';
COMMENT ON COLUMN public.user_relationships.status IS 'pending = invitation sent, active = accepted, rejected = declined, revoked = cancelled';

COMMENT ON FUNCTION public.user_can_see_editor IS 'Checks if a user can see an editor (including reciprocal relationships)';
COMMENT ON FUNCTION public.user_can_see_client IS 'Checks if a user can see a client (including reciprocal relationships)';

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '✅ Reciprocal access logic fix complete!';
  RAISE NOTICE '📊 Updated RLS policies for editors and clients';
  RAISE NOTICE '🔗 Added helper functions for better relationship checking';
  RAISE NOTICE '👥 Created view for easy relationship visualization';
  RAISE NOTICE '✨ Now editors can see their clients and vice versa!';
  RAISE NOTICE '📋 Projects assigned to editors/clients are now visible to them!';
END $$;

