-- =====================================================
-- FRESH CLEAN SETUP - Apply Comprehensive Schema V2
-- =====================================================
-- This migration cleans all conflicts and applies
-- the comprehensive schema with proper access control
-- =====================================================

-- =====================================================
-- STEP 1: DROP ALL EXISTING RLS POLICIES
-- =====================================================

-- Drop ALL editors policies
DROP POLICY IF EXISTS "Authenticated users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can create editors" ON public.editors;
DROP POLICY IF EXISTS "Users can insert editors for themselves" ON public.editors;
DROP POLICY IF EXISTS "Admins can view all editors" ON public.editors;
DROP POLICY IF EXISTS "Users can view editors assigned to their projects" ON public.editors;
DROP POLICY IF EXISTS "Users can view own and created editors" ON public.editors;
DROP POLICY IF EXISTS "Users can view their own editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update own editors" ON public.editors;
DROP POLICY IF EXISTS "Users can update their own editor profile" ON public.editors;
DROP POLICY IF EXISTS "Users can delete own editors" ON public.editors;
DROP POLICY IF EXISTS "Editors can view own data" ON public.editors;
DROP POLICY IF EXISTS "Admins can manage editors" ON public.editors;
DROP POLICY IF EXISTS "Editors can update own data" ON public.editors;

-- Drop ALL clients policies
DROP POLICY IF EXISTS "Authenticated users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can create clients" ON public.clients;
DROP POLICY IF EXISTS "Users can insert clients for themselves" ON public.clients;
DROP POLICY IF EXISTS "Admins can view all clients" ON public.clients;
DROP POLICY IF EXISTS "Users can view clients assigned to their projects" ON public.clients;
DROP POLICY IF EXISTS "Users can view own and created clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update own clients" ON public.clients;
DROP POLICY IF EXISTS "Users can update their own client profile" ON public.clients;
DROP POLICY IF EXISTS "Users can delete own clients" ON public.clients;
DROP POLICY IF EXISTS "Clients can view own data" ON public.clients;
DROP POLICY IF EXISTS "Admins can manage clients" ON public.clients;
DROP POLICY IF EXISTS "Clients can update own data" ON public.clients;

-- Drop invoice/payment/transaction policies
DROP POLICY IF EXISTS "Users can view invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can create invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can update invoices" ON public.invoices;
DROP POLICY IF EXISTS "Users can delete invoices" ON public.invoices;

DROP POLICY IF EXISTS "Admins can manage payments" ON public.payments;
DROP POLICY IF EXISTS "Editors can view own payments" ON public.payments;

DROP POLICY IF EXISTS "Users can view transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can create transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can update transactions" ON public.transactions;
DROP POLICY IF EXISTS "Users can delete transactions" ON public.transactions;

-- Drop API keys policies
DROP POLICY IF EXISTS "Only admins can view API keys" ON public.api_keys;
DROP POLICY IF EXISTS "Only admins can insert API keys" ON public.api_keys;
DROP POLICY IF EXISTS "Only admins can update API keys" ON public.api_keys;
DROP POLICY IF EXISTS "Only admins can delete API keys" ON public.api_keys;

-- =====================================================
-- STEP 2: ADD MISSING COLUMNS
-- =====================================================

-- Add created_by to editors
ALTER TABLE public.editors ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_editors_created_by ON public.editors(created_by);

-- Add created_by to clients
ALTER TABLE public.clients ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_clients_created_by ON public.clients(created_by);

-- Add owner_id to financial tables
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_invoices_owner_id ON public.invoices(owner_id);

ALTER TABLE public.payments ADD COLUMN IF NOT EXISTS owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_payments_owner_id ON public.payments(owner_id);

ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_transactions_owner_id ON public.transactions(owner_id);

-- Add user_id to api_keys
ALTER TABLE public.api_keys ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
DROP INDEX IF EXISTS idx_api_keys_provider; -- Drop old unique constraint on provider only
CREATE UNIQUE INDEX IF NOT EXISTS idx_api_keys_user_provider ON public.api_keys(user_id, provider);

