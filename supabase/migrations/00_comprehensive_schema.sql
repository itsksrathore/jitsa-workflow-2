-- =====================================================
-- COMPREHENSIVE DATABASE SCHEMA
-- Complete schema for the entire application
-- Version: 1.0
-- Date: 2024-10-23
-- =====================================================
-- This migration creates all tables, types, functions, 
-- policies, indexes, and triggers for the application
-- =====================================================

-- =====================================================
-- 1. ENABLE EXTENSIONS
-- =====================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =====================================================
-- 2. CREATE ENUMS
-- =====================================================

-- Create user_category enum
DO $$ BEGIN
    CREATE TYPE user_category AS ENUM ('editor', 'client', 'agency');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create app_role enum
DO $$ BEGIN
    CREATE TYPE app_role AS ENUM ('admin', 'editor', 'client', 'agency');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create employment_type enum
DO $$ BEGIN
    CREATE TYPE employment_type AS ENUM ('fulltime', 'freelance');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create payment_status enum
DO $$ BEGIN
    CREATE TYPE payment_status AS ENUM ('pending', 'paid', 'overdue');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create payment_type enum
DO $$ BEGIN
    CREATE TYPE payment_type AS ENUM ('freelance', 'fulltime');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create project_status enum
DO $$ BEGIN
    CREATE TYPE project_status AS ENUM ('draft', 'in_review', 'approved', 'completed', 'pending');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create subscription_tier enum
DO $$ BEGIN
    CREATE TYPE subscription_tier AS ENUM ('free', 'basic', 'pro', 'premium', 'enterprise');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create approval_status enum
DO $$ BEGIN
    CREATE TYPE approval_status AS ENUM ('pending', 'approved', 'rejected', 'corrections_needed');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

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

