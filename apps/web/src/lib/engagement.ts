/**
 * The rules behind Saved, Updates and "For you" on the web.
 *
 * The twin of the app's `features/updates/application/engagement.dart`
 * and `data/providers/activity.dart`: same windows, same ids, same
 * milestones, so both feel like one product. Pure functions with `now`
 * passed in.
 */
import type { CommunityEventDTO, EventDTO } from "@event-tree/api-client";

/** An event kept in this browser, the same shape the app stores. */
export interface SavedEvent {
  id: string;
  username: string;
  slug: string;
  title: string;
  startsAt: string;
  endsAt: string;
  venue: string;
  category: string;
  coverUrl: string;
  savedAt: string;
}

export type UpdateKind = "new_event" | "starts_soon" | "moved" | "reviews_open";

/** One entry in the Updates inbox. */
export interface AppUpdate {
  /** Stable per cause (`new:<eventId>`, `soon:<eventId>`...), so nothing is listed twice. */
  id: string;
  kind: UpdateKind;
  title: string;
  body: string;
  /** The path it opens, `/:username/:slug`. */
  link: string;
  /** ISO time it happened, for sorting and "2h ago". */
  at: string;
  read: boolean;
}

const HOUR = 3_600_000;
const DAY = 24 * HOUR;
/** A saved event this close counts as "starting soon". */
export const STARTS_SOON_MS = DAY;
/** A finished saved event asks for a review for this long. */
export const REVIEWS_OPEN_MS = 3 * DAY;
/** How far ahead "For you" looks. */
export const FOR_YOU_HORIZON_MS = 7 * DAY;
/** The most cards "For you" shows. */
export const FOR_YOU_LIMIT = 10;

export const eventLink = (username: string, slug: string) => `/${username}/${slug}`;

const ms = (iso: string) => {
  const t = new Date(iso).getTime();
  return Number.isNaN(t) ? null : t;
};
const clock = (iso: string) => new Date(iso).toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" });
const day = (iso: string) => new Date(iso).toLocaleDateString(undefined, { weekday: "short", day: "numeric", month: "short" });

/** An event as this browser keeps it. */
export function toSaved(e: EventDTO, username: string, now = Date.now()): SavedEvent {
  return {
    id: e.id,
    username,
    slug: e.slug,
    title: e.title,
    startsAt: e.startsAt,
    endsAt: e.endsAt,
    venue: e.venue ?? "",
    category: e.category ?? "",
    coverUrl: e.coverImage?.url ?? "",
    savedAt: new Date(now).toISOString(),
  };
}

/** "Starting soon" for saved events within a day, "How was it?" for those that just ended. */
export function deriveSavedUpdates(saved: SavedEvent[], now = Date.now()): AppUpdate[] {
  const out: AppUpdate[] = [];
  for (const e of saved) {
    const start = ms(e.startsAt);
    if (start === null) continue;
    const end = ms(e.endsAt) ?? start;
    const link = eventLink(e.username, e.slug);
    if (start > now && start <= now + STARTS_SOON_MS) {
      out.push({
        id: `soon:${e.id}`,
        kind: "starts_soon",
        title: "Starting soon",
        body: `${e.title} · ${clock(e.startsAt)}`,
        link,
        at: new Date(start - STARTS_SOON_MS).toISOString(),
        read: false,
      });
    }
    if (end <= now && end > now - REVIEWS_OPEN_MS) {
      out.push({
        id: `reviews:${e.id}`,
        kind: "reviews_open",
        title: "How was it?",
        body: `Rate ${e.title} and add your photos`,
        link,
        at: new Date(end).toISOString(),
        read: false,
      });
    }
  }
  return out;
}

export function newEventUpdate(username: string, e: EventDTO, now = Date.now()): AppUpdate {
  return {
    id: `new:${e.id}`,
    kind: "new_event",
    title: `New from @${username}`,
    body: e.title,
    link: eventLink(username, e.slug),
    at: new Date(now).toISOString(),
    read: false,
  };
}

export function movedUpdate(e: SavedEvent, now = Date.now()): AppUpdate {
  return {
    id: `moved:${e.id}:${e.startsAt}`,
    kind: "moved",
    title: "Time changed",
    body: `${e.title} · Now ${day(e.startsAt)} · ${clock(e.startsAt)}`,
    link: eventLink(e.username, e.slug),
    at: new Date(now).toISOString(),
    read: false,
  };
}

