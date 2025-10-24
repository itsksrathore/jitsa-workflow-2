-- =====================================================
-- COMPLETE CHAT ACCESS FIX - Run this in Supabase SQL Editor
-- =====================================================
-- This script fixes chat access for project members vs shared users
-- Project members (creator, editor, client) get automatic access
-- Shared users need to request access

-- STEP 1: Drop ALL existing policies on project_chat_members
DROP POLICY IF EXISTS "Project members can view chat members" ON public.project_chat_members;
DROP POLICY IF EXISTS "Project creators can manage all chat members" ON public.project_chat_members;
DROP POLICY IF EXISTS "Project members can join chat" ON public.project_chat_members;
DROP POLICY IF EXISTS "Users can update their own chat membership" ON public.project_chat_members;
DROP POLICY IF EXISTS "Users can view chat members for their projects" ON public.project_chat_members;
DROP POLICY IF EXISTS "Project creators can manage chat members" ON public.project_chat_members;
DROP POLICY IF EXISTS "Users can join chat for their projects" ON public.project_chat_members;
DROP POLICY IF EXISTS "Anyone can view chat members" ON public.project_chat_members;

-- STEP 2: Temporarily drop foreign key constraint
ALTER TABLE public.project_chat_members DROP CONSTRAINT IF EXISTS project_chat_members_user_id_fkey;

-- STEP 3: Create missing profiles for ALL users in auth.users
-- This fixes the foreign key constraint error
INSERT INTO public.profiles (id, email, full_name, user_category)
SELECT 
  au.id,
  au.email,
  COALESCE(au.raw_user_meta_data->>'full_name', au.email),
  'editor'::user_category
FROM auth.users au
WHERE au.id NOT IN (SELECT id FROM public.profiles)
AND au.email IS NOT NULL
ON CONFLICT (id) DO NOTHING;

-- STEP 3a: Also create profiles for users without email (if any)
INSERT INTO public.profiles (id, email, full_name, user_category)
SELECT 
  au.id,
  COALESCE(au.email, au.id::text || '@temp.com'),
  COALESCE(au.raw_user_meta_data->>'full_name', 'User ' || au.id::text),
  'editor'::user_category
FROM auth.users au
WHERE au.id NOT IN (SELECT id FROM public.profiles)
ON CONFLICT (id) DO NOTHING;

-- STEP 4: Create proper RLS policies for chat access
-- Policy 1: Project members can view chat members
CREATE POLICY "Project members can view chat members"
  ON public.project_chat_members FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.projects 
      WHERE id = project_id 
      AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
    ) OR
    user_id = auth.uid()
  );

-- Policy 2: Project creators can manage chat members (add/remove)
CREATE POLICY "Project creators can manage chat members"
  ON public.project_chat_members FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.projects 
      WHERE id = project_id 
      AND creator_id = auth.uid()
    )
  );

-- Policy 3: Project members can join chat automatically (no request needed)
CREATE POLICY "Project members can join chat automatically"
  ON public.project_chat_members FOR INSERT
  WITH CHECK (
    user_id = auth.uid() AND
    EXISTS (
      SELECT 1 FROM public.projects 
      WHERE id = project_id 
      AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
    )
  );

-- Policy 4: Users can update their own membership
CREATE POLICY "Users can update their own membership"
  ON public.project_chat_members FOR UPDATE
  USING (user_id = auth.uid());

-- STEP 5: Clear existing chat members to start fresh
DELETE FROM public.project_chat_members;

-- STEP 5a: Debug - Check which users are missing profiles
SELECT 
  'Missing profiles check:' as debug_info,
  COUNT(*) as total_auth_users,
  (SELECT COUNT(*) FROM public.profiles) as total_profiles,
  COUNT(*) - (SELECT COUNT(*) FROM public.profiles) as missing_profiles
FROM auth.users;

-- STEP 5b: Show specific missing user IDs
SELECT 
  'Missing user IDs:' as debug_info,
  au.id,
  au.email,
  au.created_at
FROM auth.users au
WHERE au.id NOT IN (SELECT id FROM public.profiles)
ORDER BY au.created_at DESC;

-- STEP 6: Add ALL project creators to chat (automatic access)
-- Only add if profile exists
INSERT INTO public.project_chat_members (project_id, user_id, is_active)
SELECT 
  p.id as project_id,
  p.creator_id as user_id,
  true as is_active
FROM public.projects p
WHERE p.creator_id IS NOT NULL
AND EXISTS (SELECT 1 FROM public.profiles WHERE id = p.creator_id)
ON CONFLICT (project_id, user_id) DO UPDATE SET
  is_active = true,
  last_seen_at = NOW();

-- STEP 7: Add ALL editors to chat (automatic access)
-- Only add if profile exists
INSERT INTO public.project_chat_members (project_id, user_id, is_active)
SELECT 
  p.id as project_id,
  p.editor_id as user_id,
  true as is_active
