-- =====================================================
-- COMPLETE RLS FIX FOR PROJECT CREATION ISSUE
-- =====================================================
-- This script fixes the "new row violates row-level security policy" error
-- Run this entire script in Supabase SQL Editor
-- =====================================================

-- =====================================================
-- 1. FIX PROJECTS TABLE RLS
-- =====================================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view their own projects" ON projects;
DROP POLICY IF EXISTS "Users can view projects they are part of" ON projects;
DROP POLICY IF EXISTS "Users can insert their own projects" ON projects;
DROP POLICY IF EXISTS "Users can create projects" ON projects;
DROP POLICY IF EXISTS "Users can update their own projects" ON projects;
DROP POLICY IF EXISTS "Users can update projects they are part of" ON projects;
DROP POLICY IF EXISTS "Users can delete their own projects" ON projects;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON projects;
DROP POLICY IF EXISTS "Enable read access for all users" ON projects;

-- Enable RLS
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;

-- SELECT policy
CREATE POLICY "Users can view projects they are part of"
ON projects
FOR SELECT
TO authenticated
USING (
  creator_id = auth.uid()
  OR editor_id = auth.uid()
  OR client_id = auth.uid()
  OR EXISTS (
    SELECT 1 FROM project_shares
    WHERE project_shares.project_id = projects.id
    AND project_shares.shared_with_user_id = auth.uid()
  )
  OR EXISTS (
    SELECT 1 FROM project_chat_members
    WHERE project_chat_members.project_id = projects.id
    AND project_chat_members.user_id = auth.uid()
    AND project_chat_members.is_active = true
  )
);

-- INSERT policy - CRITICAL for project creation
CREATE POLICY "Users can create projects"
ON projects
FOR INSERT
TO authenticated
WITH CHECK (
  creator_id = auth.uid()
);

-- UPDATE policy
CREATE POLICY "Users can update projects they are part of"
ON projects
FOR UPDATE
TO authenticated
USING (
  creator_id = auth.uid()
  OR editor_id = auth.uid()
  OR client_id = auth.uid()
)
WITH CHECK (
  creator_id = auth.uid()
  OR editor_id = auth.uid()
  OR client_id = auth.uid()
);

-- DELETE policy
CREATE POLICY "Users can delete their own projects"
ON projects
FOR DELETE
TO authenticated
USING (
  creator_id = auth.uid()
);

-- =====================================================
-- 2. FIX CONVERSATIONS TABLE RLS
-- =====================================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view conversations they are part of" ON conversations;
DROP POLICY IF EXISTS "Users can create conversations for their projects" ON conversations;
DROP POLICY IF EXISTS "Users can update their conversations" ON conversations;
DROP POLICY IF EXISTS "Users can delete their conversations" ON conversations;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON conversations;
DROP POLICY IF EXISTS "Enable read access for all users" ON conversations;

-- Enable RLS
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;

-- SELECT policy
CREATE POLICY "Users can view conversations they are part of"
ON conversations
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND (
      projects.creator_id = auth.uid()
      OR projects.editor_id = auth.uid()
      OR projects.client_id = auth.uid()
    )
  )
  OR EXISTS (
    SELECT 1 FROM project_chat_members
    WHERE project_chat_members.project_id = conversations.project_id
    AND project_chat_members.user_id = auth.uid()
    AND project_chat_members.is_active = true
  )
  OR project_id IS NULL  -- Allow viewing conversations without project_id
);

-- INSERT policy - CRITICAL for auto-creating conversations
CREATE POLICY "Users can create conversations for their projects"
ON conversations
FOR INSERT
TO authenticated
WITH CHECK (
  -- Allow if creating conversation for a project user has access to
  (
    project_id IS NOT NULL 
    AND EXISTS (
      SELECT 1 FROM projects 
      WHERE projects.id = conversations.project_id 
      AND (
        projects.creator_id = auth.uid()
        OR projects.editor_id = auth.uid()
        OR projects.client_id = auth.uid()
      )
    )
  )
  OR
  -- Allow creating conversations without project_id
  project_id IS NULL
);

-- UPDATE policy
CREATE POLICY "Users can update their conversations"
ON conversations
FOR UPDATE
TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND (
      projects.creator_id = auth.uid()
      OR projects.editor_id = auth.uid()
      OR projects.client_id = auth.uid()
    )
  )
);

-- DELETE policy
CREATE POLICY "Users can delete their conversations"
ON conversations
FOR DELETE
TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.creator_id = auth.uid()
  )
);

-- =====================================================
-- 3. VERIFY POLICIES
-- =====================================================

-- Show all policies for projects table
SELECT 
  schemaname, 
  tablename, 
  policyname, 
  permissive, 
  roles, 
  cmd 
FROM pg_policies 
WHERE tablename = 'projects'
ORDER BY cmd, policyname;

-- Show all policies for conversations table
SELECT 
  schemaname, 
  tablename, 
  policyname, 
  permissive, 
  roles, 
  cmd 
FROM pg_policies 
WHERE tablename = 'conversations'
ORDER BY cmd, policyname;

-- =====================================================
-- DONE! Now try creating a project again
-- =====================================================