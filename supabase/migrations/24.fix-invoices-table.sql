-- Fix invoices table - add missing editor_id column
-- This migration adds the editor_id column that's required for invoice generation

-- Add editor_id column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'editor_id'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN editor_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    END IF;
END $$;

-- Add month column if it doesn't exist (for invoice generation)
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'month'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN month TEXT;
    END IF;
END $$;

-- Add paid_amount column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'paid_amount'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN paid_amount DECIMAL(10, 2) DEFAULT 0;
    END IF;
END $$;

-- Add remaining_amount column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'remaining_amount'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN remaining_amount DECIMAL(10, 2) DEFAULT 0;
    END IF;
END $$;

-- Add proceed_date column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'proceed_date'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN proceed_date TIMESTAMPTZ;
    END IF;
END $$;

-- Add notes column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'notes'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN notes TEXT;
    END IF;
END $$;

-- Add payment_method column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'payment_method'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN payment_method TEXT;
    END IF;
END $$;

-- Add paid_date column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'paid_date'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN paid_date TIMESTAMPTZ;
    END IF;
END $$;

-- Add total_deductions column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'total_deductions'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN total_deductions DECIMAL(10, 2) DEFAULT 0;
    END IF;
END $$;

-- Add due_date column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'due_date'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN due_date TIMESTAMPTZ;
    END IF;
END $$;

-- Add amount column if it doesn't exist (for backward compatibility)
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'amount'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN amount DECIMAL(10, 2) DEFAULT 0;
    END IF;
END $$;

-- Add tax_amount column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'tax_amount'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN tax_amount DECIMAL(10, 2) DEFAULT 0;
    END IF;
END $$;

-- Add issue_date column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'invoices' 
        AND column_name = 'issue_date'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.invoices 
        ADD COLUMN issue_date TIMESTAMPTZ DEFAULT NOW();
    END IF;
END $$;

-- Update RLS policies to include editor_id
DROP POLICY IF EXISTS "Admins can manage invoices" ON public.invoices;
CREATE POLICY "Admins can manage invoices" ON public.invoices
  FOR ALL USING (public.has_role(auth.uid(), 'admin'));

-- Add policy for editors to manage their own invoices
DROP POLICY IF EXISTS "Editors can manage own invoices" ON public.invoices;
CREATE POLICY "Editors can manage own invoices" ON public.invoices
  FOR ALL USING (editor_id = auth.uid());

-- Add policy for authenticated users to create invoices (temporary fix)
DROP POLICY IF EXISTS "Authenticated users can create invoices" ON public.invoices;
CREATE POLICY "Authenticated users can create invoices" ON public.invoices
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

-- Add policy for authenticated users to view invoices
DROP POLICY IF EXISTS "Authenticated users can view invoices" ON public.invoices;
CREATE POLICY "Authenticated users can view invoices" ON public.invoices
  FOR SELECT USING (auth.uid() IS NOT NULL);

-- Add policy for authenticated users to update invoices
DROP POLICY IF EXISTS "Authenticated users can update invoices" ON public.invoices;
CREATE POLICY "Authenticated users can update invoices" ON public.invoices
  FOR UPDATE USING (auth.uid() IS NOT NULL);

-- Add policy for authenticated users to delete invoices
DROP POLICY IF EXISTS "Authenticated users can delete invoices" ON public.invoices;
CREATE POLICY "Authenticated users can delete invoices" ON public.invoices
  FOR DELETE USING (auth.uid() IS NOT NULL);

-- Create index for better performance
CREATE INDEX IF NOT EXISTS idx_invoices_editor_id 
ON public.invoices(editor_id);

CREATE INDEX IF NOT EXISTS idx_invoices_month 
ON public.invoices(month);

-- Create invoice_items table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.invoice_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  invoice_id UUID NOT NULL REFERENCES public.invoices(id) ON DELETE CASCADE,
  project_id UUID REFERENCES public.projects(id),
  item_name TEXT NOT NULL,
  amount DECIMAL(10, 2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Enable RLS for invoice_items
ALTER TABLE public.invoice_items ENABLE ROW LEVEL SECURITY;

-- RLS policies for invoice_items
DROP POLICY IF EXISTS "Users can view invoice items" ON public.invoice_items;
CREATE POLICY "Users can view invoice items" ON public.invoice_items
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.invoices 
      WHERE invoices.id = invoice_items.invoice_id 
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

DROP POLICY IF EXISTS "Users can insert invoice items" ON public.invoice_items;
CREATE POLICY "Users can insert invoice items" ON public.invoice_items
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.invoices 
      WHERE invoices.id = invoice_items.invoice_id 
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

DROP POLICY IF EXISTS "Users can update invoice items" ON public.invoice_items;
CREATE POLICY "Users can update invoice items" ON public.invoice_items
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.invoices 
      WHERE invoices.id = invoice_items.invoice_id 
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

DROP POLICY IF EXISTS "Users can delete invoice items" ON public.invoice_items;
CREATE POLICY "Users can delete invoice items" ON public.invoice_items
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM public.invoices 
      WHERE invoices.id = invoice_items.invoice_id 
      AND (invoices.editor_id = auth.uid() OR public.has_role(auth.uid(), 'admin'))
    )
  );

-- Create index for better performance
CREATE INDEX IF NOT EXISTS idx_invoice_items_invoice_id 
ON public.invoice_items(invoice_id);

CREATE INDEX IF NOT EXISTS idx_invoice_items_project_id 
ON public.invoice_items(project_id);
