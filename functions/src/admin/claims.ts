import { Auth, UserRecord } from 'firebase-admin/auth';

/**
 * `admin: true` custom claim used by firestore.rules / storage.rules (`isAdmin()`), which also
 * require `email_verified`. Other existing claims are kept.
 */
export async function grantAdmin(auth: Auth, email: string): Promise<UserRecord> {
  const user = await auth.getUserByEmail(email.trim().toLowerCase());
  if (!user.emailVerified) {
    throw new Error(`${user.email} is not verified; the rules would still deny it. Verify the e-mail first.`);
  }
  await auth.setCustomUserClaims(user.uid, { ...(user.customClaims ?? {}), admin: true });
  return auth.getUser(user.uid);
}

/** Removes the claim and revokes refresh tokens, so no new ID token carries it. */
export async function revokeAdmin(auth: Auth, email: string): Promise<UserRecord> {
  const user = await auth.getUserByEmail(email.trim().toLowerCase());
  const claims: Record<string, unknown> = { ...(user.customClaims ?? {}) };
  delete claims.admin;
  await auth.setCustomUserClaims(user.uid, Object.keys(claims).length ? claims : null);
  await auth.revokeRefreshTokens(user.uid);
  return auth.getUser(user.uid);
}

export async function listAdmins(auth: Auth): Promise<UserRecord[]> {
  const admins: UserRecord[] = [];
  let pageToken: string | undefined;
  do {
    const page = await auth.listUsers(1000, pageToken);
    admins.push(...page.users.filter((u) => u.customClaims?.admin === true));
    pageToken = page.pageToken;
  } while (pageToken);
  return admins;
}

/**
 * Moderation custom claims: `banned: true` read by `isUserBanned()` in firestore.rules (no profile
 * read per write) and `restrictedFeatures` read by the app (UserModerationState). Claims are not
 * user-writable, so deleting / recreating the profile document cannot lift a restriction.
 * Fields left undefined and other claims are kept; a missing Auth user is ignored.
 */
export async function setModerationClaims(
  auth: Auth, uid: string, change: { banned?: boolean; restrictedFeatures?: string[] },
): Promise<void> {
  let user: UserRecord;
  try {
    user = await auth.getUser(uid);
  } catch (err) {
    if ((err as { code?: string })?.code === 'auth/user-not-found') return;
    throw err;
  }
  const claims: Record<string, unknown> = { ...(user.customClaims ?? {}) };
  const before = JSON.stringify([claims.banned, claims.restrictedFeatures]);
  if (change.banned === true) claims.banned = true;
  else if (change.banned === false) delete claims.banned;
  if (change.restrictedFeatures?.length) claims.restrictedFeatures = change.restrictedFeatures;
  else if (change.restrictedFeatures) delete claims.restrictedFeatures;
  if (JSON.stringify([claims.banned, claims.restrictedFeatures]) === before) return;
  await auth.setCustomUserClaims(uid, Object.keys(claims).length ? claims : null);
}

export const setBanClaim = (auth: Auth, uid: string, banned: boolean) => setModerationClaims(auth, uid, { banned });
