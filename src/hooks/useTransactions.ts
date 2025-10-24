import { useState, useEffect } from 'react';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';

export interface Transaction {
  id: string;
  invoice_id?: string;
  amount: number;
  payment_method?: string;
  payment_date?: string;
  notes?: string;
  created_by?: string;
  created_at?: string;
}

export const useTransactions = (invoiceId?: string) => {
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [loading, setLoading] = useState(true);

  const fetchTransactions = async () => {
    try {
      setLoading(true);
      const { data: { user } } = await supabase.auth.getUser();
      
      if (!user?.id) {
        setTransactions([]);
        setLoading(false);
        return;
      }
      
      // FIXED: Only fetch user's own transactions
      let query = supabase
        .from('transactions')
        .select('*')
        .eq('created_by', user.id)
        .order('payment_date', { ascending: false });

      if (invoiceId) {
        query = query.eq('invoice_id', invoiceId);
      }

      const { data, error } = await query;

      if (error) throw error;
      setTransactions(data || []);
    } catch (error: any) {
      console.error('Error fetching transactions:', error);
      toast.error('Failed to load transactions');
    } finally {
      setLoading(false);
    }
  };

  const createTransaction = async (transactionData: Omit<Transaction, 'id' | 'created_at'>) => {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      
      const { data, error } = await supabase
        .from('transactions')
        .insert([{ ...transactionData, created_by: user?.id }])
        .select()
        .single();

      if (error) throw error;
      
      toast.success('Transaction created successfully');
      await fetchTransactions();
      return data;
    } catch (error: any) {
      console.error('Error creating transaction:', error);
      toast.error(error.message || 'Failed to create transaction');
      throw error;
    }
  };

  useEffect(() => {
    fetchTransactions();
  }, [invoiceId]);

  return {
    transactions,
    loading,
    createTransaction,
    refetch: fetchTransactions,
  };
};
