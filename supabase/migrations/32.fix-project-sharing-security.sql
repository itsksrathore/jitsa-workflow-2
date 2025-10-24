-- Migration: Fix Project Sharing Security Issues
-- Description: Fix project sharing to only share specific project data, not entire profile
-- Date: 2025-10-21

-- ==============================================
-- 1. DATABASE SCHEMA FIXES
-- ==============================================

-- Add missing columns to projects table
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS rotation integer DEFAULT 0;
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS client_id uuid;
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS editor_id uuid;
ALTER TABLE public.projects ADD COLUMN IF NOT EXISTS created_by uuid;

-- Add foreign key constraints
ALTER TABLE public.projects ADD CONSTRAINT IF NOT EXISTS projects_client_id_fkey 
    FOREIGN KEY (client_id) REFERENCES public.clients(id) ON DELETE SET NULL;
ALTER TABLE public.projects ADD CONSTRAINT IF NOT EXISTS projects_editor_id_fkey 
    FOREIGN KEY (editor_id) REFERENCES public.editors(id) ON DELETE SET NULL;
ALTER TABLE public.projects ADD CONSTRAINT IF NOT EXISTS projects_created_by_fkey 
    FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

-- Add missing columns to transactions table
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS project_id uuid;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS client_id uuid;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS editor_id uuid;

-- Add foreign key constraints for transactions
ALTER TABLE public.transactions ADD CONSTRAINT IF NOT EXISTS transactions_project_id_fkey 
    FOREIGN KEY (project_id) REFERENCES public.projects(id) ON DELETE SET NULL;
ALTER TABLE public.transactions ADD CONSTRAINT IF NOT EXISTS transactions_client_id_fkey 
    FOREIGN KEY (client_id) REFERENCES public.clients(id) ON DELETE SET NULL;
ALTER TABLE public.transactions ADD CONSTRAINT IF NOT EXISTS transactions_editor_id_fkey 
    FOREIGN KEY (editor_id) REFERENCES public.editors(id) ON DELETE SET NULL;

-- Add missing columns to editors table
ALTER TABLE public.editors ADD COLUMN IF NOT EXISTS user_id uuid;
ALTER TABLE public.editors ADD CONSTRAINT IF NOT EXISTS editors_user_id_fkey 
    FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

-- Add missing columns to clients table
ALTER TABLE public.clients ADD COLUMN IF NOT EXISTS user_id uuid;
ALTER TABLE public.clients ADD CONSTRAINT IF NOT EXISTS clients_user_id_fkey 
    FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

-- Add missing columns to project_shares table
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS shared_by uuid;
ALTER TABLE public.project_shares ADD CONSTRAINT IF NOT EXISTS project_shares_shared_by_fkey 
    FOREIGN KEY (shared_by) REFERENCES auth.users(id) ON DELETE CASCADE;

-- ==============================================
-- 2. CREATE MISSING UNIQUE INDEXES
-- ==============================================

-- Create unique indexes for ON CONFLICT operations
CREATE UNIQUE INDEX IF NOT EXISTS project_chat_members_project_id_user_id_key
ON public.project_chat_members(project_id, user_id);

CREATE UNIQUE INDEX IF NOT EXISTS project_chat_members_project_id_guest_name_key
ON public.project_chat_members(project_id, guest_name);

CREATE UNIQUE INDEX IF NOT EXISTS conversations_project_id_key
ON public.conversations(project_id);

-- ==============================================
-- 3. FIX RLS POLICIES FOR PROJECTS
-- ==============================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view projects they created or are assigned to" ON public.projects;
DROP POLICY IF EXISTS "Users can create projects" ON public.projects;
DROP POLICY IF EXISTS "Users can update projects they created or are assigned to" ON public.projects;
DROP POLICY IF EXISTS "Users can delete projects they created" ON public.projects;

-- Create new policies
CREATE POLICY "Users can view projects they created or are assigned to"
ON public.projects FOR SELECT
USING (
    created_by = auth.uid() OR
    EXISTS (SELECT 1 FROM public.editors WHERE id = projects.editor_id AND user_id = auth.uid()) OR
    EXISTS (SELECT 1 FROM public.clients WHERE id = projects.client_id AND user_id = auth.uid()) OR
    EXISTS (
        SELECT 1 FROM public.project_shares
        WHERE project_id = projects.id
        AND shared_with_email = public.get_user_email(auth.uid())
    )
);

CREATE POLICY "Users can create projects"
ON public.projects FOR INSERT
WITH CHECK (created_by = auth.uid());

CREATE POLICY "Users can update projects they created or are assigned to"
ON public.projects FOR UPDATE
USING (
    created_by = auth.uid() OR
    EXISTS (SELECT 1 FROM public.editors WHERE id = projects.editor_id AND user_id = auth.uid()) OR
    EXISTS (SELECT 1 FROM public.clients WHERE id = projects.client_id AND user_id = auth.uid())
)
WITH CHECK (
    created_by = auth.uid() OR
    EXISTS (SELECT 1 FROM public.editors WHERE id = projects.editor_id AND user_id = auth.uid()) OR
    EXISTS (SELECT 1 FROM public.clients WHERE id = projects.client_id AND user_id = auth.uid())
);

CREATE POLICY "Users can delete projects they created"
ON public.projects FOR DELETE
USING (created_by = auth.uid());

-- ==============================================
-- 4. FIX RLS POLICIES FOR CONVERSATIONS
-- ==============================================

-- Drop existing policies
DROP POLICY IF EXISTS "Users can view accessible conversations" ON conversations;
DROP POLICY IF EXISTS "Users can create conversations" ON conversations;
DROP POLICY IF EXISTS "Users can update accessible conversations" ON conversations;
DROP POLICY IF EXISTS "Users can delete accessible conversations" ON conversations;

-- Create new policies
CREATE POLICY "Users can view accessible conversations"
ON conversations
FOR SELECT
TO authenticated
USING (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

CREATE POLICY "Users can create conversations"
ON conversations
FOR INSERT
TO authenticated
WITH CHECK (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

CREATE POLICY "Users can update accessible conversations"
ON conversations
FOR UPDATE
TO authenticated
USING (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
)
WITH CHECK (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

CREATE POLICY "Users can delete accessible conversations"
ON conversations
FOR DELETE
TO authenticated
USING (
  project_id IS NULL
  OR public.user_has_project_access(auth.uid(), project_id)
);

-- ==============================================
-- 5. FIX TRIGGER FUNCTION
-- ==============================================

-- Fix the auto_add_project_members_to_chat function
CREATE OR REPLACE FUNCTION public.auto_add_project_members_to_chat()
RETURNS TRIGGER AS $$
BEGIN
  -- Add project creator to chat (only if exists in profiles)
  IF EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.creator_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    VALUES (NEW.id, NEW.creator_id)
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;

  -- Add editor to chat (only if exists in profiles)
  IF NEW.editor_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.editor_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    VALUES (NEW.id, NEW.editor_id)
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;

  -- Add client to chat (only if exists in profiles)
  IF NEW.client_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.client_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    VALUES (NEW.id, NEW.client_id)
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;

  -- Create conversation for the project
  INSERT INTO public.conversations (project_id, name, is_group)
  VALUES (NEW.id, 'Project Chat', true)
  ON CONFLICT (project_id) DO NOTHING;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER; -- CRITICAL: Added SECURITY DEFINER
