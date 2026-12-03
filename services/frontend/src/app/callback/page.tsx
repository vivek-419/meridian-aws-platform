"use client";

import { useEffect, useState } from "react";
import { completeLogin } from "@/lib/auth";

export default function CallbackPage() {
  const [status, setStatus] = useState("Completing login...");

  useEffect(() => {
    const code = new URLSearchParams(window.location.search).get("code");
    if (!code) {
      setStatus("Missing authorization code.");
      return;
    }
    completeLogin(code)
      .then(() => {
        window.location.href = "/";
      })
      .catch((e) => setStatus(`Login failed: ${e}`));
  }, []);

  return <div className="card">{status}</div>;
}
