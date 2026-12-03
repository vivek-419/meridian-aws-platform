"use client";

import { useEffect, useState } from "react";
import { getToken, logout, startLogin } from "@/lib/auth";

interface Product {
  sku: string;
  name: string;
  category: string;
  unit_price_cents: number;
}

const API_BASE = process.env.NEXT_PUBLIC_API_BASE || "";

export default function HomePage() {
  const [items, setItems] = useState<Product[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loggedIn, setLoggedIn] = useState(false);

  useEffect(() => {
    setLoggedIn(Boolean(getToken()));
    fetch(`${API_BASE}/api/catalog`)
      .then((r) => (r.ok ? r.json() : Promise.reject(`HTTP ${r.status}`)))
      .then((d) => setItems(d.items || []))
      .catch((e) => setError(String(e)));
  }, []);

  return (
    <div>
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "1.5rem" }}>
        <div>
          <h1>Product Catalog</h1>
          <p className="muted">Served via CloudFront → ALB → ECS Fargate</p>
        </div>
        {loggedIn ? (
          <button className="btn" onClick={logout}>Logout</button>
        ) : (
          <button className="btn" onClick={() => startLogin()}>Login with Cognito</button>
        )}
      </div>

      {error && <div className="card">Could not load catalog: {error}</div>}

      <div className="grid">
        {items.map((p) => (
          <div key={p.sku} className="card">
            <div className="muted">{p.category} · {p.sku}</div>
            <h3>{p.name}</h3>
            <p style={{ marginTop: "0.5rem", fontWeight: 700 }}>
              ${(p.unit_price_cents / 100).toFixed(2)}
            </p>
          </div>
        ))}
      </div>
    </div>
  );
}
