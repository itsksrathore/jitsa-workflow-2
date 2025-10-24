-- Fix RLS policies for conversations table
-- This fixes the "new row violates row-level security policy" error when creating projects
-- Run this script in Supabase SQL Editor

-- Drop existing policies if any
DROP POLICY IF EXISTS "Users can view conversations they are part of" ON conversations;
DROP POLICY IF EXISTS "Users can create conversations for their projects" ON conversations;
DROP POLICY IF EXISTS "Users can update their conversations" ON conversations;
DROP POLICY IF EXISTS "Users can delete their conversations" ON conversations;
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON conversations;
DROP POLICY IF EXISTS "Enable read access for all users" ON conversations;

-- Enable RLS
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view conversations for projects they have access to
CREATE POLICY "Users can view conversations they are part of"
ON conversations
FOR SELECT
TO authenticated
USING (
  -- User created the project
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.creator_id = auth.uid()
  )
  OR
  -- User is the editor
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.editor_id = auth.uid()
  )
  OR
  -- User is the client
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.client_id = auth.uid()
  )
  OR
  -- User is a chat member
  EXISTS (
    SELECT 1 FROM project_chat_members
    WHERE project_chat_members.project_id = conversations.project_id
    AND project_chat_members.user_id = auth.uid()
    AND project_chat_members.is_active = true
  )
);

-- Policy: Authenticated users can create conversations for their projects
-- This is CRITICAL for allowing project creation
CREATE POLICY "Users can create conversations for their projects"
ON conversations
FOR INSERT
TO authenticated
WITH CHECK (
  -- Allow if user has access to the project
  project_id IS NOT NULL 
  AND (
    -- User created the project
    EXISTS (
      SELECT 1 FROM projects 
      WHERE projects.id = conversations.project_id 
      AND projects.creator_id = auth.uid()
    )
    OR
    -- User is the editor
    EXISTS (
      SELECT 1 FROM projects 
      WHERE projects.id = conversations.project_id 
      AND projects.editor_id = auth.uid()
    )
    OR
    -- User is the client
    EXISTS (
      SELECT 1 FROM projects 
      WHERE projects.id = conversations.project_id 
      AND projects.client_id = auth.uid()
    )
  )
  OR
  -- Allow creating conversations without project_id (for direct messages, etc.)
  project_id IS NULL
);

-- Policy: Users can update conversations they have access to
CREATE POLICY "Users can update their conversations"
ON conversations
FOR UPDATE
TO authenticated
USING (
  -- User created the project
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.creator_id = auth.uid()
  )
  OR
  -- User is the editor
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.editor_id = auth.uid()
  )
  OR
  -- User is the client
  EXISTS (
    SELECT 1 FROM projects 
    WHERE projects.id = conversations.project_id 
    AND projects.client_id = auth.uid()
  )
);

-- Policy: Users can delete conversations for projects they created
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

-- Verify policies were created
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual 
FROM pg_policies 
WHERE tablename = 'conversations';