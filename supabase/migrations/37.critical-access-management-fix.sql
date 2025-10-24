-- =====================================================
-- CRITICAL ACCESS MANAGEMENT & DATA ISOLATION FIX
-- =====================================================
-- This migration fixes catastrophic security vulnerabilities:
-- 1. Data isolation across all tables
-- 2. Missing owner/creator tracking
-- 3. Financial data leakage
-- 4. Reciprocal relationship system
-- 5. Proper notification triggers
-- =====================================================

-- =====================================================
-- STEP 1: ADD MISSING OWNER/CREATED_BY COLUMNS
-- =====================================================

-- Add created_by to editors table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'created_by'
  ) THEN
    ALTER TABLE public.editors 
    ADD COLUMN created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    
    CREATE INDEX idx_editors_created_by ON public.editors(created_by);
    RAISE NOTICE 'Added created_by column to editors table';
  END IF;
END $$;

-- Add created_by to clients table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'created_by'
  ) THEN
    ALTER TABLE public.clients 
    ADD COLUMN created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    
    CREATE INDEX idx_clients_created_by ON public.clients(created_by);
    RAISE NOTICE 'Added created_by column to clients table';
  END IF;
END $$;

-- Add owner_id to invoices table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'invoices' 
    AND column_name = 'owner_id'
  ) THEN
    ALTER TABLE public.invoices 
    ADD COLUMN owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    
    CREATE INDEX idx_invoices_owner_id ON public.invoices(owner_id);
    RAISE NOTICE 'Added owner_id column to invoices table';
  END IF;
END $$;

-- Add owner_id to payments table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'payments' 
    AND column_name = 'owner_id'
  ) THEN
    ALTER TABLE public.payments 
    ADD COLUMN owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    
    CREATE INDEX idx_payments_owner_id ON public.payments(owner_id);
    RAISE NOTICE 'Added owner_id column to payments table';
  END IF;
END $$;

-- Add owner_id to transactions table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'transactions' 
    AND column_name = 'owner_id'
  ) THEN
    ALTER TABLE public.transactions 
    ADD COLUMN owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    
    CREATE INDEX idx_transactions_owner_id ON public.transactions(owner_id);
    RAISE NOTICE 'Added owner_id column to transactions table';
  END IF;
END $$;

-- =====================================================
-- STEP 2: CREATE USER RELATIONSHIPS TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS public.user_relationships (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  
  -- Who initiated this relationship
  initiator_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  
  -- Who is the related user (can be NULL if pending invitation)
  related_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  
  -- Email for invitations (when related_user_id is NULL)
  related_email TEXT,
  
  -- What role does the related user have for the initiator
  -- 'editor' = initiator added them as editor
  -- 'client' = initiator added them as client
  relationship_type TEXT NOT NULL CHECK (relationship_type IN ('editor', 'client', 'agency')),
  
  -- Reference to the actual editor/client record
  editor_id UUID REFERENCES public.editors(id) ON DELETE CASCADE,
  client_id UUID REFERENCES public.clients(id) ON DELETE CASCADE,
  
  -- Status tracking
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'rejected', 'revoked')),
  
  -- Invitation details
  invitation_sent_at TIMESTAMPTZ DEFAULT NOW(),
  accepted_at TIMESTAMPTZ,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Ensure we don't have duplicate relationships
  CONSTRAINT unique_user_relationship UNIQUE NULLS NOT DISTINCT (initiator_user_id, related_user_id, relationship_type),
  CONSTRAINT unique_email_relationship UNIQUE NULLS NOT DISTINCT (initiator_user_id, related_email, relationship_type)
);

CREATE INDEX IF NOT EXISTS idx_relationships_initiator ON public.user_relationships(initiator_user_id);
CREATE INDEX IF NOT EXISTS idx_relationships_related ON public.user_relationships(related_user_id);
CREATE INDEX IF NOT EXISTS idx_relationships_email ON public.user_relationships(related_email);
CREATE INDEX IF NOT EXISTS idx_relationships_status ON public.user_relationships(status);
CREATE INDEX IF NOT EXISTS idx_relationships_type ON public.user_relationships(relationship_type);

ALTER TABLE public.user_relationships ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- STEP 3: RLS POLICIES FOR USER RELATIONSHIPS
-- =====================================================

