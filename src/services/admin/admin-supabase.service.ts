/**
 * Admin Supabase Service
 * Direct Supabase integration for admin operations
 */

import { supabase } from "@/integrations/supabase/client";

export class AdminSupabaseService {
  // ============================================
  // USER MANAGEMENT
  // ============================================
  
  async getAllUsers() {
    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .order('created_at', { ascending: false });
    
    if (error) throw error;
    
    // Transform to match UserProfile interface
    return (data || []).map(profile => ({
      ...profile,
      subscription_active: true // Default - adjust based on your logic
    }));
  }

  async getUserById(userId: string) {
    const { data, error } = await supabase
      .from('profiles')
      .select('*')
      .eq('id', userId)
      .single();
    
    if (error) throw error;
    return data;
  }

  async updateUser(userId: string, updates: any) {
    const { data, error } = await supabase
      .from('profiles')
      .update(updates)
      .eq('id', userId)
      .select()
      .single();
    
    if (error) throw error;
    return data;
  }

  async deleteUser(userId: string) {
    const { error } = await supabase.auth.admin.deleteUser(userId);
    if (error) throw error;
  }

  // ============================================
  // PROJECT MANAGEMENT
  // ============================================
  
  async getAllProjects() {
    const { data, error } = await supabase
      .from('projects')
      .select('*')
      .order('created_at', { ascending: false });
    
    if (error) throw error;
    
    // Transform to match expected interface
    return (data || []).map((project: any) => ({
      id: project.id,
      name: project.title || '',
      title: project.title,
      status: project.status,
      creator_id: project.created_by || project.creator_id,
      created_at: project.created_at,
      deadline: project.deadline,
      fee: null,
      project_type: null
    }));
  }

  async getProjectById(projectId: string) {
    const { data, error } = await supabase
      .from('projects')
      .select('*')
      .eq('id', projectId)
      .single();
    
    if (error) throw error;
    return data;
  }

  async updateProject(projectId: string, updates: any) {
    const { data, error } = await supabase
      .from('projects')
      .update(updates)
      .eq('id', projectId)
      .select()
      .single();
    
    if (error) throw error;
    return data;
  }

  async deleteProject(projectId: string) {
    const { error } = await supabase
      .from('projects')
      .delete()
      .eq('id', projectId);
    
    if (error) throw error;
  }

  // ============================================
  // SUBSCRIPTION MANAGEMENT
  // ============================================
  
  async getAllSubscriptions() {
    const { data, error } = await supabase
      .from('profiles')
      .select('id, email, full_name, subscription_tier, created_at')
      .order('created_at', { ascending: false });
    
    if (error) throw error;
    
    // Transform to match expected format
    return (data || []).map(profile => ({
      id: profile.id,
      user_email: profile.email,
      full_name: profile.full_name,
      plan_name: profile.subscription_tier || 'free',
      status: 'active', // Simplified - you can enhance based on actual subscription status
      start_date: profile.created_at,
      end_date: null,
      amount: 0 // Will be calculated based on plan
    }));
  }

  async updateSubscriptionStatus(userId: string, updates: any) {
    const { data, error } = await supabase
      .from('profiles')
      .update({
        subscription_tier: updates.subscription_tier
      })
      .eq('id', userId)
      .select()
      .single();
    
    if (error) throw error;
    return data;
  }

  // ============================================
  // PAYMENT MANAGEMENT
  // ============================================
  
  async getAllPayments() {
    const { data, error } = await supabase
      .from('payments')
      .select('*')
      .order('created_at', { ascending: false });
    
    if (error) throw error;
    
    // Transform to match expected interface
    return (data || []).map((payment: any) => ({
      id: payment.id,
      amount: payment.amount || 0,
      status: payment.status || 'pending',
      payment_type: payment.payment_type || 'project',
      due_date: payment.due_date,
      paid_date: payment.paid_date,
      created_at: payment.created_at,
      payer_id: payment.payer_id,
      recipient_id: payment.recipient_id || ''
    }));
  }

  async updatePayment(paymentId: string, updates: any) {
    const { data, error } = await supabase
      .from('payments')
      .update(updates)
      .eq('id', paymentId)
      .select()
      .single();
    
    if (error) throw error;
    return data;
  }

  // ============================================
  // NOTIFICATION MANAGEMENT
  // ============================================
  
  async getAllNotifications(limit = 100) {
    try {
      const { data, error } = await (supabase as any)
        .from('notifications')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(limit);
      
      if (error) throw error;
      return data || [];
    } catch (error) {
      console.warn('Notifications table may not exist yet:', error);
      return [];
    }
  }

  async createBroadcastNotification(title: string, message: string, userIds?: string[]) {
    try {
      // If no specific users, get all users
      if (!userIds) {
        const { data: users } = await supabase
          .from('profiles')
          .select('id');
        
        userIds = users?.map(u => u.id) || [];
      }

      // Create notification for each user
      const notifications = userIds.map(userId => ({
        user_id: userId,
        title,
        message,
        type: 'broadcast',
        is_read: false
      }));

      const { error } = await (supabase as any)
        .from('notifications')
        .insert(notifications);
      
      if (error) throw error;
    } catch (error) {
      console.warn('Notifications table may not exist yet:', error);
      throw new Error('Notifications feature not available yet');
    }
  }

  // ============================================
  // STATISTICS
  // ============================================
  
  async getDashboardStats() {
    // Get user count
    const { count: userCount } = await supabase
      .from('profiles')
      .select('*', { count: 'exact', head: true });

    // Get project count
    const { count: projectCount } = await supabase
      .from('projects')
      .select('*', { count: 'exact', head: true });

    // Get total revenue
    const { data: payments } = await supabase
      .from('payments')
      .select('amount')
      .eq('status', 'paid');

    // Get active subscriptions (simplified)
    const { count: activeSubCount } = await supabase
      .from('profiles')
      .select('*', { count: 'exact', head: true });

    const totalRevenue = payments?.reduce((sum, p) => sum + (p.amount || 0), 0) || 0;

    return {
      totalUsers: userCount || 0,
      totalProjects: projectCount || 0,
      totalRevenue,
      activeSubscriptions: activeSubCount || 0
    };
  }

  // ============================================
  // EDITORS & CLIENTS
  // ============================================
  
  async getAllEditors() {
    const { data, error } = await supabase
      .from('editors')
      .select('*')
      .order('created_at', { ascending: false });
    
    if (error) throw error;
    return data || [];
  }

  async getAllClients() {
    const { data, error } = await supabase
      .from('clients')
      .select('*')
      .order('created_at', { ascending: false });
    
    if (error) throw error;
    return data || [];
  }
}

export const adminSupabaseService = new AdminSupabaseService();
