# @ackl/editorial

A small, framework-agnostic CSS design system extracted from [ackl.in](https://ackl.in). It is deliberately restrained: the page recedes so the writing, documentation, and product details do the work.

## Design decisions

| Foundation | Value |
| --- | --- |
| Typeface | Arimo, with a native system-sans fallback |
| Reading measure | 42rem (672px) |
| Spatial rhythm | 1.5rem base unit; 0.375rem, 0.75rem, 1.5rem, 2.25rem, 3rem steps |
| Colour | Semantic near-black/white tokens with automatic dark mode |
| Type | 16px body, 1.5 leading, bold 1em labels and headings |
| Shape | Square by default (`--ed-radius: 0`) |
| Responsiveness | Timelines become two columns from 800px |

The system is scoped under `.editorial`. It will not reset or retheme the rest of an application.

## Use in a static site

Copy `editorial.css` next to the deployed HTML, load it, and add `editorial` to the page wrapper.

```html
<link rel="stylesheet" href="/editorial.css" />

<body class="editorial">
  <main class="editorial__container editorial__stack editorial__stack--loose">
    <section class="editorial__section">
      <h1 class="editorial__heading editorial__heading--display">A quiet page.</h1>
      <p class="editorial__lede">A content-first starting point.</p>
    </section>
  </main>
</body>
```

## Use in Next.js

Install from a registry or as a local workspace dependency, then place this import before ordinary CSS rules in `app/globals.css`.

```css
@import "@ackl/editorial/editorial.css";
@import "tailwindcss";
```

Use the same semantic classes in JSX. Tailwind utilities can safely handle layout or one-off adaptations around them.

## Primitives

- `editorial__container` (`--narrow`, `--wide`) — reading measure
- `editorial__section` — vertical sections
- `editorial__heading` (`--display`, `--section`) — headings
- `editorial__lede` and `editorial__stack` (`--tight`, `--loose`) — text rhythm
- `editorial__timeline`, `editorial__meta`, and `editorial__entry-title` — responsive editorial metadata lists
- `editorial__rule`, `editorial__code`, `editorial__actions`, `editorial__action`, and `editorial__footer` — common page details

## Theming

Override custom properties on an `.editorial` wrapper when a product needs its own restrained variation:

```css
.alex-page {
  --ed-measure: 46rem;
  --ed-radius: 0.375rem;
}
```

Keep `--ed-color-foreground`, `--ed-color-background`, and `--ed-color-link` semantic so dark mode remains coherent.
