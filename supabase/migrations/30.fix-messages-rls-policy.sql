-- Fix Messages RLS Policy
-- Problem: Current policy allows all authenticated users to view all messages
-- This causes permission issues and should be more restrictive

-- First, drop the old policy
DROP POLICY IF EXISTS "Users can view messages in their projects" ON public.messages;

-- Create a proper policy that checks project access
-- User can view messages if:
-- 1. User is the sender
-- 2. OR User is the project creator
CREATE POLICY "Users can view messages in accessible projects"
  ON public.messages 
  FOR SELECT
  USING (
    auth.uid() IS NOT NULL 
    AND (
      -- User is the sender
      sender_id = auth.uid()
      OR
      -- User is the project creator
      EXISTS (
        SELECT 1 FROM projects p
        WHERE p.id = messages.project_id
        AND p.creator_id = auth.uid()
      )
    )
  );

-- Update policy for creating messages
DROP POLICY IF EXISTS "Users can create messages" ON public.messages;

CREATE POLICY "Users can create messages in authorized projects"
  ON public.messages 
  FOR INSERT
  WITH CHECK (
    auth.uid() = sender_id
    AND EXISTS (
      SELECT 1 FROM projects p
      WHERE p.id = project_id
      AND p.creator_id = auth.uid()
    )
  );

-- Allow users to update their own messages
DROP POLICY IF EXISTS "Users can update their own messages" ON public.messages;

CREATE POLICY "Users can update their own messages"
  ON public.messages
  FOR UPDATE
  USING (auth.uid() = sender_id)
  WITH CHECK (auth.uid() = sender_id);

-- Allow users to delete their own messages
DROP POLICY IF EXISTS "Users can delete their own messages" ON public.messages;

CREATE POLICY "Users can delete their own messages"
  ON public.messages
  FOR DELETE
  USING (auth.uid() = sender_id);
