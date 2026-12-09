const fail=(status,message)=>{throw Object.assign(new Error(message),{status});};
const text=value=>String(value||'').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g,'');
const escape=value=>text(value).replace(/\\/g,'\\\\').replace(/\r\n|\r|\n/g,'\\n').replace(/;/g,'\\;').replace(/,/g,'\\,');
const stamp=value=>new Date(value).toISOString().replace(/[-:]/g,'').replace(/\.\d{3}Z$/,'Z');
// RFC 5545 folds physical lines at 75 UTF-8 octets, never within a code point.
export function foldCalendarLine(line){let out='',current='',bytes=0;for(const ch of line){const n=Buffer.byteLength(ch);if(bytes+n>75){out+=current+'\r\n';current=' ';bytes=1;}current+=ch;bytes+=n;}return out+current;}
export function calendarEvent(row,meta){
 if(meta.status==='cancelled')fail(409,'This event has been cancelled.');
 const start=new Date(meta.startAt||NaN),end=new Date(meta.endAt||NaN),zone=meta.timeZone;
 if(!Number.isFinite(start.getTime())||!Number.isFinite(end.getTime())||end<=start||typeof zone!=='string')fail(422,'The organizer needs to confirm the start time, end time and time zone before this event can be added to a calendar.');
 try{new Intl.DateTimeFormat('en-US',{timeZone:zone}).format(start);}catch{fail(422,'The event time zone is unavailable. Please contact the organizer.');}
 return {id:Number(row.id),uid:`numie-event-${row.id}@numieapps.cn`,title:text(row.title),location:text(row.location),description:text(row.description),startAt:start.toISOString(),endAt:end.toISOString(),timeZone:zone};
}
export function calendarFile(event,now=new Date()){
 const description=event.description+'\n\nNumie event #'+event.id+'. This is a separate calendar copy. Check Numie for changes or cancellations.';
 return ['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//Numie//Activity Calendar//EN','CALSCALE:GREGORIAN','METHOD:PUBLISH','BEGIN:VEVENT','UID:'+event.uid,'DTSTAMP:'+stamp(now),'DTSTART:'+stamp(event.startAt),'DTEND:'+stamp(event.endAt),'SUMMARY:'+escape(event.title),'LOCATION:'+escape(event.location),'DESCRIPTION:'+escape(description),'STATUS:CONFIRMED','TRANSP:OPAQUE','END:VEVENT','END:VCALENDAR'].map(foldCalendarLine).join('\r\n')+'\r\n';
}
export function createCalendar(db,{community,availableEvent}){return {async handle({path,method,user,reply}){
 const match=/^\/api\/v1\/events\/([1-9]\d{0,15})\/calendar$/.exec(path);
 if(match&&method==='GET'){
  const id=Number(match[1]);if(!Number.isSafeInteger(id))fail(422,'Invalid event');
  const row=await availableEvent(id),event=calendarEvent(row,await community.details('event',id));
  reply(200,{event,filename:`numie-event-${id}.ics`,ics:calendarFile(event)});return true;
 }
 if(path==='/api/v1/me/calendar'&&method==='GET'){
  if(!user)fail(401,'Please log in to see your calendar plans.');
  const rows=await db.prepare("SELECT e.*,d.detail_json FROM events e LEFT JOIN entity_details d ON d.entity_type='event' AND d.entity_id=e.id WHERE (e.host_id=? OR EXISTS(SELECT 1 FROM registrations r WHERE r.event_id=e.id AND r.user_id=?)) AND NOT EXISTS(SELECT 1 FROM moderation_states m WHERE (m.entity_type='event' AND m.entity_id=e.id AND m.status='hidden') OR (m.entity_type='group' AND m.entity_id=e.group_id AND m.status='disabled')) ORDER BY e.id DESC LIMIT 201").all(user.id,user.id);
  const items=[];let unscheduled=0;
  for(const row of rows.slice(0,200)){
   const meta=typeof row.detail_json==='string'?JSON.parse(row.detail_json):row.detail_json||{};if(meta.status==='cancelled')continue;
   try{const e=calendarEvent(row,meta);if(Date.parse(e.endAt)>Date.now()){const {description,...summary}=e;items.push({...summary,hosted:row.host_id===user.id});}}catch(e){if(e.status!==422)throw e;unscheduled++;}
  }
  items.sort((a,b)=>a.startAt.localeCompare(b.startAt)||a.id-b.id);
  reply(200,{events:items,unscheduled,hasMore:rows.length>200,limit:200});return true;
 }
 return false;
}};}
