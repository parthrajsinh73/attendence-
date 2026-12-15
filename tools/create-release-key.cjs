'use strict';
const {randomBytes} = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const {execFileSync} = require('node:child_process');
const android = path.resolve(__dirname, '../android');
const props = path.join(android, 'key.properties');
const store = path.join(android, 'daymark-release.jks');
if (fs.existsSync(props) || fs.existsSync(store)) {
  throw new Error('Existing signing material found. Keep it for future updates.');
}
const password = randomBytes(32).toString('hex');
const options = {stdio:'inherit',env:{...process.env, DAYMARK_PASS:password}};
const args = ['-keystore',store,'-storepass:env','DAYMARK_PASS','-alias','daymark'];
execFileSync('keytool', ['-genkeypair',...args,'-storetype','JKS',
  '-keypass:env','DAYMARK_PASS','-keyalg','RSA','-keysize','3072',
  '-validity','10000','-dname','CN=Daymark Android Release'], options);
fs.writeFileSync(props, [
  'storeFile=daymark-release.jks','keyAlias=daymark',
  'storePassword='+password,'keyPassword='+password,''
].join('\n'),{flag:'wx',mode:0o600});
execFileSync('keytool',['-list','-v',...args],options);
