-- ================================================
-- CRITICAL SECURITY FIX: Data Isolation (Clean Version)
-- ================================================

-- Create helper functions
CREATE OR REPLACE FUNCTION public.user_is_project_editor(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.projects p
    INNER JOIN public.editors e ON p.editor_id = e.id
    WHERE p.id = _project_id
      AND e.user_id = _user_id
  );
$$;

CREATE OR REPLACE FUNCTION public.user_is_project_client(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.projects p
    INNER JOIN public.clients c ON p.client_id = c.id
    WHERE p.id = _project_id
      AND c.user_id = _user_id
  );
$$;

CREATE OR REPLACE FUNCTION public.user_accessible_project_ids(_user_id uuid)
RETURNS TABLE(project_id uuid)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT id FROM public.projects WHERE creator_id = _user_id OR created_by = _user_id
  UNION
  SELECT p.id FROM public.projects p
  INNER JOIN public.editors e ON p.editor_id = e.id
  WHERE e.user_id = _user_id
  UNION
  SELECT p.id FROM public.projects p
  INNER JOIN public.clients c ON p.client_id = c.id
  WHERE c.user_id = _user_id
  UNION
  SELECT project_id FROM public.project_access WHERE user_id = _user_id
  UNION
  SELECT project_id FROM public.project_shares
  WHERE shared_with_user_id = _user_id
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > now());
$$;

-- Grant permissions
GRANT EXECUTE ON FUNCTION public.user_is_project_editor(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.user_is_project_client(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.user_accessible_project_ids(uuid) TO authenticated;