import { FieldValue } from 'firebase-admin/firestore';
import { db } from '../core/app';
import { AuthContext } from '../core/guard';

export interface AuditEntry {
  action: string;
  actionTitle: string;
  targetUid: string;
  targetUserEmail?: string;
  targetUserName?: string;
  details?: Record<string, unknown>;
}

/**
 * Append-only `admin_audit_logs` entry with the server commit time, same shape the web panel
 * writes (`createdAt` = server timestamp, `timestamp` = epoch millis for legacy readers).
 */
export async function writeAudit(admin: AuthContext | 'system', entry: AuditEntry): Promise<void> {
  await db().collection('admin_audit_logs').add({
    action: entry.action,
    actionTitle: entry.actionTitle,
    adminEmail: admin === 'system' ? 'system' : admin.email ?? '',
    adminUid: admin === 'system' ? 'system' : admin.uid,
    targetUid: entry.targetUid,
    ...(entry.targetUserEmail ? { targetUserEmail: entry.targetUserEmail } : {}),
    ...(entry.targetUserName ? { targetUserName: entry.targetUserName } : {}),
    details: entry.details ?? {},
    source: 'functions',
    timestamp: Date.now(),
    createdAt: FieldValue.serverTimestamp(),
  });
}
