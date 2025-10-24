-- Create/update helper functions only (policies already exist)

-- Function to check if user is editor assigned to project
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

-- Function to check if user is client assigned to project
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

-- Function to get all project IDs user has access to
CREATE OR REPLACE FUNCTION public.user_accessible_project_ids(_user_id uuid)
RETURNS TABLE(project_id uuid)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  -- Projects created by user
  SELECT id FROM public.projects WHERE creator_id = _user_id OR created_by = _user_id
  UNION
  -- Projects where user is assigned editor
  SELECT p.id FROM public.projects p
  INNER JOIN public.editors e ON p.editor_id = e.id
  WHERE e.user_id = _user_id
  UNION
  -- Projects where user is assigned client
  SELECT p.id FROM public.projects p
  INNER JOIN public.clients c ON p.client_id = c.id
  WHERE c.user_id = _user_id
  UNION
  -- Projects with explicit access grants
  SELECT project_id FROM public.project_access WHERE user_id = _user_id
  UNION
  -- Projects with active shares
  SELECT project_id FROM public.project_shares
  WHERE shared_with_user_id = _user_id
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > now());
$$;

-- Grant permissions
GRANT EXECUTE ON FUNCTION public.user_is_project_editor(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.user_is_project_client(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.user_accessible_project_ids(uuid) TO authenticated;