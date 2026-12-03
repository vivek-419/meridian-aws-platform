import type { Metadata } from "next";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: "Meridian | Regulated Retail Platform",
  description: "Compliance-ready order management platform on AWS",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>
        <nav className="nav">
          <strong>MERIDIAN</strong>
          <div className="nav-links">
            <Link href="/">Catalog</Link>
            <Link href="/orders">Orders</Link>
            <Link href="/reports">Reports</Link>
            <Link href="/status">Status</Link>
          </div>
        </nav>
        <main className="container">{children}</main>
      </body>
    </html>
  );
}
