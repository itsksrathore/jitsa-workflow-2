-- Migration: Complete Project Sharing System Fix
-- Description: Final migration to ensure all project sharing issues are resolved
-- Date: 2025-10-21

-- ==============================================
-- 1. ENSURE ALL REQUIRED TABLES EXIST
-- ==============================================

-- Create project_shares table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.project_shares (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  shared_by uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  shared_with_user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  shared_with_email text,
  share_token text UNIQUE NOT NULL,
  access_level text DEFAULT 'view' CHECK (access_level IN ('view', 'edit', 'chat', 'admin', 'owner')),
  is_active boolean DEFAULT true,
  expires_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT NOW(),
  updated_at timestamp with time zone DEFAULT NOW()
);

-- Create project_access_requests table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.project_access_requests (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  share_token text NOT NULL,
  requester_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  requester_email text,
  requester_name text,
  requested_access_level text NOT NULL CHECK (requested_access_level IN ('view', 'edit', 'chat', 'admin')),
  message text,
  status text DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT NOW(),
  updated_at timestamp with time zone DEFAULT NOW()
);

-- Create project_share_access_logs table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.project_share_access_logs (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  share_id uuid REFERENCES public.project_shares(id) ON DELETE CASCADE,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  guest_identifier text,
  ip_address inet,
  user_agent text,
  accessed_at timestamp with time zone DEFAULT NOW()
);

-- ==============================================
-- 2. ENABLE ROW LEVEL SECURITY
-- ==============================================

ALTER TABLE public.project_shares ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_access_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_share_access_logs ENABLE ROW LEVEL SECURITY;

-- ==============================================
-- 3. CREATE ALL REQUIRED FUNCTIONS
-- ==============================================

-- User owns project function
CREATE OR REPLACE FUNCTION public.user_owns_project(_user_id uuid, _project_id uuid)
RETURNS boolean AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM public.projects
    WHERE id = _project_id
      AND creator_id = _user_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- User has project access function
CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id uuid, _project_id uuid)
RETURNS boolean AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM public.projects
    WHERE id = _project_id
      AND (
        creator_id = _user_id
        OR editor_id IN (SELECT id FROM public.editors WHERE user_id = _user_id)
        OR client_id IN (SELECT id FROM public.clients WHERE user_id = _user_id)
        OR EXISTS (
          SELECT 1 FROM public.project_shares
          WHERE project_id = _project_id
          AND shared_with_email = public.get_user_email(_user_id)
        )
      )
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get user email function
CREATE OR REPLACE FUNCTION public.get_user_email(_user_id uuid)
RETURNS text AS $$
BEGIN
  RETURN (
    SELECT email
    FROM auth.users
    WHERE id = _user_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Validate share token function
CREATE OR REPLACE FUNCTION public.validate_share_token(_token text)
RETURNS boolean AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM public.project_shares
    WHERE share_token = _token
      AND is_active = true
      AND (expires_at IS NULL OR expires_at > NOW())
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get share info function
CREATE OR REPLACE FUNCTION public.get_share_info(_token text)
RETURNS jsonb AS $$
DECLARE
  share_data jsonb;
BEGIN
  SELECT to_jsonb(ps.*) INTO share_data
  FROM public.project_shares ps
  WHERE ps.share_token = _token
    AND ps.is_active = true
    AND (ps.expires_at IS NULL OR ps.expires_at > NOW());
  
  RETURN share_data;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ==============================================
-- 4. CREATE ALL REQUIRED POLICIES
-- ==============================================

-- Project shares policies
DROP POLICY IF EXISTS "Public can view active shares" ON public.project_shares;
DROP POLICY IF EXISTS "Users can create shares for owned projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can delete shares for owned projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can update shares for owned projects" ON public.project_shares;

CREATE POLICY "Public can view active shares"
ON public.project_shares FOR SELECT
TO anon, authenticated
USING (is_active = true);

CREATE POLICY "Users can create shares for owned projects"
ON public.project_shares FOR INSERT
TO authenticated
WITH CHECK (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can delete shares for owned projects"
ON public.project_shares FOR DELETE
TO authenticated
USING (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can update shares for owned projects"
ON public.project_shares FOR UPDATE
TO authenticated
USING (public.user_owns_project(auth.uid(), project_id))
WITH CHECK (public.user_owns_project(auth.uid(), project_id));

-- Project access requests policies
DROP POLICY IF EXISTS "Users can view access requests for their projects" ON public.project_access_requests;
DROP POLICY IF EXISTS "Users can create access requests" ON public.project_access_requests;
DROP POLICY IF EXISTS "Users can update access requests for their projects" ON public.project_access_requests;
DROP POLICY IF EXISTS "Users can delete access requests for their projects" ON public.project_access_requests;

CREATE POLICY "Users can view access requests for their projects"
ON public.project_access_requests FOR SELECT
USING (
  EXISTS (
    SELECT 1 FROM public.projects 
    WHERE id = project_access_requests.project_id 
    AND (created_by = auth.uid() OR editor_id IN (
      SELECT id FROM public.editors WHERE user_id = auth.uid()
    ) OR client_id IN (
      SELECT id FROM public.clients WHERE user_id = auth.uid()
    ))
  )
  OR requester_user_id = auth.uid()
);

CREATE POLICY "Users can create access requests"
ON public.project_access_requests FOR INSERT
WITH CHECK (requester_user_id = auth.uid());

CREATE POLICY "Users can update access requests for their projects"
ON public.project_access_requests FOR UPDATE
USING (
  EXISTS (
    SELECT 1 FROM public.projects 
    WHERE id = project_access_requests.project_id 
    AND (created_by = auth.uid() OR editor_id IN (
      SELECT id FROM public.editors WHERE user_id = auth.uid()
    ) OR client_id IN (
      SELECT id FROM public.clients WHERE user_id = auth.uid()
    ))
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.projects 
    WHERE id = project_access_requests.project_id 
    AND (created_by = auth.uid() OR editor_id IN (
      SELECT id FROM public.editors WHERE user_id = auth.uid()
    ) OR client_id IN (
      SELECT id FROM public.clients WHERE user_id = auth.uid()
    ))
  )
);

CREATE POLICY "Users can delete access requests for their projects"
ON public.project_access_requests FOR DELETE
USING (
  EXISTS (
    SELECT 1 FROM public.projects 
    WHERE id = project_access_requests.project_id 
    AND (created_by = auth.uid() OR editor_id IN (
      SELECT id FROM public.editors WHERE user_id = auth.uid()
    ) OR client_id IN (
      SELECT id FROM public.clients WHERE user_id = auth.uid()
    ))
  )
  OR requester_user_id = auth.uid()
);

-- Project share access logs policies
DROP POLICY IF EXISTS "Users can view their own access logs" ON public.project_share_access_logs;
DROP POLICY IF EXISTS "Anyone can insert access logs" ON public.project_share_access_logs;

CREATE POLICY "Users can view their own access logs"
ON public.project_share_access_logs FOR SELECT
TO authenticated
USING (user_id = auth.uid());

CREATE POLICY "Anyone can insert access logs"
ON public.project_share_access_logs FOR INSERT
TO anon, authenticated
WITH CHECK (true);

-- ==============================================
-- 5. CREATE REQUIRED INDEXES
-- ==============================================

-- Project shares indexes
CREATE INDEX IF NOT EXISTS idx_project_shares_token ON public.project_shares(share_token);
CREATE INDEX IF NOT EXISTS idx_project_shares_active ON public.project_shares(is_active);
CREATE INDEX IF NOT EXISTS idx_project_shares_project_id ON public.project_shares(project_id);

-- Project access requests indexes
CREATE INDEX IF NOT EXISTS idx_project_access_requests_project_id ON public.project_access_requests(project_id);
CREATE INDEX IF NOT EXISTS idx_project_access_requests_requester ON public.project_access_requests(requester_user_id);
CREATE INDEX IF NOT EXISTS idx_project_access_requests_status ON public.project_access_requests(status);

-- Project share access logs indexes
CREATE INDEX IF NOT EXISTS idx_project_share_access_logs_share_id ON public.project_share_access_logs(share_id);
CREATE INDEX IF NOT EXISTS idx_project_share_access_logs_user_id ON public.project_share_access_logs(user_id);
CREATE INDEX IF NOT EXISTS idx_project_share_access_logs_accessed_at ON public.project_share_access_logs(accessed_at);

-- ==============================================
-- 6. CREATE TRIGGERS
-- ==============================================

-- Trigger for project access request notifications
CREATE OR REPLACE FUNCTION notify_project_owner_of_access_request()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.notifications (
    user_id,
    title,
    message,
    type,
    link,
    priority,
    created_at
  )
  SELECT 
    p.creator_id,
    'New Access Request',
    COALESCE(NEW.requester_name, 'Someone') || ' requested access to: ' || p.title,
    'access_request',
    '/projects/' || NEW.project_id,
    'high',
    NOW()
  FROM public.projects p
  WHERE p.id = NEW.project_id;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger if it doesn't exist
DROP TRIGGER IF EXISTS trigger_notify_access_request ON public.project_access_requests;
CREATE TRIGGER trigger_notify_access_request
  AFTER INSERT ON public.project_access_requests
  FOR EACH ROW
  EXECUTE FUNCTION notify_project_owner_of_access_request();

-- ==============================================
-- 7. ADD COMMENTS FOR DOCUMENTATION
-- ==============================================

COMMENT ON TABLE public.project_shares IS 'Stores project sharing information with access tokens';
COMMENT ON TABLE public.project_access_requests IS 'Stores requests for project access from shared links';
COMMENT ON TABLE public.project_share_access_logs IS 'Logs access to shared projects for analytics';

COMMENT ON COLUMN public.project_shares.share_token IS 'Unique token for accessing shared project';
COMMENT ON COLUMN public.project_shares.access_level IS 'Level of access: view, edit, chat, admin';
COMMENT ON COLUMN public.project_shares.is_active IS 'Whether the share link is currently active';
COMMENT ON COLUMN public.project_shares.expires_at IS 'Optional expiration date for the share link';

COMMENT ON COLUMN public.project_access_requests.requested_access_level IS 'Level of access requested by user';
COMMENT ON COLUMN public.project_access_requests.status IS 'Status of the access request: pending, approved, rejected';

COMMENT ON COLUMN public.project_share_access_logs.guest_identifier IS 'Identifier for non-authenticated users';
COMMENT ON COLUMN public.project_share_access_logs.user_agent IS 'Browser user agent string';
COMMENT ON COLUMN public.project_share_access_logs.ip_address IS 'IP address of the user accessing the share';
