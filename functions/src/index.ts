import { setGlobalOptions } from 'firebase-functions/v2';
import { REGION } from './core/app';

setGlobalOptions({ region: REGION, maxInstances: 10 });

export { verifyPurchase, playRtdn } from './billing/purchases';
export { vaultQuotaOnFinalize, vaultQuotaOnDelete } from './storage/vaultQuota';
export { broadcastPush, userNotificationPush } from './push/notifications';
export { deleteAccount } from './account/deleteAccount';
export { createTripInvite, joinTripByInvite } from './trips/invites';
export { requestVaultPinResetCode, verifyVaultPinResetCode } from './vault/pinResetOtp';
