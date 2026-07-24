import type { Metadata } from "next";
import Link from "next/link";

export const metadata: Metadata = {
  title: "Support",
  description: "Help with selecting references, alignment, and camera controls in Duplis.",
  alternates: {
    canonical: "/support",
  },
};

export default function SupportPage() {
  return (
    <main className="duplis">
      <article className="editorial__container duplis__section duplis__legal">
        <Link className="duplis__back" href="/">
          ← Duplis
        </Link>
        <h1>Support</h1>
        <p>
          Need help or found a bug? Email{" "}
          <a href="mailto:james@ackl.in?subject=Duplis%20support">
            james@ackl.in
          </a>
          .
        </p>

        <h2>How do I choose a reference photo?</h2>
        <p>
          Tap the photo-library button at the edge of the camera controls, then
          select an image. Duplis centers and crops it to the active camera
          stage.
        </p>

        <h2>How do I change overlay opacity?</h2>
        <p>
          Swipe up or down on the viewfinder while a reference is visible. The
          temporary readout shows the current opacity between 10% and 90%.
        </p>

        <h2>How do I use Alignment mode?</h2>
        <p>
          Select a reference, then turn on the alignment helper from the camera
          controls. Follow the live movement cue until the frames settle into
          place. Strong texture and a reference taken from a similar position
          produce the best result.
        </p>

        <h2>Why is 0.5× unavailable?</h2>
        <p>
          Ultra-wide zoom appears only when the current iPhone and camera
          configuration support it. Pinch on the viewfinder to move smoothly
          through the available zoom range.
        </p>

        <h2>Will the reference be saved in my new photo?</h2>
        <p>
          No. The reference is a viewfinder guide only and never appears in the
          captured image.
        </p>

        <h2>Why does Duplis need photo access?</h2>
        <p>
          Access is used to let you select a reference and save captures. Duplis
          does not upload or analyze your library on a server.
        </p>
      </article>
    </main>
  );
}
