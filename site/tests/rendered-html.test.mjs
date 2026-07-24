import assert from "node:assert/strict";
import test from "node:test";

async function render(pathname = "/") {
  const workerUrl = new URL("../dist/server/index.js", import.meta.url);
  workerUrl.searchParams.set("test", `${process.pid}-${Date.now()}-${pathname}`);
  const { default: worker } = await import(workerUrl.href);

  return worker.fetch(
    new Request(`http://localhost${pathname}`, {
      headers: { accept: "text/html" },
    }),
    {
      ASSETS: {
        fetch: async () => new Response("Not found", { status: 404 }),
      },
    },
    {
      waitUntil() {},
      passThroughOnException() {},
    },
  );
}

test("server-renders the Duplis marketing page", async () => {
  const response = await render();
  assert.equal(response.status, 200);
  assert.match(response.headers.get("content-type") ?? "", /^text\/html\b/i);

  const html = await response.text();
  assert.match(html, /<title>Duplis — Take the same photo twice<\/title>/i);
  assert.match(html, /Frame-match any photo/);
  assert.match(html, /Alignment help, on device/);
  assert.match(html, /The overlay is only a guide/);
  assert.match(html, /href="\/privacy"/);
  assert.match(html, /href="\/support"/);
  assert.doesNotMatch(html, /codex-preview|react-loading-skeleton/i);
});

test("server-renders privacy and support pages", async () => {
  const [privacy, support] = await Promise.all([
    render("/privacy"),
    render("/support"),
  ]);

  assert.equal(privacy.status, 200);
  assert.match(await privacy.text(), /Privacy policy/);
  assert.equal(support.status, 200);
  assert.match(await support.text(), /How do I choose a reference photo/);
});
