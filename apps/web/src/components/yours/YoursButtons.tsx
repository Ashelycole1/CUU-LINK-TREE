import { useEffect, useState } from "react";
import { Link, useLocation, useNavigate } from "react-router-dom";
import { ApiError, type EventDTO } from "@event-tree/api-client";
import { ANALYTICS_EVENTS } from "../../lib/analyticsEvents";
import { posthog } from "../../lib/posthog";
import { isFollowing, isSaved, refreshSavedUpdates, SignInRequired, toggleFollow, toggleSave, unreadCount, useYours } from "../../lib/yours";
import { Icon, useToast } from "../ui";

/**
 * Runs a Save or Follow. Signed out, it goes to log in and comes back
 * here afterwards; a failed request says so.
 */
function useYoursAction() {
  const navigate = useNavigate();
  const location = useLocation();
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const run = async (action: () => Promise<string>) => {
    if (busy) return;
    setBusy(true);
    try {
      toast(await action(), { tone: "success" });
    } catch (error) {
      if (error instanceof SignInRequired) {
        toast("Log in to save events and follow hosts. Only you can see them.");
        navigate("/login", { state: { from: location.pathname } });
      } else {
        toast(error instanceof ApiError ? error.message : "That didn't go through. Try again.", { tone: "danger" });
      }
    } finally {
      setBusy(false);
    }
  };
  return { run, busy };
}

/** Save or Saved for one event, kept on your account. */
export function SaveButton({ event, username, className = "btn btn-secondary" }: { event: EventDTO; username: string; className?: string }) {
  const yours = useYours();
  const { run, busy } = useYoursAction();
  const saved = isSaved(yours, event.id);
  return (
    <button
      type="button"
      className={`${className}${saved ? " is-on" : ""}`}
      aria-pressed={saved}
      aria-busy={busy || undefined}
      onClick={() =>
        run(async () => {
          const now = await toggleSave(event, username);
          if (now) posthog.capture(ANALYTICS_EVENTS.eventSaved, { event_status: event.status });
          return now ? "Saved. Find it under the bookmark at the top." : "Removed from Saved";
        })
      }
    >
      <Icon name={saved ? "bookmarkCheck" : "bookmark"} size={18} />
      <span>{saved ? "Saved" : "Save"}</span>
    </button>
  );
}

/**
 * Follow or Following for a host, kept on your account. [knownIds] are
 * their events already on screen, so only later ones show up as new.
 */
export function FollowButton({ username, name, knownIds, compact }: { username: string; name?: string; knownIds?: string[]; compact?: boolean }) {
  const yours = useYours();
  const { run, busy } = useYoursAction();
  const following = isFollowing(yours, username);
  return (
    <button
      type="button"
      className={`btn ${following ? "btn-secondary" : "btn-primary"}${compact ? " btn-small" : ""} follow-btn`}
      aria-pressed={following}
      aria-busy={busy || undefined}
      aria-label={following ? `Following ${name ?? `@${username}`}. Select to stop` : `Follow ${name ?? `@${username}`}`}
      onClick={() =>
        run(async () => {
          const now = await toggleFollow(username, knownIds);
          if (now) posthog.capture(ANALYTICS_EVENTS.hostFollowed);
          return now ? `Following @${username}. New events will show under the bell.` : `No longer following @${username}.`;
        })
      }
    >
      <Icon name={following ? "check" : "plus"} size={16} />
      {following ? "Following" : "Follow"}
    </button>
  );
}

/** The bell that opens Updates, with how many are unread, and the way to Saved. */
export function YoursNav() {
  const yours = useYours();
  useEffect(() => refreshSavedUpdates(), [yours.signedIn]);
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

/** What Saved and Updates show when nobody is signed in. */
export function SignInToSee({ what }: { what: string }) {
  const location = useLocation();
  return (
    <div className="cm-empty">
      <Icon name="bookmark" size={32} />
      <h2>Log in to see {what}</h2>
      <p>Saved events and the hosts you follow are kept on your account. Only you can see them, in the app and here.</p>
      <div className="yours-gate">
        <Link className="btn btn-primary" to="/login" state={{ from: location.pathname }}>
          Log in
        </Link>
        <Link className="btn btn-secondary" to="/app/join" state={{ from: location.pathname }}>
          Create an account
        </Link>
      </div>
    </div>
  );
}
