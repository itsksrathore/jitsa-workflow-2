-- CRITICAL SECURITY FIX: Add proper RLS policies for data isolation
-- This ensures users can only see their own data

-- Fix invoices table RLS - users should only see their own invoices
DROP POLICY IF EXISTS "Authenticated users can view invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can create invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can update invoices" ON public.invoices;
DROP POLICY IF EXISTS "Authenticated users can delete invoices" ON public.invoices;

CREATE POLICY "Users can view own invoices"
ON public.invoices FOR SELECT
TO authenticated
USING (
  editor_id = auth.uid() 
  OR EXISTS (
    SELECT 1 FROM projects p 
    WHERE p.id = invoices.project_id 
    AND p.creator_id = auth.uid()
  )
);

CREATE POLICY "Users can create own invoices"
ON public.invoices FOR INSERT
TO authenticated
WITH CHECK (
  editor_id = auth.uid()
  OR EXISTS (
    SELECT 1 FROM projects p 
    WHERE p.id = invoices.project_id 
    AND p.creator_id = auth.uid()
  )
);

CREATE POLICY "Users can update own invoices"
ON public.invoices FOR UPDATE
TO authenticated
USING (
  editor_id = auth.uid()
  OR EXISTS (
    SELECT 1 FROM projects p 
    WHERE p.id = invoices.project_id 
    AND p.creator_id = auth.uid()
  )
);

CREATE POLICY "Users can delete own invoices"
ON public.invoices FOR DELETE
TO authenticated
USING (
  editor_id = auth.uid()
  OR EXISTS (
    SELECT 1 FROM projects p 
    WHERE p.id = invoices.project_id 
    AND p.creator_id = auth.uid()
  )
);

-- Fix transactions table RLS
DROP POLICY IF EXISTS "Authenticated users can view transactions" ON public.transactions;
DROP POLICY IF EXISTS "Authenticated users can create transactions" ON public.transactions;
DROP POLICY IF EXISTS "Authenticated users can update transactions" ON public.transactions;
DROP POLICY IF EXISTS "Authenticated users can delete transactions" ON public.transactions;

CREATE POLICY "Users can view own transactions"
ON public.transactions FOR SELECT
TO authenticated
USING (
  created_by = auth.uid()
  OR is_transaction_owner(transactions, auth.uid())
  OR is_transaction_editor(transactions, auth.uid())
  OR is_transaction_client(transactions, auth.uid())
  OR is_transaction_project_owner(transactions, auth.uid())
);

CREATE POLICY "Users can create own transactions"
ON public.transactions FOR INSERT
TO authenticated
WITH CHECK (created_by = auth.uid());

CREATE POLICY "Users can update own transactions"
ON public.transactions FOR UPDATE
TO authenticated
USING (
  created_by = auth.uid()
  OR is_transaction_owner(transactions, auth.uid())
);

CREATE POLICY "Users can delete own transactions"
ON public.transactions FOR DELETE
TO authenticated
USING (created_by = auth.uid());