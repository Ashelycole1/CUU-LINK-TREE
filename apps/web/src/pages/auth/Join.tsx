import { useState, type FormEvent } from "react";
import { Link, Navigate, useLocation, useNavigate } from "react-router-dom";
import { ApiError, EMAIL_NOT_VERIFIED } from "@event-tree/api-client";
import { useAuth } from "../../auth/AuthContext";
import { AuthShowcase } from "../../components/auth/AuthShowcase";
import { VerifyEmailForm } from "../../components/auth/VerifyEmailForm";
import { GoogleButton } from "../../components/auth/GoogleButton";
import { Logo } from "../../components/brand/Logo";
import { PasswordField } from "../../components/ui/PasswordField";

/**
 * /app/join: an account for following hosts and saving events, without
 * a page of your own. Name, email and password, then the emailed code,
 * then back to where Save or Follow was pressed. A page can be claimed
 * later from /signup with the same account.
 */
export function Join() {
  const { identity, checking, signUp } = useAuth();
  const navigate = useNavigate();
  const from = (useLocation().state as { from?: string } | null)?.from ?? "/app/saved";
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [verifying, setVerifying] = useState(false);

  const done = () => navigate(from, { replace: true });

  async function submit(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await signUp({ email, password, name: name.trim() });
      done();
    } catch (err) {
      if (err instanceof ApiError && err.code === EMAIL_NOT_VERIFIED) return setVerifying(true);
      setError(err instanceof ApiError ? err.message : "Couldn't create your account.");
    } finally {
      setBusy(false);
    }
  }

  if (checking) return <p className="loading-note" role="status"><span className="spinner" aria-hidden="true" /> Loading…</p>;
  if (identity && !verifying) return <Navigate to={from} replace />;

  return (
    <div className="auth-page">
      <div className="auth-card">
        <Logo />
        {verifying ? (
          <VerifyEmailForm email={email} onVerified={done} onBack={() => setVerifying(false)} />
        ) : (
          <form onSubmit={submit} className="auth-form">
            <h1>Keep your events</h1>
            <p>Save events and follow hosts. Only you can see them, in the app and on the web.</p>
            <GoogleButton returnTo={from} />
            <label>
              Your name
              <input value={name} onChange={(e) => setName(e.target.value)} required maxLength={60} autoComplete="name" autoFocus />
            </label>
            <label>
              Email
              <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoComplete="email" />
            </label>
            <PasswordField label="Password" value={password} onChange={setPassword} autoComplete="new-password" minLength={8} hint="At least 8 characters." />
            {error && <p className="form-error" role="alert">{error}</p>}
            <button className="btn btn-primary btn-block" disabled={busy} aria-busy={busy}>
              {busy && <span className="spinner" aria-hidden="true" />}
              {busy ? "Creating your account…" : "Create account"}
            </button>
          </form>
        )}
        <p className="auth-switch">
          Already have an account?{" "}
          <Link to="/login" state={{ from }}>
            Log in
          </Link>
          . Hosting events? <Link to="/signup">Claim a page</Link>
        </p>
      </div>
      <AuthShowcase caption="Saved events count down on your Saved page, and new events from hosts you follow show up under the bell." />
    </div>
  );
}