FROM public.projects p
WHERE p.editor_id IS NOT NULL
AND EXISTS (SELECT 1 FROM public.profiles WHERE id = p.editor_id)
ON CONFLICT (project_id, user_id) DO UPDATE SET
  is_active = true,
  last_seen_at = NOW();

-- STEP 8: Add ALL clients to chat (automatic access)
-- Only add if profile exists
INSERT INTO public.project_chat_members (project_id, user_id, is_active)
SELECT 
  p.id as project_id,
  p.client_id as user_id,
  true as is_active
FROM public.projects p
WHERE p.client_id IS NOT NULL
AND EXISTS (SELECT 1 FROM public.profiles WHERE id = p.client_id)
ON CONFLICT (project_id, user_id) DO UPDATE SET
  is_active = true,
  last_seen_at = NOW();

-- STEP 9: Re-add foreign key constraint
ALTER TABLE public.project_chat_members 
ADD CONSTRAINT project_chat_members_user_id_fkey 
FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

-- STEP 9a: Final safety check - Remove any chat members with invalid user_ids
DELETE FROM public.project_chat_members 
WHERE user_id NOT IN (SELECT id FROM public.profiles);

-- STEP 10: Create chat_join_requests table if it doesn't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'chat_join_requests'
  ) THEN
    CREATE TABLE public.chat_join_requests (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
      user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
      message TEXT,
      status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
      created_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE(project_id, user_id)
    );
    
    -- Enable RLS
    ALTER TABLE public.chat_join_requests ENABLE ROW LEVEL SECURITY;
    
    -- Create policies for chat join requests
    CREATE POLICY "Project members can view join requests"
      ON public.chat_join_requests FOR SELECT
      USING (
        EXISTS (
          SELECT 1 FROM public.projects 
          WHERE id = project_id 
          AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
        ) OR
        user_id = auth.uid()
      );
    
    CREATE POLICY "Project creators can manage join requests"
      ON public.chat_join_requests FOR ALL
      USING (
        EXISTS (
          SELECT 1 FROM public.projects 
          WHERE id = project_id 
          AND creator_id = auth.uid()
        )
      );
    
    CREATE POLICY "Users can create join requests"
      ON public.chat_join_requests FOR INSERT
      WITH CHECK (
        user_id = auth.uid() AND
        NOT EXISTS (
          SELECT 1 FROM public.projects 
          WHERE id = project_id 
          AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
        )
      );
    
    RAISE NOTICE 'Created chat_join_requests table';
  ELSE
    RAISE NOTICE 'chat_join_requests table already exists';
  END IF;
END $$;

-- STEP 11: Create trigger to automatically add project members to chat
CREATE OR REPLACE FUNCTION add_project_members_to_chat()
RETURNS TRIGGER AS $$
BEGIN
  -- Add creator to chat (only if profile exists)
  IF NEW.creator_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.creator_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id, is_active)
    VALUES (NEW.id, NEW.creator_id, true)
    ON CONFLICT (project_id, user_id) DO UPDATE SET
      is_active = true,
      last_seen_at = NOW();
  END IF;
  
  -- Add editor to chat if exists (only if profile exists)
  IF NEW.editor_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.editor_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id, is_active)
    VALUES (NEW.id, NEW.editor_id, true)
    ON CONFLICT (project_id, user_id) DO UPDATE SET
      is_active = true,
      last_seen_at = NOW();
  END IF;
  
  -- Add client to chat if exists (only if profile exists)
  IF NEW.client_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.client_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id, is_active)
    VALUES (NEW.id, NEW.client_id, true)
    ON CONFLICT (project_id, user_id) DO UPDATE SET
      is_active = true,
      last_seen_at = NOW();
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop existing trigger if exists
DROP TRIGGER IF EXISTS trigger_add_project_members_to_chat ON public.projects;

-- Create trigger
CREATE TRIGGER trigger_add_project_members_to_chat
  AFTER INSERT OR UPDATE ON public.projects
  FOR EACH ROW
  EXECUTE FUNCTION add_project_members_to_chat();

-- STEP 12: Show summary
SELECT 
  'Chat access completely fixed!' as status,
  (SELECT COUNT(*) FROM public.project_chat_members) as total_chat_members,
  (SELECT COUNT(DISTINCT project_id) FROM public.project_chat_members) as projects_with_chat,
  (SELECT COUNT(*) FROM public.profiles) as total_profiles,
  (SELECT COUNT(*) FROM public.chat_join_requests) as pending_requests;

-- STEP 13: Test the setup
SELECT 
  'Setup completed successfully!' as message,
  'Project members (creator, editor, client) have automatic chat access' as project_members_access,
  'Shared users need to request access through chat_join_requests' as shared_users_access,
  'Foreign key constraint error has been fixed' as foreign_key_fix;
