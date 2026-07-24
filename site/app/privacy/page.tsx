import type { Metadata } from "next";
import Link from "next/link";

export const metadata: Metadata = {
  title: "Privacy",
  description: "How Duplis handles photos, camera access, and app data.",
  alternates: {
    canonical: "/privacy",
  },
};

export default function PrivacyPage() {
  return (
    <main className="duplis">
      <article className="editorial__container duplis__section duplis__legal">
        <Link className="duplis__back" href="/">
          ← Duplis
        </Link>
        <h1>Privacy policy</h1>
        <p>Effective July 23, 2026</p>

        <h2>The short version</h2>
        <p>
          Duplis does not collect, transmit, sell, or share personal data. It
          has no accounts, advertising, analytics, or third-party tracking.
        </p>

        <h2>Camera and photo library</h2>
        <p>
          Duplis requests camera access to show the viewfinder and capture
          photos. It requests photo-library access so you can select a reference
          image and save new photos. Those images remain on your device and in
          the photo library you control.
        </p>

        <h2>Alignment processing</h2>
        <p>
          Alignment guidance is computed on your iPhone using Apple system
          frameworks. Reference images and live camera frames are not uploaded
          to a Duplis server.
        </p>

        <h2>Settings</h2>
        <p>
          Duplis stores limited preferences, such as whether onboarding has
          been completed, in Apple&apos;s local UserDefaults storage. These
          preferences are not associated with an account or sent off device.
        </p>

        <h2>Children</h2>
        <p>
          Because Duplis does not collect personal data, it does not knowingly
          collect personal information from children.
        </p>

        <h2>Changes and contact</h2>
        <p>
          If this policy changes, the updated version and effective date will
          appear on this page. Questions can be sent to{" "}
          <a href="mailto:james@ackl.in">james@ackl.in</a>.
        </p>
      </article>
    </main>
  );
}
