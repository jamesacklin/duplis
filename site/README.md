# Duplis marketing site

The public marketing, privacy, and support site for the Duplis iPhone camera
app.

## Development

Requires Node.js 22.13 or later.

```bash
npm install
npm run dev
```

Run `npm test` before publishing. The deployment build uses vinext and the
Cloudflare-compatible Sites worker in `worker/index.ts`.

## Design system

The shared `@ackl/editorial` package is vendored under
`vendor/editorial-layout/`. Update those files from the local
`editorial-system` checkout when the shared system changes.

## Routes

- `/` — marketing page
- `/privacy` — App Store privacy-policy URL
- `/support` — App Store support URL
