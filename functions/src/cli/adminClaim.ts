/**
 * Admin custom-claim tool (works on Spark too; no Cloud Functions needed).
 *
 *   gcloud auth application-default login            # or GOOGLE_APPLICATION_CREDENTIALS=<key.json>
 *   npm run admin:claim -- grant  <email> --project packbuddy-1
 *   npm run admin:claim -- revoke <email> --project packbuddy-1
 *   npm run admin:claim -- list          --project packbuddy-1
 *
 * After `grant`, the admin signs out and in again (or waits ≤1 h) so the ID token carries the claim.
 */
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { grantAdmin, listAdmins, revokeAdmin } from '../admin/claims';

async function main(argv: string[]): Promise<number> {
  const projectIdx = argv.indexOf('--project');
  const projectId = projectIdx >= 0 ? argv[projectIdx + 1] : process.env.GCLOUD_PROJECT;
  const [command, email] = argv.filter((_, i) => i !== projectIdx && i !== projectIdx + 1);
  if (!projectId || !['grant', 'revoke', 'list'].includes(command) || (command !== 'list' && !email)) {
    console.error('usage: admin:claim -- <grant|revoke> <email> | list  --project <projectId>');
    return 2;
  }
  initializeApp({ projectId });
  const auth = getAuth();
  if (command === 'list') {
    for (const u of await listAdmins(auth)) console.log(`${u.uid}  ${u.email}  verified=${u.emailVerified}`);
    return 0;
  }
  const user = command === 'grant' ? await grantAdmin(auth, email) : await revokeAdmin(auth, email);
  console.log(`${command} ok: ${user.email} (${user.uid}) claims=${JSON.stringify(user.customClaims ?? {})}`);
  return 0;
}

main(process.argv.slice(2)).then((code) => process.exit(code), (err) => {
  console.error(err instanceof Error ? err.message : err);
  process.exit(1);
});
