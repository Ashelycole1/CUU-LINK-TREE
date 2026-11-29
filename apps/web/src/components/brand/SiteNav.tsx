import type { ReactNode } from "react";
import { Link, NavLink } from "react-router-dom";
import { useAuth } from "../../auth/AuthContext";
import { ThemeToggle } from "../ui";
import { YoursNav } from "../yours/YoursButtons";
import { Logo } from "./Logo";

/**
 * The top bar on Event Tree's own public pages (landing, Community, Saved,
 * Updates): logo, links, Saved and Updates, theme, account. On phones it
 * keeps to one row: the wordmark and extra links go, button labels get
 * shorter, and on the narrowest screens the theme toggle goes too (the
 * site still follows the phone's light or dark setting).
 */
export function SiteNav({ children }: { children?: ReactNode }) {
  const { user } = useAuth();
  return (
    <nav className="site-nav" aria-label="Main">
      <Logo />
      <div className="site-nav-links">
        <NavLink to="/explore">Community</NavLink>
        {children}
      </div>
      <div className="site-nav-actions">
        <YoursNav />
        <span className="site-nav-theme">
          <ThemeToggle />
        </span>
        {user ? (
          <Link className="btn btn-primary" to="/admin">
            <span className="nav-long">Open dashboard</span>
            <span className="nav-short">Dashboard</span>
          </Link>
        ) : (
          <>
            <Link className="btn btn-ghost" to="/login">
              Log in
            </Link>
            <Link className="btn btn-primary" to="/signup">
              <span className="nav-long">Sign up free</span>
              <span className="nav-short">Sign up</span>
            </Link>
          </>
        )}
      </div>
    </nav>
  );
}
