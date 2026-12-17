import {notificationKeys} from './notification-preferences.js';
const object = (properties) => ({ type: "object", properties });
const string = { type: "string" };
const appleProof=object({challengeId:string,code:string,identityToken:string});
const credentials = object({
  email: { type: "string", format: "email" },
  password: { type: "string", minLength: 8, maxLength: 128 },
  profile: object({
    name: string,
    city: string,
    bio: string,
    birthdate: {type:'string',format:'date',description:'Required for registration; must be a valid UTC calendar date at least 18 years ago.'},
    gender: string,
    interests: { type: "array", items: string },
  }),
});
const definitions = [
 ["/me/blocked-users","get","Own blocked users only; before=user ID cursor, 50/page; public profile fields only"],
 ["/me/blocked-live","get","Own blocked users who host Live rooms; before=user ID cursor, 50/page; shares user-level block state"],
 ["/groups/{id}/settings","get","Owner-only group information, membership rules, privacy and optional features"],
 ["/groups/{id}/settings","patch","Owner-only transactional group settings update; private conversion requires PRIVATE and is irreversible",object({basic:object({name:string,description:string,city:string,country:string,zipCode:string,videoURL:string,memberLabel:string,slug:string,topics:{type:'array',maxItems:15,items:string},cover:{type:'integer'},coverURL:string}),approval:{type:'boolean'},requirePhoto:{type:'boolean'},welcome:{type:'string',maxLength:2000},private:{type:'boolean'},confirmation:string,features:object(Object.fromEntries(['messageBoard','photoAlbums','mailingList','memberIntroductions'].map(k=>[k,{type:'boolean'}])) )})],
 ["/groups/{id}/notification-preferences","get","Member's own group notification preferences"],
 ["/groups/{id}/notification-preferences","patch","Save own group preferences; existing notifications remain",object({enabled:{type:'boolean'},photosComments:{type:'boolean'},newEventAnnouncements:{type:'boolean'}})],
 ["/groups/{id}/entries","get","Visible group entries; kind=board|photo|announcement|introduction, page, 20/page; private-group access, feature switches and user blocks enforced"],
 ["/groups/{id}/entries","post","Member post with idempotent clientId; owner-only announcements; uploaded photos must belong to author; 10 posts/minute",object({kind:{enum:['board','photo','announcement','introduction']},body:{type:'string',maxLength:2000},url:string,clientId:string})],
 ["/groups/{id}/entries/{entryId}","patch","Author or group owner can hide; only owner can restore",object({status:{enum:['active','hidden']}})],
 ["/me/notification-preferences","get","Own global notification preferences and per-group choices"],
 ["/me/notification-preferences","patch","Persist master and per-category preferences; push/email statuses do not claim delivery before provider setup",object(Object.fromEntries(notificationKeys.map(k=>[k,{type:'boolean'}])))],
 ["/live-rooms/{id}/comments","get","Latest 30 visible room messages, chronological; before=id reads earlier notes; no polling required",undefined,false],
 ["/live-rooms/{id}/comments","post","Authenticated room message, max 200 characters, idempotent clientId, 10 messages/minute; returns refreshed latest messages",object({text:string,clientId:{type:'string',format:'uuid'}})],
 ["/live-rooms/{id}","get","Read a visible room and licensed video metadata; published clips use native playback with HTTP range support",undefined,false],
 ["/me/blocked-events","get","List own hidden events; inaccessible events expose only an unavailable placeholder"],
 ["/events/{id}/block","put","Hide event from own feeds, preserving registration and ticket; own hosted events cannot be blocked"],
 ["/events/{id}/block","delete","Unhide event; idempotent even if event is unavailable"],
 ["/auth/apple/notifications","post","Apple server-to-server signed payload; verifies signature, issuer, client audience and jti; idempotent session revocation and relay state without deleting Numie data",object({payload:string}),false],
 ["/me/security/apple/challenge","post","Create a single-use Apple reauthentication challenge bound to account, session and delete/export purpose; expires in 5 minutes",object({purpose:{type:'string',enum:['delete','export']}})],
 ["/groups/{id}/members/{userId}/grant-role","post","Owner only: appoint an existing unrestricted member as co-organizer (review, own-friend invitations, attendance; no policy/role/ownership changes)",object({reason:string})],
 ["/groups/{id}/members/{userId}/revoke-role","post","Owner only: remove delegated permissions and revoke pending invitations sent by that person; keep membership/tickets",object({reason:string})],
 ["/groups/{id}/welcome","get","Authenticated recipient: latest delivered group welcome, optional notificationId selects an immutable delivery; never returns the current organizer draft"],
 ["/me/onboarding","patch","Complete required adult profile for Apple or legacy accounts; business APIs return PROFILE_COMPLETION_REQUIRED until ready. Does not create a new account",object({profile:object({name:string,birthdate:{type:'string',format:'date'},gender:string,city:string,interests:{type:'array',items:string}})})],
 ["/me/blocked-groups","get","List groups hidden by this account; membership/tickets retained"],
 ["/groups/{id}/block","put","Hide group and its events from own feeds; cannot block own group"],
 ["/groups/{id}/block","delete","Unhide group in own feeds"],
 ["/groups/{id}/dissolve","post","Owner only: irreversible dissolution, cancel upcoming events, retain history",object({confirmation:{type:'string',enum:['DISSOLVE']}})],
 ["/groups/{id}/access","get","Organizer: paginated requests/friends/invitations (tab, q, page; 30/page). Other members: own request/invitation status only"],
 ["/groups/{id}/access","patch","Owner only: approval/photo rules; making private requires PRIVATE confirmation and cannot be reversed. Existing members/tickets are preserved",object({approval:{type:'boolean'},private:{type:'boolean'},requirePhoto:{type:'boolean'},welcome:{type:'string',maxLength:2000,description:'Plain-text message delivered once on each new membership. Blank disables future welcomes; existing delivered messages are retained.'},confirmation:{type:'string',enum:['PRIVATE']}})],
 ["/groups/{id}/requests/{userId}/approve","post","Organizer approves pending join request idempotently; current account/restriction checks apply"],
 ["/groups/{id}/requests/{userId}/decline","post","Organizer declines pending join request; resubmission waits 24 hours"],
 ["/groups/{id}/invitations/{userId}/invite","post","Organizer invites an accepted friend; 7 day expiry, max 20/hour; does not add membership"],
 ["/groups/{id}/invitations/{userId}/revoke","post","Organizer revokes pending invitation without affecting existing memberships"],
 ["/groups/{id}/invitations/{userId}/accept","post","Recipient only: accept an unexpired organizer invitation and confirm membership, bypassing application review"],
 ["/groups/{id}/invitations/{userId}/decline","post","Recipient only: decline invitation, without changing an existing join request"],
 ["/me/security/export/request","post","Request a one-time identity verification code for a personal export; current local delivery policy applies"],
 ["/me/exports","get","List this account's latest 10 personal export tasks; expired copies cannot be downloaded"],
 ["/me/exports","post","Verify Apple identity, current password or one-time export code and queue a private ZIP; 24h retention, max 3/day; 202 includes job and memory-only 15-minute accessToken",object({clientId:{type:'string',format:'uuid'},currentPassword:string,challengeId:string,code:string,apple:appleProof})],
 ["/me/exports/{exportId}","get","Get own export task status, counts and expiry"],
 ["/me/exports/{exportId}","delete","Revoke own export immediately; private file cleanup follows"],
 ["/me/exports/{exportId}/access","post","Reverify identity to replace the short-lived download grant for a ready export",object({currentPassword:string,challengeId:string,code:string,apple:appleProof})],
 ["/me/exports/{exportId}/file","get","Download own private ZIP; requires session and X-Numie-Export-Access grant; no redirects or public URL"],
 ["/groups/{id}/manage","get","Organizer-only member/restriction roster and audit; tab=members|banned, q, page; 30 per page"],
 ["/groups/{id}/members/{userId}/remove","post","Organizer removes a member; existing tickets remain valid",object({reason:string})],
 ["/groups/{id}/members/{userId}/ban","post","Restrict rejoining and new bookings, remove membership and pending waitlist requests; existing tickets remain",object({reason:string})],
 ["/groups/{id}/members/{userId}/unban","post","Lift restriction without automatically restoring membership",object({reason:string})],
 ["/groups/{id}/members/{userId}/transfer","post","Transfer group and all its events to an active existing member, copy referenced uploaded covers, preserve old organizer as member",object({reason:string,confirmation:{enum:['TRANSFER']}})],
 ["/events/{id}/waitlist","get","Current account waitlist position and confirmed registration state"],
 ["/events/{id}/waitlist","put","Join/update an organizer-managed FIFO waitlist for a free event; no charge or seat reservation",object({guests:{type:'integer',minimum:0,maximum:3}})],
 ["/events/{id}/waitlist","delete","Leave the current account waitlist"],
 ["/events/{id}/waitlist/{userId}/confirm","post","Organizer atomically confirms the first eligible party if capacity permits",object({})],
 ["/events/{id}/manage","get","Organizer-only paged attendees, checked-in or waitlist roster; page, q, tab query parameters"],
 ["/events/{id}/check-in","post","Organizer checks in a real event-scoped ticket, including its guests; idempotent",object({code:string})],
 ["/events/{id}/check-in","delete","Organizer undoes ticket check-in",object({code:string})],
 ["/events/{id}/calendar","get","Current visible event's verified schedule and RFC 5545 calendar file; cancelled or unscheduled events are rejected",undefined,false],
 ["/me/calendar","get","Upcoming confirmed or hosted calendar plans (200 most recent candidate events), excluding hidden and cancelled activities"],
 ["/conversations/{id}/archive","put","Archive an existing conversation for the current account; retains messages and read state",object({})],
 ["/conversations/{id}/archive","delete","Unarchive a conversation for the current account"],
 ["/media/photos","post","Upload an owned activity photo; decoded and metadata stripped",object({image:string})],
 ["/events/{id}/comments","post","Publish an idempotent comment (2000 characters)",object({text:string,clientId:string})],
 ["/events/{id}/photos","post","Organizer or registered attendee publishes an owned uploaded photo",object({url:string,caption:string,clientId:string})],
 ["/comments/{id}/like","put","Like a visible comment idempotently",object({})],
 ["/comments/{id}/like","delete","Remove your like from a visible comment"],
 ["/comments/{id}","delete","Delete your own comment"],
 ["/photos/{id}","delete","Delete your own photo and detach its stored file"],
 ["/reports","post","Submit a report for administrative review",object({entityType:{enum:['user','event','group','comment','photo','live']},entityId:{type:'integer'},reason:{enum:['spam','harassment','sexual_content','violence','fraud','privacy','other']},body:string,clientId:string})],
 ["/feedback","post","Submit account feedback for administrative review",object({body:string,clientId:string})],
 ["/auth/password/reset/request","post","Request a one-time password reset code (local delivery only until an email provider is configured)",object({email:string}),false],
 ["/auth/password/reset/confirm","post","Use a reset code once; revoke all previous sessions",object({challengeId:string,code:string,password:string}),false],
 ["/me/security/status","get","Account email verification, password and appleLinked state"],
 ["/me/security/email/request","post","Request email verification code",object({})],
 ["/me/security/email/confirm","post","Verify current email with a single-use code",object({challengeId:string,code:string})],
 ["/me/security/deletion/request","post","Request an account-deletion verification code",object({})],
 ["/me/password","patch","Verify current password, replace it and rotate sessions",object({currentPassword:string,newPassword:string})],
 ["/me/account","delete","Delete profile and conversations, close owned communities, retain financial reconciliation records",object({confirmation:{enum:['DELETE']},currentPassword:string,challengeId:string,code:string,apple:appleProof})],

 ["/media/covers","post","Upload an owned cover photo without changing the avatar",object({image:string})],
 ["/notifications","get","Current user's notifications and unread count"],
 ["/notifications/{id}/read","patch","Mark one owned notification read",object({})],
 ["/notifications/read-all","patch","Mark all owned notifications read",object({})],
 ["/groups/{id}","patch","Owner updates group details, cover, topics and rules",object({name:string,city:string,description:string,cover:{type:'integer'},topics:{type:'array',items:string},rules:string})],
 ["/events/{id}","patch","Owner updates or cancels event and notifies members",object({startAt:string,endAt:string,timeZone:string,status:{enum:['published','cancelled']},localStart:string,localEnd:string})],
  ["/auth/apple/challenge","post","Create a single-use Apple authorization challenge",object({}),false],
  ["/auth/apple","post","Verify Apple authorization and create/link the same account; profileCompletionRequired gates new or incomplete accounts",object({challengeId:string,code:string,identityToken:string,name:string}),false],
  ["/wallet","get","Account token, permitted coin products and server balance"],
  ["/iap/complete","post","Credit a client-reported StoreKit 1 purchase once; no Apple verification",object({transactionId:string,productId:string,appAccountToken:string})],
  ["/wallet/consume","post","Debit the signed-in wallet once; retries reuse requestId",object({coins:{type:'integer',minimum:1},requestId:string,reason:string})],
  ["/iap/verify","post","Verify transaction with Apple and deliver coins once",object({transactionId:string})],
  ["/iap/notifications","post","App Store Server Notifications V2 (signed payload required)",object({signedPayload:string}),false],
  ["/me/settings","patch","Persist account preferences",object({notifications:{type:"boolean"},emailUpdates:{type:"boolean"},darkMode:{type:"boolean"},privateProfile:{type:"boolean"}})],
  ["/groups/{id}/members","get","Visible group members and organizer"],
  ["/people","get","Public profiles and friend relationships"],
  ["/people/discover","get","Discover people filtered by city, age range and shared groups"],
  ["/people/connections","get","Accepted, received and sent friend relationships"],
  ["/people/{id}/profile","get","Public profile respecting visibility and friend access"],
  ["/people/{id}/friend","post","Send friend request",object({})],
  ["/people/{id}/friend","put","Accept incoming friend request",object({})],
  ["/people/{id}/friend","delete","Remove friend relationship"],
  ["/people/{id}/block","put","Block account",object({})],
  ["/people/{id}/block","delete","Unblock account"],
  ["/people/{id}/messages","get","Messages between accepted friends; optional before cursor, 100 per page, hasMore; marks only returned incoming messages read"],
  ["/people/{id}/messages","post","Send an idempotent message",object({text:string,clientId:string})],
  ["/conversations","get","Current user's latest conversation per contact, archived flag, unread counts and avatar presets (up to 500)"],
  ["/live-rooms","get","Live and scheduled room catalog filtered by scope and category, excluding blocked/unavailable hosts; status and artwork included; no fabricated viewer counts; playbackAvailable is false until streaming is configured",undefined,false],
  ["/events/{id}/attendees","get","Event attendee profiles"],
  ["/events/{id}/content","get","Visible event photos (20/page) and comments (50/page); beforePhoto/beforeComment ID cursors with hasMore flags",undefined,false],
  ["/auth/register", "post", "Register an adult account with complete name, birthdate, gender, city and interests", credentials, false],
  ["/auth/login", "post", "Log in", credentials, false],
  ["/auth/logout", "post", "Revoke the current session", undefined, false],
  [
    "/bootstrap",
    "get",
    "Public catalog and current user state",
    undefined,
    false,
  ],
  ["/me", "get", "Current account"],
  [
    "/me/draft",
    "put",
    "Save or clear your activity draft",
    object({
      draft: {
        oneOf: [
          object({
            title: string,
            description: string,
            date: string,
            location: string,
            group: string,
          }),
          { type: "null" },
        ],
      },
    }),
  ],
  [
    "/me",
    "patch",
    "Update profile",
    object({ profile: credentials.properties.profile }),
  ],
  ["/events", "get", "List events", undefined, false],
  [
    "/events",
    "post",
    "Publish one event and atomically debit 20 coins; drafts and edits are free; cancellation does not refund the publishing fee",
    object({
      acceptedFeeCoins:{type:"integer",enum:[20]},requestId:{type:"string",minLength:16,maxLength:80},
      startAt:string,endAt:string,localStart:string,localEnd:string,timeZone:string,cover:{type:"integer"},
      groupId: { type: "integer" },
      title: string,
      date: string,
      time: string,
      location: string,
      description: string,
      capacity: { type: "integer", minimum: 1, maximum: 10000 },
      category: string,
    }),
  ],
  ["/events/{id}/favorite", "put", "Save an event"],
  ["/events/{id}/favorite", "delete", "Unsave an event"],
  [
    "/events/{id}/registration",
    "put",
    "Register or update guests idempotently",
    object({ guests: { type: "integer", minimum: 0, maximum: 3 } }),
  ],
  ["/events/{id}/registration", "get", "Read your own ticket"],
  ["/events/{id}/registration", "delete", "Cancel your registration"],
  [
    "/groups",
    "post",
    "Create a group and atomically debit 20 coins; explicit fee consent and stable requestId required; retries return the same group",
    object({ name: string, city: string, description: string, topics:{type:"array",items:string},rules:string,cover:{type:"integer"},acceptedFeeCoins:{type:"integer",enum:[20]},requestId:{type:"string",minLength:16,maxLength:80} }),
  ],
  ["/groups/{id}/membership", "put", "Join an open group or submit an approval request; repeated pending requests are idempotent"],
  ["/groups/{id}/membership", "delete", "Leave a group or cancel own pending application; existing event tickets remain valid"],
];
export const numiePaths = {};
for (const [path, method, summary, schema, auth = true] of definitions) {
  const operation = {
    tags: ["Numie"],
    summary,
    security: auth ? [{ sessionBearer: [] }, { sessionCookie: [] }] : [],
    responses: {
      200: { description: "Success" },
      201: { description: "Created" },
      401: { description: "Login required" },
      403: { description: "Forbidden" },
      409: { description: "Conflict or event full" },
      422: { description: "Validation failed" },
      429: { description: "Rate limit exceeded" },
    },
  };
  if (schema)
    operation.requestBody = {
      required: true,
      content: { "application/json": { schema } },
    };
  if (path.includes("{id}"))
    operation.parameters = [
      {
        name: "id",
        in: "path",
        required: true,
        schema: { type: "integer", minimum: 1 },
      },
    ];
  numiePaths["/api/v1" + path] ||= {};
  numiePaths["/api/v1" + path][method] = operation;
}

for(const [path,methods] of Object.entries(numiePaths))if(path.includes('{exportId}'))for(const op of Object.values(methods)){
 op.parameters=[{name:'exportId',in:'path',required:true,schema:{type:'string',format:'uuid'}}];
 if(path.endsWith('/file')){op.parameters.push({name:'X-Numie-Export-Access',in:'header',required:true,schema:{type:'string'}});op.responses[200]={description:'Private ZIP; X-Numie-Sha256 contains checksum',content:{'application/zip':{schema:{type:'string',format:'binary'}}}};}
}

for(const [path,methods] of Object.entries(numiePaths))if(path.includes('{userId}'))for(const op of Object.values(methods)){
 op.parameters ||= [];op.parameters.push({name:'userId',in:'path',required:true,schema:{type:'integer',minimum:1}});
}

for(const path of ["/api/v1/groups","/api/v1/events"])numiePaths[path].post.requestBody.content["application/json"].schema.required=["acceptedFeeCoins","requestId"];

for(const [path,methods] of Object.entries(numiePaths))if(path.includes('{entryId}'))for(const op of Object.values(methods)){op.parameters ||= [];op.parameters.push({name:'entryId',in:'path',required:true,schema:{type:'integer',minimum:1}});}
