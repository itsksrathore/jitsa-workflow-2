-- =====================================================
-- FIX MESSAGES TABLE SCHEMA
-- =====================================================
-- Add missing columns for WhatsApp-like features

-- STEP 1: Add missing columns to messages table
DO $$
BEGIN
  -- Add is_starred column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'is_starred'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN is_starred BOOLEAN DEFAULT false;
    CREATE INDEX IF NOT EXISTS idx_messages_is_starred ON public.messages(is_starred);
    RAISE NOTICE 'Added is_starred column to messages';
  END IF;

  -- Add is_pinned column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'is_pinned'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN is_pinned BOOLEAN DEFAULT false;
    CREATE INDEX IF NOT EXISTS idx_messages_is_pinned ON public.messages(is_pinned);
    RAISE NOTICE 'Added is_pinned column to messages';
  END IF;

  -- Add is_forwarded column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'is_forwarded'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN is_forwarded BOOLEAN DEFAULT false;
    CREATE INDEX IF NOT EXISTS idx_messages_is_forwarded ON public.messages(is_forwarded);
    RAISE NOTICE 'Added is_forwarded column to messages';
  END IF;

  -- Add forwarded_from_message_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'forwarded_from_message_id'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN forwarded_from_message_id UUID REFERENCES public.messages(id) ON DELETE SET NULL;
    CREATE INDEX IF NOT EXISTS idx_messages_forwarded_from ON public.messages(forwarded_from_message_id);
    RAISE NOTICE 'Added forwarded_from_message_id column to messages';
  END IF;

  -- Add forwarded_from_user_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'forwarded_from_user_id'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN forwarded_from_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL;
    CREATE INDEX IF NOT EXISTS idx_messages_forwarded_from_user ON public.messages(forwarded_from_user_id);
    RAISE NOTICE 'Added forwarded_from_user_id column to messages';
  END IF;

  -- Add message_status column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'message_status'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN message_status TEXT DEFAULT 'sent';
    CREATE INDEX IF NOT EXISTS idx_messages_status ON public.messages(message_status);
    RAISE NOTICE 'Added message_status column to messages';
  END IF;

  -- Add edited_at column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'messages' 
    AND column_name = 'edited_at'
  ) THEN
    ALTER TABLE public.messages ADD COLUMN edited_at TIMESTAMPTZ;
    CREATE INDEX IF NOT EXISTS idx_messages_edited_at ON public.messages(edited_at);
    RAISE NOTICE 'Added edited_at column to messages';
  END IF;
END $$;

-- STEP 2: Create message_read_receipts table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.message_read_receipts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  message_id UUID REFERENCES public.messages(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  read_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(message_id, user_id)
);

-- Enable RLS on message_read_receipts
ALTER TABLE public.message_read_receipts ENABLE ROW LEVEL SECURITY;

-- Create RLS policies for message_read_receipts
DO $$
BEGIN
  -- Drop existing policies if they exist
  DROP POLICY IF EXISTS "Users can view their own read receipts" ON public.message_read_receipts;
  DROP POLICY IF EXISTS "Users can create their own read receipts" ON public.message_read_receipts;
  DROP POLICY IF EXISTS "Users can update their own read receipts" ON public.message_read_receipts;
  
  -- Create new policies
  CREATE POLICY "Users can view their own read receipts"
    ON public.message_read_receipts FOR SELECT
    USING (user_id = auth.uid());

  CREATE POLICY "Users can create their own read receipts"
    ON public.message_read_receipts FOR INSERT
    WITH CHECK (user_id = auth.uid());

  CREATE POLICY "Users can update their own read receipts"
    ON public.message_read_receipts FOR UPDATE
    USING (user_id = auth.uid());
    
  RAISE NOTICE 'Created RLS policies for message_read_receipts';
END $$;

-- STEP 3: Show summary
SELECT 
  'Messages table columns:' as info,
  column_name,
  data_type,
  is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' 
AND table_name = 'messages'
ORDER BY ordinal_position;
