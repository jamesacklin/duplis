import Image from "next/image";
import Link from "next/link";

export default function Home() {
  return (
    <main className="duplis">
      <div className="editorial__container">
        <header className="duplis__header">
          <Image
            className="duplis__icon"
            src="/duplis-icon.png"
            alt="Duplis app icon"
            width={72}
            height={72}
            priority
          />
          <h1>Duplis</h1>
          <p className="duplis__sub">
            Take the same photo twice. Overlay a previous photo on the live
            camera, then line up the new frame by eye or with an on-device
            alignment helper.
          </p>
        </header>

        <hr className="editorial__rule" />

        <section className="duplis__section" aria-labelledby="frame-match">
          <h2 id="frame-match">Frame-match any photo</h2>
          <p>
            Choose a reference from your photo library and Duplis places it
            directly over the viewfinder. Swipe up or down to move from a faint
            10% guide to a strong 90% overlay. The reference stays visible
            between shots, so repeated photos stay consistent.
          </p>
        </section>

        <hr className="editorial__rule" />

        <section className="duplis__section" aria-labelledby="alignment">
          <h2 id="alignment">Alignment help, on device</h2>
          <p>
            Switch on Alignment mode for live guidance that compares the
            reference with the current frame. Duplis points out the direction
            to move and helps settle the camera when the composition matches.
            The analysis uses Apple frameworks on your iPhone; your photos are
            not uploaded for processing.
          </p>
        </section>

        <hr className="editorial__rule" />

        <section className="duplis__section" aria-labelledby="camera">
          <h2 id="camera">A camera, not a compositing tool</h2>
          <p>
            Pinch to zoom, tap to focus and expose, switch cameras, set a timer,
            choose an aspect ratio, and use flash when the device supports it.
            The overlay is only a guide: it never appears in the finished
            photo.
          </p>
        </section>

        <hr className="editorial__rule" />

        <section className="duplis__section" aria-labelledby="uses">
          <h2 id="uses">Made for repeatable frames</h2>
          <p>
            Recreate a family photo years later. Track a renovation from the
            same angle. Build a consistent product catalog. Match continuity
            between takes. Document a garden, a job site, a collection, or
            anything else that changes over time.
          </p>
        </section>

        <hr className="editorial__rule" />

        <section className="duplis__section" aria-labelledby="availability">
          <h2 id="availability">Get Duplis</h2>
          <p>
            Duplis is built for iPhone and requires iOS 17 or later. The first
            public release is coming soon to the App Store.
          </p>
        </section>

        <hr className="editorial__rule" />

        <div className="duplis__qa">
          <p className="duplis__question">Does the overlay appear in my photo?</p>
          <p>No. Duplis captures the clean camera image and keeps the reference
            only in the viewfinder.</p>
        </div>
        <div className="duplis__qa">
          <p className="duplis__question">What happens to my photos?</p>
          <p>
            Camera and photo-library access stay on your device. Duplis has no
            account system, advertising, tracking, or analytics, and does not
            sell or share personal data.
          </p>
        </div>
        <div className="duplis__qa">
          <p className="duplis__question">Can I use different aspect ratios?</p>
          <p>
            Yes. The reference is centered and cropped to match the active
            camera stage, including 1:1, 4:3, and 16:9 compositions.
          </p>
        </div>

        <footer className="editorial__footer duplis__footer">
          <Link href="/privacy">Privacy</Link>
          <span aria-hidden="true">·</span>
          <Link href="/support">Support</Link>
          <span aria-hidden="true">·</span>
          <span>Made for iPhone.</span>
        </footer>
      </div>
    </main>
  );
}
