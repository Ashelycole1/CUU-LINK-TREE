/**
 * Your saved events, followed hosts, Updates inbox and activity.
 *
 * Saves and follows belong to your account: they live on the server
 * (`/library`), only you can read them, and they are the same in the app
 * and on the website. Signed out, there is nothing here and Save/Follow
 * ask you to log in.
 *
 * The inbox and the review/photo tallies are worked out in this browser,
 * kept under your account's id so someone else signing in on the same
 * computer never sees them, and cleared from view when you log out.
 */
import { useEffect, useSyncExternalStore } from "react";
import type { CommunityEventDTO, EventDTO, LibraryDTO } from "@event-tree/api-client";
import { useAuth } from "../auth/AuthContext";
import { api } from "./api";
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
  /** Whether someone is signed in; without that there is no library. */
  signedIn: boolean;
  /** True until the first copy of the library has arrived. */
  loading: boolean;
  saved: SavedEvent[];
  following: string[];
  /** Per followed host, the event ids already known, so only new ones are announced. */
  seen: Record<string, string[]>;
  updates: AppUpdate[];
  reviews: number;
  photos: number;
}

/** What this browser keeps per account, besides the server's copy. */
type Local = Pick<Yours, "saved" | "following" | "seen" | "updates" | "reviews" | "photos">;

const SIGNED_OUT: Yours = { signedIn: false, loading: false, saved: [], following: [], seen: {}, updates: [], reviews: 0, photos: 0 };
/** Before accounts: one shared copy per browser. Moved into the account at first sign-in. */
const LEGACY_KEY = "et-yours-v1";
const keyFor = (ownerId: string) => `et-yours-v2:${ownerId}`;

let owner: string | null = null;
let current: Yours = SIGNED_OUT;
const listeners = new Set<() => void>();
const emit = () => listeners.forEach((l) => l());

function readLocal(ownerId: string): Local {
  const raw = new BrowserStore<Partial<Local> | null>(keyFor(ownerId), null).get();
  const r = raw && typeof raw === "object" ? raw : {};
  return {
    saved: Array.isArray(r.saved) ? r.saved.filter((e) => e && typeof e.id === "string") : [],
    following: Array.isArray(r.following) ? r.following.filter((u) => typeof u === "string") : [],
    seen: r.seen && typeof r.seen === "object" ? r.seen : {},
    updates: Array.isArray(r.updates) ? r.updates.filter((u) => u && typeof u.id === "string" && typeof u.link === "string") : [],
    reviews: Number(r.reviews) || 0,
    photos: Number(r.photos) || 0,
  };
}

