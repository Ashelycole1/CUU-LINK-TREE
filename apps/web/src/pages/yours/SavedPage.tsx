import { useEffect } from "react";
import { Link } from "react-router-dom";
import { SiteNav } from "../../components/brand/SiteNav";
import { CoverArt, Icon, IconButton, type IconName } from "../../components/ui";
import { api } from "../../lib/api";
import { dayNumber, monthShort, startsIn, whenLine } from "../../lib/dates";
import { milestonesFor, type Milestone, type SavedEvent } from "../../lib/engagement";
import { SignInToSee } from "../../components/yours/YoursButtons";
import { catchUp, forget, reloadLibrary, toggleFollow, useYours } from "../../lib/yours";

const MILESTONE_ICON: Record<string, IconName> = {
  first_save: "bookmark",
  planner: "bookmark",
  first_follow: "userPlus",
  insider: "userPlus",
  first_review: "star",
  critic: "star",
  first_photo: "camera",
};

const over = (e: SavedEvent, now = Date.now()) => new Date(e.endsAt || e.startsAt).getTime() < now;

/**
 * Saved at /app/saved (the same path as the app): your activity and
 * milestones, what you saved (coming up, then over), and who you follow.
 * Kept on your account, so only you see it; signed out, it asks you to
 * log in.
 */
export function SavedPage() {
  const yours = useYours();

  useEffect(() => {
    document.title = "Saved | Event Tree";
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

  const byStart = (a: SavedEvent, b: SavedEvent) => a.startsAt.localeCompare(b.startsAt);
  const upcoming = yours.saved.filter((e) => !over(e)).sort(byStart);
  const past = yours.saved.filter((e) => over(e)).sort((a, b) => byStart(b, a));

  return (
    <div className="cm">
      <SiteNav />
      <header className="cm-head">
        <p className="cm-kicker">Yours</p>
        <h1>Saved</h1>
        <p className="cm-lead">Kept on your account. Only you can see it, in the app and here.</p>
      </header>
      <main className="cm-body">
        {!yours.signedIn ? (
          <SignInToSee what="your saved events" />
        ) : (
          <>
        <Activity />

        <section className="cm-group" aria-labelledby="sv-up">
          <h2 id="sv-up" className="cm-h2">
            Coming up <span>{upcoming.length}</span>
          </h2>
          {upcoming.length === 0 ? (
            <p className="sv-empty">
              Nothing saved yet. Open an event and press <b>Save</b>, or <Link to="/explore">browse what's on</Link>.
            </p>
          ) : (
            <SavedList events={upcoming} />
          )}
        </section>

        {past.length > 0 && (
          <section className="cm-group" aria-labelledby="sv-past">
            <h2 id="sv-past" className="cm-h2">
              Over <span>{past.length}</span>
            </h2>
            <SavedList events={past} />
          </section>
        )}

        <section className="cm-group" aria-labelledby="sv-following">
          <h2 id="sv-following" className="cm-h2">
            Following <span>{yours.following.length}</span>
          </h2>
          {yours.following.length === 0 ? (
            <p className="sv-empty">
              Follow a host and their new events show up under the bell. <Link to="/explore">Find hosts</Link>.
            </p>
          ) : (
            <ul className="sv-follow" role="list">
              {yours.following.map((u) => (
                <li key={u}>
                  <Link to={`/${u}`}>@{u}</Link>
                  <IconButton icon="close" label={`Stop following @${u}`} size={16} onClick={() => void toggleFollow(u).catch(() => undefined)} />
                </li>
              ))}
            </ul>
          )}
        </section>
          </>
        )}
      </main>
    </div>
  );
}

function SavedList({ events }: { events: SavedEvent[] }) {
  return (
    <ul className="sv-list" role="list">
      {events.map((e) => (
        <li key={e.id} className={over(e) ? "is-over" : undefined}>
          <Link to={`/${e.username}/${e.slug}`} className="sv-item">
            <span className="feed-date" aria-hidden="true">
              <span>{monthShort(e.startsAt)}</span>
              <b>{dayNumber(e.startsAt)}</b>
            </span>
            <CoverArt src={e.coverUrl || null} name={e.title} category={e.category} size={48} />
            <span className="sv-text">
              <b>{e.title}</b>
              <span>
                {whenLine(e.startsAt)}
                {e.venue ? ` · ${e.venue}` : ""}
              </span>
              <small>
                @{e.username} · {over(e) ? "Over. Leave a review?" : startsIn(e.startsAt, e.endsAt)}
              </small>
            </span>
          </Link>
          <IconButton icon="trash" label={`Remove ${e.title} from Saved`} size={18} onClick={() => void forget(e.id).catch(() => undefined)} />
        </li>
      ))}
    </ul>
  );
}

/** Four counts and the milestones they earn; earned ones first, the rest with progress. */
function Activity() {
  const yours = useYours();
  const counts = { saved: yours.saved.length, following: yours.following.length, reviews: yours.reviews, photos: yours.photos };
  const milestones = milestonesFor(counts);
  const earned = milestones.filter((m) => m.earned).length;
  return (
    <section className="act" aria-labelledby="act-title">
      <div className="act-head">
        <h2 id="act-title">Your activity</h2>
        <span>
          {earned} of {milestones.length} milestones
        </span>
      </div>
      <dl className="act-stats">
        {(
          [
            ["Saved", counts.saved],
            ["Following", counts.following],
            ["Reviews", counts.reviews],
            ["Photos", counts.photos],
          ] as const
        ).map(([label, value]) => (
          <div key={label}>
            <dt>{label}</dt>
            <dd>{value}</dd>
          </div>
        ))}
      </dl>
      <ul className="act-chips" role="list">
        {milestones.map((m) => (
          <MilestoneChip key={m.id} m={m} />
        ))}
      </ul>
    </section>
  );
}

function MilestoneChip({ m }: { m: Milestone }) {
  return (
    <li className={`act-chip${m.earned ? " is-earned" : ""}`} title={m.earned ? "Earned" : m.hint}>
      <Icon name={MILESTONE_ICON[m.id] ?? "award"} size={14} />
      <span>{m.earned ? m.title : `${m.title} ${m.progress}/${m.goal}`}</span>
      {!m.earned && <span className="sr-only">. {m.hint}</span>}
    </li>
  );
}