-- Users can see relationships where they're involved
DROP POLICY IF EXISTS "Users can view their relationships" ON public.user_relationships;
CREATE POLICY "Users can view their relationships"
  ON public.user_relationships FOR SELECT
  USING (
    auth.uid() = initiator_user_id 
    OR auth.uid() = related_user_id
    OR public.has_role(auth.uid(), 'admin')
  );

-- Users can create relationships where they're the initiator
DROP POLICY IF EXISTS "Users can create relationships" ON public.user_relationships;
CREATE POLICY "Users can create relationships"
  ON public.user_relationships FOR INSERT
  WITH CHECK (auth.uid() = initiator_user_id);

-- Users can update their own relationships
DROP POLICY IF EXISTS "Users can update relationships" ON public.user_relationships;
CREATE POLICY "Users can update relationships"
  ON public.user_relationships FOR UPDATE
  USING (
    auth.uid() = initiator_user_id 
    OR auth.uid() = related_user_id
    OR public.has_role(auth.uid(), 'admin')
  );

-- Users can delete relationships they initiated
DROP POLICY IF EXISTS "Users can delete relationships" ON public.user_relationships;
CREATE POLICY "Users can delete relationships"
  ON public.user_relationships FOR DELETE
  USING (
    auth.uid() = initiator_user_id
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 4: FIX EDITORS TABLE RLS POLICIES
-- =====================================================

-- Drop old broken policies
DROP POLICY IF EXISTS "Editors can view own data" ON public.editors;
DROP POLICY IF EXISTS "Admins can manage editors" ON public.editors;
DROP POLICY IF EXISTS "Editors can update own data" ON public.editors;
DROP POLICY IF EXISTS "Users can view own and created editors" ON public.editors;
DROP POLICY IF EXISTS "Users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update own editors" ON public.editors;
DROP POLICY IF EXISTS "Users can delete own editors" ON public.editors;

-- NEW: Users can see editors they created OR editors they are
CREATE POLICY "Users can view own and created editors"
  ON public.editors FOR SELECT
  USING (
    auth.uid() = user_id  -- Editor viewing their own profile
    OR auth.uid() = created_by  -- Creator viewing their editors
    OR public.has_role(auth.uid(), 'admin')
    OR EXISTS (  -- Related through relationships
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.editor_id = editors.id
      AND ur.related_user_id = auth.uid()
      AND ur.status = 'active'
    )
  );

-- Users can only create editors with themselves as owner
CREATE POLICY "Users can create editors"
  ON public.editors FOR INSERT
  WITH CHECK (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- Users can update editors they created or their own profile
CREATE POLICY "Users can update own editors"
  ON public.editors FOR UPDATE
  USING (
    auth.uid() = user_id 
    OR auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- Users can delete editors they created
CREATE POLICY "Users can delete own editors"
  ON public.editors FOR DELETE
  USING (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 5: FIX CLIENTS TABLE RLS POLICIES
-- =====================================================

-- Drop old broken policies
DROP POLICY IF EXISTS "Clients can view own data" ON public.clients;
DROP POLICY IF EXISTS "Admins can manage clients" ON public.clients;
DROP POLICY IF EXISTS "Clients can update own data" ON public.clients;
DROP POLICY IF EXISTS "Users can view own and created clients" ON public.clients;
DROP POLICY IF EXISTS "Users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update own clients" ON public.clients;
DROP POLICY IF EXISTS "Users can delete own clients" ON public.clients;

-- NEW: Proper owner-based access
CREATE POLICY "Users can view own and created clients"
  ON public.clients FOR SELECT
  USING (
    auth.uid() = user_id  -- Client viewing their own profile
    OR auth.uid() = created_by  -- Creator viewing their clients
    OR public.has_role(auth.uid(), 'admin')
    OR EXISTS (  -- Related through relationships
      SELECT 1 FROM public.user_relationships ur
      WHERE ur.client_id = clients.id
      AND ur.related_user_id = auth.uid()
      AND ur.status = 'active'
    )
  );

CREATE POLICY "Users can create clients"
  ON public.clients FOR INSERT
  WITH CHECK (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can update own clients"
  ON public.clients FOR UPDATE
  USING (
    auth.uid() = user_id 
    OR auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can delete own clients"
  ON public.clients FOR DELETE
  USING (
    auth.uid() = created_by
    OR public.has_role(auth.uid(), 'admin')
  );

-- =====================================================
-- STEP 6: FIX INVOICES TABLE RLS - CRITICAL SECURITY FIX
-- =====================================================

-- Drop catastrophically broken policies
DROP POLICY IF EXISTS "Users can view invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can create invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can update invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can delete invoices" ON public.invoices;
DROP POLICY IF EXISTS "Admins can manage invoices" ON public.invoices;
DROP POLICY IF EXISTS "Editors can manage own invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can create invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can view invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can update invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can delete invoices" ON public.invoices;

-- NEW: Secure, owner-based policies
CREATE POLICY "Users can view own invoices"
  ON public.invoices FOR SELECT
  USING (
    auth.uid() = owner_id
    OR auth.uid() = editor_id
    OR EXISTS (
      SELECT 1 FROM public.clients c
      WHERE c.id = invoices.client_id
      AND (c.user_id = auth.uid() OR c.created_by = auth.uid())
    )
    OR EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = invoices.project_id
      AND public.user_has_project_access(auth.uid(), p.id)
    )
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can create own invoices"
  ON public.invoices FOR INSERT
  WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Users can update own invoices"
  ON public.invoices FOR UPDATE
  USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Users can delete own invoices"
  ON public.invoices FOR DELETE
  USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

-- =====================================================
-- STEP 7: FIX PAYMENTS TABLE RLS
-- =====================================================

-- Drop old policies
DROP POLICY IF EXISTS "Admins can manage payments" ON public.payments;
DROP POLICY IF EXISTS "Editors can view own payments" ON public.payments;
DROP POLICY IF EXISTS "Users can view relevant payments" ON public.payments;
DROP POLICY IF EXISTS "Users can create payments" ON public.payments;
DROP POLICY IF EXISTS "Users can update own payments" ON public.payments;

-- NEW: Secure policies
CREATE POLICY "Users can view relevant payments"
  ON public.payments FOR SELECT
  USING (
    auth.uid() = owner_id
    OR auth.uid() = payer_id
    OR auth.uid() = recipient_id
    OR EXISTS (
      SELECT 1 FROM public.editors e
      WHERE e.id = payments.editor_id
      AND (e.user_id = auth.uid() OR e.created_by = auth.uid())
    )
    OR EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = payments.project_id
      AND public.user_has_project_access(auth.uid(), p.id)
    )
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can create payments"
  ON public.payments FOR INSERT
  WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Users can update own payments"
  ON public.payments FOR UPDATE
  USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Users can delete own payments"
  ON public.payments FOR DELETE
  USING (auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

-- =====================================================
-- STEP 8: FIX TRANSACTIONS TABLE RLS
-- =====================================================

-- Drop broken policies
DROP POLICY IF EXISTS "Users can view transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can create transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can update transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can delete transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can view relevant transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can update own transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can delete own transactions" ON public.transactions;

-- NEW: Secure policies
CREATE POLICY "Users can view relevant transactions"
  ON public.transactions FOR SELECT
  USING (
    auth.uid() = owner_id
    OR auth.uid() = created_by
    OR EXISTS (
      SELECT 1 FROM public.editors e
      WHERE e.id = transactions.editor_id
      AND (e.user_id = auth.uid() OR e.created_by = auth.uid())
    )
    OR EXISTS (
      SELECT 1 FROM public.clients c
      WHERE c.id = transactions.client_id
      AND (c.user_id = auth.uid() OR c.created_by = auth.uid())
    )
    OR EXISTS (
      SELECT 1 FROM public.projects p
      WHERE p.id = transactions.project_id
      AND public.user_has_project_access(auth.uid(), p.id)
    )
    OR public.has_role(auth.uid(), 'admin')
  );

CREATE POLICY "Users can create transactions"
  ON public.transactions FOR INSERT
  WITH CHECK (auth.uid() = created_by OR auth.uid() = owner_id);

CREATE POLICY "Users can update own transactions"
  ON public.transactions FOR UPDATE
  USING (auth.uid() = created_by OR auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Users can delete own transactions"
  ON public.transactions FOR DELETE
  USING (auth.uid() = created_by OR auth.uid() = owner_id OR public.has_role(auth.uid(), 'admin'));

-- =====================================================
-- STEP 9: CREATE HELPER FUNCTIONS FOR RELATIONSHIP ACCESS
-- =====================================================

-- Check if user has editor relationship
CREATE OR REPLACE FUNCTION public.user_has_editor_relationship(_user_id UUID, _editor_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_relationships ur
    WHERE ur.editor_id = _editor_id
    AND (ur.initiator_user_id = _user_id OR ur.related_user_id = _user_id)
    AND ur.status = 'active'
  )
$$;

-- Check if user has client relationship
CREATE OR REPLACE FUNCTION public.user_has_client_relationship(_user_id UUID, _client_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_relationships ur
    WHERE ur.client_id = _client_id
    AND (ur.initiator_user_id = _user_id OR ur.related_user_id = _user_id)
    AND ur.status = 'active'
  )
$$;

-- Update user_has_project_access to include relationship-based access
CREATE OR REPLACE FUNCTION public.user_has_project_access(_user_id UUID, _project_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (
    -- Direct project member
    public.user_is_project_creator(_user_id, _project_id)
    OR public.user_is_project_editor(_user_id, _project_id)
    OR public.user_is_project_client(_user_id, _project_id)
    
    -- Shared access
    OR public.user_has_shared_access(_user_id, _project_id)
    OR public.user_assigned_to_project(_user_id, _project_id)
    
    -- Chat member
    OR EXISTS (
      SELECT 1 FROM public.project_chat_members
      WHERE project_id = _project_id
      AND user_id = _user_id
      AND is_active = true
    )
    
    -- Relationship-based access (editor/client relationship with project creator)
    OR EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.user_relationships ur ON (
        ur.initiator_user_id = p.creator_id
        AND ur.related_user_id = _user_id
        AND ur.status = 'active'
      )
      WHERE p.id = _project_id
    )
  )
$$;

-- =====================================================
-- STEP 10: CREATE TRIGGERS FOR AUTOMATIC RELATIONSHIP CREATION
-- =====================================================

-- Trigger for automatic editor relationship creation
CREATE OR REPLACE FUNCTION public.auto_create_editor_relationship()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Only proceed if created_by is set
  IF NEW.created_by IS NULL THEN
    RETURN NEW;
  END IF;

  -- Create relationship record
  INSERT INTO public.user_relationships (
    initiator_user_id,
    related_user_id,
    related_email,
    relationship_type,
    editor_id,
    status
  ) VALUES (
    NEW.created_by,
    NEW.user_id,  -- NULL if editor doesn't have account yet
    NEW.email,
    'editor',
    NEW.id,
    CASE WHEN NEW.user_id IS NOT NULL THEN 'active' ELSE 'pending' END
  )
  ON CONFLICT ON CONSTRAINT unique_user_relationship
  DO UPDATE SET 
    editor_id = NEW.id, 
    status = CASE WHEN NEW.user_id IS NOT NULL THEN 'active' ELSE 'pending' END,
    updated_at = NOW();
  
  -- Send notification if user exists
  IF NEW.user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      user_id,
      title,
      message,
      type,
      priority
    )
    SELECT
      NEW.user_id,
      'Added as Editor',
      COALESCE(u.email, 'Someone') || ' added you as their editor',
      'role_assigned',
      'high'
    FROM auth.users u
    WHERE u.id = NEW.created_by;
  END IF;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_create_editor_relationship ON public.editors;
CREATE TRIGGER trigger_auto_create_editor_relationship
  AFTER INSERT OR UPDATE ON public.editors
  FOR EACH ROW
  EXECUTE FUNCTION public.auto_create_editor_relationship();

-- Trigger for automatic client relationship creation
CREATE OR REPLACE FUNCTION public.auto_create_client_relationship()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Only proceed if created_by is set
  IF NEW.created_by IS NULL THEN
    RETURN NEW;
  END IF;

  -- Create relationship record
  INSERT INTO public.user_relationships (
    initiator_user_id,
    related_user_id,
    related_email,
    relationship_type,
    client_id,
    status
  ) VALUES (
    NEW.created_by,
    NEW.user_id,
    NEW.email,
    'client',
    NEW.id,
    CASE WHEN NEW.user_id IS NOT NULL THEN 'active' ELSE 'pending' END
  )
  ON CONFLICT ON CONSTRAINT unique_user_relationship
  DO UPDATE SET 
    client_id = NEW.id, 
    status = CASE WHEN NEW.user_id IS NOT NULL THEN 'active' ELSE 'pending' END,
    updated_at = NOW();
  
  -- Send notification if user exists
  IF NEW.user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      user_id,
      title,
      message,
      type,
      priority
    )
    SELECT
      NEW.user_id,
      'Added as Client',
      COALESCE(u.email, 'Someone') || ' added you as their client',
      'role_assigned',
      'high'
    FROM auth.users u
    WHERE u.id = NEW.created_by;
  END IF;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_auto_create_client_relationship ON public.clients;
CREATE TRIGGER trigger_auto_create_client_relationship
  AFTER INSERT OR UPDATE ON public.clients
  FOR EACH ROW
  EXECUTE FUNCTION public.auto_create_client_relationship();

-- =====================================================
-- STEP 11: CREATE TRIGGER FOR PENDING INVITATION ACTIVATION
-- =====================================================

CREATE OR REPLACE FUNCTION public.activate_pending_relationships()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Update pending relationships when user signs up
  UPDATE public.user_relationships
  SET 
    related_user_id = NEW.id,
    status = 'active',
    accepted_at = NOW(),
    updated_at = NOW()
  WHERE related_email = NEW.email
  AND status = 'pending'
  AND related_user_id IS NULL;
  
  -- Send notifications for activated relationships
  INSERT INTO public.notifications (
    user_id,
    title,
    message,
    type,
    priority
  )
  SELECT
    NEW.id,
    'Role Assignment Activated',
    COALESCE(u.email, 'Someone') || ' had added you as their ' || ur.relationship_type,
    'role_assigned',
    'high'
  FROM public.user_relationships ur
  JOIN auth.users u ON u.id = ur.initiator_user_id
  WHERE ur.related_user_id = NEW.id
  AND ur.status = 'active'
  AND ur.accepted_at >= NOW() - INTERVAL '5 seconds';  -- Recently activated
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_activate_pending_relationships ON auth.users;
CREATE TRIGGER trigger_activate_pending_relationships
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.activate_pending_relationships();

-- =====================================================
-- STEP 12: CREATE NOTIFICATION TRIGGERS FOR PROJECT ASSIGNMENT
-- =====================================================

CREATE OR REPLACE FUNCTION public.notify_project_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  -- Notify editor when assigned
  IF NEW.editor_id IS NOT NULL AND (OLD IS NULL OR OLD.editor_id IS DISTINCT FROM NEW.editor_id) THEN
    INSERT INTO public.notifications (
      user_id,
      title,
      message,
      type,
      link,
      priority
    )
    SELECT
      e.user_id,
      'Project Assigned',
      'You have been assigned to project: ' || NEW.title,
      'project_assigned',
      '/projects/' || NEW.id,
      'high'
    FROM public.editors e
    WHERE e.id = NEW.editor_id AND e.user_id IS NOT NULL;
  END IF;
  
  -- Notify client when assigned
  IF NEW.client_id IS NOT NULL AND (OLD IS NULL OR OLD.client_id IS DISTINCT FROM NEW.client_id) THEN
    INSERT INTO public.notifications (
      user_id,
      title,
      message,
      type,
      link,
      priority
    )
    SELECT
      c.user_id,
      'Project Created',
      'New project created for you: ' || NEW.title,
      'project_assigned',
      '/projects/' || NEW.id,
      'high'
    FROM public.clients c
    WHERE c.id = NEW.client_id AND c.user_id IS NOT NULL;
  END IF;
  
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_notify_project_assignment ON public.projects;
CREATE TRIGGER trigger_notify_project_assignment
  AFTER INSERT OR UPDATE ON public.projects
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_project_assignment();

-- =====================================================
-- STEP 13: UPDATE UPDATED_AT TRIGGER FOR USER_RELATIONSHIPS
-- =====================================================

DROP TRIGGER IF EXISTS update_user_relationships_updated_at ON public.user_relationships;
CREATE TRIGGER update_user_relationships_updated_at
  BEFORE UPDATE ON public.user_relationships
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '✅ Critical access management fix complete!';
  RAISE NOTICE '📊 Added missing owner/created_by columns';
  RAISE NOTICE '🔗 Created user_relationships table for reciprocal connections';
  RAISE NOTICE '🔒 Fixed catastrophic RLS policies on editors, clients, invoices, payments, transactions';
  RAISE NOTICE '🔔 Added automatic relationship creation and notification triggers';
  RAISE NOTICE '⚠️  IMPORTANT: Update your application code to pass created_by/owner_id when creating records!';
END $$;

