import { randomBytes } from 'node:crypto';
import { mkdir,writeFile,chmod } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { startDatabaseTunnel } from '../src/numie/ssh-tunnel.js';
import { openDatabase } from '../src/numie/database.js';
import { createAdminAccount } from '../src/numie/admin.js';
const username=process.env.NUMIE_ADMIN_USERNAME||'admin';
const password=process.env.NUMIE_ADMIN_PASSWORD||randomBytes(24).toString('base64url');
let db,tunnel;
try {
 tunnel=await startDatabaseTunnel();db=await openDatabase();
 // Keep the recoverable bootstrap secret local, mode 0600; never print it.
 const file=fileURLToPath(new URL('../private/admin-login.txt',import.meta.url));
 await mkdir(new URL('../private/',import.meta.url),{recursive:true,mode:0o700});
 // Do not replace the credential file if the account operation is rejected.
 await createAdminAccount(db,username,password,{reset:process.argv.includes('--reset')});
 await writeFile(file,`Numie administrator\nUsername: ${username}\nPassword: ${password}\n\nChange this password in Account after first sign-in.\n`,{mode:0o600});await chmod(file,0o600);
 console.log(`Administrator ready. Credentials saved to: ${file}`);
} catch(error){console.error(error.status?error.message:`Administrator setup failed: ${error.code||error.name}`);process.exitCode=1;}
finally{await db?.close();tunnel?.close();}
