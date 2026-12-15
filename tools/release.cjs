'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {execFileSync} = require('node:child_process');
const {createHash} = require('node:crypto');
process.chdir(path.resolve(__dirname,'..'));
const local = path.resolve('.toolchain');
const java = path.join(local,'jdk');
const sdk = path.join(local,'android-sdk');
if (fs.existsSync(java)) process.env.JAVA_HOME = java;
if (fs.existsSync(sdk)) process.env.ANDROID_HOME = sdk;
if (fs.existsSync(path.join(local,'pub'))) process.env.PUB_CACHE = path.join(local,'pub');
process.env.PATH = [path.join(local,'git','cmd'),path.join(local,'flutter','bin'),
  path.join(process.env.JAVA_HOME || java,'bin'),process.env.PATH].join(';');

function check(ok, message) {
  if (!ok) throw new Error(message);
}
const props = Object.fromEntries(fs.readFileSync('android/key.properties','utf8')
  .split(/\r?\n/).filter(Boolean).map(line => line.split(/=(.*)/s,2)));
const cert = execFileSync('keytool',['-exportcert','-keystore',path.resolve('android',props.storeFile),
  '-alias',props.keyAlias,'-storepass:env','DAYMARK_PASS'],
  {env:{...process.env, DAYMARK_PASS:props.storePassword}});
const fingerprint = algo => createHash(algo).update(cert).digest('hex');
for (const algo of ['sha1','sha256']) console.log(algo, fingerprint(algo).toUpperCase().match(/../g).join(':'));
const config = JSON.parse(fs.readFileSync('android/app/google-services.json','utf8').replace(/^\uFEFF/,''));
const app = config.client.find(c=>c.client_info.android_client_info?.package_name === 'in.daymark.attendance');
check(app,'Download google-services.json for in.daymark.attendance.');
const clients = app.oauth_client || [];
check(clients.some(c=>c.client_type===3),'Enable Google authentication and download the updated file.');
if (!clients.some(c=>c.android_info?.certificate_hash?.toLowerCase()===fingerprint('sha1'))) {
  console.warn('Confirm the release SHA-1 is registered in Firebase before using Google sign-in.');
}
const buildTools = path.join(process.env.ANDROID_HOME,'build-tools');
const version = fs.readdirSync(buildTools).filter(v=>fs.existsSync(path.join(buildTools,v,'apksigner.bat')))
  .sort((a,b)=>b.localeCompare(a,'en',{numeric:true}))[0];
check(version,'Install Android SDK build tools.');
execFileSync('cmd.exe',['/d','/c','flutter.bat build apk --release'],{stdio:'inherit'});
const apk = 'build\\app\\outputs\\flutter-apk\\app-release.apk';
const report = execFileSync('cmd.exe',['/d','/c','apksigner.bat verify --verbose --print-certs '+apk],
  {encoding:'utf8',env:{...process.env,PATH:path.join(buildTools,version)+';'+process.env.PATH}});
check(report.toLowerCase().includes('certificate sha-256 digest: '+fingerprint('sha256')),
  'APK signing certificate does not match the local release key.');
console.log(report);
console.log('Verified',path.resolve(apk), 'SHA-256',createHash('sha256').update(fs.readFileSync(apk)).digest('hex'));
