// 내 컴퓨터에서 바로 실행해 보는 용도의 작은 서버예요 (npm start).
// 실제 배포는 Vercel이 public/ 폴더와 api/ 폴더를 그대로 사용해요.
import http from "node:http";
import { readFile } from "node:fs/promises";
import { extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL(".", import.meta.url));
// .env 파일이 있으면 읽어요 (Node 20.12+)
try { process.loadEnvFile(join(root, ".env")); } catch {}

const routes = {
  health: (await import("./api/health.js")).default,
  angles: (await import("./api/angles.js")).default,
  script: (await import("./api/script.js")).default,
  image: (await import("./api/image.js")).default,
  voice: (await import("./api/voice.js")).default,
};
const types = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".css": "text/css", ".png": "image/png", ".svg": "image/svg+xml" };

function wrap(res) {
  res.status = (code) => { res.statusCode = code; return res; };
  res.json = (obj) => { res.setHeader("content-type", "application/json; charset=utf-8"); res.end(JSON.stringify(obj)); };
  return res;
}

http.createServer(async (req, res) => {
  wrap(res);
  const url = new URL(req.url, "http://localhost");
  const api = url.pathname.match(/^\/api\/([a-z]+)$/);
  if (api) {
    const fn = routes[api[1]];
    if (!fn) return res.status(404).json({ error: "없는 주소예요." });
    let raw = "";
    for await (const chunk of req) raw += chunk;
    try { req.body = raw ? JSON.parse(raw) : {}; } catch { return res.status(400).json({ error: "요청 형식이 잘못됐어요." }); }
    return fn(req, res);
  }
  const path = normalize(url.pathname === "/" ? "/index.html" : url.pathname).replace(/^(\.\.[/\\])+/, "");
  try {
    const file = await readFile(join(root, "public", path));
    res.setHeader("content-type", types[extname(path)] || "application/octet-stream");
    res.end(file);
  } catch {
    res.statusCode = 404; res.end("Not found");
  }
}).listen(process.env.PORT || 3000, () => console.log(`숏폼 메이커: http://localhost:${process.env.PORT || 3000}`));
