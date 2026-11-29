import { useEffect } from "react";
import { Link, useNavigate } from "react-router-dom";
import { SiteNav } from "../../components/brand/SiteNav";
import { Icon, type IconName } from "../../components/ui";
import { api } from "../../lib/api";
import { timeAgo, type AppUpdate, type UpdateKind } from "../../lib/engagement";
import { SignInToSee } from "../../components/yours/YoursButtons";
import { catchUp, markAllRead, markRead, reloadLibrary, unreadCount, useYours } from "../../lib/yours";

const LOOK: Record<UpdateKind, { icon: IconName; tone: string }> = {
  new_event: { icon: "sparkles", tone: "accent" },
  starts_soon: { icon: "alarm", tone: "success" },
  moved: { icon: "calendarClock", tone: "danger" },
  reviews_open: { icon: "star", tone: "accent" },
};

/**
 * Updates at /app/updates (the same path as the app): new events from
 * followed hosts, saved events about to start or moved, and finished
 * ones asking for a review. Needs a sign-in, like Saved: it follows from
 * what you saved and follow on your account.
 */
export function UpdatesPage() {
  const yours = useYours();
  const navigate = useNavigate();
  const unread = unreadCount(yours);

  useEffect(() => {
    document.title = "Updates | Event Tree";
    let live = true;
    void reloadLibrary();
    api
      .getCommunity({ limit: 100 })
      .then((c) => live && catchUp(c.events))
      .catch(() => undefined);
    return () => {
      live = false;
    };
  }, []);

  const fresh = yours.updates.filter((u) => !u.read);
  const earlier = yours.updates.filter((u) => u.read);
  const open = (u: AppUpdate) => {
    markRead(u.id);
    navigate(u.link);
  };

  return (
    <div className="cm">
      <SiteNav />
      <header className="cm-head yours-head">
        <div>
          <p className="cm-kicker">Yours</p>
          <h1>Updates</h1>
        </div>
        {unread > 0 && (
          <button type="button" className="btn btn-secondary btn-small" onClick={markAllRead}>
            Mark all read
          </button>
        )}
      </header>
      <main className="cm-body">
        {!yours.signedIn ? (
          <SignInToSee what="your updates" />
        ) : yours.updates.length === 0 ? (
          <div className="cm-empty">
            <Icon name="bell" size={32} />
            <h2>Nothing new yet</h2>
            <p>Follow a few hosts and save the events you like. New events, reminders and "how was it?" requests land here.</p>
            <Link className="btn btn-primary" to="/explore">
              Find hosts
            </Link>
          </div>
        ) : (
          <>
            {fresh.length > 0 && <UpdateGroup title="New" updates={fresh} onOpen={open} />}
            {earlier.length > 0 && <UpdateGroup title="Earlier" updates={earlier} onOpen={open} />}
          </>
        )}
      </main>
    </div>
  );
}

function UpdateGroup({ title, updates, onOpen }: { title: string; updates: AppUpdate[]; onOpen: (u: AppUpdate) => void }) {
  return (
    <section className="cm-group">
      <h2 className="up-h">{title}</h2>
      <ul className="up-list" role="list">
        {updates.map((u) => (
          <li key={u.id}>
            <button type="button" className={`up-item${u.read ? "" : " is-unread"}`} onClick={() => onOpen(u)}>
              <span className={`up-icon is-${LOOK[u.kind].tone}`} aria-hidden="true">
                <Icon name={LOOK[u.kind].icon} size={20} />
              </span>
              <span className="up-text">
                <b>
                  {!u.read && <span className="sr-only">Unread. </span>}
                  {u.title}
                </b>
                <span>{u.body}</span>
                <small>{timeAgo(u.at)}</small>
              </span>
              {!u.read && <span className="up-dot" aria-hidden="true" />}
            </button>
          </li>
        ))}
      </ul>
    </section>
  );
}
