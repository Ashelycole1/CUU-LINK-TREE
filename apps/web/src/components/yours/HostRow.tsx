import type { CSSProperties } from "react";
import { Link } from "react-router-dom";
import type { CommunityEventDTO, CommunityPageDTO } from "@event-tree/api-client";
import { headerTint } from "../../lib/dates";
import { CoverArt } from "../ui";
import { FollowButton } from "./YoursButtons";

/**
 * Every host on Event Tree, each with Follow, so a club someone has not
 * heard of is one tap from their Updates. Following here takes the host's
 * events already in the feed as known, so only later ones count as new.
 */
export function HostRow({ pages, feed }: { pages: CommunityPageDTO[]; feed: CommunityEventDTO[] }) {
  if (pages.length === 0) return null;
  return (
    <section className="cm-group" aria-labelledby="cm-hosts">
      <h2 id="cm-hosts" className="cm-h2">
        Hosts <span>{pages.length}</span>
      </h2>
      <ul className="hr-row" role="list">
        {pages.map((p) => {
          const name = p.displayName || p.username;
          return (
            <li key={p.username} className="hr-host" style={{ "--host-tint": headerTint(p.color || "#444444") } as CSSProperties}>
              <Link to={`/${p.username}`} className="hr-link">
                <CoverArt src={p.avatarUrl || null} name={name} icon="users" size={72} round />
                <b>{name}</b>
                <span>
                  {p.upcoming} upcoming · @{p.username}
                </span>
              </Link>
              <FollowButton
                username={p.username}
                name={name}
                compact
                knownIds={feed.filter((x) => x.host.username === p.username).map((x) => x.event.id)}
              />
            </li>
          );
        })}
      </ul>
    </section>
  );
}
