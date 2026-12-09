// Prepares the App Store signing of Buccanet in the Apple Developer account of EMMANUEL MANAGEMENT SAS,
// through the App Store Connect API, and installs what Xcode reads. Each step leaves what already exists
// as it is, so the script can run again, for example once a profile or a certificate expired.
//
// 1. The bundle identifier chat.buccanet, which the iPhone app and the Mac app share, so the App Store
//    sells them as one app with universal purchase, with the Push Notifications capability: a push wakes
//    the closed app (P4). Adding the capability invalidates the profiles made before it, which step 3
//    replaces. The Mac app's sandbox and network client entitlements need no capability.
// 2. The Mac Installer Distribution certificate that signs the Mac app's package, made from the request
//    signing/installer.csr (key signing/installer.key) and imported into SIGNING_KEYCHAIN.
// 3. The App Store profiles of the iPhone app and the Mac app, on the Apple Distribution certificate,
//    installed where Xcode finds them. store/archive.sh signs with them.
//
// The API key and the keychain come from ~/.config/appstoreconnect/.env: ASC_ISSUER_ID, ASC_KEY_ID,
// ASC_KEY_PATH (a .p8), SIGNING_KEYCHAIN and SIGNING_KEYCHAIN_PASSWORD. Run: node store/signing.mjs
import { execFileSync } from 'node:child_process';
import { createSign } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';

const API = 'https://api.appstoreconnect.apple.com';
const CONFIG = `${homedir()}/.config/appstoreconnect`;
const PROFILES_DIR = `${homedir()}/Library/Developer/Xcode/UserData/Provisioning Profiles`;
const BUNDLE_ID = { identifier: 'chat.buccanet', name: 'Buccanet', platform: 'UNIVERSAL' };
const PROFILES = [
  { name: 'Buccanet App Store iOS', profileType: 'IOS_APP_STORE', extension: 'mobileprovision' },
  { name: 'Buccanet App Store Mac', profileType: 'MAC_APP_STORE', extension: 'provisionprofile' },
];

function readEnv() {
  const lines = readFileSync(`${CONFIG}/.env`, 'utf8').split('\n');
  const pairs = lines.filter((line) => line.includes('=') && !line.startsWith('#'));
  return Object.fromEntries(pairs.map((line) => {
    const at = line.indexOf('=');
    return [line.slice(0, at), line.slice(at + 1).replace(/^"|"$/g, '').replace(/^~/, homedir())];
  }));
}

// An ES256 token for the App Store Connect API, valid ten minutes.
function token(env) {
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const head = encode({ alg: 'ES256', kid: env.ASC_KEY_ID, typ: 'JWT' });
  const body = encode({ iss: env.ASC_ISSUER_ID, iat: now, exp: now + 600, aud: 'appstoreconnect-v1' });
  const key = readFileSync(env.ASC_KEY_PATH);
  const signature = createSign('SHA256').update(`${head}.${body}`).sign({ key, dsaEncoding: 'ieee-p1363' });
  return `${head}.${body}.${signature.toString('base64url')}`;
}

function client(bearer) {
  return async (method, path, data) => {
    const response = await fetch(API + path, {
      method,
      headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'application/json' },
      body: data === undefined ? undefined : JSON.stringify({ data }),
    });
    // A deletion answers 204 with no body.
    const json = response.status === 204 ? {} : await response.json();
    if (!response.ok) {
      throw new Error(`${method} ${path}: ${response.status} ${json.errors?.[0]?.detail ?? ''}`);
    }
    return json.data;
  };
}

async function ensureBundleId(call) {
  const found = await call('GET', `/v1/bundleIds?filter[identifier]=${BUNDLE_ID.identifier}`);
  const exact = found.find((item) => item.attributes.identifier === BUNDLE_ID.identifier);
  if (exact) {
    console.log(`bundle id ${BUNDLE_ID.identifier}: registered (${exact.id})`);
    return exact.id;
  }
  const created = await call('POST', '/v1/bundleIds', { type: 'bundleIds', attributes: BUNDLE_ID });
  console.log(`bundle id ${BUNDLE_ID.identifier}: registered now (${created.id})`);
  return created.id;
}

