"use client";

import { useEffect, useState } from "react";

const API_BASE = process.env.NEXT_PUBLIC_API_BASE || "";

export default function StatusPage() {
  const [health, setHealth] = useState<Record<string, string> | null>(null);
  const [version, setVersion] = useState<string>("unknown");

  useEffect(() => {
    fetch(`${API_BASE}/api/health`).then((r) => r.json()).then(setHealth).catch(() => setHealth({ status: "unreachable" }));
    fetch(`${API_BASE}/api/version`).then((r) => r.json()).then((d) => setVersion(d.version || "dev")).catch(() => {});
  }, []);

  return (
    <div>
      <h1>Platform Status</h1>
      <div className="card">
        <p><strong>API Version:</strong> {version}</p>
        <p><strong>Health:</strong> {JSON.stringify(health)}</p>
      </div>
    </div>
  );
}
