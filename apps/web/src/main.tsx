import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { BrowserRouter } from "react-router-dom";
import { App } from "./App";
import { AuthProvider } from "./auth/AuthContext";
import { ToastProvider } from "./components/ui";
import "./lib/posthog";
import "@fontsource-variable/figtree";
import { LibrarySync } from "./lib/yours";
import "./styles/tokens.css";
import "./styles/base.css";
import "./styles/landing.css";
import "./styles/auth.css";
import "./styles/admin.css";
import "./styles/tree.css";
import "./styles/ui.css";
import "./styles/host.css";
import "./styles/shell.css";
import "./styles/event.css";
import "./styles/community.css";
import "./styles/yours.css";

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <BrowserRouter future={{ v7_startTransition: true, v7_relativeSplatPath: true }}>
      <AuthProvider>
        <ToastProvider>
          <LibrarySync />
          <App />
        </ToastProvider>
      </AuthProvider>
    </BrowserRouter>
  </StrictMode>,
);
