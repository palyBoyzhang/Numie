import ssh2 from 'ssh2';
import {createServer} from 'node:net';
import {readFileSync} from 'node:fs';

// Database traffic stays on loopback at both ends of an authenticated, pinned SSH channel.
export async function openSshTunnel(config) {
  if(!config.host||!config.username||!Number.isInteger(config.targetPort)||config.targetPort<1||config.targetPort>65535)throw new Error('Invalid SSH database connection configuration');
  if(!/^[a-f0-9]{64}$/.test(config.hostKeySha256||''))throw new Error('A pinned SSH host key is required');
  const sockets=new Set();let client,ready=false,closed=false,retry,timer;
  let resolveFirst,rejectFirst;const first=new Promise((resolve,reject)=>{resolveFirst=resolve;rejectFirst=reject;});let connectedOnce=false;
  const server=createServer(socket=>{
    socket.setNoDelay(true);sockets.add(socket);socket.on('close',()=>sockets.delete(socket));socket.on('error',()=>{});
    if(!ready){socket.destroy();return;}
    client.forwardOut('127.0.0.1',socket.remotePort||0,config.targetHost||'127.0.0.1',config.targetPort,(error,stream)=>{
      if(error){socket.destroy();return;}
      stream.on('error',()=>socket.destroy());socket.on('close',()=>stream.destroy());socket.pipe(stream).pipe(socket);
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(config.localPort||0,'127.0.0.1',resolve);});
  const close=()=>{closed=true;ready=false;clearTimeout(timer);clearTimeout(retry);for(const socket of sockets)socket.destroy();client?.end();server.close();};
  let retries=0;
  function connect(){
    if(closed)return;
    client=new ssh2.Client();
    client.on('ready',()=>{client.setNoDelay(true);ready=true;connectedOnce=true;retries=0;resolveFirst();});
    client.on('error',error=>{if(!connectedOnce)rejectFirst(new Error(`SSH connection failed (${error.level||'transport'})`));});
    client.on('close',()=>{
      ready=false;for(const socket of sockets)socket.destroy();
      if(!connectedOnce){rejectFirst(new Error('SSH connection closed before authentication'));return;}
      if(!closed)retry=setTimeout(connect,Math.min(1000*2**retries++,30000));
    });
    client.connect({host:config.host,port:config.port||22,username:config.username,password:config.password,...(config.privateKeyFile?{privateKey:readFileSync(config.privateKeyFile)}:{}),hostHash:'sha256',hostVerifier:hash=>hash===config.hostKeySha256,algorithms:config.hostKeyAlgorithm?{serverHostKey:[config.hostKeyAlgorithm]}:undefined,readyTimeout:15000,keepaliveInterval:15000,keepaliveCountMax:3});
  }
  connect();timer=setTimeout(()=>rejectFirst(new Error('SSH tunnel connection timed out')),20000);
  try{await first;clearTimeout(timer);return {port:server.address().port,close};}catch(error){close();throw error;}
}
export async function startDatabaseTunnel(env=process.env){
  if(!env.NUMIE_SSH_CONFIG_FILE)return;
  const config=JSON.parse(readFileSync(env.NUMIE_SSH_CONFIG_FILE,'utf8'));
  const tunnel=await openSshTunnel(config);
  env.MYSQL_HOST='127.0.0.1';env.MYSQL_PORT=String(tunnel.port);
  return tunnel;
}