-- EDITORS TABLE
CREATE TABLE IF NOT EXISTS public.editors (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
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

-- CLIENTS TABLE
CREATE TABLE IF NOT EXISTS public.clients (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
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

-- VIDEO VERSIONS TABLE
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

-- VIDEO FEEDBACK TABLE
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

-- CONVERSATIONS TABLE
CREATE TABLE IF NOT EXISTS public.conversations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL UNIQUE,
  name TEXT,
  is_group BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- CONVERSATION MEMBERS TABLE
CREATE TABLE IF NOT EXISTS public.conversation_members (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  conversation_id UUID REFERENCES public.conversations(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  joined_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(conversation_id, user_id)
);

-- MESSAGES TABLE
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

-- MESSAGE READ RECEIPTS TABLE
CREATE TABLE IF NOT EXISTS public.message_read_receipts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  message_id UUID REFERENCES public.messages(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  read_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(message_id, user_id)
);

-- PROJECT LAST READ (MESSAGE READ TRACKING)
CREATE TABLE IF NOT EXISTS public.project_last_read (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE NOT NULL,
  user_id UUID NOT NULL,
  last_read_at TIMESTAMPTZ DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(project_id, user_id)
);

-- CHAT JOIN REQUESTS TABLE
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

-- PROJECT CHAT MEMBERS TABLE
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

-- PROJECT SHARES TABLE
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

-- PROJECT ACCESS REQUESTS TABLE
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

-- PROJECT SHARE ACCESS LOGS TABLE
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
-- 7. FINANCIAL TABLES
-- =====================================================

-- PAYMENTS TABLE
CREATE TABLE IF NOT EXISTS public.payments (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- INVOICES TABLE
CREATE TABLE IF NOT EXISTS public.invoices (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- INVOICE ITEMS TABLE
CREATE TABLE IF NOT EXISTS public.invoice_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  invoice_id UUID REFERENCES public.invoices(id) ON DELETE CASCADE NOT NULL,
  project_id UUID REFERENCES public.projects(id) ON DELETE SET NULL,
  item_name TEXT NOT NULL,
  amount DECIMAL(10, 2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- TRANSACTIONS TABLE
CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- NOTIFICATIONS TABLE
CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  type TEXT NOT NULL,
  link TEXT,
  priority TEXT,
  read BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- API KEYS TABLE
CREATE TABLE IF NOT EXISTS public.api_keys (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  provider TEXT NOT NULL CHECK (provider IN ('openai', 'gemini', 'grok', 'openrouter')),
  api_key TEXT NOT NULL,
  is_active BOOLEAN DEFAULT true,
  created_by UUID,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(provider)
);

-- AI CONVERSATIONS TABLE
CREATE TABLE IF NOT EXISTS public.ai_conversations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  title TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- AI MESSAGES TABLE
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

-- Profiles indexes
CREATE INDEX IF NOT EXISTS idx_profiles_email ON public.profiles(email);
CREATE INDEX IF NOT EXISTS idx_profiles_user_category ON public.profiles(user_category);

-- User roles indexes
CREATE INDEX IF NOT EXISTS idx_user_roles_user_id ON public.user_roles(user_id);
CREATE INDEX IF NOT EXISTS idx_user_roles_role ON public.user_roles(role);

-- Editors indexes
CREATE INDEX IF NOT EXISTS idx_editors_user_id ON public.editors(user_id);
CREATE INDEX IF NOT EXISTS idx_editors_email ON public.editors(email);
CREATE INDEX IF NOT EXISTS idx_editors_employment_type ON public.editors(employment_type);

-- Clients indexes
CREATE INDEX IF NOT EXISTS idx_clients_user_id ON public.clients(user_id);
CREATE INDEX IF NOT EXISTS idx_clients_email ON public.clients(email);

-- Projects indexes
CREATE INDEX IF NOT EXISTS idx_projects_creator_id ON public.projects(creator_id);
CREATE INDEX IF NOT EXISTS idx_projects_created_by ON public.projects(created_by);
CREATE INDEX IF NOT EXISTS idx_projects_client_id ON public.projects(client_id);
CREATE INDEX IF NOT EXISTS idx_projects_editor_id ON public.projects(editor_id);
CREATE INDEX IF NOT EXISTS idx_projects_status ON public.projects(status);
CREATE INDEX IF NOT EXISTS idx_projects_deadline ON public.projects(deadline);

-- Video versions indexes
CREATE INDEX IF NOT EXISTS idx_video_versions_project_id ON public.video_versions(project_id);
CREATE INDEX IF NOT EXISTS idx_video_versions_approval_status ON public.video_versions(approval_status);

-- Video feedback indexes
CREATE INDEX IF NOT EXISTS idx_video_feedback_version_id ON public.video_feedback(version_id);
CREATE INDEX IF NOT EXISTS idx_video_feedback_user_id ON public.video_feedback(user_id);
CREATE INDEX IF NOT EXISTS idx_video_feedback_parent_id ON public.video_feedback(parent_id);

-- Conversations indexes
CREATE INDEX IF NOT EXISTS idx_conversations_project_id ON public.conversations(project_id);

-- Messages indexes
CREATE INDEX IF NOT EXISTS idx_messages_conversation_id ON public.messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_messages_sender_id ON public.messages(sender_id);
CREATE INDEX IF NOT EXISTS idx_messages_project_id ON public.messages(project_id);
CREATE INDEX IF NOT EXISTS idx_messages_created_at ON public.messages(created_at);

-- Message read receipts indexes
CREATE INDEX IF NOT EXISTS idx_message_read_receipts_message_id ON public.message_read_receipts(message_id);
CREATE INDEX IF NOT EXISTS idx_message_read_receipts_user_id ON public.message_read_receipts(user_id);

-- Project shares indexes
CREATE INDEX IF NOT EXISTS idx_project_shares_token ON public.project_shares(share_token);
CREATE INDEX IF NOT EXISTS idx_project_shares_project_id ON public.project_shares(project_id);

-- Notifications indexes
CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON public.notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_read ON public.notifications(read);

-- Invoices indexes
CREATE INDEX IF NOT EXISTS idx_invoices_client_id ON public.invoices(client_id);
CREATE INDEX IF NOT EXISTS idx_invoices_project_id ON public.invoices(project_id);
CREATE INDEX IF NOT EXISTS idx_invoices_month ON public.invoices(month);

-- Transactions indexes
CREATE INDEX IF NOT EXISTS idx_transactions_editor_id ON public.transactions(editor_id);
CREATE INDEX IF NOT EXISTS idx_transactions_client_id ON public.transactions(client_id);
CREATE INDEX IF NOT EXISTS idx_transactions_project_id ON public.transactions(project_id);

-- AI conversations indexes
CREATE INDEX IF NOT EXISTS idx_ai_conversations_user_id ON public.ai_conversations(user_id);

-- AI messages indexes
CREATE INDEX IF NOT EXISTS idx_ai_messages_conversation_id ON public.ai_messages(conversation_id);

-- =====================================================
-- 10. CREATE UTILITY FUNCTIONS
-- =====================================================

-- Function to update updated_at column
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to check if user has role
CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role app_role)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = _user_id AND role = _role
  )
$$;

-- Function to check if user is admin
CREATE OR REPLACE FUNCTION public.is_admin(_user_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = _user_id AND role = 'admin'
  )
$$;

-- Function to get user email
CREATE OR REPLACE FUNCTION public.get_user_email(_user_id UUID)
RETURNS TEXT
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT email FROM auth.users WHERE id = _user_id
$$;

-- Function to check if user owns project
CREATE OR REPLACE FUNCTION public.user_owns_project(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = _project_id AND creator_id = _user_id
  )
$$;

-- Function to check if user is project creator
CREATE OR REPLACE FUNCTION public.user_is_project_creator(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = _project_id AND creator_id = _user_id
  )
$$;

-- Function to check if user is project editor
CREATE OR REPLACE FUNCTION public.user_is_project_editor(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects p
    JOIN public.editors e ON p.editor_id = e.id
    WHERE p.id = _project_id AND e.user_id = _user_id
  )
$$;

-- Function to check if user is project client
CREATE OR REPLACE FUNCTION public.user_is_project_client(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects p
    JOIN public.clients c ON p.client_id = c.id
    WHERE p.id = _project_id AND c.user_id = _user_id
  )
$$;

-- Function to check if user is project member
CREATE OR REPLACE FUNCTION public.user_is_project_member(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = _project_id
    AND (
      creator_id = _user_id
      OR editor_id IN (SELECT id FROM public.editors WHERE user_id = _user_id)
      OR client_id IN (SELECT id FROM public.clients WHERE user_id = _user_id)
    )
  )
$$;

-- Function to check if user has shared access
CREATE OR REPLACE FUNCTION public.user_has_shared_access(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.project_shares
    WHERE project_id = _project_id
    AND shared_with_user_id = _user_id
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > NOW())
  )
$$;

-- Function to check if user assigned to project
CREATE OR REPLACE FUNCTION public.user_assigned_to_project(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = _project_id
    AND (
      assigned_editor_id IN (SELECT id FROM public.editors WHERE user_id = _user_id)
    )
  )
$$;

-- Function to check if user has project access (comprehensive)
CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (
    public.user_is_project_creator(_user_id, _project_id)
    OR public.user_is_project_editor(_user_id, _project_id)
    OR public.user_is_project_client(_user_id, _project_id)
    OR public.user_has_shared_access(_user_id, _project_id)
    OR public.user_assigned_to_project(_user_id, _project_id)
    OR EXISTS (
      SELECT 1 FROM public.project_chat_members
      WHERE project_id = _project_id
      AND user_id = _user_id
      AND is_active = true
    )
  )
$$;

-- Function to get accessible project IDs for a user
CREATE OR REPLACE FUNCTION public.user_accessible_project_ids(_user_id UUID)
RETURNS TABLE(project_id UUID)
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT DISTINCT id as project_id
  FROM public.projects
  WHERE creator_id = _user_id
     OR editor_id IN (SELECT id FROM public.editors WHERE user_id = _user_id)
     OR client_id IN (SELECT id FROM public.clients WHERE user_id = _user_id)
     OR id IN (
       SELECT project_id FROM public.project_shares
       WHERE shared_with_user_id = _user_id
       AND is_active = true
       AND (expires_at IS NULL OR expires_at > NOW())
     )
     OR id IN (
       SELECT project_id FROM public.project_chat_members
       WHERE user_id = _user_id AND is_active = true
     )
$$;

-- Transaction helper functions
CREATE OR REPLACE FUNCTION public.is_transaction_owner(transaction_row public.transactions, user_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
  SELECT transaction_row.created_by = user_id
$$;

CREATE OR REPLACE FUNCTION public.is_transaction_editor(transaction_row public.transactions, user_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.editors
    WHERE id = transaction_row.editor_id AND editors.user_id = user_id
  )
$$;

CREATE OR REPLACE FUNCTION public.is_transaction_client(transaction_row public.transactions, user_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.clients
    WHERE id = transaction_row.client_id AND clients.user_id = user_id
  )
$$;

CREATE OR REPLACE FUNCTION public.is_transaction_project_owner(transaction_row public.transactions, user_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id = transaction_row.project_id AND creator_id = user_id
  )
$$;

-- Function to validate share token
CREATE OR REPLACE FUNCTION public.validate_share_token(_token TEXT)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.project_shares
    WHERE share_token = _token
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > NOW())
  )
$$;

-- Function to get share info
CREATE OR REPLACE FUNCTION public.get_share_info(_token TEXT)
RETURNS JSONB
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT to_jsonb(ps.*)
  FROM public.project_shares ps
  WHERE ps.share_token = _token
  AND ps.is_active = true
  AND (ps.expires_at IS NULL OR ps.expires_at > NOW())
  LIMIT 1
$$;

-- Function to check share access level
CREATE OR REPLACE FUNCTION public.has_share_access(
  p_user_id UUID,
  p_project_id UUID,
  p_required_level TEXT
)
RETURNS BOOLEAN
LANGUAGE PLPGSQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  user_level TEXT;
  level_hierarchy TEXT[] := ARRAY['view', 'chat', 'edit', 'admin', 'owner'];
  required_index INT;
  user_index INT;
BEGIN
  -- Get user's access level
  SELECT access_level INTO user_level
  FROM public.project_shares
  WHERE project_id = p_project_id
  AND shared_with_user_id = p_user_id
  AND is_active = true
  AND (expires_at IS NULL OR expires_at > NOW())
  LIMIT 1;
  
  IF user_level IS NULL THEN
    RETURN false;
  END IF;
  
  -- Get indexes in hierarchy
  SELECT array_position(level_hierarchy, p_required_level) INTO required_index;
  SELECT array_position(level_hierarchy, user_level) INTO user_index;
  
  -- User has access if their level is >= required level
  RETURN user_index >= required_index;
END;
$$;

-- =====================================================
-- 11. CREATE TRIGGERS
-- =====================================================

-- Trigger for profiles updated_at
DROP TRIGGER IF EXISTS update_profiles_updated_at ON public.profiles;
CREATE TRIGGER update_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for projects updated_at
DROP TRIGGER IF EXISTS update_projects_updated_at ON public.projects;
CREATE TRIGGER update_projects_updated_at
  BEFORE UPDATE ON public.projects
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for editors updated_at
DROP TRIGGER IF EXISTS update_editors_updated_at ON public.editors;
CREATE TRIGGER update_editors_updated_at
  BEFORE UPDATE ON public.editors
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for clients updated_at
DROP TRIGGER IF EXISTS update_clients_updated_at ON public.clients;
CREATE TRIGGER update_clients_updated_at
  BEFORE UPDATE ON public.clients
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for video_versions updated_at
DROP TRIGGER IF EXISTS update_video_versions_updated_at ON public.video_versions;
CREATE TRIGGER update_video_versions_updated_at
  BEFORE UPDATE ON public.video_versions
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for video_feedback updated_at
DROP TRIGGER IF EXISTS update_video_feedback_updated_at ON public.video_feedback;
CREATE TRIGGER update_video_feedback_updated_at
  BEFORE UPDATE ON public.video_feedback
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for conversations updated_at
DROP TRIGGER IF EXISTS update_conversations_updated_at ON public.conversations;
CREATE TRIGGER update_conversations_updated_at
  BEFORE UPDATE ON public.conversations
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for project_shares updated_at
DROP TRIGGER IF EXISTS update_project_shares_updated_at ON public.project_shares;
CREATE TRIGGER update_project_shares_updated_at
  BEFORE UPDATE ON public.project_shares
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for api_keys updated_at
DROP TRIGGER IF EXISTS update_api_keys_updated_at ON public.api_keys;
CREATE TRIGGER update_api_keys_updated_at
  BEFORE UPDATE ON public.api_keys
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for ai_conversations updated_at
DROP TRIGGER IF EXISTS update_ai_conversations_updated_at ON public.ai_conversations;
CREATE TRIGGER update_ai_conversations_updated_at
  BEFORE UPDATE ON public.ai_conversations
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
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
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- Auto-add project members to chat
CREATE OR REPLACE FUNCTION public.auto_add_project_members_to_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  -- Add project creator to chat
  IF EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.creator_id) THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    VALUES (NEW.id, NEW.creator_id)
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;

  -- Add editor to chat if exists
  IF NEW.editor_id IS NOT NULL THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    SELECT NEW.id, e.user_id
    FROM public.editors e
    WHERE e.id = NEW.editor_id AND e.user_id IS NOT NULL
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;

  -- Add client to chat if exists
  IF NEW.client_id IS NOT NULL THEN
    INSERT INTO public.project_chat_members (project_id, user_id)
    SELECT NEW.id, c.user_id
    FROM public.clients c
    WHERE c.id = NEW.client_id AND c.user_id IS NOT NULL
    ON CONFLICT (project_id, user_id) DO NOTHING;
  END IF;

  -- Create conversation for the project
  INSERT INTO public.conversations (project_id, name, is_group)
  VALUES (NEW.id, 'Project Chat', true)
  ON CONFLICT (project_id) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_add_project_members ON public.projects;
CREATE TRIGGER trigger_auto_add_project_members
  AFTER INSERT ON public.projects
  FOR EACH ROW
  EXECUTE FUNCTION public.auto_add_project_members_to_chat();

-- Notify project owner of access request
CREATE OR REPLACE FUNCTION public.notify_project_owner_of_access_request()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO public.notifications (
    user_id,
    title,
    message,
    type,
    link,
    priority
  )
  SELECT
    p.creator_id,
    'New Access Request',
    COALESCE(NEW.requester_name, 'Someone') || ' requested access to: ' || p.title,
    'access_request',
    '/projects/' || NEW.project_id,
    'high'
  FROM public.projects p
  WHERE p.id = NEW.project_id;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_notify_access_request ON public.project_access_requests;
CREATE TRIGGER trigger_notify_access_request
  AFTER INSERT ON public.project_access_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_project_owner_of_access_request();

-- =====================================================
-- 12. ENABLE ROW LEVEL SECURITY
-- =====================================================

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.editors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.video_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.video_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversation_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.message_read_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_last_read ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_join_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_chat_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_shares ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_access_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_share_access_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoice_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_messages ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- 13. CREATE RLS POLICIES
-- =====================================================

-- PROFILES POLICIES
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
CREATE POLICY "Users can view own profile"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

-- USER ROLES POLICIES
DROP POLICY IF EXISTS "Users can view own roles" ON public.user_roles;
CREATE POLICY "Users can view own roles"
  ON public.user_roles FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins can view all roles" ON public.user_roles;
CREATE POLICY "Admins can view all roles"
  ON public.user_roles FOR SELECT
  USING (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Admins can manage roles" ON public.user_roles;
CREATE POLICY "Admins can manage roles"
  ON public.user_roles FOR ALL
  USING (public.has_role(auth.uid(), 'admin'));

-- EDITORS POLICIES
DROP POLICY IF EXISTS "Editors can view own data" ON public.editors;
CREATE POLICY "Editors can view own data"
  ON public.editors FOR SELECT
  USING (auth.uid() = user_id OR public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Admins can manage editors" ON public.editors;
CREATE POLICY "Admins can manage editors"
  ON public.editors FOR ALL
  USING (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Editors can update own data" ON public.editors;
CREATE POLICY "Editors can update own data"
  ON public.editors FOR UPDATE
  USING (auth.uid() = user_id);

-- CLIENTS POLICIES
DROP POLICY IF EXISTS "Clients can view own data" ON public.clients;
CREATE POLICY "Clients can view own data"
  ON public.clients FOR SELECT
  USING (auth.uid() = user_id OR public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Admins can manage clients" ON public.clients;
CREATE POLICY "Admins can manage clients"
  ON public.clients FOR ALL
  USING (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Clients can update own data" ON public.clients;
CREATE POLICY "Clients can update own data"
  ON public.clients FOR UPDATE
  USING (auth.uid() = user_id);

-- PROJECT TYPES POLICIES
DROP POLICY IF EXISTS "Anyone can view project types" ON public.project_types;
CREATE POLICY "Anyone can view project types"
  ON public.project_types FOR SELECT
  TO authenticated USING (true);

DROP POLICY IF EXISTS "Admins can manage project types" ON public.project_types;
CREATE POLICY "Admins can manage project types"
  ON public.project_types FOR ALL
  USING (public.has_role(auth.uid(), 'admin'));

-- PROJECTS POLICIES
DROP POLICY IF EXISTS "Users can view accessible projects" ON public.projects;
CREATE POLICY "Users can view accessible projects"
  ON public.projects FOR SELECT
  TO authenticated
  USING (public.user_has_project_access(auth.uid(), id));

DROP POLICY IF EXISTS "Users can create projects" ON public.projects;
CREATE POLICY "Users can create projects"
  ON public.projects FOR INSERT
  TO authenticated
  WITH CHECK (creator_id = auth.uid());

DROP POLICY IF EXISTS "Users can update their projects" ON public.projects;
CREATE POLICY "Users can update their projects"
  ON public.projects FOR UPDATE
  TO authenticated
  USING (public.user_is_project_member(auth.uid(), id));

DROP POLICY IF EXISTS "Users can delete their projects" ON public.projects;
CREATE POLICY "Users can delete their projects"
  ON public.projects FOR DELETE
  TO authenticated
  USING (public.user_is_project_creator(auth.uid(), id));

-- PROJECT CLIENTS POLICIES
DROP POLICY IF EXISTS "Users can view project clients" ON public.project_clients;
CREATE POLICY "Users can view project clients"
  ON public.project_clients FOR SELECT
  USING (public.user_has_project_access(auth.uid(), project_id));

DROP POLICY IF EXISTS "Project creators can manage clients" ON public.project_clients;
CREATE POLICY "Project creators can manage clients"
  ON public.project_clients FOR ALL
  USING (public.user_is_project_creator(auth.uid(), project_id));

-- VIDEO VERSIONS POLICIES
DROP POLICY IF EXISTS "Users can view project versions" ON public.video_versions;
CREATE POLICY "Users can view project versions"
  ON public.video_versions FOR SELECT
  USING (public.user_has_project_access(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can create versions" ON public.video_versions;
CREATE POLICY "Users can create versions"
  ON public.video_versions FOR INSERT
  WITH CHECK (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can update versions" ON public.video_versions;
CREATE POLICY "Users can update versions"
  ON public.video_versions FOR UPDATE
  USING (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can delete versions" ON public.video_versions;
CREATE POLICY "Users can delete versions"
  ON public.video_versions FOR DELETE
  USING (public.user_is_project_creator(auth.uid(), project_id));

-- VIDEO FEEDBACK POLICIES
DROP POLICY IF EXISTS "Users can view feedback" ON public.video_feedback;
CREATE POLICY "Users can view feedback"
  ON public.video_feedback FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.video_versions vv
      WHERE vv.id = version_id
      AND public.user_has_project_access(auth.uid(), vv.project_id)
    )
  );

DROP POLICY IF EXISTS "Users can add feedback" ON public.video_feedback;
CREATE POLICY "Users can add feedback"
  ON public.video_feedback FOR INSERT
  WITH CHECK (
    auth.uid() = user_id
    AND EXISTS (
      SELECT 1 FROM public.video_versions vv
      WHERE vv.id = version_id
      AND public.user_has_project_access(auth.uid(), vv.project_id)
    )
  );

DROP POLICY IF EXISTS "Users can update own feedback" ON public.video_feedback;
CREATE POLICY "Users can update own feedback"
  ON public.video_feedback FOR UPDATE
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete own feedback" ON public.video_feedback;
CREATE POLICY "Users can delete own feedback"
  ON public.video_feedback FOR DELETE
  USING (auth.uid() = user_id);

-- CONVERSATIONS POLICIES
DROP POLICY IF EXISTS "Users can view accessible conversations" ON public.conversations;
CREATE POLICY "Users can view accessible conversations"
  ON public.conversations FOR SELECT
  USING (
    project_id IS NULL
    OR public.user_has_project_access(auth.uid(), project_id)
  );

DROP POLICY IF EXISTS "Users can create conversations" ON public.conversations;
CREATE POLICY "Users can create conversations"
  ON public.conversations FOR INSERT
  WITH CHECK (
    project_id IS NULL
    OR public.user_has_project_access(auth.uid(), project_id)
  );

DROP POLICY IF EXISTS "Users can update conversations" ON public.conversations;
CREATE POLICY "Users can update conversations"
  ON public.conversations FOR UPDATE
  USING (
    project_id IS NULL
    OR public.user_has_project_access(auth.uid(), project_id)
  );

-- CONVERSATION MEMBERS POLICIES
DROP POLICY IF EXISTS "Users can view conversation members" ON public.conversation_members;
CREATE POLICY "Users can view conversation members"
  ON public.conversation_members FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = conversation_id
      AND (c.project_id IS NULL OR public.user_has_project_access(auth.uid(), c.project_id))
    )
  );

DROP POLICY IF EXISTS "Users can add conversation members" ON public.conversation_members;
CREATE POLICY "Users can add conversation members"
  ON public.conversation_members FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = conversation_id
      AND (c.project_id IS NULL OR public.user_has_project_access(auth.uid(), c.project_id))
    )
  );

-- MESSAGES POLICIES
DROP POLICY IF EXISTS "Users can view relevant messages" ON public.messages;
CREATE POLICY "Users can view relevant messages"
  ON public.messages FOR SELECT
  USING (
    sender_id = auth.uid()
    OR recipient_id = auth.uid()
    OR (project_id IS NOT NULL AND public.user_has_project_access(auth.uid(), project_id))
  );

DROP POLICY IF EXISTS "Users can send messages" ON public.messages;
CREATE POLICY "Users can send messages"
  ON public.messages FOR INSERT
  WITH CHECK (
    sender_id = auth.uid()
    AND (project_id IS NULL OR public.user_has_project_access(auth.uid(), project_id))
  );

DROP POLICY IF EXISTS "Users can update message status" ON public.messages;
CREATE POLICY "Users can update message status"
  ON public.messages FOR UPDATE
  USING (recipient_id = auth.uid() OR sender_id = auth.uid());

DROP POLICY IF EXISTS "Users can delete their messages" ON public.messages;
CREATE POLICY "Users can delete their messages"
  ON public.messages FOR DELETE
  USING (sender_id = auth.uid());

-- MESSAGE READ RECEIPTS POLICIES
DROP POLICY IF EXISTS "Users can view read receipts" ON public.message_read_receipts;
CREATE POLICY "Users can view read receipts"
  ON public.message_read_receipts FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create read receipts" ON public.message_read_receipts;
CREATE POLICY "Users can create read receipts"
  ON public.message_read_receipts FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update read receipts" ON public.message_read_receipts;
CREATE POLICY "Users can update read receipts"
  ON public.message_read_receipts FOR UPDATE
  USING (auth.uid() = user_id);

-- PROJECT LAST READ POLICIES
DROP POLICY IF EXISTS "Users can manage own read status" ON public.project_last_read;
CREATE POLICY "Users can manage own read status"
  ON public.project_last_read FOR ALL
  USING (auth.uid() = user_id);

-- CHAT JOIN REQUESTS POLICIES
DROP POLICY IF EXISTS "Users can view join requests" ON public.chat_join_requests;
CREATE POLICY "Users can view join requests"
  ON public.chat_join_requests FOR SELECT
  USING (public.user_has_project_access(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can create join requests" ON public.chat_join_requests;
CREATE POLICY "Users can create join requests"
  ON public.chat_join_requests FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Project creators can manage requests" ON public.chat_join_requests;
CREATE POLICY "Project creators can manage requests"
  ON public.chat_join_requests FOR UPDATE
  USING (public.user_is_project_creator(auth.uid(), project_id));

-- PROJECT CHAT MEMBERS POLICIES
DROP POLICY IF EXISTS "Users can view chat members" ON public.project_chat_members;
CREATE POLICY "Users can view chat members"
  ON public.project_chat_members FOR SELECT
  USING (public.user_has_project_access(auth.uid(), project_id));

DROP POLICY IF EXISTS "Project members can add chat members" ON public.project_chat_members;
CREATE POLICY "Project members can add chat members"
  ON public.project_chat_members FOR INSERT
  WITH CHECK (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Project members can update chat members" ON public.project_chat_members;
CREATE POLICY "Project members can update chat members"
  ON public.project_chat_members FOR UPDATE
  USING (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Project members can remove chat members" ON public.project_chat_members;
CREATE POLICY "Project members can remove chat members"
  ON public.project_chat_members FOR DELETE
  USING (public.user_is_project_member(auth.uid(), project_id));

-- PROJECT SHARES POLICIES
DROP POLICY IF EXISTS "Users can view relevant shares" ON public.project_shares;
CREATE POLICY "Users can view relevant shares"
  ON public.project_shares FOR SELECT
  USING (
    public.user_is_project_member(auth.uid(), project_id)
    OR shared_with_user_id = auth.uid()
  );

DROP POLICY IF EXISTS "Users can create shares" ON public.project_shares;
CREATE POLICY "Users can create shares"
  ON public.project_shares FOR INSERT
  WITH CHECK (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can update shares" ON public.project_shares;
CREATE POLICY "Users can update shares"
  ON public.project_shares FOR UPDATE
  USING (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can delete shares" ON public.project_shares;
CREATE POLICY "Users can delete shares"
  ON public.project_shares FOR DELETE
  USING (public.user_is_project_member(auth.uid(), project_id));

-- PROJECT ACCESS REQUESTS POLICIES
DROP POLICY IF EXISTS "Users can view access requests" ON public.project_access_requests;
CREATE POLICY "Users can view access requests"
  ON public.project_access_requests FOR SELECT
  USING (
    public.user_has_project_access(auth.uid(), project_id)
    OR requester_user_id = auth.uid()
  );

DROP POLICY IF EXISTS "Users can create access requests" ON public.project_access_requests;
CREATE POLICY "Users can create access requests"
  ON public.project_access_requests FOR INSERT
  WITH CHECK (requester_user_id = auth.uid());

DROP POLICY IF EXISTS "Project owners can manage requests" ON public.project_access_requests;
CREATE POLICY "Project owners can manage requests"
  ON public.project_access_requests FOR UPDATE
  USING (public.user_is_project_member(auth.uid(), project_id));

DROP POLICY IF EXISTS "Users can delete own requests" ON public.project_access_requests;
CREATE POLICY "Users can delete own requests"
  ON public.project_access_requests FOR DELETE
  USING (
    public.user_is_project_member(auth.uid(), project_id)
    OR requester_user_id = auth.uid()
  );

-- PROJECT SHARE ACCESS LOGS POLICIES
DROP POLICY IF EXISTS "Users can view own access logs" ON public.project_share_access_logs;
CREATE POLICY "Users can view own access logs"
  ON public.project_share_access_logs FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Anyone can insert access logs" ON public.project_share_access_logs;
CREATE POLICY "Anyone can insert access logs"
  ON public.project_share_access_logs FOR INSERT
  TO anon, authenticated
  WITH CHECK (true);

-- PAYMENTS POLICIES
DROP POLICY IF EXISTS "Admins can manage payments" ON public.payments;
CREATE POLICY "Admins can manage payments"
  ON public.payments FOR ALL
  USING (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Editors can view own payments" ON public.payments;
CREATE POLICY "Editors can view own payments"
  ON public.payments FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.editors
      WHERE editors.id = editor_id
      AND editors.user_id = auth.uid()
    )
  );

-- INVOICES POLICIES
DROP POLICY IF EXISTS "Users can view invoices" ON public.invoices;
CREATE POLICY "Users can view invoices"
  ON public.invoices FOR SELECT
  USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users can create invoices" ON public.invoices;
CREATE POLICY "Users can create invoices"
  ON public.invoices FOR INSERT
  WITH CHECK (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users can update invoices" ON public.invoices;
CREATE POLICY "Users can update invoices"
  ON public.invoices FOR UPDATE
  USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users can delete invoices" ON public.invoices;
CREATE POLICY "Users can delete invoices"
  ON public.invoices FOR DELETE
  USING (auth.uid() IS NOT NULL);

-- INVOICE ITEMS POLICIES
DROP POLICY IF EXISTS "Users can view invoice items" ON public.invoice_items;
CREATE POLICY "Users can view invoice items"
  ON public.invoice_items FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.invoices
      WHERE invoices.id = invoice_id
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

DROP POLICY IF EXISTS "Users can insert invoice items" ON public.invoice_items;
CREATE POLICY "Users can insert invoice items"
  ON public.invoice_items FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.invoices
      WHERE invoices.id = invoice_id
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

DROP POLICY IF EXISTS "Users can update invoice items" ON public.invoice_items;
CREATE POLICY "Users can update invoice items"
  ON public.invoice_items FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.invoices
      WHERE invoices.id = invoice_id
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

DROP POLICY IF EXISTS "Users can delete invoice items" ON public.invoice_items;
CREATE POLICY "Users can delete invoice items"
  ON public.invoice_items FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM public.invoices
      WHERE invoices.id = invoice_id
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

-- TRANSACTIONS POLICIES
DROP POLICY IF EXISTS "Users can view transactions" ON public.transactions;
CREATE POLICY "Users can view transactions"
  ON public.transactions FOR SELECT
  USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users can create transactions" ON public.transactions;
CREATE POLICY "Users can create transactions"
  ON public.transactions FOR INSERT
  WITH CHECK (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users can update transactions" ON public.transactions;
CREATE POLICY "Users can update transactions"
  ON public.transactions FOR UPDATE
  USING (auth.uid() IS NOT NULL);

DROP POLICY IF EXISTS "Users can delete transactions" ON public.transactions;
CREATE POLICY "Users can delete transactions"
  ON public.transactions FOR DELETE
  USING (auth.uid() IS NOT NULL);

-- NOTIFICATIONS POLICIES
DROP POLICY IF EXISTS "Users can view own notifications" ON public.notifications;
CREATE POLICY "Users can view own notifications"
  ON public.notifications FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own notifications" ON public.notifications;
CREATE POLICY "Users can update own notifications"
  ON public.notifications FOR UPDATE
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "System can create notifications" ON public.notifications;
CREATE POLICY "System can create notifications"
  ON public.notifications FOR INSERT
  WITH CHECK (true);

-- API KEYS POLICIES
DROP POLICY IF EXISTS "Only admins can view API keys" ON public.api_keys;
CREATE POLICY "Only admins can view API keys"
  ON public.api_keys FOR SELECT
  USING (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Only admins can insert API keys" ON public.api_keys;
CREATE POLICY "Only admins can insert API keys"
  ON public.api_keys FOR INSERT
  WITH CHECK (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Only admins can update API keys" ON public.api_keys;
CREATE POLICY "Only admins can update API keys"
  ON public.api_keys FOR UPDATE
  USING (public.has_role(auth.uid(), 'admin'));

DROP POLICY IF EXISTS "Only admins can delete API keys" ON public.api_keys;
CREATE POLICY "Only admins can delete API keys"
  ON public.api_keys FOR DELETE
  USING (public.has_role(auth.uid(), 'admin'));

-- AI CONVERSATIONS POLICIES
DROP POLICY IF EXISTS "Users can view own conversations" ON public.ai_conversations;
CREATE POLICY "Users can view own conversations"
  ON public.ai_conversations FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create own conversations" ON public.ai_conversations;
CREATE POLICY "Users can create own conversations"
  ON public.ai_conversations FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own conversations" ON public.ai_conversations;
CREATE POLICY "Users can update own conversations"
  ON public.ai_conversations FOR UPDATE
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete own conversations" ON public.ai_conversations;
CREATE POLICY "Users can delete own conversations"
  ON public.ai_conversations FOR DELETE
  USING (auth.uid() = user_id);

-- AI MESSAGES POLICIES
DROP POLICY IF EXISTS "Users can view messages from their conversations" ON public.ai_messages;
CREATE POLICY "Users can view messages from their conversations"
  ON public.ai_messages FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.ai_conversations
      WHERE ai_conversations.id = conversation_id
      AND ai_conversations.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Users can create messages in their conversations" ON public.ai_messages;
CREATE POLICY "Users can create messages in their conversations"
  ON public.ai_messages FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.ai_conversations
      WHERE ai_conversations.id = conversation_id
      AND ai_conversations.user_id = auth.uid()
    )
  );

-- =====================================================
-- 14. GRANT PERMISSIONS
-- =====================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA public TO anon, authenticated;

-- =====================================================
-- 15. ENABLE REALTIME (OPTIONAL)
-- =====================================================

-- Add tables to realtime publication for live updates
ALTER PUBLICATION supabase_realtime ADD TABLE public.messages;
ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
ALTER PUBLICATION supabase_realtime ADD TABLE public.projects;
ALTER PUBLICATION supabase_realtime ADD TABLE public.video_versions;

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '✅ Comprehensive database schema migration complete!';
  RAISE NOTICE '📊 All tables, types, functions, and policies created';
  RAISE NOTICE '🔒 Row Level Security enabled on all tables';
  RAISE NOTICE '⚡ Indexes created for optimal performance';
  RAISE NOTICE '🔄 Triggers configured for automatic updates';
  RAISE NOTICE '🎯 Ready for production use!';
END $$;

