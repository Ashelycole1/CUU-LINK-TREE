import { Link } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";
import { ClaimForm } from "../components/brand/ClaimForm";
import { Logo } from "../components/brand/Logo";
import { SiteNav } from "../components/brand/SiteNav";
import { EventFeed } from "../components/community/EventFeed";
import { useShowcase } from "../lib/useShowcase";
import { CoverArt, Icon, Stars } from "../components/ui";
import { ANDROID_APK_URL, PUBLIC_HOST } from "../lib/config";

/** Photo tiles for the "afterwards" stage: flat colour stand-ins for guest photos. */
const PHOTO_TONES = ["#5b3a8c", "#2f5d50", "#8c4a2f", "#2f4a8c"];

/** Views per event for the dashboard teaser. */
const STATS = [
  { title: "Rooftop Sessions", views: 1284, clicks: 412 },
  { title: "Open Mic Night", views: 836, clicks: 233 },
  { title: "Summer Block Party", views: 591, clicks: 120 },
];

/** The marketing home page: claim a name, see what's on, follow one event from announcement to reviews. */
export function Landing() {
  const { user } = useAuth();
  const { events, real, pages, totals } = useShowcase();
  const next = new Map<string, string>();
  if (real) for (const x of events) if (!next.has(x.host.username)) next.set(x.host.username, x.event.title);
  const maxViews = Math.max(...STATS.map((s) => s.views));

  return (
    <div className="landing lp">
      <a className="skip-link" href="#main">
        Skip to content
      </a>
      <SiteNav>
        <a href="#how">How it works</a>
        <a href="#app">Android app</a>
        {pages.length > 0 && <a href="#examples">Pages</a>}
      </SiteNav>

      <header className="lp-hero" id="main" tabIndex={-1}>
        <div className="lp-hero-copy">
          <h1>
            Every event
            <br />
            you host.
            <br />
            One link.
          </h1>
          <p className="lp-lede">
            Post what's coming up. When an event ends it files itself under Past, with the photos and reviews your guests leave.
          </p>
          <ClaimForm />
          <p className="lp-note">Free, and ready in about a minute.</p>
        </div>

        <figure className="lp-window" aria-label={real ? "Events on Event Tree" : "Example events on Event Tree"}>
          <div className="lp-window-bar" aria-hidden="true">
            <span className="lp-window-dots">
              <i />
              <i />
              <i />
            </span>
            <span className="lp-window-url">{PUBLIC_HOST}/explore</span>
          </div>
          <div className="lp-window-page">
            <EventFeed events={events} />
          </div>
        </figure>
      </header>


      <section id="how" className="lp-section lp-life" aria-labelledby="life-title">
        <div className="lp-section-head">
          <h2 id="life-title">One event, start to finish</h2>
          <p>You add it once. The page keeps it current from the announcement to the last review.</p>
        </div>

        <ol className="lp-stages">
          <li className="lp-stage">
            <h3>
              <span className="lp-stage-n">1</span> You announce it
            </h3>
            <div className="lp-stage-card">
              <div className="lp-event">
                <CoverArt name="Rooftop Sessions" category="Music" size={56} />
                <div>
                  <b>Rooftop Sessions</b>
                  <span>The Terrace</span>
                </div>
              </div>
              <p className="lp-stage-status">Starts in 4 days</p>
              <div className="lp-fake-btns">
                <span className="lp-fake-btn is-primary">
                  <Icon name="ticket" size={16} /> Tickets
                </span>
                <span className="lp-fake-btn">
                  <Icon name="calendar" size={16} /> Add to calendar
                </span>
              </div>
            </div>
            <p>Title, date, a poster and the links people need: tickets, sign-up, slides, livestream.</p>
          </li>

          <li className="lp-stage">
            <h3>
              <span className="lp-stage-n">2</span> Doors open
            </h3>
            <div className="lp-stage-card is-live">
              <div className="lp-event">
                <CoverArt name="Rooftop Sessions" category="Music" size={56} />
                <div>
                  <b>Rooftop Sessions</b>
                  <span>The Terrace</span>
                </div>
              </div>
              <p className="lp-stage-status">
                <span className="live-pip" aria-hidden="true" />
                Happening now
              </p>
              <div className="lp-fake-btns">
                <span className="lp-fake-btn is-primary">
                  <Icon name="live" size={16} /> Watch live
                </span>
                <span className="lp-fake-btn">
                  <Icon name="star" size={16} /> Rate it
                </span>
              </div>
            </div>
            <p>The page marks it live on its own, and guests can start rating it.</p>
          </li>

          <li className="lp-stage">
            <h3>
              <span className="lp-stage-n">3</span> Afterwards
            </h3>
            <div className="lp-stage-card">
              <div className="lp-rating">
                <b>4.8</b>
                <div>
                  <Stars value={4.8} size={16} />
                  <span>37 reviews</span>
                </div>
              </div>
              <blockquote>Packed roof, brilliant set, best night of the summer.</blockquote>
              <div className="lp-photos" aria-hidden="true">
                {PHOTO_TONES.map((c, i) => (
                  <span key={c} style={{ background: c }}>
                    {i === PHOTO_TONES.length - 1 && "+24"}
                  </span>
                ))}
              </div>
            </div>
            <p>It moves to Past with every photo and review. You don't touch a thing.</p>
          </li>
        </ol>
      </section>

      <section className="lp-section lp-split" aria-labelledby="stats-title">
        <div className="lp-split-copy">
          <h2 id="stats-title">See what people open</h2>
          <p>
            Your dashboard counts page views and event clicks each day and ranks your events by interest. No cookies and no
            tracking pixels.
          </p>
          <Link className="btn btn-ghost" to={user ? "/admin/analytics" : "/signup"}>
            {user ? "Open analytics" : "Start your page"}
          </Link>
        </div>
        <div className="lp-stats" aria-hidden="true">
          <div className="lp-stats-head">
            <span>Event</span>
            <span>Views</span>
            <span>Clicks</span>
          </div>
          {STATS.map((s, i) => (
            <div key={s.title} className="lp-stats-row">
              <span className="lp-stats-rank">{i + 1}</span>
              <span className="lp-stats-title">
                {s.title}
                <i style={{ width: `${(s.views / maxViews) * 100}%` }} />
              </span>
              <b>{s.views.toLocaleString()}</b>
              <span>{s.clicks}</span>
            </div>
          ))}
        </div>
      </section>

      <section id="app" className="lp-section lp-split lp-app" aria-labelledby="app-title">
        <div className="lp-split-copy">
          <p className="lp-app-tag">
            <Icon name="smartphone" size={16} /> Android preview
          </p>
          <h2 id="app-title">Try the Android app</h2>
          <p>
            Browse events, save the ones you want and get a reminder before they start. Hosts can run their page from the
            phone too. It's an early test build, so expect rough edges.
          </p>
          <a className="btn btn-primary" href={ANDROID_APK_URL} download>
            <Icon name="download" size={18} /> Download for Android
          </a>
          <p className="lp-note">Android 7 or newer. iPhone isn't ready yet.</p>
        </div>
        <ol className="lp-app-steps">
          <li>
            <span className="lp-stage-n">1</span>
            <div>
              <b>Download on your phone</b>
              <span>Open this page on the Android phone and tap Download. The file is called event-tree.apk.</span>
            </div>
          </li>
          <li>
            <span className="lp-stage-n">2</span>
            <div>
              <b>Allow the install</b>
              <span>
                Open the file. If Android asks, let your browser install unknown apps. It's a test build, so it doesn't come
                from the Play Store.
              </span>
            </div>
          </li>
          <li>
            <span className="lp-stage-n">3</span>
            <div>
              <b>Open Event Tree</b>
              <span>Log in with the same account you use here. Your page and events are already there.</span>
            </div>
          </li>
          <li className="lp-app-update">
            <Icon name="alert" size={18} />
            <span>Updating from an older test build? Uninstall it first, or Android may say "App not installed".</span>
          </li>
        </ol>
      </section>

      {pages.length > 0 && (
        <section id="examples" className="lp-section" aria-labelledby="examples-title">
          <div className="lp-section-head">
            <h2 id="examples-title">Pages already running</h2>
            {totals && (
              <p className="lp-totals">
                <b>{totals.pages}</b> page{totals.pages === 1 ? "" : "s"} · <b>{totals.events}</b> event{totals.events === 1 ? "" : "s"} posted
              </p>
            )}
          </div>
          <ul className="lp-pages" role="list">
            {pages.map((p) => (
              <li key={p.username}>
                <Link to={`/${p.username}`} className="lp-page">
                  <CoverArt src={p.avatarUrl || null} name={p.displayName} icon="users" size={64} round />
                  <span className="lp-page-text">
                    <b>{p.displayName}</b>
                    <span>
                      {next.get(p.username)
                        ? `Next: ${next.get(p.username)}`
                        : p.upcoming + p.past === 0
                          ? "No events yet"
                          : `${p.past} past event${p.past === 1 ? "" : "s"}`}
                    </span>
                  </span>
                  {p.upcoming > 0 && <span className="lp-page-count">{p.upcoming} up next</span>}
                </Link>
              </li>
            ))}
          </ul>
        </section>
      )}

      <section className="lp-final" aria-labelledby="final-title">
        <h2 id="final-title">Your next event needs a link.</h2>
        <ClaimForm size="small" />
      </section>

      <footer className="site-footer">
        <Logo inverted />
        <p>Event Tree is a link-in-bio page for people who host events.</p>
      </footer>
    </div>
  );
}
