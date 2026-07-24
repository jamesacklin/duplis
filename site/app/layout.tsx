import type { Metadata } from "next";
import "./globals.css";

const siteUrl = "https://duplis.ackl.in";

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl),
  title: {
    default: "Duplis — Take the same photo twice",
    template: "%s — Duplis",
  },
  description:
    "Overlay a previous photo on your iPhone camera and line up a nearly identical frame with adjustable opacity and on-device alignment help.",
  applicationName: "Duplis",
  alternates: {
    canonical: "/",
  },
  icons: {
    icon: "/duplis-icon.png",
    apple: "/duplis-icon.png",
  },
  openGraph: {
    type: "website",
    url: siteUrl,
    siteName: "Duplis",
    title: "Duplis — Take the same photo twice",
    description:
      "Overlay a previous photo on your live camera and recreate the frame.",
    images: [
      {
        url: "/og.png",
        width: 1200,
        height: 630,
        alt: "Duplis — Take the same photo twice.",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "Duplis — Take the same photo twice",
    description:
      "Overlay a previous photo on your live camera and recreate the frame.",
    images: ["/og.png"],
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en">
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="" />
        <link
          href="https://fonts.googleapis.com/css2?family=Arimo:wght@400;700&display=swap"
          rel="stylesheet"
        />
      </head>
      <body className="editorial">{children}</body>
    </html>
  );
}
