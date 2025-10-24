export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "13.0.5"
  }
  public: {
    Tables: {
      ai_conversations: {
        Row: {
          created_at: string | null
          id: string
          title: string | null
          updated_at: string | null
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          title?: string | null
          updated_at?: string | null
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          title?: string | null
          updated_at?: string | null
          user_id?: string
        }
        Relationships: []
      }
      ai_messages: {
        Row: {
          content: string
          conversation_id: string
          created_at: string | null
          id: string
          role: string
        }
        Insert: {
          content: string
          conversation_id: string
          created_at?: string | null
          id?: string
          role: string
        }
        Update: {
          content?: string
          conversation_id?: string
          created_at?: string | null
          id?: string
          role?: string
        }
        Relationships: [
          {
            foreignKeyName: "ai_messages_conversation_id_fkey"
            columns: ["conversation_id"]
            isOneToOne: false
            referencedRelation: "ai_conversations"
            referencedColumns: ["id"]
          },
        ]
      }
      api_keys: {
        Row: {
          api_key: string
          created_at: string | null
          created_by: string | null
          id: string
          is_active: boolean | null
          provider: string
          updated_at: string | null
        }
        Insert: {
          api_key: string
          created_at?: string | null
          created_by?: string | null
          id?: string
          is_active?: boolean | null
          provider: string
          updated_at?: string | null
        }
        Update: {
          api_key?: string
          created_at?: string | null
          created_by?: string | null
          id?: string
          is_active?: boolean | null
          provider?: string
          updated_at?: string | null
        }
        Relationships: []
      }
      chat_join_requests: {
        Row: {
          created_at: string | null
          id: string
          message: string | null
          project_id: string
          status: string
          updated_at: string | null
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          message?: string | null
          project_id: string
          status?: string
          updated_at?: string | null
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          message?: string | null
          project_id?: string
          status?: string
          updated_at?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "chat_join_requests_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_join_requests_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      clients: {
        Row: {
          address: string | null
          budget_range: string | null
          company: string | null
          company_name: string | null
          created_at: string | null
          email: string
          employment_type: string | null
          full_name: string | null
          id: string
          industry: string | null
          is_active: boolean | null
          name: string
          phone: string | null
          preferred_communication: string | null
          updated_at: string | null
          user_id: string | null
        }
        Insert: {
          address?: string | null
          budget_range?: string | null
          company?: string | null
          company_name?: string | null
          created_at?: string | null
          email: string
          employment_type?: string | null
          full_name?: string | null
          id?: string
          industry?: string | null
          is_active?: boolean | null
          name: string
          phone?: string | null
          preferred_communication?: string | null
          updated_at?: string | null
          user_id?: string | null
        }
        Update: {
          address?: string | null
          budget_range?: string | null
          company?: string | null
          company_name?: string | null
          created_at?: string | null
          email?: string
          employment_type?: string | null
          full_name?: string | null
          id?: string
          industry?: string | null
          is_active?: boolean | null
          name?: string
          phone?: string | null
          preferred_communication?: string | null
          updated_at?: string | null
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_clients_user_id"
            columns: ["user_id"]
            isOneToOne: true
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      conversation_members: {
        Row: {
          conversation_id: string
          id: string
          joined_at: string | null
          user_id: string
        }
        Insert: {
          conversation_id: string
          id?: string
          joined_at?: string | null
          user_id: string
        }
        Update: {
          conversation_id?: string
          id?: string
          joined_at?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "conversation_members_conversation_id_fkey"
            columns: ["conversation_id"]
            isOneToOne: false
            referencedRelation: "conversations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "conversation_members_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      conversations: {
        Row: {
          created_at: string | null
          id: string
          is_group: boolean | null
          name: string | null
          project_id: string
          updated_at: string | null
        }
        Insert: {
          created_at?: string | null
          id?: string
          is_group?: boolean | null
          name?: string | null
          project_id: string
          updated_at?: string | null
        }
        Update: {
          created_at?: string | null
          id?: string
          is_group?: boolean | null
          name?: string | null
          project_id?: string
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "conversations_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: true
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      editors: {
        Row: {
          availability_status: string | null
          created_at: string | null
          email: string
          employment_type: Database["public"]["Enums"]["employment_type"] | null
          experience_years: number | null
          full_name: string | null
          hourly_rate: number | null
          id: string
          is_active: boolean | null
          monthly_salary: number | null
          name: string
          phone: string | null
          skills: string[] | null
          specialization: string | null
          specialty: string | null
          updated_at: string | null
          user_id: string | null
        }
        Insert: {
          availability_status?: string | null
          created_at?: string | null
          email: string
          employment_type?:
            | Database["public"]["Enums"]["employment_type"]
            | null
          experience_years?: number | null
          full_name?: string | null
          hourly_rate?: number | null
          id?: string
          is_active?: boolean | null
          monthly_salary?: number | null
          name: string
          phone?: string | null
          skills?: string[] | null
          specialization?: string | null
          specialty?: string | null
          updated_at?: string | null
          user_id?: string | null
        }
        Update: {
          availability_status?: string | null
          created_at?: string | null
          email?: string
          employment_type?:
            | Database["public"]["Enums"]["employment_type"]
            | null
          experience_years?: number | null
          full_name?: string | null
          hourly_rate?: number | null
          id?: string
          is_active?: boolean | null
          monthly_salary?: number | null
          name?: string
          phone?: string | null
          skills?: string[] | null
          specialization?: string | null
          specialty?: string | null
          updated_at?: string | null
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_editors_user_id"
            columns: ["user_id"]
            isOneToOne: true
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      invoice_items: {
        Row: {
          amount: number
          created_at: string | null
          id: string
          invoice_id: string
          item_name: string
          project_id: string | null
        }
        Insert: {
          amount: number
          created_at?: string | null
          id?: string
          invoice_id: string
          item_name: string
          project_id?: string | null
        }
        Update: {
          amount?: number
          created_at?: string | null
          id?: string
          invoice_id?: string
          item_name?: string
          project_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "invoice_items_invoice_id_fkey"
            columns: ["invoice_id"]
            isOneToOne: false
            referencedRelation: "invoices"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "invoice_items_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      invoices: {
        Row: {
          amount: number
          client_id: string | null
          created_at: string | null
          due_date: string | null
          editor_id: string | null
          id: string
          invoice_number: string
          issue_date: string | null
          month: string | null
          notes: string | null
          paid_amount: number | null
          paid_date: string | null
          payment_method: string | null
          proceed_date: string | null
          project_id: string | null
          remaining_amount: number | null
          status: Database["public"]["Enums"]["payment_status"] | null
          tax_amount: number | null
          total_amount: number
          total_deductions: number | null
          updated_at: string | null
        }
        Insert: {
          amount: number
          client_id?: string | null
          created_at?: string | null
          due_date?: string | null
          editor_id?: string | null
          id?: string
          invoice_number: string
          issue_date?: string | null
          month?: string | null
          notes?: string | null
          paid_amount?: number | null
          paid_date?: string | null
          payment_method?: string | null
          proceed_date?: string | null
          project_id?: string | null
          remaining_amount?: number | null
          status?: Database["public"]["Enums"]["payment_status"] | null
          tax_amount?: number | null
          total_amount: number
          total_deductions?: number | null
          updated_at?: string | null
        }
        Update: {
          amount?: number
          client_id?: string | null
          created_at?: string | null
          due_date?: string | null
          editor_id?: string | null
          id?: string
          invoice_number?: string
          issue_date?: string | null
          month?: string | null
          notes?: string | null
          paid_amount?: number | null
          paid_date?: string | null
          payment_method?: string | null
          proceed_date?: string | null
          project_id?: string | null
          remaining_amount?: number | null
          status?: Database["public"]["Enums"]["payment_status"] | null
          tax_amount?: number | null
          total_amount?: number
          total_deductions?: number | null
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "invoices_client_id_fkey"
            columns: ["client_id"]
            isOneToOne: false
            referencedRelation: "clients"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "invoices_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      message_read_receipts: {
        Row: {
          created_at: string | null
          id: string
          message_id: string
          read_at: string | null
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          message_id: string
          read_at?: string | null
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          message_id?: string
          read_at?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "message_read_receipts_message_id_fkey"
            columns: ["message_id"]
            isOneToOne: false
            referencedRelation: "messages"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "message_read_receipts_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      messages: {
        Row: {
          attachment_url: string | null
          content: string
          conversation_id: string
          created_at: string | null
          edited_at: string | null
          forwarded_from_message_id: string | null
          forwarded_from_user_id: string | null
          id: string
          is_forwarded: boolean | null
          is_pinned: boolean | null
          is_read: boolean | null
          is_starred: boolean | null
          is_system_message: boolean | null
          message_status: string | null
          message_type: string | null
          project_id: string | null
          read_at: string | null
          read_status: boolean | null
          recipient_id: string | null
          reply_to_message_id: string | null
          sender_id: string
        }
        Insert: {
          attachment_url?: string | null
          content: string
          conversation_id: string
          created_at?: string | null
          edited_at?: string | null
          forwarded_from_message_id?: string | null
          forwarded_from_user_id?: string | null
          id?: string
          is_forwarded?: boolean | null
          is_pinned?: boolean | null
          is_read?: boolean | null
          is_starred?: boolean | null
          is_system_message?: boolean | null
          message_status?: string | null
          message_type?: string | null
          project_id?: string | null
          read_at?: string | null
          read_status?: boolean | null
          recipient_id?: string | null
          reply_to_message_id?: string | null
          sender_id: string
        }
        Update: {
          attachment_url?: string | null
          content?: string
          conversation_id?: string
          created_at?: string | null
          edited_at?: string | null
          forwarded_from_message_id?: string | null
          forwarded_from_user_id?: string | null
          id?: string
          is_forwarded?: boolean | null
          is_pinned?: boolean | null
          is_read?: boolean | null
          is_starred?: boolean | null
          is_system_message?: boolean | null
          message_status?: string | null
          message_type?: string | null
          project_id?: string | null
          read_at?: string | null
          read_status?: boolean | null
          recipient_id?: string | null
          reply_to_message_id?: string | null
          sender_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "messages_conversation_id_fkey"
            columns: ["conversation_id"]
            isOneToOne: false
            referencedRelation: "conversations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_forwarded_from_message_id_fkey"
            columns: ["forwarded_from_message_id"]
            isOneToOne: false
            referencedRelation: "messages"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_forwarded_from_user_id_fkey"
            columns: ["forwarded_from_user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_reply_to_message_id_fkey"
            columns: ["reply_to_message_id"]
            isOneToOne: false
            referencedRelation: "messages"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_sender_id_fkey"
            columns: ["sender_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      notifications: {
        Row: {
          created_at: string | null
          id: string
          link: string | null
          message: string
          priority: string | null
          read: boolean | null
          title: string
          type: string
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          link?: string | null
          message: string
          priority?: string | null
          read?: boolean | null
          title: string
          type: string
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          link?: string | null
          message?: string
          priority?: string | null
          read?: boolean | null
          title?: string
          type?: string
          user_id?: string
        }
        Relationships: []
      }
      payments: {
        Row: {
          amount: number
          created_at: string | null
          due_date: string | null
          editor_id: string | null
          id: string
          notes: string | null
          paid_date: string | null
          payer_id: string | null
          payment_type: Database["public"]["Enums"]["payment_type"]
          project_id: string | null
          recipient_id: string | null
          status: Database["public"]["Enums"]["payment_status"] | null
          updated_at: string | null
        }
        Insert: {
          amount: number
          created_at?: string | null
          due_date?: string | null
          editor_id?: string | null
          id?: string
          notes?: string | null
          paid_date?: string | null
          payer_id?: string | null
          payment_type: Database["public"]["Enums"]["payment_type"]
          project_id?: string | null
          recipient_id?: string | null
          status?: Database["public"]["Enums"]["payment_status"] | null
          updated_at?: string | null
        }
        Update: {
          amount?: number
          created_at?: string | null
          due_date?: string | null
          editor_id?: string | null
          id?: string
          notes?: string | null
          paid_date?: string | null
          payer_id?: string | null
          payment_type?: Database["public"]["Enums"]["payment_type"]
          project_id?: string | null
          recipient_id?: string | null
          status?: Database["public"]["Enums"]["payment_status"] | null
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "payments_editor_id_fkey"
            columns: ["editor_id"]
            isOneToOne: false
            referencedRelation: "editors"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payments_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          created_at: string | null
          email: string
          full_name: string | null
          id: string
          is_trial_active: boolean | null
          subscription_start_date: string | null
          subscription_tier:
            | Database["public"]["Enums"]["subscription_tier"]
            | null
          trial_end_date: string | null
          updated_at: string | null
          user_category: Database["public"]["Enums"]["user_category"] | null
        }
        Insert: {
          created_at?: string | null
          email: string
          full_name?: string | null
          id: string
          is_trial_active?: boolean | null
          subscription_start_date?: string | null
          subscription_tier?:
            | Database["public"]["Enums"]["subscription_tier"]
            | null
          trial_end_date?: string | null
          updated_at?: string | null
          user_category?: Database["public"]["Enums"]["user_category"] | null
        }
        Update: {
          created_at?: string | null
          email?: string
          full_name?: string | null
          id?: string
          is_trial_active?: boolean | null
          subscription_start_date?: string | null
          subscription_tier?:
            | Database["public"]["Enums"]["subscription_tier"]
            | null
          trial_end_date?: string | null
          updated_at?: string | null
          user_category?: Database["public"]["Enums"]["user_category"] | null
        }
        Relationships: []
      }
      project_access: {
        Row: {
          access_level: string
          assigned_at: string | null
          assigned_by: string | null
          id: string
          project_id: string
          user_id: string
        }
        Insert: {
          access_level?: string
          assigned_at?: string | null
          assigned_by?: string | null
          id?: string
          project_id: string
          user_id: string
        }
        Update: {
          access_level?: string
          assigned_at?: string | null
          assigned_by?: string | null
          id?: string
          project_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "project_access_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      project_access_requests: {
        Row: {
          created_at: string | null
          id: string
          message: string | null
          project_id: string
          requested_access_level: string
          requester_email: string | null
          requester_name: string | null
          requester_user_id: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          share_token: string
          status: string
          updated_at: string | null
        }
        Insert: {
          created_at?: string | null
          id?: string
          message?: string | null
          project_id: string
          requested_access_level?: string
          requester_email?: string | null
          requester_name?: string | null
          requester_user_id?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          share_token: string
          status?: string
          updated_at?: string | null
        }
        Update: {
          created_at?: string | null
          id?: string
          message?: string | null
          project_id?: string
          requested_access_level?: string
          requester_email?: string | null
          requester_name?: string | null
          requester_user_id?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          share_token?: string
          status?: string
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "project_access_requests_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      project_chat_members: {
        Row: {
          guest_name: string | null
          id: string
          is_active: boolean
          joined_at: string
          last_seen_at: string
          project_id: string
          share_id: string | null
          user_id: string | null
        }
        Insert: {
          guest_name?: string | null
          id?: string
          is_active?: boolean
          joined_at?: string
          last_seen_at?: string
          project_id: string
          share_id?: string | null
          user_id?: string | null
        }
        Update: {
          guest_name?: string | null
          id?: string
          is_active?: boolean
          joined_at?: string
          last_seen_at?: string
          project_id?: string
          share_id?: string | null
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "project_chat_members_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "project_chat_members_share_id_fkey"
            columns: ["share_id"]
            isOneToOne: false
            referencedRelation: "project_shares"
            referencedColumns: ["id"]
          },
        ]
      }
      project_clients: {
        Row: {
          client_id: string
          created_at: string | null
          id: string
          project_id: string
        }
        Insert: {
          client_id: string
          created_at?: string | null
          id?: string
          project_id: string
        }
        Update: {
          client_id?: string
          created_at?: string | null
          id?: string
          project_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "project_clients_client_id_fkey"
            columns: ["client_id"]
            isOneToOne: false
            referencedRelation: "clients"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "project_clients_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      project_last_read: {
        Row: {
          created_at: string | null
          id: string
          last_read_at: string | null
          project_id: string
          updated_at: string | null
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          last_read_at?: string | null
          project_id: string
          updated_at?: string | null
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          last_read_at?: string | null
          project_id?: string
          updated_at?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "project_last_read_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      project_share_access_log: {
        Row: {
          accessed_at: string
          guest_identifier: string | null
          id: string
          ip_address: string | null
          share_id: string
          user_agent: string | null
          user_id: string | null
        }
        Insert: {
          accessed_at?: string
          guest_identifier?: string | null
          id?: string
          ip_address?: string | null
          share_id: string
          user_agent?: string | null
          user_id?: string | null
        }
        Update: {
          accessed_at?: string
          guest_identifier?: string | null
          id?: string
          ip_address?: string | null
          share_id?: string
          user_agent?: string | null
          user_id?: string | null
        }
        Relationships: []
      }
      project_share_access_logs: {
        Row: {
          accessed_at: string
          guest_identifier: string | null
          id: string
          ip_address: string | null
          share_id: string
          user_agent: string | null
          user_id: string | null
        }
        Insert: {
          accessed_at?: string
          guest_identifier?: string | null
          id?: string
          ip_address?: string | null
          share_id: string
          user_agent?: string | null
          user_id?: string | null
        }
        Update: {
          accessed_at?: string
          guest_identifier?: string | null
          id?: string
          ip_address?: string | null
          share_id?: string
          user_agent?: string | null
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "project_share_access_logs_share_id_fkey"
            columns: ["share_id"]
            isOneToOne: false
            referencedRelation: "project_shares"
            referencedColumns: ["id"]
          },
        ]
      }
      project_shares: {
        Row: {
          access_level: string
          created_at: string
          creator_id: string | null
          expires_at: string | null
          id: string
          is_active: boolean
          project_id: string
          share_token: string
          shared_by: string
          shared_with_user_id: string | null
          updated_at: string
        }
        Insert: {
          access_level: string
          created_at?: string
          creator_id?: string | null
          expires_at?: string | null
          id?: string
          is_active?: boolean
          project_id: string
          share_token: string
          shared_by: string
          shared_with_user_id?: string | null
          updated_at?: string
        }
        Update: {
          access_level?: string
          created_at?: string
          creator_id?: string | null
          expires_at?: string | null
          id?: string
          is_active?: boolean
          project_id?: string
          share_token?: string
          shared_by?: string
          shared_with_user_id?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "project_shares_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      project_types: {
        Row: {
          created_at: string | null
          default_rate: number | null
          description: string | null
          id: string
          name: string
        }
        Insert: {
          created_at?: string | null
          default_rate?: number | null
          description?: string | null
          id?: string
          name: string
        }
        Update: {
          created_at?: string | null
          default_rate?: number | null
          description?: string | null
          id?: string
          name?: string
        }
        Relationships: []
      }
      projects: {
        Row: {
          agency_margin: number | null
          assigned_date: string | null
          assigned_editor_id: string | null
          base_price: number | null
          budget: number | null
          client_fee: number | null
          client_id: string | null
          created_at: string | null
          created_by: string | null
          creator_id: string
          deadline: string | null
          description: string | null
          editor_fee: number | null
          editor_id: string | null
          fee: number | null
          hide_editor_from_client: boolean | null
          id: string
          is_priority: boolean | null
          is_subproject: boolean | null
          name: string | null
          parent_project_id: string | null
          project_type: string | null
          project_type_id: string | null
          raw_footage_link: string | null
          rotation: number | null
          status: Database["public"]["Enums"]["project_status"] | null
          title: string
          total_cost: number | null
          updated_at: string | null
        }
        Insert: {
          agency_margin?: number | null
          assigned_date?: string | null
          assigned_editor_id?: string | null
          base_price?: number | null
          budget?: number | null
          client_fee?: number | null
          client_id?: string | null
          created_at?: string | null
          created_by?: string | null
          creator_id: string
          deadline?: string | null
          description?: string | null
          editor_fee?: number | null
          editor_id?: string | null
          fee?: number | null
          hide_editor_from_client?: boolean | null
          id?: string
          is_priority?: boolean | null
          is_subproject?: boolean | null
          name?: string | null
          parent_project_id?: string | null
          project_type?: string | null
          project_type_id?: string | null
          raw_footage_link?: string | null
          rotation?: number | null
          status?: Database["public"]["Enums"]["project_status"] | null
          title: string
          total_cost?: number | null
          updated_at?: string | null
        }
        Update: {
          agency_margin?: number | null
          assigned_date?: string | null
          assigned_editor_id?: string | null
          base_price?: number | null
          budget?: number | null
          client_fee?: number | null
          client_id?: string | null
          created_at?: string | null
          created_by?: string | null
          creator_id?: string
          deadline?: string | null
          description?: string | null
          editor_fee?: number | null
          editor_id?: string | null
          fee?: number | null
          hide_editor_from_client?: boolean | null
          id?: string
          is_priority?: boolean | null
          is_subproject?: boolean | null
          name?: string | null
          parent_project_id?: string | null
          project_type?: string | null
          project_type_id?: string | null
          raw_footage_link?: string | null
          rotation?: number | null
          status?: Database["public"]["Enums"]["project_status"] | null
          title?: string
          total_cost?: number | null
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_projects_client_id"
            columns: ["client_id"]
            isOneToOne: false
            referencedRelation: "clients"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fk_projects_created_by"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fk_projects_editor_id"
            columns: ["editor_id"]
            isOneToOne: false
            referencedRelation: "editors"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "projects_assigned_editor_id_fkey"
            columns: ["assigned_editor_id"]
            isOneToOne: false
            referencedRelation: "editors"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "projects_parent_project_id_fkey"
            columns: ["parent_project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "projects_project_type_id_fkey"
            columns: ["project_type_id"]
            isOneToOne: false
            referencedRelation: "project_types"
            referencedColumns: ["id"]
          },
        ]
      }
      transactions: {
        Row: {
          amount: number
          category: string | null
          client_id: string | null
          created_at: string | null
          created_by: string | null
          description: string | null
          editor_id: string | null
          id: string
          invoice_id: string | null
          notes: string | null
          payment_date: string | null
          payment_method: string | null
          project_id: string | null
          transaction_date: string | null
          transaction_type: string | null
        }
        Insert: {
          amount: number
          category?: string | null
          client_id?: string | null
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          editor_id?: string | null
          id?: string
          invoice_id?: string | null
          notes?: string | null
          payment_date?: string | null
          payment_method?: string | null
          project_id?: string | null
          transaction_date?: string | null
          transaction_type?: string | null
        }
        Update: {
          amount?: number
          category?: string | null
          client_id?: string | null
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          editor_id?: string | null
          id?: string
          invoice_id?: string | null
          notes?: string | null
          payment_date?: string | null
          payment_method?: string | null
          project_id?: string | null
          transaction_date?: string | null
          transaction_type?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_transactions_client_id"
            columns: ["client_id"]
            isOneToOne: false
            referencedRelation: "clients"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fk_transactions_editor_id"
            columns: ["editor_id"]
            isOneToOne: false
            referencedRelation: "editors"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "fk_transactions_project_id"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      user_roles: {
        Row: {
          created_at: string | null
          id: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          role?: Database["public"]["Enums"]["app_role"]
          user_id?: string
        }
        Relationships: []
      }
      video_feedback: {
        Row: {
          comment_text: string
          created_at: string | null
          id: string
          is_resolved: boolean | null
          parent_id: string | null
          timestamp_seconds: number | null
          updated_at: string | null
          user_id: string
          version_id: string
        }
        Insert: {
          comment_text: string
          created_at?: string | null
          id?: string
          is_resolved?: boolean | null
          parent_id?: string | null
          timestamp_seconds?: number | null
          updated_at?: string | null
          user_id: string
          version_id: string
        }
        Update: {
          comment_text?: string
          created_at?: string | null
          id?: string
          is_resolved?: boolean | null
          parent_id?: string | null
          timestamp_seconds?: number | null
          updated_at?: string | null
          user_id?: string
          version_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "fk_video_feedback_user_id"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "video_feedback_parent_id_fkey"
            columns: ["parent_id"]
            isOneToOne: false
            referencedRelation: "video_feedback"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "video_feedback_version_id_fkey"
            columns: ["version_id"]
            isOneToOne: false
            referencedRelation: "video_versions"
            referencedColumns: ["id"]
          },
        ]
      }
      video_versions: {
        Row: {
          approval_status: Database["public"]["Enums"]["approval_status"] | null
          created_at: string | null
          creator_id: string | null
          duration: number | null
          feedback: string | null
          file_size: number | null
          file_url: string | null
          final_url: string | null
          id: string
          is_approved: boolean | null
          notes: string | null
          preview_url: string
          project_id: string
          thumbnail_url: string | null
          updated_at: string | null
          version_number: number
        }
        Insert: {
          approval_status?:
            | Database["public"]["Enums"]["approval_status"]
            | null
          created_at?: string | null
          creator_id?: string | null
          duration?: number | null
          feedback?: string | null
          file_size?: number | null
          file_url?: string | null
          final_url?: string | null
          id?: string
          is_approved?: boolean | null
          notes?: string | null
          preview_url: string
          project_id: string
          thumbnail_url?: string | null
          updated_at?: string | null
          version_number: number
        }
        Update: {
          approval_status?:
            | Database["public"]["Enums"]["approval_status"]
            | null
          created_at?: string | null
          creator_id?: string | null
          duration?: number | null
          feedback?: string | null
          file_size?: number | null
          file_url?: string | null
          final_url?: string | null
          id?: string
          is_approved?: boolean | null
          notes?: string | null
          preview_url?: string
          project_id?: string
          thumbnail_url?: string | null
          updated_at?: string | null
          version_number?: number
        }
        Relationships: [
          {
            foreignKeyName: "video_versions_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      get_all_tables: {
        Args: Record<PropertyKey, never>
        Returns: {
          row_count: number
          table_name: string
        }[]
      }
      get_table_schema: {
        Args: { p_table_name: string }
        Returns: {
          dflt_value: string
          name: string
          nullable: string
          pk: number
          type: string
        }[]
      }
      get_user_email: {
        Args: { user_id: string }
        Returns: string
      }
      has_role: {
        Args: {
          _role: Database["public"]["Enums"]["app_role"]
          _user_id: string
        }
        Returns: boolean
      }
      has_share_access: {
        Args: {
          p_project_id: string
          p_required_level: string
          p_user_id: string
        }
        Returns: boolean
      }
      is_admin: {
        Args: { _user_id: string }
        Returns: boolean
      }
      is_transaction_client: {
        Args: {
          transaction_row: Database["public"]["Tables"]["transactions"]["Row"]
          user_id: string
        }
        Returns: boolean
      }
      is_transaction_editor: {
        Args: {
          transaction_row: Database["public"]["Tables"]["transactions"]["Row"]
          user_id: string
        }
        Returns: boolean
      }
      is_transaction_owner: {
        Args: {
          transaction_row: Database["public"]["Tables"]["transactions"]["Row"]
          user_id: string
        }
        Returns: boolean
      }
      is_transaction_project_owner: {
        Args: {
          transaction_row: Database["public"]["Tables"]["transactions"]["Row"]
          user_id: string
        }
        Returns: boolean
      }
      user_accessible_project_ids: {
        Args: { _user_id: string }
        Returns: {
          project_id: string
        }[]
      }
      user_assigned_to_project: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_has_project_access: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_has_shared_access: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_is_project_client: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_is_project_creator: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_is_project_editor: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_is_project_member: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
      user_owns_project: {
        Args: { _project_id: string; _user_id: string }
        Returns: boolean
      }
    }
    Enums: {
      app_role: "admin" | "editor" | "client" | "agency"
      approval_status:
        | "pending"
        | "approved"
        | "rejected"
        | "corrections_needed"
      employment_type: "fulltime" | "freelance"
      payment_status: "pending" | "paid" | "overdue"
      payment_type: "freelance" | "fulltime"
      project_status:
        | "draft"
        | "in_review"
        | "approved"
        | "completed"
        | "pending"
      subscription_tier: "free" | "basic" | "pro" | "premium" | "enterprise"
      user_category: "editor" | "client" | "agency"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {
      app_role: ["admin", "editor", "client", "agency"],
      approval_status: [
        "pending",
        "approved",
        "rejected",
        "corrections_needed",
      ],
      employment_type: ["fulltime", "freelance"],
      payment_status: ["pending", "paid", "overdue"],
      payment_type: ["freelance", "fulltime"],
      project_status: [
        "draft",
        "in_review",
        "approved",
        "completed",
        "pending",
      ],
      subscription_tier: ["free", "basic", "pro", "premium", "enterprise"],
      user_category: ["editor", "client", "agency"],
    },
  },
} as const
