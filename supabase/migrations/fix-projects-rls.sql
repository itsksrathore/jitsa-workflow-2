-- Fix RLS policies for projects table
-- This ensures users can create and manage their projects
-- Run this script in Supabase SQL Editor

-- Drop existing policies if any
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

-- Policy: Users can view projects they have access to
CREATE POLICY "Users can view projects they are part of"
ON projects
FOR SELECT
TO authenticated
USING (
  -- User created the project
  creator_id = auth.uid()
  OR
  -- User is the editor
  editor_id = auth.uid()
  OR
  -- User is the client
  client_id = auth.uid()
  OR
  -- User has been shared the project
  EXISTS (
    SELECT 1 FROM project_shares
    WHERE project_shares.project_id = projects.id
    AND project_shares.shared_with_user_id = auth.uid()
  )
  OR
  -- User is a chat member
  EXISTS (
    SELECT 1 FROM project_chat_members
    WHERE project_chat_members.project_id = projects.id
    AND project_chat_members.user_id = auth.uid()
    AND project_chat_members.is_active = true
  )
);

-- Policy: Authenticated users can create projects
CREATE POLICY "Users can create projects"
ON projects
FOR INSERT
TO authenticated
WITH CHECK (
  -- User must be the creator
  creator_id = auth.uid()
);

-- Policy: Users can update projects they have access to
CREATE POLICY "Users can update projects they are part of"
ON projects
FOR UPDATE
TO authenticated
USING (
  -- User created the project
  creator_id = auth.uid()
  OR
  -- User is the editor
  editor_id = auth.uid()
  OR
  -- User is the client
  client_id = auth.uid()
)
WITH CHECK (
  -- User created the project
  creator_id = auth.uid()
  OR
  -- User is the editor
  editor_id = auth.uid()
  OR
  -- User is the client
  client_id = auth.uid()
);

-- Policy: Users can delete projects they created
CREATE POLICY "Users can delete their own projects"
ON projects
FOR DELETE
TO authenticated
USING (
  creator_id = auth.uid()
);

-- Verify policies were created
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual 
FROM pg_policies 
WHERE tablename = 'projects';