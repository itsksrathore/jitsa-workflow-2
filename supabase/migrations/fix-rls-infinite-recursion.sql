-- =====================================================
-- FIX INFINITE RECURSION IN RLS POLICIES
-- =====================================================
-- This script fixes "infinite recursion detected" errors
-- by using security definer functions instead of direct table joins
-- Run this in Supabase SQL Editor
-- =====================================================

-- =====================================================
-- 1. CREATE SECURITY DEFINER FUNCTIONS
-- =====================================================

-- Function to check if user has access to a project
CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM projects
    WHERE id = _project_id
    AND (
      creator_id = _user_id
      OR editor_id = _user_id
      OR client_id = _user_id
    )
  )
  OR EXISTS (
    SELECT 1 FROM project_shares
    WHERE project_id = _project_id
    AND shared_with_user_id = _user_id
  )
  OR EXISTS (
    SELECT 1 FROM project_chat_members
    WHERE project_id = _project_id
    AND user_id = _user_id
    AND is_active = true
  )
$$;

-- Function to check if user is project creator
CREATE OR REPLACE FUNCTION public.user_is_project_creator(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM projects
    WHERE id = _project_id
    AND creator_id = _user_id
  )
$$;

-- Function to check if user is project member (creator, editor, or client)
CREATE OR REPLACE FUNCTION public.user_is_project_member(_user_id uuid, _project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM projects
    WHERE id = _project_id
    AND (
      creator_id = _user_id
      OR editor_id = _user_id
      OR client_id = _user_id
    )
  )
$$;

-- =====================================================
-- 2. FIX PROJECTS TABLE RLS POLICIES
-- =====================================================

-- Drop ALL existing policies on projects
DROP POLICY IF EXISTS "Users can view their own projects" ON projects;
DROP POLICY IF EXISTS "Users can view projects they are part of" ON projects;
DROP POLICY IF EXISTS "Users can insert their own projects" ON projects;
DROP POLICY IF EXISTS "Users can create projects" ON projects;
DROP POLICY IF EXISTS "Users can update their own projects" ON projects;
DROP POLICY IF EXISTS "Users can update projects they are part of" ON projects;
DROP POLICY IF EXISTS "Users can delete their own projects" ON projects;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON projects;
DROP POLICY IF EXISTS "Enable read access for all users" ON projects;
-- Also drop policies created by this script (idempotent)
DROP POLICY IF EXISTS "Users can view accessible projects" ON projects;
DROP POLICY IF EXISTS "Users can update their projects" ON projects;
DROP POLICY IF EXISTS "Users can delete their projects" ON projects;

-- Enable RLS
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;

-- SELECT policy using security definer function
CREATE POLICY "Users can view accessible projects"
ON projects
FOR SELECT
TO authenticated
USING (
  public.user_has_project_access(auth.uid(), id)
);

-- INSERT policy - simple check, user must be creator
CREATE POLICY "Users can create projects"
ON projects
FOR INSERT
TO authenticated
WITH CHECK (
  creator_id = auth.uid()
);

-- UPDATE policy using security definer function
CREATE POLICY "Users can update their projects"
ON projects
FOR UPDATE
TO authenticated
USING (
  public.user_is_project_member(auth.uid(), id)
)
WITH CHECK (
  public.user_is_project_member(auth.uid(), id)
);

-- DELETE policy - only creator can delete
CREATE POLICY "Users can delete their projects"
ON projects
FOR DELETE
TO authenticated
USING (
  public.user_is_project_creator(auth.uid(), id)
);

-- =====================================================
-- 3. FIX PROJECT_SHARES TABLE RLS POLICIES
-- =====================================================

-- Drop existing policies on project_shares
DROP POLICY IF EXISTS "Users can view shares for their projects" ON project_shares;
DROP POLICY IF EXISTS "Users can create shares for their projects" ON project_shares;
DROP POLICY IF EXISTS "Users can update shares for their projects" ON project_shares;
DROP POLICY IF EXISTS "Users can delete shares for their projects" ON project_shares;
DROP POLICY IF EXISTS "Users can view shares they received" ON project_shares;
-- Also drop policy created by this script (idempotent)
DROP POLICY IF EXISTS "Users can view relevant shares" ON project_shares;

-- Enable RLS
ALTER TABLE project_shares ENABLE ROW LEVEL SECURITY;

-- SELECT policy
CREATE POLICY "Users can view relevant shares"
ON project_shares
FOR SELECT
TO authenticated
USING (
  -- User is the one who shared (project creator/member)
  public.user_is_project_member(auth.uid(), project_id)
  OR
  -- User is the recipient
  shared_with_user_id = auth.uid()
);

-- INSERT policy
CREATE POLICY "Users can create shares for their projects"
ON project_shares
FOR INSERT
TO authenticated
WITH CHECK (
  public.user_is_project_member(auth.uid(), project_id)
);

-- UPDATE policy
CREATE POLICY "Users can update shares for their projects"
ON project_shares
FOR UPDATE
TO authenticated
USING (
  public.user_is_project_member(auth.uid(), project_id)
)
WITH CHECK (
  public.user_is_project_member(auth.uid(), project_id)
);

-- DELETE policy
CREATE POLICY "Users can delete shares for their projects"
ON project_shares
FOR DELETE
TO authenticated
USING (
  public.user_is_project_member(auth.uid(), project_id)
);

