-- =====================================================
-- FIX CHAT ACCESS ISSUES - Run this in Supabase SQL Editor
-- =====================================================
-- This script fixes RLS policies and ensures project creators have access

-- STEP 1: Drop existing problematic policies
DROP POLICY IF EXISTS "Users can view chat members for their projects" ON public.project_chat_members;
DROP POLICY IF EXISTS "Project creators can manage chat members" ON public.project_chat_members;
DROP POLICY IF EXISTS "Users can join chat for their projects" ON public.project_chat_members;

-- STEP 2: Create better RLS policies for project_chat_members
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

CREATE POLICY "Project creators can manage all chat members"
  ON public.project_chat_members FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.projects 
      WHERE id = project_id 
      AND creator_id = auth.uid()
    )
  );

CREATE POLICY "Project members can join chat"
  ON public.project_chat_members FOR INSERT
  WITH CHECK (
    user_id = auth.uid() AND
    EXISTS (
      SELECT 1 FROM public.projects 
      WHERE id = project_id 
      AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
    )
  );

CREATE POLICY "Users can update their own chat membership"
  ON public.project_chat_members FOR UPDATE
  USING (user_id = auth.uid());

-- STEP 3: First, create missing profiles for users who exist in auth.users but not in profiles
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

-- STEP 4: Ensure all project creators are in chat for their projects (only if they exist in profiles)
INSERT INTO public.project_chat_members (project_id, user_id, is_active)
SELECT 
  p.id as project_id,
  p.creator_id as user_id,
  true as is_active
FROM public.projects p
JOIN public.profiles pr ON pr.id = p.creator_id
WHERE NOT EXISTS (
  SELECT 1 FROM public.project_chat_members pcm 
  WHERE pcm.project_id = p.id AND pcm.user_id = p.creator_id
)
ON CONFLICT (project_id, user_id) DO NOTHING;

-- STEP 5: Ensure all editors are in chat for their projects (only if they exist in profiles)
INSERT INTO public.project_chat_members (project_id, user_id, is_active)
SELECT 
  p.id as project_id,
  p.editor_id as user_id,
  true as is_active
FROM public.projects p
JOIN public.profiles pr ON pr.id = p.editor_id
WHERE p.editor_id IS NOT NULL
AND NOT EXISTS (
  SELECT 1 FROM public.project_chat_members pcm 
  WHERE pcm.project_id = p.id AND pcm.user_id = p.editor_id
)
ON CONFLICT (project_id, user_id) DO NOTHING;

-- STEP 6: Ensure all clients are in chat for their projects (only if they exist in profiles)
INSERT INTO public.project_chat_members (project_id, user_id, is_active)
SELECT 
  p.id as project_id,
  p.client_id as user_id,
  true as is_active
FROM public.projects p
JOIN public.profiles pr ON pr.id = p.client_id
WHERE p.client_id IS NOT NULL
AND NOT EXISTS (
  SELECT 1 FROM public.project_chat_members pcm 
  WHERE pcm.project_id = p.id AND pcm.user_id = p.client_id
)
ON CONFLICT (project_id, user_id) DO NOTHING;

-- STEP 7: Show summary
SELECT 
  'Chat access fixed!' as status,
  (SELECT COUNT(*) FROM public.project_chat_members) as total_chat_members,
  (SELECT COUNT(DISTINCT project_id) FROM public.project_chat_members) as projects_with_chat;
