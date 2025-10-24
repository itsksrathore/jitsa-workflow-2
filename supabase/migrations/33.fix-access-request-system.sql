-- Migration: Fix Access Request System
-- Description: Fix project access request creation and notification system
-- Date: 2025-10-21

-- ==============================================
-- 1. FIX RLS POLICIES FOR PROJECT ACCESS REQUESTS
-- ==============================================

-- Drop duplicate policies
DROP POLICY IF EXISTS "Users can view access requests for their projects" ON public.project_access_requests;
DROP POLICY IF EXISTS "Users can create access requests" ON public.project_access_requests;
DROP POLICY IF EXISTS "Users can update access requests for their projects" ON public.project_access_requests;
DROP POLICY IF EXISTS "Users can delete access requests for their projects" ON public.project_access_requests;

-- Create clean policies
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

-- ==============================================
-- 2. FIX NOTIFICATION FUNCTION
-- ==============================================

-- Fix the notify_project_owner_of_access_request function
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

-- ==============================================
-- 3. CREATE HELPER FUNCTIONS
-- ==============================================

-- Create user_owns_project function if it doesn't exist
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

-- Create user_has_project_access function if it doesn't exist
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

-- Create get_user_email function if it doesn't exist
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
