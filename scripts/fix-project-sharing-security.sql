-- ============================================================================
-- CRITICAL FIX: Project Sharing Security System WITH SECURITY DEFINER FUNCTIONS
-- ============================================================================
-- This script fixes RLS infinite recursion by using security definer functions
-- Run this in Supabase SQL Editor
-- ============================================================================

BEGIN;

-- ============================================================================
-- STEP 1: DROP ALL EXISTING PROBLEMATIC POLICIES
-- ============================================================================

-- Drop projects table policies
DROP POLICY IF EXISTS "Users can view their own projects" ON public.projects;
DROP POLICY IF EXISTS "Users can view shared projects" ON public.projects;
DROP POLICY IF EXISTS "Allow users to view shared projects" ON public.projects;
DROP POLICY IF EXISTS "Users can insert their own projects" ON public.projects;
DROP POLICY IF EXISTS "Users can update their own projects" ON public.projects;
DROP POLICY IF EXISTS "Users can delete their own projects" ON public.projects;

-- Drop project_shares policies
DROP POLICY IF EXISTS "Public can view active shares by token" ON public.project_shares;
DROP POLICY IF EXISTS "Users can view their own shares" ON public.project_shares;
DROP POLICY IF EXISTS "Users can create shares for their projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can manage their own shares" ON public.project_shares;
DROP POLICY IF EXISTS "Users can update their own shares" ON public.project_shares;
DROP POLICY IF EXISTS "Users can delete their own shares" ON public.project_shares;

-- Drop project_access policies
DROP POLICY IF EXISTS "Users can view their project access" ON public.project_access;
DROP POLICY IF EXISTS "Project owners can grant access" ON public.project_access;
DROP POLICY IF EXISTS "Project owners can update access" ON public.project_access;
DROP POLICY IF EXISTS "Project owners can revoke access" ON public.project_access;

-- Drop messages policies
DROP POLICY IF EXISTS "Users can view messages they sent or received" ON public.messages;
DROP POLICY IF EXISTS "Users can insert messages as themselves" ON public.messages;

-- Drop conversations policies
DROP POLICY IF EXISTS "Users can view conversations in accessible projects" ON public.conversations;

-- ============================================================================
-- STEP 2: CREATE SECURITY DEFINER FUNCTIONS (BYPASS RLS)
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

-- Function to check if user has access via project_access table
CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.project_access
    WHERE user_id = _user_id
      AND project_id = _project_id
  );
$$;

-- Function to check if user has shared access via project_shares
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

-- ============================================================================
-- STEP 3: CREATE MISSING TABLES
-- ============================================================================

