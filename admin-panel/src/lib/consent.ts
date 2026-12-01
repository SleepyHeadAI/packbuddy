import type { DocumentData } from 'firebase/firestore';

/** Fields the app writes only with analytics consent since Phase 1 (IP location + session telemetry). */
export const CONSENT_FIELDS = ['liveCountryCode', 'liveCountryName', 'liveCity', 'liveLocationUpdatedAt', 'totalSessionSeconds', 'sessionCount', 'lastSessionSeconds'];

export const isResidue = (u: DocumentData) =>
  u.legalAnalyticsConsent !== true && (CONSENT_FIELDS.some((f) => u[f] !== undefined && u[f] !== null && u[f] !== '' && u[f] !== 0));
