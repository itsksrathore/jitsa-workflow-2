-- =====================================================
-- CREATE CHAT SYSTEM TABLES - Run this in Supabase SQL Editor
-- =====================================================
-- This script creates all necessary tables for the chat system

-- STEP 1: Create chat_join_requests table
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
    
    RAISE NOTICE 'Created chat_join_requests table';
  ELSE
    RAISE NOTICE 'chat_join_requests table already exists';
  END IF;
END $$;

-- STEP 2: Create project_chat_members table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'project_chat_members'
  ) THEN
    CREATE TABLE public.project_chat_members (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
      user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
      joined_at TIMESTAMPTZ DEFAULT NOW(),
      last_seen_at TIMESTAMPTZ DEFAULT NOW(),
      is_active BOOLEAN DEFAULT true,
      UNIQUE(project_id, user_id)
    );
    
    RAISE NOTICE 'Created project_chat_members table';
  ELSE
    RAISE NOTICE 'project_chat_members table already exists';
  END IF;
END $$;

-- STEP 3: Create conversations table if it doesn't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'conversations'
  ) THEN
    CREATE TABLE public.conversations (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
      name TEXT,
      is_group BOOLEAN DEFAULT true,
      created_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE(project_id)
    );
    
    RAISE NOTICE 'Created conversations table';
  ELSE
    RAISE NOTICE 'conversations table already exists';
  END IF;
END $$;

-- STEP 4: Create conversation_members table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name = 'conversation_members'
  ) THEN
    CREATE TABLE public.conversation_members (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      conversation_id UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
      user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
      joined_at TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE(conversation_id, user_id)
    );
    
    RAISE NOTICE 'Created conversation_members table';
  ELSE
    RAISE NOTICE 'conversation_members table already exists';
  END IF;
END $$;

-- STEP 5: Create indexes for better performance
DO $$
BEGIN
  -- Index for chat_join_requests
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'chat_join_requests' 
    AND indexname = 'idx_chat_join_requests_project_id'
  ) THEN
    CREATE INDEX idx_chat_join_requests_project_id ON public.chat_join_requests(project_id);
    RAISE NOTICE 'Created index on chat_join_requests.project_id';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'chat_join_requests' 
    AND indexname = 'idx_chat_join_requests_user_id'
  ) THEN
    CREATE INDEX idx_chat_join_requests_user_id ON public.chat_join_requests(user_id);
    RAISE NOTICE 'Created index on chat_join_requests.user_id';
  END IF;

  -- Index for project_chat_members
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'project_chat_members' 
    AND indexname = 'idx_project_chat_members_project_id'
  ) THEN
    CREATE INDEX idx_project_chat_members_project_id ON public.project_chat_members(project_id);
    RAISE NOTICE 'Created index on project_chat_members.project_id';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND tablename = 'project_chat_members' 
    AND indexname = 'idx_project_chat_members_user_id'
  ) THEN
    CREATE INDEX idx_project_chat_members_user_id ON public.project_chat_members(user_id);
    RAISE NOTICE 'Created index on project_chat_members.user_id';
  END IF;
END $$;