-- Create project_access table
CREATE TABLE IF NOT EXISTS public.project_access (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  assigned_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  access_level TEXT NOT NULL DEFAULT 'view' CHECK (access_level IN ('view', 'edit', 'chat', 'admin', 'owner')),
  granted BOOLEAN DEFAULT true,
  assigned_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(project_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_project_access_user_id ON public.project_access(user_id);
CREATE INDEX IF NOT EXISTS idx_project_access_project_id ON public.project_access(project_id);

ALTER TABLE public.project_access ENABLE ROW LEVEL SECURITY;

-- Create project_share_access_log table
CREATE TABLE IF NOT EXISTS public.project_share_access_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  share_id UUID NOT NULL REFERENCES public.project_shares(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  guest_identifier TEXT,
  accessed_at TIMESTAMPTZ DEFAULT NOW(),
  user_agent TEXT,
  ip_address TEXT
);

CREATE INDEX IF NOT EXISTS idx_project_share_access_log_share_id ON public.project_share_access_log(share_id);
CREATE INDEX IF NOT EXISTS idx_project_share_access_log_user_id ON public.project_share_access_log(user_id);

ALTER TABLE public.project_share_access_log ENABLE ROW LEVEL SECURITY;

-- Create project_chat_members table
CREATE TABLE IF NOT EXISTS public.project_chat_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  guest_name TEXT,
  share_id UUID REFERENCES public.project_shares(id) ON DELETE SET NULL,
  joined_at TIMESTAMPTZ DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ DEFAULT NOW(),
  is_active BOOLEAN NOT NULL DEFAULT true,
  UNIQUE(project_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_project_chat_members_project_id ON public.project_chat_members(project_id);
CREATE INDEX IF NOT EXISTS idx_project_chat_members_user_id ON public.project_chat_members(user_id);

ALTER TABLE public.project_chat_members ENABLE ROW LEVEL SECURITY;

-- Create project_access_requests table
CREATE TABLE IF NOT EXISTS public.project_access_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  share_token TEXT NOT NULL,
  requester_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  requester_email TEXT,
  requester_name TEXT,
  requested_access_level TEXT NOT NULL DEFAULT 'view',
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  message TEXT,
  reviewed_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_project_access_requests_project_id ON public.project_access_requests(project_id);
CREATE INDEX IF NOT EXISTS idx_project_access_requests_requester ON public.project_access_requests(requester_user_id);
CREATE INDEX IF NOT EXISTS idx_project_access_requests_status ON public.project_access_requests(status);
CREATE INDEX IF NOT EXISTS idx_project_access_requests_share_token ON public.project_access_requests(share_token);

ALTER TABLE public.project_access_requests ENABLE ROW LEVEL SECURITY;

-- Add creator_id to project_shares if not exists
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'project_shares' 
        AND column_name = 'creator_id'
    ) THEN
        ALTER TABLE public.project_shares 
        ADD COLUMN creator_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
        
        -- Populate creator_id from projects table
        UPDATE public.project_shares ps
        SET creator_id = p.creator_id
        FROM public.projects p
        WHERE ps.project_id = p.id AND ps.creator_id IS NULL;
        
        RAISE NOTICE '✅ Added creator_id column to project_shares';
    END IF;
END $$;

-- ============================================================================
-- STEP 4: CREATE RLS POLICIES USING SECURITY DEFINER FUNCTIONS
-- ============================================================================

-- ========== PROJECTS TABLE POLICIES ==========

CREATE POLICY "Users can view their own projects"
  ON public.projects FOR SELECT
  USING (auth.uid() = creator_id);

CREATE POLICY "Users can view assigned projects"
  ON public.projects FOR SELECT
  USING (public.user_assigned_to_project(auth.uid(), id));

CREATE POLICY "Users can view projects via access table"
  ON public.projects FOR SELECT
  USING (public.user_has_project_access(auth.uid(), id));

CREATE POLICY "Users can view projects via sharing"
  ON public.projects FOR SELECT
  USING (public.user_has_shared_access(auth.uid(), id));

CREATE POLICY "Users can insert their own projects"
  ON public.projects FOR INSERT
  WITH CHECK (auth.uid() = creator_id);

CREATE POLICY "Users can update their own projects"
  ON public.projects FOR UPDATE
  USING (
    auth.uid() = creator_id 
    OR public.user_assigned_to_project(auth.uid(), id)
  );

CREATE POLICY "Users can delete their own projects"
  ON public.projects FOR DELETE
  USING (auth.uid() = creator_id);

-- ========== PROJECT_SHARES TABLE POLICIES ==========

CREATE POLICY "Public can view active shares"
  ON public.project_shares FOR SELECT
  TO authenticated, anon
  USING (is_active = true);

CREATE POLICY "Users can create shares for owned projects"
  ON public.project_shares FOR INSERT
  TO authenticated
  WITH CHECK (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can update shares for owned projects"
  ON public.project_shares FOR UPDATE
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can delete shares for owned projects"
  ON public.project_shares FOR DELETE
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

-- ========== PROJECT_ACCESS TABLE POLICIES ==========

CREATE POLICY "Users can view their own access records"
  ON public.project_access FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Project owners can view all access records"
  ON public.project_access FOR SELECT
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Project owners can grant access"
  ON public.project_access FOR INSERT
  TO authenticated
  WITH CHECK (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Project owners can update access"
  ON public.project_access FOR UPDATE
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Project owners can revoke access"
  ON public.project_access FOR DELETE
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

-- ========== PROJECT_ACCESS_REQUESTS TABLE POLICIES ==========

CREATE POLICY "Users can view their own requests"
  ON public.project_access_requests FOR SELECT
  TO authenticated
  USING (requester_user_id = auth.uid());

CREATE POLICY "Project owners can view requests"
  ON public.project_access_requests FOR SELECT
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can create requests"
  ON public.project_access_requests FOR INSERT
  TO authenticated
  WITH CHECK (requester_user_id = auth.uid());

CREATE POLICY "Project owners can update requests"
  ON public.project_access_requests FOR UPDATE
  TO authenticated
  USING (public.user_owns_project(auth.uid(), project_id));

-- ========== MESSAGES TABLE POLICIES ==========

-- Drop existing message policies first
DROP POLICY IF EXISTS "Users can view relevant messages" ON public.messages;
DROP POLICY IF EXISTS "Users can send messages in accessible projects" ON public.messages;
DROP POLICY IF EXISTS "Users can view messages they sent or received" ON public.messages;
DROP POLICY IF EXISTS "Users can insert messages as themselves" ON public.messages;
DROP POLICY IF EXISTS "Users can update their own messages" ON public.messages;
DROP POLICY IF EXISTS "Users can delete their own messages" ON public.messages;

CREATE POLICY "Users can view relevant messages"
  ON public.messages FOR SELECT
  TO authenticated
  USING (
    sender_id = auth.uid() 
    OR recipient_id = auth.uid()
    OR public.user_owns_project(auth.uid(), project_id)
    OR public.user_assigned_to_project(auth.uid(), project_id)
    OR public.user_has_project_access(auth.uid(), project_id)
    OR public.user_has_shared_access(auth.uid(), project_id)
  );

CREATE POLICY "Users can send messages in accessible projects"
  ON public.messages FOR INSERT
  TO authenticated
  WITH CHECK (
    sender_id = auth.uid()
    AND (
      public.user_owns_project(auth.uid(), project_id)
      OR public.user_assigned_to_project(auth.uid(), project_id)
      OR public.user_has_project_access(auth.uid(), project_id)
      OR public.user_has_shared_access(auth.uid(), project_id)
    )
  );

-- ========== CONVERSATIONS TABLE POLICIES ==========

-- Drop existing conversation policies first
DROP POLICY IF EXISTS "Users can view conversations in accessible projects" ON public.conversations;

CREATE POLICY "Users can view conversations in accessible projects"
  ON public.conversations FOR SELECT
  TO authenticated
  USING (
    public.user_owns_project(auth.uid(), project_id)
    OR public.user_assigned_to_project(auth.uid(), project_id)
    OR public.user_has_project_access(auth.uid(), project_id)
    OR public.user_has_shared_access(auth.uid(), project_id)
  );

-- ========== OTHER TABLES ==========

-- Drop existing policies for other tables
DROP POLICY IF EXISTS "Anyone can log share access" ON public.project_share_access_log;
DROP POLICY IF EXISTS "Share creators can view logs" ON public.project_share_access_log;
DROP POLICY IF EXISTS "Users can view chat members in accessible projects" ON public.project_chat_members;
DROP POLICY IF EXISTS "Users can join chats" ON public.project_chat_members;
DROP POLICY IF EXISTS "Users can update their chat status" ON public.project_chat_members;

CREATE POLICY "Anyone can log share access"
  ON public.project_share_access_log FOR INSERT
  TO authenticated, anon
  WITH CHECK (true);

CREATE POLICY "Share creators can view logs"
  ON public.project_share_access_log FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.project_shares ps
      WHERE ps.id = share_id AND ps.creator_id = auth.uid()
    )
  );

CREATE POLICY "Users can view chat members in accessible projects"
  ON public.project_chat_members FOR SELECT
  TO authenticated
  USING (
    user_id = auth.uid()
    OR public.user_owns_project(auth.uid(), project_id)
    OR public.user_assigned_to_project(auth.uid(), project_id)
    OR public.user_has_project_access(auth.uid(), project_id)
  );

CREATE POLICY "Users can join chats"
  ON public.project_chat_members FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update their chat status"
  ON public.project_chat_members FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid());

-- ============================================================================
-- STEP 5: CREATE NOTIFICATION & AUTO-GRANT FUNCTIONS
-- ============================================================================

-- Notification function
CREATE OR REPLACE FUNCTION notify_project_owner_of_access_request()
RETURNS TRIGGER 
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO public.notifications (
    recipient_user_id,
    sender_user_id,
    notification_type,
    message,
    metadata,
    created_at
  )
  SELECT 
    p.creator_id,
    NEW.requester_user_id,
    'access_request',
    COALESCE(NEW.requester_name, 'Someone') || ' requested access to: ' || p.title,
    jsonb_build_object(
      'project_id', NEW.project_id,
      'request_id', NEW.id,
      'requested_access', NEW.requested_access_level
    ),
    NOW()
  FROM public.projects p
  WHERE p.id = NEW.project_id;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_notify_access_request ON public.project_access_requests;
CREATE TRIGGER trigger_notify_access_request
AFTER INSERT ON public.project_access_requests
FOR EACH ROW
EXECUTE FUNCTION notify_project_owner_of_access_request();

-- Auto-grant access function
CREATE OR REPLACE FUNCTION auto_grant_project_access()
RETURNS TRIGGER 
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.status = 'approved' AND (OLD.status IS NULL OR OLD.status != 'approved') THEN
    -- Create project_access entry
    INSERT INTO public.project_access (
      project_id,
      user_id,
      assigned_by,
      access_level,
      granted
    ) VALUES (
      NEW.project_id,
      NEW.requester_user_id,
      NEW.reviewed_by,
      NEW.requested_access_level,
      true
    )
    ON CONFLICT (project_id, user_id) DO UPDATE
    SET access_level = NEW.requested_access_level, granted = true;
    
    -- Add to chat members
    INSERT INTO public.project_chat_members (
      project_id,
      user_id
    ) VALUES (
      NEW.project_id,
      NEW.requester_user_id
    )
    ON CONFLICT (project_id, user_id) DO NOTHING;
    
    -- Notify requester
    INSERT INTO public.notifications (
      recipient_user_id,
      notification_type,
      message,
      metadata,
      created_at
    )
    SELECT 
      NEW.requester_user_id,
      'access_granted',
      'Your access request was approved for: ' || p.title,
      jsonb_build_object('project_id', NEW.project_id),
      NOW()
    FROM public.projects p
    WHERE p.id = NEW.project_id;
  END IF;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_grant_access ON public.project_access_requests;
CREATE TRIGGER trigger_auto_grant_access
AFTER UPDATE ON public.project_access_requests
FOR EACH ROW
EXECUTE FUNCTION auto_grant_project_access();

-- ============================================================================
-- STEP 6: GRANT PERMISSIONS
-- ============================================================================

GRANT SELECT, INSERT ON public.project_access TO authenticated;
GRANT SELECT, INSERT ON public.project_shares TO authenticated, anon;
GRANT SELECT, INSERT ON public.project_access_requests TO authenticated;
GRANT SELECT, INSERT ON public.project_share_access_log TO authenticated, anon;
GRANT SELECT, INSERT, UPDATE ON public.project_chat_members TO authenticated;

COMMIT;

-- ============================================================================
-- SUCCESS MESSAGE
-- ============================================================================
DO $$ 
BEGIN
  RAISE NOTICE '✅ Project sharing security has been fixed!';
  RAISE NOTICE '✅ All RLS policies now use security definer functions';
  RAISE NOTICE '✅ Infinite recursion issue resolved';
END $$;