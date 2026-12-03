"use client";

import { useEffect, useState } from "react";
import { getToken, startLogin } from "@/lib/auth";

interface Order {
  order_id: string;
  status: string;
  total_cents: number;
}

const API_BASE = process.env.NEXT_PUBLIC_API_BASE || "";

export default function OrdersPage() {
  const [orders, setOrders] = useState<Order[]>([]);
  const [sku, setSku] = useState("MED-KIT-01");
  const [qty, setQty] = useState(1);
  const [msg, setMsg] = useState<string | null>(null);

  const token = getToken();

  const loadOrders = () => {
    if (!token) return;
    fetch(`${API_BASE}/api/orders`, {
      headers: { Authorization: `Bearer ${token}` },
    })
      .then((r) => (r.ok ? r.json() : Promise.reject(`HTTP ${r.status}`)))
      .then((d) => setOrders(d.orders || []))
      .catch((e) => setMsg(String(e)));
  };

  useEffect(() => {
    loadOrders();
  }, []);

  const createOrder = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!token) return;
    const resp = await fetch(`${API_BASE}/api/orders`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        idempotency_key: `web-${Date.now()}`,
        items: [{ sku, qty, unit_price_cents: 4500 }],
      }),
    });
    const data = await resp.json();
    setMsg(`Order ${data.order_id || "error"}: ${resp.status}`);
    loadOrders();
  };

  if (!token) {
    return (
      <div className="card">
        <h2>Orders</h2>
        <p className="muted" style={{ margin: "0.75rem 0" }}>Sign in to place and view orders.</p>
        <button className="btn" onClick={() => startLogin()}>Login with Cognito</button>
      </div>
    );
  }

  return (
    <div>
      <h1>Orders</h1>
      <p className="muted" style={{ marginBottom: "1rem" }}>Served via CloudFront → API Gateway → Lambda → DynamoDB</p>

      <form onSubmit={createOrder} className="card" style={{ display: "flex", gap: "0.75rem", alignItems: "center" }}>
        <input value={sku} onChange={(e) => setSku(e.target.value)} style={{ padding: "0.4rem" }} />
        <input type="number" min={1} value={qty} onChange={(e) => setQty(Number(e.target.value))} style={{ width: 70, padding: "0.4rem" }} />
        <button className="btn" type="submit">Place Order</button>
      </form>

      {msg && <div className="card">{msg}</div>}

      {orders.map((o) => (
        <div key={o.order_id} className="card">
          <strong>{o.order_id}</strong> — <span>{o.status}</span> (${(o.total_cents / 100).toFixed(2)})
        </div>
      ))}
    </div>
  );
}
