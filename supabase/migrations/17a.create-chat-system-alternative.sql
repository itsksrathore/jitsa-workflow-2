-- =====================================================
-- ALTERNATIVE: CREATE CHAT SYSTEM WITH CONSTRAINT HANDLING
-- Run this if the main migration fails due to foreign key issues
-- =====================================================

-- STEP 1: Temporarily disable foreign key checks
SET session_replication_role = replica;

-- STEP 2: Create chat_join_requests table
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
  END IF;
END $$;

-- STEP 3: Create project_chat_members table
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
  END IF;
END $$;

-- STEP 4: Create conversations table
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
  END IF;
END $$;

-- STEP 5: Create conversation_members table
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
  END IF;
END $$;

-- STEP 6: Re-enable foreign key checks
SET session_replication_role = DEFAULT;

-- STEP 7: Create indexes
CREATE INDEX IF NOT EXISTS idx_chat_join_requests_project_id ON public.chat_join_requests(project_id);
CREATE INDEX IF NOT EXISTS idx_chat_join_requests_user_id ON public.chat_join_requests(user_id);
CREATE INDEX IF NOT EXISTS idx_project_chat_members_project_id ON public.project_chat_members(project_id);
CREATE INDEX IF NOT EXISTS idx_project_chat_members_user_id ON public.project_chat_members(user_id);

-- STEP 8: Enable RLS
ALTER TABLE public.chat_join_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_chat_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversation_members ENABLE ROW LEVEL SECURITY;

-- STEP 9: Create basic RLS policies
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

-- STEP 10: Add missing columns to existing conversations table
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

-- STEP 11: Create conversations for existing projects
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

-- STEP 12: Show success message
SELECT 'Chat system tables created successfully!' as status;
