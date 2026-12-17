// Shared by member counts and the member directory. Never expose hidden identities.
export const visibleGroupMemberSQL="NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.user_id=? AND b.blocked_id=u.id) OR (b.user_id=u.id AND b.blocked_id=?)) AND NOT EXISTS(SELECT 1 FROM moderation_states s WHERE s.entity_type='user' AND s.entity_id=u.id AND s.status IN ('banned','deleted'))";
