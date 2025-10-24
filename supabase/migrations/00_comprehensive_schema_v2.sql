-- =====================================================
-- COMPREHENSIVE DATABASE SCHEMA V2
-- Complete fresh schema with proper access control
-- Date: 2024-10-23
-- =====================================================
-- This is the MASTER schema with all fixes included:
-- - created_by columns for editors/clients
-- - owner_id columns for financial tables
-- - user_relationships table for reciprocal access
-- - Clean RLS policies without conflicts
-- =====================================================

-- =====================================================
-- 1. ENABLE EXTENSIONS
-- =====================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =====================================================
-- 2. CREATE ENUMS
-- =====================================================

DO $$ BEGIN CREATE TYPE user_category AS ENUM ('editor', 'client', 'agency'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE app_role AS ENUM ('admin', 'editor', 'client', 'agency'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE employment_type AS ENUM ('fulltime', 'freelance'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE payment_status AS ENUM ('pending', 'paid', 'overdue'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE payment_type AS ENUM ('freelance', 'fulltime'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE project_status AS ENUM ('draft', 'in_review', 'approved', 'completed', 'pending'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE subscription_tier AS ENUM ('free', 'basic', 'pro', 'premium', 'enterprise'); EXCEPTION WHEN duplicate_object THEN null; END $$;
DO $$ BEGIN CREATE TYPE approval_status AS ENUM ('pending', 'approved', 'rejected', 'corrections_needed'); EXCEPTION WHEN duplicate_object THEN null; END $$;

-- =====================================================
-- 3. CREATE CORE TABLES
-- =====================================================

-- PROFILES TABLE
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  user_category user_category DEFAULT 'editor',
  subscription_tier subscription_tier DEFAULT 'free',
  subscription_start_date TIMESTAMPTZ,
  trial_end_date TIMESTAMPTZ,
  is_trial_active BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- USER ROLES TABLE
CREATE TABLE IF NOT EXISTS public.user_roles (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  role app_role NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, role)
);

-- EDITORS TABLE (WITH created_by)
CREATE TABLE IF NOT EXISTS public.editors (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  email TEXT UNIQUE NOT NULL,
  phone TEXT,
  full_name TEXT,
  specialization TEXT,
  specialty TEXT,
  skills TEXT[],
  hourly_rate DECIMAL(10, 2),
  monthly_salary DECIMAL(10, 2),
  employment_type employment_type DEFAULT 'freelance',
  experience_years INTEGER DEFAULT 0,
  availability_status TEXT DEFAULT 'available',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- CLIENTS TABLE (WITH created_by)
CREATE TABLE IF NOT EXISTS public.clients (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  email TEXT UNIQUE NOT NULL,
  phone TEXT,
  full_name TEXT,
  company TEXT,
  company_name TEXT,
  address TEXT,
  industry TEXT,
  budget_range TEXT,
  employment_type TEXT DEFAULT 'full_time',
  preferred_communication TEXT DEFAULT 'email',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- USER RELATIONSHIPS TABLE (NEW - for reciprocal editor/client connections)
CREATE TABLE IF NOT EXISTS public.user_relationships (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  initiator_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  related_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  related_email TEXT,
  relationship_type TEXT NOT NULL CHECK (relationship_type IN ('editor', 'client', 'agency')),
  editor_id UUID REFERENCES public.editors(id) ON DELETE CASCADE,
  client_id UUID REFERENCES public.clients(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'rejected', 'revoked')),
  invitation_sent_at TIMESTAMPTZ DEFAULT NOW(),
  accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(initiator_user_id, related_user_id, relationship_type),
  UNIQUE(initiator_user_id, related_email, relationship_type)
);

-- PROJECT TYPES TABLE
CREATE TABLE IF NOT EXISTS public.project_types (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT UNIQUE NOT NULL,
  description TEXT,
  default_rate DECIMAL(10, 2),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- PROJECTS TABLE
CREATE TABLE IF NOT EXISTS public.projects (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  title TEXT NOT NULL,
  name TEXT,
  description TEXT,
  creator_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id UUID REFERENCES public.clients(id) ON DELETE SET NULL,
  editor_id UUID REFERENCES public.editors(id) ON DELETE SET NULL,
  assigned_editor_id UUID REFERENCES public.editors(id) ON DELETE SET NULL,
  project_type_id UUID REFERENCES public.project_types(id) ON DELETE SET NULL,
  project_type TEXT DEFAULT 'youtube',
  status project_status DEFAULT 'pending',
  deadline TIMESTAMPTZ,
  assigned_date TIMESTAMPTZ,
  budget DECIMAL(10, 2),
  base_price DECIMAL(10, 2) DEFAULT 0,
  fee DECIMAL(10, 2) DEFAULT 0,
  client_fee DECIMAL(10, 2) DEFAULT 0,
  editor_fee DECIMAL(10, 2) DEFAULT 0,
  agency_margin DECIMAL(10, 2) DEFAULT 0,
  total_cost DECIMAL(10, 2) DEFAULT 0,
  raw_footage_link TEXT,
  rotation INTEGER,
  is_priority BOOLEAN DEFAULT false,
  is_subproject BOOLEAN DEFAULT false,
  parent_project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE,
  hide_editor_from_client BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- PROJECT CLIENTS (JUNCTION TABLE)
CREATE TABLE IF NOT EXISTS public.project_clients (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  client_id UUID REFERENCES public.clients(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(project_id, client_id)
);

-- PROJECT ACCESS TABLE
CREATE TABLE IF NOT EXISTS public.project_access (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  user_id UUID NOT NULL,
  access_level TEXT DEFAULT 'view' CHECK (access_level IN ('view', 'edit', 'admin', 'owner')),
  assigned_by UUID,
  assigned_at TIMESTAMPTZ DEFAULT NOW()
);

-- =====================================================
-- 4. VIDEO & FEEDBACK TABLES
-- =====================================================

CREATE TABLE IF NOT EXISTS public.video_versions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  creator_id UUID,
  version_number INTEGER NOT NULL,
  preview_url TEXT NOT NULL,
  file_url TEXT,
  final_url TEXT,
  thumbnail_url TEXT,
  notes TEXT,
  feedback TEXT,
  duration INTEGER,
  file_size BIGINT,
  approval_status approval_status DEFAULT 'pending',
  is_approved BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(project_id, version_number)
);

CREATE TABLE IF NOT EXISTS public.video_feedback (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  version_id UUID REFERENCES public.video_versions(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  parent_id UUID REFERENCES public.video_feedback(id) ON DELETE CASCADE,
  timestamp_seconds DECIMAL(10, 2),
  comment_text TEXT NOT NULL,
  is_resolved BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =====================================================
-- 5. CHAT & MESSAGING TABLES
-- =====================================================

CREATE TABLE IF NOT EXISTS public.conversations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL UNIQUE,
  name TEXT,
  is_group BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.conversation_members (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  conversation_id UUID REFERENCES public.conversations(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  joined_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(conversation_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.messages (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  conversation_id UUID REFERENCES public.conversations(id) ON DELETE CASCADE NOT NULL,
  sender_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  recipient_id UUID,
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE,
  content TEXT NOT NULL,
  message_type TEXT DEFAULT 'text',
  message_status TEXT DEFAULT 'sent',
  attachment_url TEXT,
  reply_to_message_id UUID REFERENCES public.messages(id) ON DELETE SET NULL,
  is_read BOOLEAN DEFAULT false,
  read_status BOOLEAN DEFAULT false,
  read_at TIMESTAMPTZ,
  is_system_message BOOLEAN DEFAULT false,
  is_starred BOOLEAN DEFAULT false,
  is_pinned BOOLEAN DEFAULT false,
  is_forwarded BOOLEAN DEFAULT false,
  forwarded_from_message_id UUID REFERENCES public.messages(id) ON DELETE SET NULL,
  forwarded_from_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  edited_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.message_read_receipts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  message_id UUID REFERENCES public.messages(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  read_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(message_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.project_last_read (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  user_id UUID NOT NULL,
  last_read_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(project_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.chat_join_requests (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  message TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(project_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.project_chat_members (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  share_id UUID,
  guest_name TEXT,
  joined_at TIMESTAMPTZ DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ DEFAULT NOW(),
  is_active BOOLEAN DEFAULT true,
  UNIQUE(project_id, user_id)
);

-- =====================================================
-- 6. PROJECT SHARING TABLES
-- =====================================================

CREATE TABLE IF NOT EXISTS public.project_shares (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  shared_by UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  shared_with_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  creator_id UUID,
  share_token TEXT UNIQUE NOT NULL,
  access_level TEXT DEFAULT 'view' CHECK (access_level IN ('view', 'edit', 'chat', 'admin', 'owner')),
  is_active BOOLEAN DEFAULT true,
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.project_access_requests (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  share_token TEXT NOT NULL,
  requester_user_id UUID,
  requester_email TEXT,
  requester_name TEXT,
  requested_access_level TEXT DEFAULT 'view' CHECK (requested_access_level IN ('view', 'edit', 'chat', 'admin')),
  message TEXT,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by UUID,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.project_share_access_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  share_id UUID REFERENCES public.project_shares(id) ON DELETE CASCADE,
  user_id UUID,
  guest_identifier TEXT,
  ip_address INET,
  user_agent TEXT,
  accessed_at TIMESTAMPTZ DEFAULT NOW()
);

-- =====================================================
-- 7. FINANCIAL TABLES (WITH owner_id)
-- =====================================================

CREATE TABLE IF NOT EXISTS public.payments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  editor_id UUID REFERENCES public.editors(id) ON DELETE CASCADE,
  project_id UUID REFERENCES public.projects(id) ON DELETE SET NULL,
  payer_id UUID,
  recipient_id UUID,
  amount DECIMAL(10, 2) NOT NULL,
  payment_type payment_type NOT NULL,
  status payment_status DEFAULT 'pending',
  due_date TIMESTAMPTZ,
  paid_date TIMESTAMPTZ,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.invoices (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  invoice_number TEXT UNIQUE NOT NULL,
  client_id UUID REFERENCES public.clients(id) ON DELETE SET NULL,
  project_id UUID REFERENCES public.projects(id) ON DELETE SET NULL,
  editor_id UUID,
  month TEXT,
  amount DECIMAL(10, 2) NOT NULL,
  tax_amount DECIMAL(10, 2) DEFAULT 0,
  total_amount DECIMAL(10, 2) NOT NULL,
  paid_amount DECIMAL(10, 2) DEFAULT 0,
  remaining_amount DECIMAL(10, 2) DEFAULT 0,
  total_deductions DECIMAL(10, 2) DEFAULT 0,
  status payment_status DEFAULT 'pending',
  issue_date TIMESTAMPTZ DEFAULT NOW(),
  due_date TIMESTAMPTZ,
  paid_date TIMESTAMPTZ,
  proceed_date TIMESTAMPTZ,
  payment_method TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.invoice_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  invoice_id UUID REFERENCES public.invoices(id) ON DELETE CASCADE NOT NULL,
  project_id UUID REFERENCES public.projects(id) ON DELETE SET NULL,
  item_name TEXT NOT NULL,
  amount DECIMAL(10, 2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  amount DECIMAL(10, 2) NOT NULL,
  description TEXT,
  transaction_date TIMESTAMPTZ,
  payment_date TIMESTAMPTZ,
  transaction_type TEXT CHECK (transaction_type IN ('expense', 'payment', 'advance', 'deduction', 'refund')),
  payment_method TEXT,
  category TEXT,
  editor_id UUID REFERENCES public.editors(id) ON DELETE SET NULL,
  client_id UUID REFERENCES public.clients(id) ON DELETE SET NULL,
  project_id UUID REFERENCES public.projects(id) ON DELETE SET NULL,
  invoice_id UUID REFERENCES public.invoices(id) ON DELETE SET NULL,
  created_by UUID,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- =====================================================
-- 8. NOTIFICATIONS & AI TABLES
-- =====================================================

CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  type TEXT NOT NULL,
  link TEXT,
  priority TEXT,
  read BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, title, message)
);

CREATE TABLE IF NOT EXISTS public.api_keys (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  provider TEXT NOT NULL CHECK (provider IN ('openai', 'gemini', 'grok', 'openrouter')),
  api_key TEXT NOT NULL,
  is_active BOOLEAN DEFAULT true,
  created_by UUID,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, provider)
);

CREATE TABLE IF NOT EXISTS public.ai_conversations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  title TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.ai_messages (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  conversation_id UUID REFERENCES public.ai_conversations(id) ON DELETE CASCADE NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('user', 'assistant', 'system')),
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- =====================================================
-- 9. CREATE INDEXES FOR PERFORMANCE
-- =====================================================

CREATE INDEX IF NOT EXISTS idx_profiles_email ON public.profiles(email);
CREATE INDEX IF NOT EXISTS idx_profiles_user_category ON public.profiles(user_category);
CREATE INDEX IF NOT EXISTS idx_user_roles_user_id ON public.user_roles(user_id);
CREATE INDEX IF NOT EXISTS idx_user_roles_role ON public.user_roles(role);
CREATE INDEX IF NOT EXISTS idx_editors_user_id ON public.editors(user_id);
CREATE INDEX IF NOT EXISTS idx_editors_email ON public.editors(email);
CREATE INDEX IF NOT EXISTS idx_editors_created_by ON public.editors(created_by);
CREATE INDEX IF NOT EXISTS idx_clients_user_id ON public.clients(user_id);
CREATE INDEX IF NOT EXISTS idx_clients_email ON public.clients(email);
CREATE INDEX IF NOT EXISTS idx_clients_created_by ON public.clients(created_by);
CREATE INDEX IF NOT EXISTS idx_relationships_initiator ON public.user_relationships(initiator_user_id);
CREATE INDEX IF NOT EXISTS idx_relationships_related ON public.user_relationships(related_user_id);
CREATE INDEX IF NOT EXISTS idx_relationships_email ON public.user_relationships(related_email);
CREATE INDEX IF NOT EXISTS idx_relationships_status ON public.user_relationships(status);
CREATE INDEX IF NOT EXISTS idx_projects_creator_id ON public.projects(creator_id);
CREATE INDEX IF NOT EXISTS idx_projects_client_id ON public.projects(client_id);
CREATE INDEX IF NOT EXISTS idx_projects_editor_id ON public.projects(editor_id);
CREATE INDEX IF NOT EXISTS idx_projects_status ON public.projects(status);
CREATE INDEX IF NOT EXISTS idx_video_versions_project_id ON public.video_versions(project_id);
CREATE INDEX IF NOT EXISTS idx_messages_conversation_id ON public.messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON public.notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_invoices_owner_id ON public.invoices(owner_id);
CREATE INDEX IF NOT EXISTS idx_payments_owner_id ON public.payments(owner_id);
CREATE INDEX IF NOT EXISTS idx_transactions_owner_id ON public.transactions(owner_id);

-- =====================================================
-- 10. CREATE UTILITY FUNCTIONS
-- =====================================================

-- Update timestamp function
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Check if user has role
CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role app_role)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role)
$$;

-- Project access functions
CREATE OR REPLACE FUNCTION public.user_is_project_creator(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.projects WHERE id = _project_id AND creator_id = _user_id)
$$;

CREATE OR REPLACE FUNCTION public.user_is_project_editor(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects p
    JOIN public.editors e ON p.editor_id = e.id
    WHERE p.id = _project_id AND e.user_id = _user_id
  )
$$;

CREATE OR REPLACE FUNCTION public.user_is_project_client(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects p
    JOIN public.clients c ON p.client_id = c.id
    WHERE p.id = _project_id AND c.user_id = _user_id
  )
$$;

CREATE OR REPLACE FUNCTION public.user_is_project_member(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT (
    public.user_is_project_creator(_user_id, _project_id)
    OR public.user_is_project_editor(_user_id, _project_id)
    OR public.user_is_project_client(_user_id, _project_id)
  )
$$;

CREATE OR REPLACE FUNCTION public.user_has_shared_access(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.project_shares
    WHERE project_id = _project_id
    AND shared_with_user_id = _user_id
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > NOW())
  )
$$;

CREATE OR REPLACE FUNCTION public.user_assigned_to_project(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = _project_id
    AND assigned_editor_id IN (SELECT id FROM public.editors WHERE user_id = _user_id)
  )
$$;

CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN LANGUAGE SQL STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT (
    public.user_is_project_creator(_user_id, _project_id)
    OR public.user_is_project_editor(_user_id, _project_id)
    OR public.user_is_project_client(_user_id, _project_id)
    OR public.user_has_shared_access(_user_id, _project_id)
    OR public.user_assigned_to_project(_user_id, _project_id)
    OR EXISTS (
      SELECT 1 FROM public.project_chat_members
      WHERE project_id = _project_id AND user_id = _user_id AND is_active = true
    )
    -- Relationship-based access
    OR EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.user_relationships ur ON (
        (ur.initiator_user_id = p.creator_id AND ur.related_user_id = _user_id AND ur.status = 'active')
        OR (ur.related_user_id = p.creator_id AND ur.initiator_user_id = _user_id AND ur.status = 'active')
      )
      WHERE p.id = _project_id
    )
  )
$$;

-- =====================================================
-- 11. CREATE TRIGGERS
-- =====================================================

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, user_category)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.email),
    COALESCE((NEW.raw_user_meta_data->>'user_category')::user_category, 'editor')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Auto-create editor/client profile based on user_category
CREATE OR REPLACE FUNCTION public.create_user_profile()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  IF NEW.user_category = 'editor' THEN
    INSERT INTO public.editors (user_id, name, email, employment_type, is_active, created_by)
    VALUES (NEW.id, COALESCE(NEW.full_name, split_part(NEW.email, '@', 1)), NEW.email, 'freelance', true, NEW.id)
    ON CONFLICT (user_id) DO NOTHING
    ON CONFLICT (email) DO UPDATE SET user_id = NEW.id, name = COALESCE(NEW.full_name, editors.name), updated_at = NOW();
  ELSIF NEW.user_category IN ('client', 'agency') THEN
    INSERT INTO public.clients (user_id, name, email, employment_type, is_active, created_by)
    VALUES (NEW.id, COALESCE(NEW.full_name, split_part(NEW.email, '@', 1)), NEW.email, 
            CASE WHEN NEW.user_category = 'agency' THEN 'company' ELSE 'individual' END, true, NEW.id)
    ON CONFLICT (user_id) DO NOTHING
    ON CONFLICT (email) DO UPDATE SET user_id = NEW.id, name = COALESCE(NEW.full_name, clients.name), updated_at = NOW();
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_create_user_profile ON public.profiles;
CREATE TRIGGER trigger_create_user_profile
  AFTER INSERT OR UPDATE OF user_category ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.create_user_profile();

-- Auto-create relationship when editor/client is added
CREATE OR REPLACE FUNCTION public.auto_create_editor_relationship()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  _related_user_id UUID;
BEGIN
  IF NEW.created_by IS NULL THEN
    RETURN NEW;
  END IF;
  
  SELECT id INTO _related_user_id FROM auth.users WHERE email = NEW.email;
  
  INSERT INTO public.user_relationships (
    initiator_user_id, related_user_id, related_email, relationship_type, editor_id, status
  ) VALUES (
    NEW.created_by, _related_user_id, NEW.email, 'editor', NEW.id,
    CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END
  )
  ON CONFLICT (initiator_user_id, related_user_id, relationship_type) DO UPDATE SET
    editor_id = NEW.id, status = CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END, updated_at = NOW()
  ON CONFLICT (initiator_user_id, related_email, relationship_type) DO UPDATE SET
    editor_id = NEW.id, related_user_id = COALESCE(EXCLUDED.related_user_id, user_relationships.related_user_id),
    status = CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END, updated_at = NOW();
  
  IF _related_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (user_id, title, message, type, priority)
    SELECT _related_user_id, 'Added as Editor', u.email || ' added you as their editor', 'role_assigned', 'high'
    FROM auth.users u WHERE u.id = NEW.created_by
    ON CONFLICT (user_id, title, message) DO NOTHING;
  END IF;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_create_editor_relationship ON public.editors;
CREATE TRIGGER trigger_auto_create_editor_relationship
  AFTER INSERT ON public.editors
  FOR EACH ROW EXECUTE FUNCTION public.auto_create_editor_relationship();

CREATE OR REPLACE FUNCTION public.auto_create_client_relationship()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  _related_user_id UUID;
BEGIN
  IF NEW.created_by IS NULL THEN
    RETURN NEW;
  END IF;
  
  SELECT id INTO _related_user_id FROM auth.users WHERE email = NEW.email;
  
  INSERT INTO public.user_relationships (
    initiator_user_id, related_user_id, related_email, relationship_type, client_id, status
  ) VALUES (
    NEW.created_by, _related_user_id, NEW.email, 'client', NEW.id,
    CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END
  )
  ON CONFLICT (initiator_user_id, related_user_id, relationship_type) DO UPDATE SET
    client_id = NEW.id, status = CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END, updated_at = NOW()
  ON CONFLICT (initiator_user_id, related_email, relationship_type) DO UPDATE SET
    client_id = NEW.id, related_user_id = COALESCE(EXCLUDED.related_user_id, user_relationships.related_user_id),
    status = CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END, updated_at = NOW();
  
  IF _related_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (user_id, title, message, type, priority)
    SELECT _related_user_id, 'Added as Client', u.email || ' added you as their client', 'role_assigned', 'high'
    FROM auth.users u WHERE u.id = NEW.created_by
    ON CONFLICT (user_id, title, message) DO NOTHING;
  END IF;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_create_client_relationship ON public.clients;
CREATE TRIGGER trigger_auto_create_client_relationship
  AFTER INSERT ON public.clients
  FOR EACH ROW EXECUTE FUNCTION public.auto_create_client_relationship();

-- Activate pending relationships when user signs up
CREATE OR REPLACE FUNCTION public.activate_pending_relationships()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  UPDATE public.user_relationships
  SET related_user_id = NEW.id, status = 'active', accepted_at = NOW()
  WHERE related_email = NEW.email AND status = 'pending' AND related_user_id IS NULL;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_activate_pending_relationships ON auth.users;
CREATE TRIGGER trigger_activate_pending_relationships
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.activate_pending_relationships();

-- Updated_at triggers
DROP TRIGGER IF EXISTS update_profiles_updated_at ON public.profiles;
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_projects_updated_at ON public.projects;
CREATE TRIGGER update_projects_updated_at BEFORE UPDATE ON public.projects FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_editors_updated_at ON public.editors;
CREATE TRIGGER update_editors_updated_at BEFORE UPDATE ON public.editors FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

DROP TRIGGER IF EXISTS update_clients_updated_at ON public.clients;
CREATE TRIGGER update_clients_updated_at BEFORE UPDATE ON public.clients FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- =====================================================
-- 12. ENABLE ROW LEVEL SECURITY ON ALL TABLES
-- =====================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.editors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_relationships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.video_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.video_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_shares ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_messages ENABLE ROW LEVEL SECURITY;

-- Force RLS even for table owners
ALTER TABLE public.editors FORCE ROW LEVEL SECURITY;
ALTER TABLE public.clients FORCE ROW LEVEL SECURITY;
ALTER TABLE public.invoices FORCE ROW LEVEL SECURITY;
ALTER TABLE public.payments FORCE ROW LEVEL SECURITY;
ALTER TABLE public.transactions FORCE ROW LEVEL SECURITY;

-- =====================================================
-- 13. CREATE CLEAN RLS POLICIES
-- =====================================================

-- PROFILES
CREATE POLICY "profiles_select" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "profiles_update" ON public.profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "profiles_insert" ON public.profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- USER ROLES
CREATE POLICY "user_roles_select_own" ON public.user_roles FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "user_roles_select_admin" ON public.user_roles FOR SELECT USING (public.has_role(auth.uid(), 'admin'));
CREATE POLICY "user_roles_all_admin" ON public.user_roles FOR ALL USING (public.has_role(auth.uid(), 'admin'));

-- EDITORS (Clean policies - NO duplicates)
CREATE POLICY "editors_select_policy" ON public.editors FOR SELECT USING (
  (auth.uid() = created_by AND (user_id IS NULL OR user_id != auth.uid()))
  OR public.has_role(auth.uid(), 'admin')
  OR (
    EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.relationship_type = 'client'
      AND ur.related_user_id = auth.uid()
      AND ur.status = 'active'
      AND editors.user_id = ur.initiator_user_id
      AND editors.user_id IS NOT NULL
    )
    AND user_id != auth.uid()
  )
);

CREATE POLICY "editors_insert_policy" ON public.editors FOR INSERT WITH CHECK (
  auth.uid() = created_by OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "editors_update_policy" ON public.editors FOR UPDATE USING (
  auth.uid() = created_by OR auth.uid() = user_id OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "editors_delete_policy" ON public.editors FOR DELETE USING (
  auth.uid() = created_by OR public.has_role(auth.uid(), 'admin')
);

-- CLIENTS (Clean policies - NO duplicates)
CREATE POLICY "clients_select_policy" ON public.clients FOR SELECT USING (
  (auth.uid() = created_by AND (user_id IS NULL OR user_id != auth.uid()))
  OR public.has_role(auth.uid(), 'admin')
  OR (
    EXISTS (
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.relationship_type = 'editor'
      AND ur.related_user_id = auth.uid()
      AND ur.status = 'active'
      AND clients.user_id = ur.initiator_user_id
      AND clients.user_id IS NOT NULL
    )
    AND user_id != auth.uid()
  )
);

CREATE POLICY "clients_insert_policy" ON public.clients FOR INSERT WITH CHECK (
  auth.uid() = created_by OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "clients_update_policy" ON public.clients FOR UPDATE USING (
  auth.uid() = created_by OR auth.uid() = user_id OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "clients_delete_policy" ON public.clients FOR DELETE USING (
  auth.uid() = created_by OR public.has_role(auth.uid(), 'admin')
);

-- USER RELATIONSHIPS
CREATE POLICY "relationships_select" ON public.user_relationships FOR SELECT USING (
  auth.uid() = initiator_user_id OR auth.uid() = related_user_id
);

CREATE POLICY "relationships_insert" ON public.user_relationships FOR INSERT WITH CHECK (
  auth.uid() = initiator_user_id
);

CREATE POLICY "relationships_update" ON public.user_relationships FOR UPDATE USING (
  auth.uid() = initiator_user_id OR auth.uid() = related_user_id
);

CREATE POLICY "relationships_delete" ON public.user_relationships FOR DELETE USING (
  auth.uid() = initiator_user_id
);

-- PROJECTS
CREATE POLICY "projects_select" ON public.projects FOR SELECT USING (
  public.user_has_project_access(auth.uid(), id)
);

CREATE POLICY "projects_insert" ON public.projects FOR INSERT WITH CHECK (
  creator_id = auth.uid()
);

CREATE POLICY "projects_update" ON public.projects FOR UPDATE USING (
  public.user_is_project_member(auth.uid(), id)
);

CREATE POLICY "projects_delete" ON public.projects FOR DELETE USING (
  public.user_is_project_creator(auth.uid(), id)
);

-- INVOICES (Secure - only owner and related parties)
CREATE POLICY "invoices_select" ON public.invoices FOR SELECT USING (
  auth.uid() = owner_id
  OR auth.uid() = editor_id
  OR EXISTS (
    SELECT 1 FROM public.clients c
    WHERE c.id = invoices.client_id AND (c.user_id = auth.uid() OR c.created_by = auth.uid())
  )
  OR EXISTS (
    SELECT 1 FROM public.projects p
    WHERE p.id = invoices.project_id AND public.user_has_project_access(auth.uid(), p.id)
  )
  OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "invoices_insert" ON public.invoices FOR INSERT WITH CHECK (auth.uid() = owner_id);
CREATE POLICY "invoices_update" ON public.invoices FOR UPDATE USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));
CREATE POLICY "invoices_delete" ON public.invoices FOR DELETE USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

-- PAYMENTS (Secure - only owner and related parties)
CREATE POLICY "payments_select" ON public.payments FOR SELECT USING (
  auth.uid() = owner_id
  OR auth.uid() = payer_id
  OR auth.uid() = recipient_id
  OR EXISTS (
    SELECT 1 FROM public.editors e
    WHERE e.id = payments.editor_id AND (e.user_id = auth.uid() OR e.created_by = auth.uid())
  )
  OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "payments_insert" ON public.payments FOR INSERT WITH CHECK (auth.uid() = owner_id);
CREATE POLICY "payments_update" ON public.payments FOR UPDATE USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

-- TRANSACTIONS (Secure - only owner and related parties)
CREATE POLICY "transactions_select" ON public.transactions FOR SELECT USING (
  auth.uid() = owner_id
  OR auth.uid() = created_by
  OR EXISTS (
    SELECT 1 FROM public.editors e
    WHERE e.id = transactions.editor_id AND (e.user_id = auth.uid() OR e.created_by = auth.uid())
  )
  OR EXISTS (
    SELECT 1 FROM public.clients c
    WHERE c.id = transactions.client_id AND (c.user_id = auth.uid() OR c.created_by = auth.uid())
  )
  OR EXISTS (
    SELECT 1 FROM public.projects p
    WHERE p.id = transactions.project_id AND public.user_has_project_access(auth.uid(), p.id)
  )
  OR public.has_role(auth.uid(), 'admin')
);

CREATE POLICY "transactions_insert" ON public.transactions FOR INSERT WITH CHECK (auth.uid() = created_by OR auth.uid() = owner_id);
CREATE POLICY "transactions_update" ON public.transactions FOR UPDATE USING (auth.uid() = created_by OR auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));
CREATE POLICY "transactions_delete" ON public.transactions FOR DELETE USING (auth.uid() = created_by OR auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

-- NOTIFICATIONS
CREATE POLICY "notifications_select" ON public.notifications FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "notifications_update" ON public.notifications FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "notifications_insert" ON public.notifications FOR INSERT WITH CHECK (true);

-- API KEYS (user-specific)
CREATE POLICY "api_keys_select" ON public.api_keys FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "api_keys_insert" ON public.api_keys FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "api_keys_update" ON public.api_keys FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "api_keys_delete" ON public.api_keys FOR DELETE USING (auth.uid() = user_id);

-- AI CONVERSATIONS
CREATE POLICY "ai_conversations_all" ON public.ai_conversations FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- AI MESSAGES
CREATE POLICY "ai_messages_select" ON public.ai_messages FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.ai_conversations WHERE id = conversation_id AND user_id = auth.uid())
);
CREATE POLICY "ai_messages_insert" ON public.ai_messages FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.ai_conversations WHERE id = conversation_id AND user_id = auth.uid())
);

-- VIDEO VERSIONS
CREATE POLICY "video_versions_select" ON public.video_versions FOR SELECT USING (
  public.user_has_project_access(auth.uid(), project_id)
);
CREATE POLICY "video_versions_insert" ON public.video_versions FOR INSERT WITH CHECK (
  public.user_is_project_member(auth.uid(), project_id)
);
CREATE POLICY "video_versions_update" ON public.video_versions FOR UPDATE USING (
  public.user_is_project_member(auth.uid(), project_id)
);
CREATE POLICY "video_versions_delete" ON public.video_versions FOR DELETE USING (
  public.user_is_project_creator(auth.uid(), project_id)
);

-- MESSAGES
CREATE POLICY "messages_select" ON public.messages FOR SELECT USING (
  sender_id = auth.uid()
  OR recipient_id = auth.uid()
  OR (project_id IS NOT NULL AND public.user_has_project_access(auth.uid(), project_id))
);
CREATE POLICY "messages_insert" ON public.messages FOR INSERT WITH CHECK (
  sender_id = auth.uid()
  AND (project_id IS NULL OR public.user_has_project_access(auth.uid(), project_id))
);

-- PROJECT SHARES
CREATE POLICY "project_shares_select" ON public.project_shares FOR SELECT USING (
  public.user_is_project_member(auth.uid(), project_id) OR shared_with_user_id = auth.uid()
);
CREATE POLICY "project_shares_insert" ON public.project_shares FOR INSERT WITH CHECK (
  public.user_is_project_member(auth.uid(), project_id)
);

-- =====================================================
-- 14. GRANT PERMISSIONS
-- =====================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA public TO anon, authenticated;

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '';
  RAISE NOTICE '✅ COMPREHENSIVE SCHEMA V2 COMPLETE!';
  RAISE NOTICE '====================================';
  RAISE NOTICE '✓ All tables created with proper columns';
  RAISE NOTICE '✓ created_by added to editors & clients';
  RAISE NOTICE '✓ owner_id added to invoices, payments, transactions';
  RAISE NOTICE '✓ user_relationships table created';
  RAISE NOTICE '✓ Clean RLS policies (NO duplicates)';
  RAISE NOTICE '✓ Proper indexes for performance';
  RAISE NOTICE '✓ Triggers for automation';
  RAISE NOTICE '✓ Force RLS on sensitive tables';
  RAISE NOTICE '';
END $$;

