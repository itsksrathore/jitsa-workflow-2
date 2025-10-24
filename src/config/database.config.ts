/**
 * Database Configuration
 * Note: This is a compatibility stub for legacy SQLite code
 * New code should use Supabase directly
 */

export interface DatabaseConfig {
  mode: 'file' | 'memory';
  filename: string;
  enableQueryLogging: boolean;
  wal: boolean;
  synchronous: 'OFF' | 'NORMAL' | 'FULL';
  cacheSize: number;
  foreignKeys: boolean;
  busyTimeout: number;
  backupDirectory: string;
}

export const getDatabaseConfig = (): DatabaseConfig => ({
  mode: 'file',
  filename: './data/database.sqlite',
  enableQueryLogging: process.env.NODE_ENV === 'development',
  wal: true,
  synchronous: 'NORMAL',
  cacheSize: -64000, // 64MB cache
  foreignKeys: true,
  busyTimeout: 5000,
  backupDirectory: './data/backups',
});