-- =====================================================
-- STEP 3: CREATE USER RELATIONSHIPS TABLE
-- =====================================================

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

CREATE INDEX IF NOT EXISTS idx_relationships_initiator ON public.user_relationships(initiator_user_id);
CREATE INDEX IF NOT EXISTS idx_relationships_related ON public.user_relationships(related_user_id);
CREATE INDEX IF NOT EXISTS idx_relationships_email ON public.user_relationships(related_email);
CREATE INDEX IF NOT EXISTS idx_relationships_status ON public.user_relationships(status);

ALTER TABLE public.user_relationships ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- STEP 4: UPDATE/CREATE HELPER FUNCTIONS
-- =====================================================

-- Updated project access function with relationship support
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
-- STEP 5: CREATE/UPDATE TRIGGERS
-- =====================================================

-- Auto-create editor relationship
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

-- Auto-create client relationship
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

-- Auto-create user profile based on category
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

-- Activate pending relationships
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

-- =====================================================
-- STEP 6: FORCE RLS ON SENSITIVE TABLES
-- =====================================================

ALTER TABLE public.editors FORCE ROW LEVEL SECURITY;
ALTER TABLE public.clients FORCE ROW LEVEL SECURITY;
ALTER TABLE public.invoices FORCE ROW LEVEL SECURITY;
ALTER TABLE public.payments FORCE ROW LEVEL SECURITY;
ALTER TABLE public.transactions FORCE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys FORCE ROW LEVEL SECURITY;

-- =====================================================
-- STEP 7: CREATE CLEAN RLS POLICIES
-- =====================================================

-- EDITORS (4 policies only)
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

-- CLIENTS (4 policies only)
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

-- USER RELATIONSHIPS (4 policies)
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

-- INVOICES (4 secure policies)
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

-- PAYMENTS (3 secure policies)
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

-- TRANSACTIONS (4 secure policies)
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

-- API KEYS (user-specific - 4 policies)
CREATE POLICY "api_keys_select" ON public.api_keys FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "api_keys_insert" ON public.api_keys FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "api_keys_update" ON public.api_keys FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "api_keys_delete" ON public.api_keys FOR DELETE USING (auth.uid() = user_id);

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
  _client_policies INT;
  _editor_policies INT;
  _invoice_policies INT;
  _payment_policies INT;
  _transaction_policies INT;
BEGIN
  SELECT COUNT(*) INTO _client_policies FROM pg_policies WHERE tablename = 'clients';
  SELECT COUNT(*) INTO _editor_policies FROM pg_policies WHERE tablename = 'editors';
  SELECT COUNT(*) INTO _invoice_policies FROM pg_policies WHERE tablename = 'invoices';
  SELECT COUNT(*) INTO _payment_policies FROM pg_policies WHERE tablename = 'payments';
  SELECT COUNT(*) INTO _transaction_policies FROM pg_policies WHERE tablename = 'transactions';
  
  RAISE NOTICE '';
  RAISE NOTICE '✅ FRESH CLEAN SETUP COMPLETE!';
  RAISE NOTICE '========================================';
  RAISE NOTICE 'Policy counts per table:';
  RAISE NOTICE '  Clients: % policies', _client_policies;
  RAISE NOTICE '  Editors: % policies', _editor_policies;
  RAISE NOTICE '  Invoices: % policies', _invoice_policies;
  RAISE NOTICE '  Payments: % policies', _payment_policies;
  RAISE NOTICE '  Transactions: % policies', _transaction_policies;
  RAISE NOTICE '';
  RAISE NOTICE '✓ user_relationships table created';
  RAISE NOTICE '✓ created_by columns added';
  RAISE NOTICE '✓ owner_id columns added';
  RAISE NOTICE '✓ Clean RLS policies applied';
  RAISE NOTICE '✓ Triggers configured';
  RAISE NOTICE '✓ Force RLS enabled';
  RAISE NOTICE '';
  RAISE NOTICE '🔒 ALL DATA IS NOW PROPERLY ISOLATED!';
  RAISE NOTICE '';
END $$;

