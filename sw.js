/* VIBEITY service worker: shows push notifications (pop-up + the phone's notification sound) even when the app is closed or the screen is locked. */
self.addEventListener("install",()=>self.skipWaiting());
self.addEventListener("activate",e=>e.waitUntil(self.clients.claim()));

self.addEventListener("push",event=>{
  let d={};
  try{d=event.data?event.data.json():{}}catch(e){d={title:"VIBEITY",body:event.data?event.data.text():""}}
  const base=self.registration.scope;
  event.waitUntil(self.registration.showNotification(d.title||"VIBEITY",{
    body:d.body||"",
    icon:base+"icons/icon-192.png",
    badge:base+"icons/favicon-32.png",
    tag:d.tag||"vibeity",
    renotify:true,              /* ring again even if an older one with the same tag is still showing */
    vibrate:[140,70,140],
    timestamp:Date.now(),
    data:{url:d.url||"/"}
  }));
});

self.addEventListener("notificationclick",event=>{
  event.notification.close();
  const url=(event.notification.data&&event.notification.data.url)||"/";
  event.waitUntil((async()=>{
    const all=await self.clients.matchAll({type:"window",includeUncontrolled:true});
    for(const c of all){
      if("focus" in c){await c.focus();c.postMessage({type:"open",url});return}
    }
    if(self.clients.openWindow)await self.clients.openWindow(url);
  })());
});
