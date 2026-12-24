// SPDX-License-Identifier: MIT
// Process-local TLS and DNS for the managed integration test. No public traffic.
import {createServer} from 'node:https';
import {request} from 'node:http';
import {connect} from 'node:net';
import {once} from 'node:events';
import dns from 'node:dns';
import tls from 'node:tls';
import {execFileSync} from 'node:child_process';
import {readFile} from 'node:fs/promises';
import {join} from 'node:path';

export async function testEdge(root,port){
 const name='game.example.test',key=join(root,'key.pem'),cert=join(root,'cert.pem');
 const openssl=process.env.OPENSSL||(process.platform==='win32'?'C:/Program Files/Git/usr/bin/openssl.exe':'openssl');
 execFileSync(openssl,['req','-x509','-newkey','rsa:2048','-nodes','-days','1','-subj','/CN='+name,
  '-addext','subjectAltName=DNS:'+name,'-keyout',key,'-out',cert],{stdio:'pipe'});
 const ca=tls.getCACertificates('default'),lookup=dns.lookup;
 const pem=await readFile(cert,'utf8');
 tls.setDefaultCACertificates([...ca,pem]);
 dns.lookup=(host,...args)=>lookup(host===name?'127.0.0.1':host,...args);
 const server=createServer({key:await readFile(key),cert:pem},(req,res)=>{
  const upstream=request({host:'127.0.0.1',port,path:req.url,headers:req.headers,method:req.method,agent:false},r=>{
   res.writeHead(r.statusCode,r.headers);r.pipe(res);
  });
  upstream.on('error',()=>res.writeHead(502).end());
  req.pipe(upstream);
 });
 server.on('upgrade',(req,socket,head)=>{
  socket.on('error',()=>socket.destroy());
  if(++server.count===server.drop)return socket.destroy();
  const upstream=connect(port,'127.0.0.1',()=>{
   upstream.write('GET '+req.url+' HTTP/1.1\r\n'+Object.entries(req.headers).map(([k,v])=>k+': '+v+'\r\n').join('')+'\r\n');
   upstream.write(head);socket.pipe(upstream).pipe(socket);
  });
  upstream.on('error',()=>socket.destroy());
  socket.on('close',()=>upstream.destroy());
 });
 server.count=0;
 server.listen(0,'127.0.0.1');
 await once(server,'listening');
 server.origin='https://'+name+':'+server.address().port;
 server.dispose=()=>{
  server.close();server.closeAllConnections();
  dns.lookup=lookup;tls.setDefaultCACertificates(ca);
 };
 return server;
}
