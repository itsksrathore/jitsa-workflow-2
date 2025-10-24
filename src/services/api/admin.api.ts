import type { 
  DatabaseStats, 
  TableMetadata, 
  QueryResult, 
  QueryHistoryEntry,
  MigrationInfo,
  BackupInfo,
  PerformanceMetrics,
  SlowQuery,
  AdminUser,
  OptimizationSuggestion
} from '@/types/admin.types';
import { supabase } from '@/integrations/supabase/client';

const API_BASE = '/api/admin';

// Helper function to get auth headers
async function getAuthHeaders() {
  const { data: { session } } = await supabase.auth.getSession();
  return {
    'Content-Type': 'application/json',
    'Authorization': session?.access_token ? `Bearer ${session.access_token}` : '',
  };
}

export const adminApi = {
  // Database operations
  async getDatabaseStats(): Promise<DatabaseStats> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/database/stats`, { headers });
    if (!response.ok) throw new Error('Failed to fetch database stats');
    return response.json();
  },

  async getDatabaseHealth(): Promise<{ status: string; checks: any[] }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/database/health`, { headers });
    if (!response.ok) throw new Error('Failed to fetch database health');
    return response.json();
  },

  async optimizeDatabase(): Promise<{ success: boolean; message: string }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/database/optimize`, {
      method: 'POST',
      headers,
    });
    if (!response.ok) throw new Error('Failed to optimize database');
    return response.json();
  },

  // Table operations
  async getTables(): Promise<TableMetadata[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables`, { headers });
    if (!response.ok) throw new Error('Failed to fetch tables');
    return response.json();
  },

  async getTableSchema(tableName: string): Promise<TableMetadata> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables/${tableName}`, { headers });
    if (!response.ok) throw new Error('Failed to fetch table schema');
    return response.json();
  },

  async getTableData(tableName: string, page = 1, pageSize = 50): Promise<QueryResult> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables/${tableName}/data?page=${page}&pageSize=${pageSize}`, { headers });
    if (!response.ok) throw new Error('Failed to fetch table data');
    return response.json();
  },

  async createTable(definition: any): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables`, {
      method: 'POST',
      headers,
      body: JSON.stringify(definition),
    });
    if (!response.ok) throw new Error('Failed to create table');
    return response.json();
  },

  async dropTable(tableName: string): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables/${tableName}`, {
      method: 'DELETE',
      headers,
    });
    if (!response.ok) throw new Error('Failed to drop table');
    return response.json();
  },

  async insertRow(tableName: string, data: any): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables/${tableName}/rows`, {
      method: 'POST',
      headers,
      body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error('Failed to insert row');
    return response.json();
  },

  async updateRow(tableName: string, id: string, data: any): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables/${tableName}/rows/${id}`, {
      method: 'PUT',
      headers,
      body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error('Failed to update row');
    return response.json();
  },

  async deleteRow(tableName: string, id: string): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/tables/${tableName}/rows/${id}`, {
      method: 'DELETE',
      headers,
    });
    if (!response.ok) throw new Error('Failed to delete row');
    return response.json();
  },

  // Query operations
  async executeQuery(query: string): Promise<QueryResult> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/query/execute`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ query }),
    });
    if (!response.ok) {
      const error = await response.json();
      throw new Error(error.message || 'Failed to execute query');
    }
    return response.json();
  },

  async getQueryHistory(): Promise<QueryHistoryEntry[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/query/history`, { headers });
    if (!response.ok) throw new Error('Failed to fetch query history');
    return response.json();
  },

  async explainQuery(query: string): Promise<any> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/query/explain`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ query }),
    });
    if (!response.ok) throw new Error('Failed to explain query');
    return response.json();
  },

  async saveQuery(name: string, query: string, description?: string): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/query/save`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ name, query, description }),
    });
    if (!response.ok) throw new Error('Failed to save query');
    return response.json();
  },

  async getSavedQueries(): Promise<any[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/query/saved`, { headers });
    if (!response.ok) throw new Error('Failed to fetch saved queries');
    return response.json();
  },

  // Migration operations
  async getMigrations(): Promise<MigrationInfo[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/migrations`, { headers });
    if (!response.ok) throw new Error('Failed to fetch migrations');
    return response.json();
  },

  async getPendingMigrations(): Promise<MigrationInfo[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/migrations/pending`, { headers });
    if (!response.ok) throw new Error('Failed to fetch pending migrations');
    return response.json();
  },

  async applyMigrations(): Promise<{ success: boolean; applied: number }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/migrations/apply`, {
      method: 'POST',
      headers,
    });
    if (!response.ok) throw new Error('Failed to apply migrations');
    return response.json();
  },

  async rollbackMigration(): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/migrations/rollback`, {
      method: 'POST',
      headers,
    });
    if (!response.ok) throw new Error('Failed to rollback migration');
    return response.json();
  },

  // Backup operations
  async getBackups(): Promise<BackupInfo[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/backups`, { headers });
    if (!response.ok) throw new Error('Failed to fetch backups');
    return response.json();
  },

  async createBackup(): Promise<{ success: boolean; filename: string }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/backups`, {
      method: 'POST',
      headers,
    });
    if (!response.ok) throw new Error('Failed to create backup');
    return response.json();
  },

  async restoreBackup(filename: string): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/backups/${filename}/restore`, {
      method: 'POST',
      headers,
    });
    if (!response.ok) throw new Error('Failed to restore backup');
    return response.json();
  },

  async deleteBackup(filename: string): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/backups/${filename}`, {
      method: 'DELETE',
      headers,
    });
    if (!response.ok) throw new Error('Failed to delete backup');
    return response.json();
  },

  // Performance operations
  async getPerformanceMetrics(): Promise<PerformanceMetrics> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/performance/metrics`, { headers });
    if (!response.ok) throw new Error('Failed to fetch performance metrics');
    return response.json();
  },

  async getSlowQueries(): Promise<SlowQuery[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/performance/slow-queries`, { headers });
    if (!response.ok) throw new Error('Failed to fetch slow queries');
    return response.json();
  },

  async getOptimizationSuggestions(): Promise<OptimizationSuggestion[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/performance/suggestions`, { headers });
    if (!response.ok) throw new Error('Failed to fetch optimization suggestions');
    return response.json();
  },

  // User management
  async getUsers(): Promise<AdminUser[]> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/users`, { headers });
    if (!response.ok) throw new Error('Failed to fetch users');
    return response.json();
  },

  async createUser(userData: Partial<AdminUser>): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/users`, {
      method: 'POST',
      headers,
      body: JSON.stringify(userData),
    });
    if (!response.ok) throw new Error('Failed to create user');
    return response.json();
  },

  async updateUser(id: string, userData: Partial<AdminUser>): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/users/${id}`, {
      method: 'PUT',
      headers,
      body: JSON.stringify(userData),
    });
    if (!response.ok) throw new Error('Failed to update user');
    return response.json();
  },

  async deleteUser(id: string): Promise<{ success: boolean }> {
    const headers = await getAuthHeaders();
    const response = await fetch(`${API_BASE}/users/${id}`, {
      method: 'DELETE',
      headers,
    });
    if (!response.ok) throw new Error('Failed to delete user');
    return response.json();
  },
};
