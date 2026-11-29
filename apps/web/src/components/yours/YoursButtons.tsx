import { useEffect } from "react";
import { Link } from "react-router-dom";
import type { EventDTO } from "@event-tree/api-client";
import { ANALYTICS_EVENTS } from "../../lib/analyticsEvents";
import { posthog } from "../../lib/posthog";
import { isFollowing, isSaved, refreshSavedUpdates, toggleFollow, toggleSave, unreadCount, useYours } from "../../lib/yours";
import { Icon, useToast } from "../ui";

/** Save or Saved for one event, kept in this browser. */
export function SaveButton({ event, username, className = "btn btn-secondary" }: { event: EventDTO; username: string; className?: string }) {
  const yours = useYours();
  const toast = useToast();
  const saved = isSaved(yours, event.id);
  return (
    <button
      type="button"
      className={`${className}${saved ? " is-on" : ""}`}
      aria-pressed={saved}
      onClick={() => {
        const now = toggleSave(event, username);
        if (now) posthog.capture(ANALYTICS_EVENTS.eventSaved, { event_status: event.status });
        toast(now ? "Saved. Find it under the bookmark at the top." : "Removed from Saved", { tone: now ? "success" : "default" });
      }}
    >
      <Icon name={saved ? "bookmarkCheck" : "bookmark"} size={18} />
      <span>{saved ? "Saved" : "Save"}</span>
    </button>
  );
}

/**
 * Follow or Following for a host. [knownIds] are their events already on
 * screen, so only events posted after this moment show up as new.
 */
export function FollowButton({ username, name, knownIds, compact }: { username: string; name?: string; knownIds?: string[]; compact?: boolean }) {
  const yours = useYours();
  const toast = useToast();
  const following = isFollowing(yours, username);
  return (
    <button
      type="button"
      className={`btn ${following ? "btn-secondary" : "btn-primary"}${compact ? " btn-small" : ""} follow-btn`}
      aria-pressed={following}
      aria-label={following ? `Following ${name ?? `@${username}`}. Select to stop` : `Follow ${name ?? `@${username}`}`}
      onClick={() => {
        const now = toggleFollow(username, knownIds);
        if (now) posthog.capture(ANALYTICS_EVENTS.hostFollowed);
        toast(now ? `Following @${username}. New events will show under the bell.` : `No longer following @${username}.`);
      }}
    >
      <Icon name={following ? "check" : "plus"} size={16} />
      {following ? "Following" : "Follow"}
    </button>
  );
}

/** The bell that opens Updates, with how many are unread, and the way to Saved. */
export function YoursNav() {
  const yours = useYours();
  useEffect(() => refreshSavedUpdates(), []);
  const unread = unreadCount(yours);
  return (
    <>
      <Link className="icon-btn" to="/app/saved" aria-label="Saved events" title="Saved events">
        <Icon name="bookmark" size={20} />
      </Link>
      <Link className="icon-btn yours-bell" to="/app/updates" aria-label={unread ? `Updates, ${unread} new` : "Updates"} title="Updates">
        <Icon name={unread ? "bellDot" : "bell"} size={20} />
        {unread > 0 && (
          <span className="yours-badge" aria-hidden="true">
            {unread > 9 ? "9+" : unread}
          </span>
        )}
      </Link>
    </>
  );
}
