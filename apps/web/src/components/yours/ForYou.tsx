import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import type { CommunityEventDTO } from "@event-tree/api-client";
import { startsIn } from "../../lib/dates";
import { forYouItems, type ForYouItem } from "../../lib/engagement";
import { useYours } from "../../lib/yours";
import { CoverArt, Icon } from "../ui";

/** Re-renders every [ms] so countdowns tick and "soon" turns into "live". */
function useNow(ms: number) {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const id = window.setInterval(() => setNow(Date.now()), ms);
    return () => window.clearInterval(id);
  }, [ms]);
  return now;
}

/** "in 2d 4h", "in 3h 12m", "in 8m", or how long is left while it is on. */
function ticking(startIso: string, endIso: string, now: number): string {
  const start = new Date(startIso).getTime();
  const end = new Date(endIso).getTime();
  if (now >= end) return "Ended";
  if (now >= start) {
    const left = Math.max(1, Math.round((end - now) / 60_000));
    return left >= 60 ? `On now · ${Math.floor(left / 60)}h ${left % 60}m left` : `On now · ${left}m left`;
  }
  const mins = Math.max(1, Math.ceil((start - now) / 60_000));
  const d = Math.floor(mins / 1440);
  const h = Math.floor((mins % 1440) / 60);
  if (d > 0) return `in ${d}d ${h}h`;
  if (h > 0) return `in ${h}h ${mins % 60}m`;
  return `in ${mins}m`;
}

const LABEL = { live: "Live now", saved: "Saved", followed: "" } as const;

/**
 * "For you" at the top of Community: saved events that are on or coming up
 * this week, with a ticking countdown, then what followed hosts have next.
 * Before anything is saved or followed, one card says how to fill it.
 */
export function ForYou({ feed }: { feed: CommunityEventDTO[] }) {
  const yours = useYours();
  const now = useNow(30_000);
  const items = forYouItems(yours.saved, yours.following, feed, now);

  if (items.length === 0) {
    if (yours.saved.length > 0 || yours.following.length > 0) return null;
    return (
      <section className="fy-start" aria-label="For you">
        <span className="fy-start-icon" aria-hidden="true">
          <Icon name="sparkles" size={22} />
        </span>
        <div>
          <b>Make this yours</b>
          <p>Save an event or follow a host. Countdowns, live events and new posts from your hosts will show up here.</p>
        </div>
      </section>
    );
  }

  return (
    <section className="fy" aria-labelledby="fy-title">
      <h2 id="fy-title" className="cm-h2">
        For you
      </h2>
      <ul className="fy-row" role="list">
        {items.map((item) => (
          <li key={item.event.id}>
            <ForYouCard item={item} now={now} />
          </li>
        ))}
      </ul>
    </section>
  );
}

function ForYouCard({ item: { event: e, reason }, now }: { item: ForYouItem; now: number }) {
  const label = reason === "followed" ? `From @${e.username}` : LABEL[reason];
  return (
    <Link className={`fy-card${e.coverUrl ? " has-cover" : ""}`} to={`/${e.username}/${e.slug}`} aria-label={`${label}. ${e.title}, ${startsIn(e.startsAt, e.endsAt, now)}`}>
      <CoverArt src={e.coverUrl || null} name={e.title} category={e.category} radius="inherit" className="fy-art" />
      <span className="fy-body">
        <span className={`fy-chip is-${reason}`}>
          {reason === "live" ? <span className="fy-dot" aria-hidden="true" /> : <Icon name={reason === "saved" ? "bookmark" : "userCheck"} size={13} />}
          {label}
        </span>
        <b className="fy-title">{e.title}</b>
        <span className="fy-when">{ticking(e.startsAt, e.endsAt, now)}</span>
      </span>
    </Link>
  );
}