function write(change: (y: Yours) => Yours) {
  const next = change(current);
  if (next === current) return;
  current = next;
  if (owner && next.signedIn) {
    const { saved, following, seen, updates, reviews, photos } = next;
    new BrowserStore<Local>(keyFor(owner), { saved, following, seen, updates, reviews, photos }).set({ saved, following, seen, updates, reviews, photos });
  }
  emit();
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

/** Everything above, re-rendering when any of it changes. */
export function useYours(): Yours {
  return useSyncExternalStore(subscribe, () => current, () => SIGNED_OUT);
}

/**
 * Takes the server's copy of saves and follows, keeping the browser-side
 * extras. The server fills saved events in from the live event, so one
 * whose start differs from the copy this browser last had has moved.
 */
function applyLibrary(library: LibraryDTO, now = Date.now()) {
  write((y) => {
    const before = new Map(y.saved.map((e) => [e.id, e.startsAt]));
    const moved = library.saved.filter((e) => before.has(e.id) && before.get(e.id) !== e.startsAt).map((e) => movedUpdate(e, now));
    return { ...y, loading: false, saved: library.saved, following: library.following, updates: mergeUpdates(y.updates, moved) };
  });
}

/** Fetches the account's library again, e.g. when Saved or Updates opens. */
export async function reloadLibrary() {
  const ownerId = owner;
  if (!ownerId) return;
  try {
    const library = await api.getLibrary();
    if (owner === ownerId) applyLibrary(library);
  } catch {
    /* offline: keep the last copy */
  }
}

/**
 * Follows the signed-in account: loads its library, moves anything this
 * browser saved before accounts into it, and empties everything on log-out.
 */
async function connect(ownerId: string | null) {
  if (ownerId === owner) return;
  owner = ownerId;
  if (!ownerId) {
    current = SIGNED_OUT;
    emit();
    return;
  }
  // Show the last copy straight away; the server's answer replaces it.
  current = { ...SIGNED_OUT, ...readLocal(ownerId), signedIn: true, loading: true };
  emit();
  try {
    const legacy = new BrowserStore<{ saved?: { id?: string }[]; following?: string[] } | null>(LEGACY_KEY, null).get();
    const legacySaved = (legacy?.saved ?? []).map((e) => e?.id).filter((id): id is string => typeof id === "string");
    const legacyFollowing = (legacy?.following ?? []).filter((u) => typeof u === "string");
    let library: LibraryDTO;
    if (legacySaved.length || legacyFollowing.length) {
      library = await api.importLibrary({ saved: legacySaved, following: legacyFollowing });
    } else {
      library = await api.getLibrary();
    }
    if (legacy) new BrowserStore(LEGACY_KEY, null).clear();
    if (owner !== ownerId) return;
    applyLibrary(library);
    refreshSavedUpdates();
  } catch {
    if (owner === ownerId) write((y) => ({ ...y, loading: false }));
  }
}

/** Keeps the library in step with who is signed in. Mounted once, near the root. */
export function LibrarySync() {
  const { identity, checking } = useAuth();
  const id = identity?.id ?? null;
  useEffect(() => {
    if (!checking) void connect(id);
  }, [id, checking]);
  return null;
}

export const isSaved = (y: Yours, id: string) => y.saved.some((e) => e.id === id);
export const isFollowing = (y: Yours, username: string) => y.following.includes(username);
export const unreadCount = (y: Yours) => y.updates.filter((u) => !u.read).length;

/** Thrown by Save and Follow when nobody is signed in. */
export class SignInRequired extends Error {
  constructor() {
    super("Log in to keep this.");
  }
}

/**
 * Runs [change] on screen at once, then on the server; the server's answer
 * wins, and a failure puts things back as they were.
 */
async function optimistic(change: (y: Yours) => Yours, call: () => Promise<LibraryDTO>) {
  if (!current.signedIn) throw new SignInRequired();
  const before = current;
  write(change);
  try {
    applyLibrary(await call());
  } catch (error) {
    write((y) => ({ ...y, saved: before.saved, following: before.following }));
    throw error;
  }
}

/** Saves or unsaves [event]; resolves to whether it is saved now. */
export async function toggleSave(event: EventDTO, username: string): Promise<boolean> {
  const saving = !isSaved(current, event.id);
  await optimistic(
    (y) => ({ ...y, saved: saving ? [toSaved(event, username), ...y.saved] : y.saved.filter((e) => e.id !== event.id) }),
    () => (saving ? api.saveEvent(event.id) : api.unsaveEvent(event.id)),
  );
  return saving;
}

export function forget(id: string): Promise<void> {
  return optimistic(
    (y) => ({ ...y, saved: y.saved.filter((e) => e.id !== id) }),
    () => api.unsaveEvent(id),
  );
}

/**
 * Follows or unfollows [username]; resolves to whether they are followed
 * now. [knownIds] are the host's events already on screen, so following
 * never floods the inbox with everything they ever posted.
 */
export async function toggleFollow(username: string, knownIds?: string[]): Promise<boolean> {
  const following = !isFollowing(current, username);
  await optimistic(
    (y) => {
      const seen = { ...y.seen };
      if (following && knownIds) seen[username] = knownIds;
      if (!following) delete seen[username];
      return { ...y, seen, following: following ? [...y.following, username] : y.following.filter((u) => u !== username) };
    },
    () => (following ? api.followHost(username) : api.unfollowHost(username)),
  );
  return following;
}

export function markRead(id: string) {
  write((y) => ({ ...y, updates: y.updates.map((u) => (u.id === id ? { ...u, read: true } : u)) }));
}

export function markAllRead() {
  write((y) => (y.updates.some((u) => !u.read) ? { ...y, updates: y.updates.map((u) => ({ ...u, read: true })) } : y));
}

export const countReview = () => write((y) => (y.signedIn ? { ...y, reviews: y.reviews + 1 } : y));
export const countPhoto = () => write((y) => (y.signedIn ? { ...y, photos: y.photos + 1 } : y));

/** Adds "starting soon" and "how was it?" for saved events. */
export function refreshSavedUpdates(now = Date.now()) {
  write((y) => {
    if (!y.signedIn) return y;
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
    if (!y.signedIn || y.loading) return y;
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
    incoming.push(...deriveSavedUpdates(y.saved, now));
    const updates = mergeUpdates(y.updates, incoming);
    if (!seenChanged && updates === y.updates) return y;
    return { ...y, seen, updates };
  });
}
