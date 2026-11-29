import { NotFoundError, ValidationError } from "../shared/errors";
import type { Clock } from "../shared/ports";
import type { LibraryDTO, LibraryImportInput, SavedEventDTO } from "../dto";
import type { EventRepository } from "../events/EventRepository";
import type { ProfileRepository } from "../profile/Profile";
import { Username } from "../users/Username";

/** What is stored per person: ids and handles only, filled in when read. */
export interface LibraryRecord {
  /** The Neon Auth identity id. A library needs a sign-in, not a page. */
  ownerId: string;
  saved: { eventId: string; savedAt: string }[];
  following: { username: string; followedAt: string }[];
}

export interface LibraryRepository {
  findByOwner(ownerId: string): Promise<LibraryRecord | null>;
  save(record: LibraryRecord): Promise<void>;
}

/** Enough for anyone's real use, small enough that one read stays cheap. */
export const LIBRARY_LIMIT = 500;

/**
 * A signed-in person's saved events and followed hosts.
 *
 * Private by construction: every method takes the caller's own identity
 * id (resolved from their token by the controller) and there is no way
 * to read anyone else's. Events are looked up fresh on every read, so a
 * moved event shows its new time and a deleted or hidden one drops out.
 */
export class LibraryService {
  constructor(
    private readonly libraries: LibraryRepository,
    private readonly events: EventRepository,
    private readonly profiles: ProfileRepository,
    private readonly clock: Clock,
  ) {}

  async get(ownerId: string): Promise<LibraryDTO> {
    return this.resolve(await this.load(ownerId));
  }

  async save(ownerId: string, eventId: string): Promise<LibraryDTO> {
    const record = await this.load(ownerId);
    if (!record.saved.some((s) => s.eventId === eventId)) {
      const event = await this.events.findById(eventId);
      if (!event || event.hidden) throw new NotFoundError("Event", eventId);
      this.checkRoom(record.saved.length);
      record.saved.unshift({ eventId, savedAt: this.clock.now().toISOString() });
      await this.libraries.save(record);
    }
    return this.resolve(record);
  }

  async unsave(ownerId: string, eventId: string): Promise<LibraryDTO> {
    const record = await this.load(ownerId);
    record.saved = record.saved.filter((s) => s.eventId !== eventId);
    await this.libraries.save(record);
    return this.resolve(record);
  }

  async follow(ownerId: string, raw: string): Promise<LibraryDTO> {
    const username = Username.of(raw).value;
    const record = await this.load(ownerId);
    if (!record.following.some((f) => f.username === username)) {
      if (!(await this.profiles.findByUsername(username))) throw new NotFoundError("Page", username);
      this.checkRoom(record.following.length);
      record.following.push({ username, followedAt: this.clock.now().toISOString() });
      await this.libraries.save(record);
    }
    return this.resolve(record);
  }

  async unfollow(ownerId: string, raw: string): Promise<LibraryDTO> {
    const username = String(raw ?? "").trim().toLowerCase().replace(/^@/, "");
    const record = await this.load(ownerId);
    record.following = record.following.filter((f) => f.username !== username);
    await this.libraries.save(record);
    return this.resolve(record);
  }

  /**
   * Adds what a phone or browser saved before signing in. Unknown, hidden
   * or duplicate entries are skipped quietly: the device's list may be old.
   */
  async import(ownerId: string, input: LibraryImportInput): Promise<LibraryDTO> {
    const record = await this.load(ownerId);
    const now = this.clock.now().toISOString();
    const eventIds = Array.isArray(input?.saved) ? input.saved.map(String).slice(0, LIBRARY_LIMIT) : [];
    for (const eventId of eventIds) {
      if (record.saved.length >= LIBRARY_LIMIT || record.saved.some((s) => s.eventId === eventId)) continue;
      const event = await this.events.findById(eventId);
      if (event && !event.hidden) record.saved.push({ eventId, savedAt: now });
    }
    const usernames = Array.isArray(input?.following) ? input.following.map(String).slice(0, LIBRARY_LIMIT) : [];
    for (const raw of usernames) {
      const username = raw.trim().toLowerCase().replace(/^@/, "");
      if (record.following.length >= LIBRARY_LIMIT || record.following.some((f) => f.username === username)) continue;
      if (await this.profiles.findByUsername(username)) record.following.push({ username, followedAt: now });
    }
    await this.libraries.save(record);
    return this.resolve(record);
  }

  private async load(ownerId: string): Promise<LibraryRecord> {
    const found = await this.libraries.findByOwner(ownerId);
    return found ? { ownerId, saved: [...found.saved], following: [...found.following] } : { ownerId, saved: [], following: [] };
  }

  private checkRoom(count: number) {
    if (count >= LIBRARY_LIMIT) throw new ValidationError(`You can keep up to ${LIBRARY_LIMIT}. Remove some first.`);
  }

  private async resolve(record: LibraryRecord): Promise<LibraryDTO> {
    const usernames = new Map<string, string | null>();
    const usernameOf = async (ownerId: string) => {
      if (!usernames.has(ownerId)) usernames.set(ownerId, (await this.profiles.findByOwner(ownerId))?.username ?? null);
      return usernames.get(ownerId) ?? null;
    };
    const saved: SavedEventDTO[] = [];
    for (const { eventId, savedAt } of record.saved) {
      const event = await this.events.findById(eventId);
      if (!event || event.hidden) continue;
      const username = await usernameOf(event.ownerId);
      if (!username) continue;
      const r = event.toRecord();
      saved.push({
        id: r.id,
        username,
        slug: r.slug,
        title: r.title,
        startsAt: r.startsAt,
        endsAt: r.endsAt,
        venue: r.venue,
        category: r.category,
        coverUrl: r.coverImage?.url ?? "",
        savedAt,
      });
    }
    return { saved, following: record.following.map((f) => f.username) };
  }
}
