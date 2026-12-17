# Figma design and interaction review — December 15, 2026

Reference: [Numie Figma](https://www.figma.com/design/5DnKUVengZuUUOYnutTlnv/Numie?node-id=0-1).

The file contains 163 `article.card` states in 13 modules; the Live section is outside that catalogue. The Figma interaction API reports **zero prototype interactions**. Frame names describe states, but they do not establish tap destinations, validation, or permission behavior. Existing product requirements and native code determine those behaviors.

This is a design inventory plus a targeted visual/interaction review, **not acceptance of all 163 states**. The complete [node inventory](figma-design-inventory-2026-12-15.json) links each state to its source area. Each entry is explicitly marked indexed rather than visually passed.

## Changes verified in the running App

- Home: restored the profile/notification order from Figma. Added **See all** beside Coming up. It opens the full upcoming list using the same `NMHomeViewModel.upcoming` rule as the rail, including relevant hosted/joined-group/registered events, sorted by start time and excluding canceled/past starts. It does not incorrectly reuse the all-time RSVP dataset. Verified all four current events and scrolling starting on a card.
- Messages: restored compact All messages / Unread pills, conversation-name color, row dividers, and the bottom-right gradient compose button from nodes `1:44721` and `1:45194`. The extra bottom content inset keeps the floating compose button from covering the final conversation.
- New message: loads accepted friends through the existing social repository; local case/diacritic-insensitive search; shared loading/retry/empty states; selection opens the existing chat route. Verified Chloe/Maya recipients, Chloe's existing conversation, no-match search, background keyboard dismissal, and Back. Opening the picker does not send a message or create a conversation. The supplied Figma “recipient” states render the underlying inbox without a visible recipient overlay, so the recipient picker uses existing native components rather than claiming an exact overlay match.
- Message timestamps: same-day time, Yesterday, otherwise month/day. Added selected accessibility traits to message category controls. These final minor changes were compile-checked; same-day/Yesterday were not exercised against fabricated online messages.

The signed simulator build used the existing `numie@gmail.com` session. No purchase, coin transfer, event/group publication, draft save, friendship mutation, report, block, or account change was performed.

## Visual and navigation observations

| Area | Evidence in this round | Result / limit |
| --- | --- | --- |
| Home | Figma high-fidelity context + current render; See all; list drag; return | Entry gaps fixed. Existing local design assets and dynamic API imagery retained. |
| Notifications | Current render and open/Back | Banner and thumbnail rows present; custom options retained per later requirement. |
| Explore | Figma context + current render; event and group navigation | Fixed header, categories, metadata and moderation entry present. Online data differs from sample design. |
| Event | Current detail render, group link, return | Cover, rounded body, attendance/save, date/location, attendees and content sections present. Conditional registration/photo/host actions retain existing permission rules; not all role states re-executed. |
| Create event | Entry and empty editor render; Close | Entry cards and editor structure correspond; disabled Publish for incomplete form. Existing draft preserved. |
| Groups | Figma context + current member-group render; More/Cancel | Organizer card, member strip, event list and joined footer present. Moderation uses the requested shared custom bottom sheet. |
| Create group | First-step render; Exit | City, step indicator, fee and Next present. Later wizard stages are indexed, not re-accepted visually in this round. |
| Friends | Figma context + current loaded render | Two-column portraits, compact filters, friend/request counts and equal-sized moderation/add controls present. |
| Messages | Figma context + before/after render; recipient and chat flows | Missing compose entry and pill layout fixed. |
| Profile | Current profile render + code/state inventory | Hero, stats, tags and biography present. Long live profile text naturally changes height. |
| Settings | Figma context + current render | Main sections match; extra account/security/privacy/calendar tools retained. |
| Auth, admissions, host management, remaining conditional states | Catalogue and source-area mapping; previous December 14 test report provides separate evidence | Not individually re-rendered or executed in this round. |

## Remaining differences and functional gaps

1. **Group settings information architecture:** membership approval, profile-photo requirement, irreversible public-to-private conversion and welcome message already exist in Requests & invitations. They are not separated into the Settings overview / New Member Settings / Privacy Settings pages shown in nodes `1:43042`, `1:43299`, `1:43374`. This is a layout/navigation difference, not a missing privacy enforcement mechanism.
2. **Group Optional features (`1:43475`):** the four per-group switches for Message board, Photo albums, Mailing list and Member introductions have no matching end-to-end implementation. They require backend configuration, permission enforcement and admin exposure, not just visual switches. Keep them recorded as missing until that contract exists.
3. **Notification preferences (`1:47477`):** App currently exposes a global notification preference and OS authorization. The five category-specific switches in Figma are not implemented as independent delivery rules. SMTP/APNs are also still unconfigured, as recorded in the release status.
4. **Group notification categories (`1:41701`, `1:41744`):** matching per-group photo/comment/new-event delivery preferences were not found in the current native source. Existing membership/approval/welcome notifications do not replace those independent controls.
5. **Tour / help layouts:** Replay onboarding currently uses three native informational steps; Help center uses explanatory content instead of the design's question rows. Content is usable, but these are not exact structural matches.
6. **Conditional states still need dedicated visual acceptance:** logged-out onboarding; waitlist/full event; nonzero paid attendance; private/nonmember visibility; owner settings; camera/library refusals; IAP success/failure. Some are covered by prior isolated/backend checks, but that is not pixel-level acceptance of the Figma frames.

## Intentional differences retained

- Email login/register only; no Apple sign-in or guest entry.
- No 300+ badge on the center tab. Dynamic counts come from the backend.
- Coin packages are a pushed page with the agreed seven products/prices.
- Live uses licensed loop videos and the later full-screen/comment/moderation design; no gifts or likes.
- Calls remain the requested camera-preview / five-second no-answer flow; no simulated connected call was added.
- Native shared loading and custom moderation sheets; no scheduled data refresh.
- Actual terms/privacy text supersedes the old short Figma copy; account deletion is real server-side behavior, not the design's obsolete “local data reset” description.
- Paid attendance remains governed by the existing product decision; this review does not silently enable it or change coin charging.

## Validation

- Signed Debug build and static analysis passed after the main changes. Final compile/check results are recorded in the task response.
- Native-only and loading audits passed: 51 routes, 36 original media files; no scheduled data refresh.
- Simulator interaction evidence is described above. Full software keyboard, real-device edge swipe, purchases and final production mutations remain outside this round.

Recommended next implementation order: group-settings page structure; real Optional features with backend/admin contracts; notification delivery/category contract; then per-state visual acceptance at small and large device widths. Do not label this inventory as 163 passing screenshots.
