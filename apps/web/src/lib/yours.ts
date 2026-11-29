/**
 * What a visitor keeps in this browser: saved events, followed hosts, the
 * Updates inbox and their activity counts. Like the app, nothing here is
 * sent to the server and no account is needed; it lives in localStorage
 * and stays in step across tabs.
 */
import { useSyncExternalStore } from "react";
import type { CommunityEventDTO, EventDTO } from "@event-tree/api-client";
import { BrowserStore } from "./BrowserStore";
import {
  deriveSavedUpdates,
  mergeUpdates,
  movedUpdate,
  newEventUpdate,
  toSaved,
  type AppUpdate,
  type SavedEvent,
} from "./engagement";

export interface Yours {
  saved: SavedEvent[];
  following: string[];
  /** Per followed host, the event ids already known, so only new ones are announced. */
  seen: Record<string, string[]>;
  updates: AppUpdate[];
  reviews: number;
  photos: number;
}

const KEY = "et-yours-v1";
const EMPTY: Yours = { saved: [], following: [], seen: {}, updates: [], reviews: 0, photos: 0 };
const store = new BrowserStore<Yours>(KEY, EMPTY);

/** Fills in anything an older or damaged copy is missing. */
function read(): Yours {
  const raw = store.get() as Partial<Yours> | null;
  if (!raw || typeof raw !== "object") return EMPTY;
  return {
    saved: Array.isArray(raw.saved) ? raw.saved.filter((e) => e && typeof e.id === "string") : [],
    following: Array.isArray(raw.following) ? raw.following.filter((u) => typeof u === "string") : [],
    seen: raw.seen && typeof raw.seen === "object" ? raw.seen : {},
    updates: Array.isArray(raw.updates) ? raw.updates.filter((u) => u && typeof u.id === "string" && typeof u.link === "string") : [],
    reviews: Number(raw.reviews) || 0,
    photos: Number(raw.photos) || 0,
  };
}

let current = typeof window === "undefined" ? EMPTY : read();
const listeners = new Set<() => void>();
const emit = () => listeners.forEach((l) => l());

function write(change: (y: Yours) => Yours) {
  const next = change(current);
  if (next === current) return;
  current = next;
  store.set(next);
  emit();
}

if (typeof window !== "undefined") {
  window.addEventListener("storage", (e) => {
    if (e.key !== KEY) return;
    current = read();
    emit();
  });
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

/** Everything this browser keeps, re-rendering when any of it changes. */
export function useYours(): Yours {
  return useSyncExternalStore(subscribe, () => current, () => EMPTY);
}

export const isSaved = (y: Yours, id: string) => y.saved.some((e) => e.id === id);
export const isFollowing = (y: Yours, username: string) => y.following.includes(username);
export const unreadCount = (y: Yours) => y.updates.filter((u) => !u.read).length;

/** Saves or unsaves [event]; returns whether it is saved now. */
export function toggleSave(event: EventDTO, username: string): boolean {
  const saving = !isSaved(current, event.id);
  write((y) => ({
    ...y,
    saved: saving ? [toSaved(event, username), ...y.saved] : y.saved.filter((e) => e.id !== event.id),
  }));
  return saving;
}

export function forget(id: string) {
  write((y) => ({ ...y, saved: y.saved.filter((e) => e.id !== id) }));
}

/**
 * Follows or unfollows [username]; returns whether they are followed now.
 * [knownIds] are the host's events already on screen, so following never
 * floods the inbox with everything they ever posted.
 */
export function toggleFollow(username: string, knownIds?: string[]): boolean {
  const following = !isFollowing(current, username);
  write((y) => {
    const seen = { ...y.seen };
    if (following && knownIds) seen[username] = knownIds;
    if (!following) delete seen[username];
    return {
      ...y,
      following: following ? [...y.following, username] : y.following.filter((u) => u !== username),
      seen,
    };
  });
  return following;
}

export function markRead(id: string) {
  write((y) => ({ ...y, updates: y.updates.map((u) => (u.id === id ? { ...u, read: true } : u)) }));
}

export function markAllRead() {
  write((y) => (y.updates.some((u) => !u.read) ? { ...y, updates: y.updates.map((u) => ({ ...u, read: true })) } : y));
}

export const countReview = () => write((y) => ({ ...y, reviews: y.reviews + 1 }));
export const countPhoto = () => write((y) => ({ ...y, photos: y.photos + 1 }));

/** Adds "starting soon" and "how was it?" for saved events. Cheap; runs whenever the bell shows. */
export function refreshSavedUpdates(now = Date.now()) {
  write((y) => {
    const updates = mergeUpdates(y.updates, deriveSavedUpdates(y.saved, now));
    return updates === y.updates ? y : { ...y, updates };
  });
}

/**
 * Catches up from the Community feed: announces events followed hosts
 * posted since last time, and notices saved events whose time moved.
 * The web's stand-in for the app's background sync.
 */
export function catchUp(feed: CommunityEventDTO[], now = Date.now()) {
  write((y) => {
    const incoming: AppUpdate[] = [];
    const seen = { ...y.seen };
    let seenChanged = false;
    for (const username of y.following) {
      const ids = feed.filter((x) => x.host.username === username).map((x) => x.event.id);
      const known = seen[username];
      if (known) {
        for (const x of feed) {
          if (x.host.username === username && !known.includes(x.event.id)) incoming.push(newEventUpdate(username, x.event, now));
        }
      }
      const merged = [...new Set([...(known ?? []), ...ids])];
      if (!known || merged.length !== known.length) {
        seen[username] = merged;
        seenChanged = true;
      }
    }
    const byId = new Map(feed.map((x) => [x.event.id, x.event]));
    let savedChanged = false;
    const saved = y.saved.map((e) => {
      const fresh = byId.get(e.id);
      if (!fresh || (fresh.startsAt === e.startsAt && fresh.endsAt === e.endsAt)) return e;
      savedChanged = true;
      const moved = { ...e, startsAt: fresh.startsAt, endsAt: fresh.endsAt, title: fresh.title, venue: fresh.venue ?? e.venue };
      if (fresh.startsAt !== e.startsAt) incoming.push(movedUpdate(moved, now));
      return moved;
    });
    incoming.push(...deriveSavedUpdates(saved, now));
    const updates = mergeUpdates(y.updates, incoming);
    if (!seenChanged && !savedChanged && updates === y.updates) return y;
    return { ...y, seen, saved, updates };
  });
}