/** Adds [incoming] to [current]: new ids only, read state kept, newest first, at most [limit]. */
export function mergeUpdates(current: AppUpdate[], incoming: AppUpdate[], limit = 60): AppUpdate[] {
  const known = new Set(current.map((u) => u.id));
  const fresh = incoming.filter((u) => !known.has(u.id) && (known.add(u.id), true));
  if (fresh.length === 0) return current;
  return [...current, ...fresh].sort((a, b) => b.at.localeCompare(a.at)).slice(0, limit);
}

export type ForYouReason = "live" | "saved" | "followed";
export interface ForYouItem {
  event: SavedEvent;
  reason: ForYouReason;
}

/** Saved events live or within a week, then unsaved ones from followed hosts; live first, then soonest. */
export function forYouItems(saved: SavedEvent[], following: string[], community: CommunityEventDTO[], now = Date.now()): ForYouItem[] {
  const horizon = now + FOR_YOU_HORIZON_MS;
  const reasonFor = (e: SavedEvent, otherwise: ForYouReason): ForYouReason | null => {
    const start = ms(e.startsAt);
    if (start === null) return null;
    const end = ms(e.endsAt) ?? start;
    if (start <= now && end > now) return "live";
    if (start > now && start <= horizon) return otherwise;
    return null;
  };
  const items: ForYouItem[] = [];
  const savedIds = new Set(saved.map((e) => e.id));
  for (const e of saved) {
    const reason = reasonFor(e, "saved");
    if (reason) items.push({ event: e, reason });
  }
  const followed = new Set(following);
  for (const { event, host } of community) {
    if (!followed.has(host.username) || savedIds.has(event.id)) continue;
    const e = toSaved(event, host.username, now);
    const reason = reasonFor(e, "followed");
    if (reason) items.push({ event: e, reason });
  }
  items.sort((a, b) => Number(b.reason === "live") - Number(a.reason === "live") || (ms(a.event.startsAt) ?? 0) - (ms(b.event.startsAt) ?? 0));
  return items.slice(0, FOR_YOU_LIMIT);
}

export interface ActivityCounts {
  saved: number;
  following: number;
  reviews: number;
  photos: number;
}

export interface Milestone {
  id: string;
  title: string;
  hint: string;
  progress: number;
  goal: number;
  earned: boolean;
}

/**
 * Milestones from things the site really sees. No attendance streaks:
 * nobody can know who went, and a streak would reward pretending.
 */
export function milestonesFor(c: ActivityCounts): Milestone[] {
  const m = (id: string, title: string, hint: string, value: number, goal: number): Milestone => ({
    id,
    title,
    hint,
    progress: Math.min(value, goal),
    goal,
    earned: value >= goal,
  });
  const all = [
    m("first_save", "First save", "Save an event", c.saved, 1),
    m("first_follow", "First follow", "Follow a host", c.following, 1),
    m("first_review", "First review", "Rate an event after it ends", c.reviews, 1),
    m("first_photo", "Shutterbug", "Add a photo to an event", c.photos, 1),
    m("planner", "Planner", "Save 5 events", c.saved, 5),
    m("insider", "Insider", "Follow 5 hosts", c.following, 5),
    m("critic", "Critic", "Leave 5 reviews", c.reviews, 5),
  ];
  return [...all.filter((x) => x.earned), ...all.filter((x) => !x.earned)];
}

/** "just now", "5m ago", "3h ago", "2d ago", "2w ago", or "in 4h" for a moment still ahead. */
export function timeAgo(iso: string, now = Date.now()): string {
  const gap = now - new Date(iso).getTime();
  if (gap < 0) return -gap >= HOUR ? `in ${Math.floor(-gap / HOUR)}h` : "soon";
  if (gap < 60_000) return "just now";
  if (gap < HOUR) return `${Math.floor(gap / 60_000)}m ago`;
  if (gap < DAY) return `${Math.floor(gap / HOUR)}h ago`;
  if (gap < 7 * DAY) return `${Math.floor(gap / DAY)}d ago`;
  return `${Math.floor(gap / (7 * DAY))}w ago`;
}
