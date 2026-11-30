import { useEffect, useState, type FormEvent } from "react";
import { Link, useLocation, useNavigate } from "react-router-dom";
import { ApiError, type MeDTO } from "@event-tree/api-client";
import { useAuth } from "../../auth/AuthContext";
import { AuthShowcase } from "../../components/auth/AuthShowcase";
import { Logo } from "../../components/brand/Logo";
import { PasswordField } from "../../components/ui/PasswordField";

const RESEND_WAIT = 30;

/**
 * /forgot: a new password from an emailed code. Step one asks for the
 * email; step two takes the 6-digit code and the new password together,
 * then signs the person in with it. The server answers the same for an
 * address with no account, so this never says who is signed up.
 */
export function Forgot() {
  const { sendResetCode, resetPassword } = useAuth();
  const navigate = useNavigate();
  const state = useLocation().state as { from?: string; email?: string } | null;
  const from = state?.from ?? "/admin";
  const [email, setEmail] = useState(state?.email ?? "");
  const [sent, setSent] = useState(false);
  const [code, setCode] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [wait, setWait] = useState(0);

  useEffect(() => {
    if (wait <= 0) return;
    const timer = window.setTimeout(() => setWait((w) => w - 1), 1000);
    return () => window.clearTimeout(timer);
  }, [wait]);

  const strong = password.length >= 8 && /[A-Za-z]/.test(password) && /[^A-Za-z]/.test(password);

  async function send(e?: FormEvent) {
    e?.preventDefault();
    setBusy(true);
    setError("");
    try {
      await sendResetCode(email.trim());
      setSent(true);
      setCode("");
      setWait(RESEND_WAIT);
    } catch (err) {
      setError(err instanceof ApiError ? err.message : "Couldn't send a code.");
    } finally {
      setBusy(false);
    }
  }

  async function reset(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      const me: MeDTO = await resetPassword({ email: email.trim(), otp: code, password });
      const visitor = !from.startsWith("/admin");
      navigate(me.user || visitor ? from : "/signup", { replace: true });
    } catch (err) {
      setError(err instanceof ApiError ? err.message : "Couldn't set a new password.");
      if (err instanceof ApiError && err.code.includes("OTP")) setCode("");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="auth-page">
      <div className="auth-card">
        <Logo />
        {!sent ? (
          <form onSubmit={send} className="auth-form">
            <h1>Forgot your password?</h1>
            <p>Enter the email you log in with and we'll send a 6-digit code to set a new one.</p>
            <label>
              Email
              <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoComplete="email" autoFocus />
            </label>
            {error && <p className="form-error" role="alert">{error}</p>}
            <button className="btn btn-primary btn-block" disabled={busy} aria-busy={busy}>
              {busy && <span className="spinner" aria-hidden="true" />}
              {busy ? "Sending…" : "Send code"}
            </button>
          </form>
        ) : (
          <form onSubmit={reset} className="auth-form">
            <h1>Set a new password</h1>
            <p>
              If <b>{email.trim()}</b> has an account, a code is on its way. It lasts 15 minutes.
            </p>
            <label>
              Code
              <input
                value={code}
                onChange={(e) => setCode(e.target.value.replace(/\D/g, "").slice(0, 6))}
                inputMode="numeric"
                autoComplete="one-time-code"
                maxLength={6}
                className="code-input"
                required
                autoFocus
              />
            </label>
            <PasswordField
              label="New password"
              value={password}
              onChange={setPassword}
              autoComplete="new-password"
              minLength={8}
              hint="At least 8 characters, with a letter and a number or symbol."
            />
            {error && <p className="form-error" role="alert">{error}</p>}
            <button className="btn btn-primary btn-block" disabled={busy || code.length !== 6 || !strong} aria-busy={busy}>
              {busy && <span className="spinner" aria-hidden="true" />}
              {busy ? "Saving…" : "Set new password"}
            </button>
            <p className="auth-switch">
              No email? Check spam, or{" "}
              <button type="button" className="text-btn" disabled={wait > 0 || busy} onClick={() => void send()}>
                {wait > 0 ? `send a new code in ${wait}s` : "send a new code"}
              </button>
              .{" "}
              <button type="button" className="text-btn" onClick={() => { setSent(false); setError(""); }}>
                Use a different email
              </button>
            </p>
          </form>
        )}
        <p className="auth-switch">
          Remembered it? <Link to="/login" state={{ from }}>Log in</Link>
        </p>
      </div>
      <AuthShowcase caption="One code by email and you're back in. Your saved events, follows and page are where you left them." />
    </div>
  );
}