-- STEP 6: Enable RLS and create policies
DO $$
BEGIN
  -- Enable RLS on chat_join_requests
  ALTER TABLE public.chat_join_requests ENABLE ROW LEVEL SECURITY;
  
  -- Drop existing policies if they exist
  DROP POLICY IF EXISTS "Users can view join requests for their projects" ON public.chat_join_requests;
  DROP POLICY IF EXISTS "Users can create join requests" ON public.chat_join_requests;
  DROP POLICY IF EXISTS "Project creators can manage join requests" ON public.chat_join_requests;
  
  -- Create policies for chat_join_requests
  CREATE POLICY "Users can view join requests for their projects"
    ON public.chat_join_requests FOR SELECT
    USING (
      EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_id 
        AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
      )
    );

  CREATE POLICY "Users can create join requests"
    ON public.chat_join_requests FOR INSERT
    WITH CHECK (user_id = auth.uid());

  CREATE POLICY "Project creators can manage join requests"
    ON public.chat_join_requests FOR UPDATE
    USING (
      EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_id 
        AND creator_id = auth.uid()
      )
    );

  -- Enable RLS on project_chat_members
  ALTER TABLE public.project_chat_members ENABLE ROW LEVEL SECURITY;
  
  -- Drop existing policies if they exist
  DROP POLICY IF EXISTS "Users can view chat members for their projects" ON public.project_chat_members;
  DROP POLICY IF EXISTS "Project creators can manage chat members" ON public.project_chat_members;
  DROP POLICY IF EXISTS "Users can join chat for their projects" ON public.project_chat_members;
  
  -- Create policies for project_chat_members
  CREATE POLICY "Users can view chat members for their projects"
    ON public.project_chat_members FOR SELECT
    USING (
      EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_id 
        AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
      )
    );

  CREATE POLICY "Project creators can manage chat members"
    ON public.project_chat_members FOR ALL
    USING (
      EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_id 
        AND creator_id = auth.uid()
      )
    );

  CREATE POLICY "Users can join chat for their projects"
    ON public.project_chat_members FOR INSERT
    WITH CHECK (
      user_id = auth.uid() AND
      EXISTS (
        SELECT 1 FROM public.projects 
        WHERE id = project_id 
        AND (creator_id = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
      )
    );

  RAISE NOTICE 'Created RLS policies for chat tables';
END $$;

-- STEP 7: Create function to automatically add project members to chat
CREATE OR REPLACE FUNCTION public.auto_add_project_members_to_chat()
RETURNS TRIGGER AS $$
BEGIN
  -- Add project creator to chat (only if exists in profiles)
  IF EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.creator_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    VALUES (NEW.id, NEW.creator_id)
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;
  
  -- Add editor to chat if exists and in profiles
  IF NEW.editor_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.editor_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    VALUES (NEW.id, NEW.editor_id)
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;
  
  -- Add client to chat if exists and in profiles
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
$$ LANGUAGE plpgsql;

-- STEP 8: Create trigger to auto-add members when project is created
DO $$
BEGIN
  DROP TRIGGER IF EXISTS trigger_auto_add_project_members ON public.projects;
  CREATE TRIGGER trigger_auto_add_project_members
    AFTER INSERT ON public.projects
    FOR EACH ROW
    EXECUTE FUNCTION public.auto_add_project_members_to_chat();
  
  RAISE NOTICE 'Created trigger for auto-adding project members to chat';
END $$;

-- STEP 9: Check for missing profiles and create them if needed
-- This handles cases where users exist in auth.users but not in profiles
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

-- STEP 10: Add existing project members to chat (for existing projects)
-- Only add users who exist in profiles table
INSERT INTO public.project_chat_members (project_id, user_id)
SELECT 
  p.id as project_id,
  p.creator_id as user_id
FROM public.projects p
JOIN public.profiles pr ON pr.id = p.creator_id
WHERE NOT EXISTS (
  SELECT 1 FROM public.project_chat_members pcm 
  WHERE pcm.project_id = p.id AND pcm.user_id = p.creator_id
)
ON CONFLICT (project_id, user_id) DO NOTHING;

INSERT INTO public.project_chat_members (project_id, user_id)
SELECT 
  p.id as project_id,
  p.editor_id as user_id
FROM public.projects p
JOIN public.profiles pr ON pr.id = p.editor_id
WHERE p.editor_id IS NOT NULL
AND NOT EXISTS (
  SELECT 1 FROM public.project_chat_members pcm 
  WHERE pcm.project_id = p.id AND pcm.user_id = p.editor_id
)
ON CONFLICT (project_id, user_id) DO NOTHING;

INSERT INTO public.project_chat_members (project_id, user_id)
SELECT 
  p.id as project_id,
  p.client_id as user_id
FROM public.projects p
JOIN public.profiles pr ON pr.id = p.client_id
WHERE p.client_id IS NOT NULL
AND NOT EXISTS (
  SELECT 1 FROM public.project_chat_members pcm 
  WHERE pcm.project_id = p.id AND pcm.user_id = p.client_id
)
ON CONFLICT (project_id, user_id) DO NOTHING;

-- STEP 11: Create conversations for existing projects
-- Check if conversations table has name column, if not add it
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'conversations' 
    AND column_name = 'name'
  ) THEN
    ALTER TABLE public.conversations ADD COLUMN name TEXT;
    RAISE NOTICE 'Added name column to conversations table';
  END IF;
  
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'conversations' 
    AND column_name = 'is_group'
  ) THEN
    ALTER TABLE public.conversations ADD COLUMN is_group BOOLEAN DEFAULT true;
    RAISE NOTICE 'Added is_group column to conversations table';
  END IF;
END $$;

INSERT INTO public.conversations (project_id, name, is_group)
SELECT 
  p.id as project_id,
  'Project Chat' as name,
  true as is_group
FROM public.projects p
WHERE NOT EXISTS (
  SELECT 1 FROM public.conversations c 
  WHERE c.project_id = p.id
)
ON CONFLICT (project_id) DO NOTHING;

-- STEP 12: Show summary
SELECT 
  'Chat system setup complete!' as status,
  (SELECT COUNT(*) FROM public.chat_join_requests) as join_requests_count,
  (SELECT COUNT(*) FROM public.project_chat_members) as chat_members_count,
  (SELECT COUNT(*) FROM public.conversations) as conversations_count;
