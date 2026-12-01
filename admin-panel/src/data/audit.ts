import { collection, doc, DocumentReference, serverTimestamp, setDoc, WriteBatch } from 'firebase/firestore';
import { auth, db } from '../firebase';

export interface AuditEntry {
  action: string;
  actionTitle: string;
  targetUid: string;
  targetUserEmail?: string;
  targetUserName?: string;
  details?: Record<string, unknown>;
}

/**
 * `admin_audit_logs` document: append-only, server commit time and the signed-in admin's own
 * e-mail (both enforced by firestore.rules), same shape the Cloud Functions write.
 */
function auditData(e: AuditEntry) {
  const user = auth.currentUser;
  return {
    action: e.action,
    actionTitle: e.actionTitle,
    adminEmail: user?.email ?? '',
    adminUid: user?.uid ?? '',
    targetUid: e.targetUid,
    ...(e.targetUserEmail ? { targetUserEmail: e.targetUserEmail } : {}),
    ...(e.targetUserName ? { targetUserName: e.targetUserName } : {}),
    details: e.details ?? {},
    source: 'web',
    timestamp: Date.now(),
    createdAt: serverTimestamp(),
  };
}

export const newAuditRef = (): DocumentReference => doc(collection(db, 'admin_audit_logs'));

export async function writeAudit(e: AuditEntry): Promise<void> {
  await setDoc(newAuditRef(), auditData(e));
}

/** Adds the audit entry to [batch] so the action and its log commit together. */
export function auditInBatch(batch: WriteBatch, e: AuditEntry): void {
  batch.set(newAuditRef(), auditData(e));
}
