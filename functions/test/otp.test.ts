import { call, rejectsWith, resetEmulators } from './helpers';
import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { getAuth } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';
import { db } from '../src/core/app';
import { deps, EmailMessage } from '../src/core/deps';
import { OTP_EMAIL_LANGUAGES, otpEmail } from '../src/vault/otpEmail';
import { maskEmail, OTP_MAX_ATTEMPTS, requestVaultPinResetCode, verifyVaultPinResetCode } from '../src/vault/pinResetOtp';

const USER = { uid: 'pinuser', email: 'pinuser@example.com', email_verified: true };
const mails: EmailMessage[] = [];
const codeFromMail = () => /\b(\d{6})\b/.exec(mails[mails.length - 1].text)![1];
const otpDoc = () => db().collection('vault_pin_otps').doc(USER.uid).get();

describe('vault PIN e-mail OTP', () => {
  beforeEach(async () => {
    await resetEmulators();
    mails.length = 0;
    deps.email = () => ({ async send(m) { mails.push(m); } });
    await getAuth().createUser({ uid: USER.uid, email: USER.email, emailVerified: true });
    await db().doc(`users/${USER.uid}`).set({ appLanguage: 'tr' });
  });

  it('e-mails a 6-digit code to the Auth address and stores only a salted hash', async () => {
    const res = await call(requestVaultPinResetCode, {}, USER);
    assert.deepEqual(res, { sentTo: maskEmail(USER.email), expiresInSeconds: 600 });
    assert.equal(mails.length, 1);
    assert.equal(mails[0].to, USER.email);
    assert.equal(mails[0].subject, otpEmail('tr', '000000').subject, 'localized from users/{uid}.appLanguage');
    const code = codeFromMail();
    const stored = (await otpDoc()).data()!;
    assert.equal(JSON.stringify(stored).includes(code), false, 'no plaintext code in Firestore');
    assert.ok(stored.hash && stored.salt);
    assert.ok((stored.expiresAt as Timestamp).toMillis() - Date.now() <= 600_000);
  });

  it('accepts the right code once; wrong codes count attempts', async () => {
    await call(requestVaultPinResetCode, {}, USER);
    const code = codeFromMail();
    const wrong = code === '000000' ? '000001' : '000000';
    await rejectsWith(call(verifyVaultPinResetCode, { code: wrong }, USER), 'invalid-argument', 'code_invalid');
    assert.equal((await otpDoc()).get('attempts'), 1);
    assert.deepEqual(await call(verifyVaultPinResetCode, { code }, USER), { verified: true });
    assert.equal((await otpDoc()).exists, false);
    await rejectsWith(call(verifyVaultPinResetCode, { code }, USER), 'deadline-exceeded', 'code_expired');
  });

  it(`burns the code after ${OTP_MAX_ATTEMPTS} wrong attempts`, async () => {
    await call(requestVaultPinResetCode, {}, USER);
    const code = codeFromMail();
    const wrong = code === '111111' ? '222222' : '111111';
    for (let i = 0; i < OTP_MAX_ATTEMPTS; i++) {
      await rejectsWith(call(verifyVaultPinResetCode, { code: wrong }, USER), 'invalid-argument', 'code_invalid');
    }
    await rejectsWith(call(verifyVaultPinResetCode, { code }, USER), 'deadline-exceeded', 'code_expired');
  });

  it('rejects expired codes, malformed input and unverified e-mails', async () => {
    await call(requestVaultPinResetCode, {}, USER);
    await db().doc(`vault_pin_otps/${USER.uid}`).update({ expiresAt: Timestamp.fromMillis(Date.now() - 1) });
    await rejectsWith(call(verifyVaultPinResetCode, { code: codeFromMail() }, USER), 'deadline-exceeded', 'code_expired');
    await rejectsWith(call(verifyVaultPinResetCode, { code: '12ab56' }, USER), 'invalid-argument', 'invalid_code');

    await getAuth().createUser({ uid: 'unverified', email: 'u@example.com', emailVerified: false });
    await rejectsWith(call(requestVaultPinResetCode, {}, { uid: 'unverified' }), 'failed-precondition', 'email_not_verified');
  });

  it('rate limits code requests (5 per hour)', async () => {
    for (let i = 0; i < 5; i++) await call(requestVaultPinResetCode, {}, USER);
    await rejectsWith(call(requestVaultPinResetCode, {}, USER), 'resource-exhausted', 'rate_limited');
    assert.equal(mails.length, 5);
  });

  it('has a template for every app language and falls back to English', () => {
    assert.equal(OTP_EMAIL_LANGUAGES.length, 20);
    assert.equal(otpEmail('xx', '123456').subject, otpEmail('en', '123456').subject);
    assert.equal(otpEmail('pt_BR', '1').subject, otpEmail('pt', '1').subject);
    assert.match(otpEmail('ar', '123456').html, /dir="rtl"/);
  });
});
