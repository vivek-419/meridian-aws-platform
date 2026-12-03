"use client";

import { useEffect, useState } from "react";
import { getToken, startLogin } from "@/lib/auth";

interface Summary {
  sku: string;
  total_qty: number;
  total_revenue_cents: number;
}

const API_BASE = process.env.NEXT_PUBLIC_API_BASE || "";

export default function ReportsPage() {
  const [rows, setRows] = useState<Summary[]>([]);
  const [error, setError] = useState<string | null>(null);
  const token = getToken();

  useEffect(() => {
    if (!token) return;
    fetch(`${API_BASE}/api/reports/sales`, {
      headers: { Authorization: `Bearer ${token}` },
    })
      .then((r) => (r.ok ? r.json() : Promise.reject(`HTTP ${r.status}`)))
      .then((d) => setRows(d.summaries || []))
      .catch((e) => setError(String(e)));
  }, [token]);

  if (!token) {
    return (
      <div className="card">
        <h2>Sales Reports</h2>
        <p className="muted" style={{ margin: "0.75rem 0" }}>Sign in to view aggregated sales reports.</p>
        <button className="btn" onClick={() => startLogin()}>Login with Cognito</button>
      </div>
    );
  }

  return (
    <div>
      <h1>Sales Reports</h1>
      <p className="muted" style={{ marginBottom: "1rem" }}>Served via ECS Fargate + RDS Postgres</p>
      {error && <div className="card">Error: {error}</div>}
      {rows.map((r) => (
        <div key={r.sku} className="card">
          <strong>{r.sku}</strong>: {r.total_qty} units · ${(r.total_revenue_cents / 100).toFixed(2)}
        </div>
      ))}
    </div>
  );
}
