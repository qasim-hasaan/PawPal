import { createServer } from 'node:http'
import { readFile } from 'node:fs/promises'
import { extname, resolve, sep } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../public', import.meta.url))
const types = {
  '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.webmanifest': 'application/manifest+json', '.webp': 'image/webp', '.png': 'image/png',
  '.woff2': 'font/woff2', '.svg': 'image/svg+xml', '.avif': 'image/avif', '.json': 'application/json', '.txt': 'text/plain; charset=utf-8',
}
const port = Number(process.env.PORT ?? 4174)

createServer(async (request, response) => {
  if (request.method !== 'GET' && request.method !== 'HEAD') {
    response.writeHead(405, { Allow: 'GET, HEAD' }).end()
    return
  }
  let pathname
  try {
    pathname = decodeURIComponent(new URL(request.url, 'http://localhost').pathname)
  } catch {
    response.writeHead(400).end()
    return
  }
  const path = resolve(root, `.${pathname === '/' ? '/index.html' : pathname}`)
  const contentType = types[extname(path)]
  if (!path.startsWith(root + sep) || !contentType) {
    response.writeHead(404).end()
    return
  }
  try {
    const content = await readFile(path)
    response.writeHead(200, {
      'Content-Type': contentType, 'Content-Length': content.length,
      'Cache-Control': 'no-cache', 'X-Content-Type-Options': 'nosniff',
    }).end(request.method === 'HEAD' ? undefined : content)
  } catch (error) {
    response.writeHead(error.code === 'ENOENT' ? 404 : 500).end()
  }
}).listen(port, 'localhost', () => {
  console.log(`PawPal is running at http://localhost:${port}`)
})