async function ensurePushCapability(call, bundleIdId) {
  const held = await call('GET', `/v1/bundleIds/${bundleIdId}/bundleIdCapabilities`);
  if (held.some((item) => item.attributes.capabilityType === 'PUSH_NOTIFICATIONS')) {
    console.log('Push Notifications capability: present');
    return;
  }
  const relationships = { bundleId: { data: { type: 'bundleIds', id: bundleIdId } } };
  const attributes = { capabilityType: 'PUSH_NOTIFICATIONS' };
  await call('POST', '/v1/bundleIdCapabilities', { type: 'bundleIdCapabilities', attributes, relationships });
  console.log('Push Notifications capability: added');
}

async function certificates(call, type) {
  const found = await call('GET', `/v1/certificates?filter[certificateType]=${type}`);
  return found.filter((item) => new Date(item.attributes.expirationDate) > new Date());
}

// Imports the key and the certificate, and lets Apple's signing tools use the key without a prompt.
function importIntoKeychain(env, files) {
  const keychain = env.SIGNING_KEYCHAIN;
  execFileSync('security', ['unlock-keychain', '-p', env.SIGNING_KEYCHAIN_PASSWORD, keychain]);
  for (const file of files) {
    execFileSync('security', ['import', `${CONFIG}/signing/${file}`, '-k', keychain, '-T', '/usr/bin/productbuild']);
  }
  const partitions = ['set-key-partition-list', '-S', 'apple-tool:,apple:', '-s', '-k', env.SIGNING_KEYCHAIN_PASSWORD];
  execFileSync('security', [...partitions, keychain], { stdio: 'ignore' });
}

async function ensureInstallerCertificate(call, env) {
  if ((await certificates(call, 'MAC_INSTALLER_DISTRIBUTION')).length > 0) {
    console.log('Mac Installer Distribution certificate: present');
    return;
  }
  const csrContent = readFileSync(`${CONFIG}/signing/installer.csr`, 'utf8');
  const attributes = { certificateType: 'MAC_INSTALLER_DISTRIBUTION', csrContent };
  const created = await call('POST', '/v1/certificates', { type: 'certificates', attributes });
  const pem = `-----BEGIN CERTIFICATE-----\n${created.attributes.certificateContent}\n-----END CERTIFICATE-----\n`;
  writeFileSync(`${CONFIG}/signing/installer.pem`, pem, { mode: 0o600 });
  importIntoKeychain(env, ['installer.key', 'installer.pem']);
  console.log(`Mac Installer Distribution certificate: created (${created.id}) and imported`);
}

async function ensureProfile(call, profile, bundleIdId, certificateIds) {
  const found = await call('GET', `/v1/profiles?filter[name]=${encodeURIComponent(profile.name)}`);
  let current = found.find((item) => item.attributes.profileState === 'ACTIVE');
  if (!current) {
    // A profile a new capability invalidated goes first, so its name is free for the new one.
    for (const stale of found) {
      await call('DELETE', `/v1/profiles/${stale.id}`);
    }
    const relationships = {
      bundleId: { data: { type: 'bundleIds', id: bundleIdId } },
      certificates: { data: certificateIds.map((id) => ({ type: 'certificates', id })) },
    };
    const attributes = { name: profile.name, profileType: profile.profileType };
    current = await call('POST', '/v1/profiles', { type: 'profiles', attributes, relationships });
  }
  mkdirSync(PROFILES_DIR, { recursive: true });
  const path = `${PROFILES_DIR}/${current.attributes.uuid}.${profile.extension}`;
  if (!existsSync(path)) {
    writeFileSync(path, Buffer.from(current.attributes.profileContent, 'base64'));
  }
  console.log(`profile ${profile.name}: installed, expires ${current.attributes.expirationDate.slice(0, 10)}`);
}

const env = readEnv();
const call = client(token(env));
const bundleIdId = await ensureBundleId(call);
await ensurePushCapability(call, bundleIdId);
await ensureInstallerCertificate(call, env);
const distribution = (await certificates(call, 'DISTRIBUTION')).map((item) => item.id);
for (const profile of PROFILES) {
  await ensureProfile(call, profile, bundleIdId, distribution);
}