-- =====================================================
-- 4. FIX CONVERSATIONS TABLE RLS POLICIES
-- =====================================================

-- Drop existing policies on conversations
DROP POLICY IF EXISTS "Users can view conversations they are part of" ON conversations;
DROP POLICY IF EXISTS "Users can create conversations for their projects" ON conversations;
DROP POLICY IF EXISTS "Users can update their conversations" ON conversations;
DROP POLICY IF EXISTS "Users can delete their conversations" ON conversations;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON conversations;
DROP POLICY IF EXISTS "Enable read access for all users" ON conversations;
-- Also drop policies created by this script (idempotent)
DROP POLICY IF EXISTS "Users can view accessible conversations" ON conversations;
DROP POLICY IF EXISTS "Users can create conversations" ON conversations;
DROP POLICY IF EXISTS "Users can update accessible conversations" ON conversations;

-- Enable RLS
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;

-- SELECT policy
CREATE POLICY "Users can view accessible conversations"
ON conversations
FOR SELECT
TO authenticated
USING (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

-- INSERT policy
CREATE POLICY "Users can create conversations"
ON conversations
FOR INSERT
TO authenticated
WITH CHECK (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

-- UPDATE policy
CREATE POLICY "Users can update accessible conversations"
ON conversations
FOR UPDATE
TO authenticated
USING (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

-- DELETE policy
CREATE POLICY "Users can delete their conversations"
ON conversations
FOR DELETE
TO authenticated
USING (
  project_id IS NULL
  OR public.user_is_project_creator(auth.uid(), project_id)
);

-- =====================================================
-- 5. FIX MESSAGES TABLE RLS POLICIES
-- =====================================================

-- Drop existing policies on messages
DROP POLICY IF EXISTS "Users can view their messages" ON messages;
DROP POLICY IF EXISTS "Users can insert their messages" ON messages;
DROP POLICY IF EXISTS "Users can update their messages" ON messages;
DROP POLICY IF EXISTS "Users can delete their messages" ON messages;
-- Also drop policies created by this script (idempotent)
DROP POLICY IF EXISTS "Users can view relevant messages" ON messages;
DROP POLICY IF EXISTS "Users can send messages" ON messages;
DROP POLICY IF EXISTS "Users can update message status" ON messages;
DROP POLICY IF EXISTS "Users can delete their sent messages" ON messages;

-- Enable RLS
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;

-- SELECT policy
CREATE POLICY "Users can view relevant messages"
ON messages
FOR SELECT
TO authenticated
USING (
  -- User is sender or recipient
  sender_id = auth.uid()
  OR recipient_id = auth.uid()
  OR
  -- User has access to the project (for project chats)
  (
    project_id IS NOT NULL
    AND public.user_has_project_access(auth.uid(), project_id)
  )
);

-- INSERT policy
CREATE POLICY "Users can send messages"
ON messages
FOR INSERT
TO authenticated
WITH CHECK (
  sender_id = auth.uid()
  AND (
    project_id IS NULL
    OR public.user_has_project_access(auth.uid(), project_id)
  )
);

-- UPDATE policy (for read status, etc.)
CREATE POLICY "Users can update message status"
ON messages
FOR UPDATE
TO authenticated
USING (
  recipient_id = auth.uid()
  OR sender_id = auth.uid()
);

-- DELETE policy
CREATE POLICY "Users can delete their sent messages"
ON messages
FOR DELETE
TO authenticated
USING (
  sender_id = auth.uid()
);

-- =====================================================
-- 6. FIX PROJECT_CHAT_MEMBERS TABLE RLS POLICIES
-- =====================================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view chat members" ON project_chat_members;
DROP POLICY IF EXISTS "Users can manage chat members" ON project_chat_members;
-- Also drop policies created by this script (idempotent)
DROP POLICY IF EXISTS "Project members can add chat members" ON project_chat_members;
DROP POLICY IF EXISTS "Project members can update chat members" ON project_chat_members;
DROP POLICY IF EXISTS "Project members can remove chat members" ON project_chat_members;

-- Enable RLS
ALTER TABLE project_chat_members ENABLE ROW LEVEL SECURITY;

-- SELECT policy
CREATE POLICY "Users can view chat members"
ON project_chat_members
FOR SELECT
TO authenticated
USING (
  public.user_has_project_access(auth.uid(), project_id)
);

-- INSERT policy
CREATE POLICY "Project members can add chat members"
ON project_chat_members
FOR INSERT
TO authenticated
WITH CHECK (
  public.user_is_project_member(auth.uid(), project_id)
);

-- UPDATE policy
CREATE POLICY "Project members can update chat members"
ON project_chat_members
FOR UPDATE
TO authenticated
USING (
  public.user_is_project_member(auth.uid(), project_id)
);

-- DELETE policy
CREATE POLICY "Project members can remove chat members"
ON project_chat_members
FOR DELETE
TO authenticated
USING (
  public.user_is_project_member(auth.uid(), project_id)
);

-- =====================================================
-- 7. VERIFY POLICIES
-- =====================================================

-- Show all policies for projects table
SELECT 
  schemaname, 
  tablename, 
  policyname, 
  cmd 
FROM pg_policies 
WHERE tablename IN ('projects', 'project_shares', 'conversations', 'messages', 'project_chat_members')
ORDER BY tablename, cmd, policyname;

-- =====================================================
-- DONE! RLS policies are now fixed with security definer functions
-- This eliminates infinite recursion issues
-- =====================================================
