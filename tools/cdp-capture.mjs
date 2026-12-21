// Connect to an Electron window's Chrome DevTools Protocol endpoint, print what the page shows,
// and optionally save a PNG screenshot. Only loopback is used.
// Usage: node cdp-capture.mjs <port> [screenshot.png]
import { writeFile } from 'node:fs/promises'

const port = Number(process.argv[2] ?? 9333)
const screenshot = process.argv[3]
const listUrl = `http://127.0.0.1:${port}/json/list`
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms))

let targets
const deadline = Date.now() + 120_000
while (Date.now() < deadline) {
  try {
    const response = await fetch(listUrl)
    if (response.ok) {
      targets = await response.json()
      if (targets.some(target => target.type === 'page')) break
    }
  } catch (error) {
    // The debugging endpoint comes up with the first BrowserWindow; retry until the deadline.
  }
  await sleep(1000)
}
if (!targets) {
  console.error(`CDP endpoint ${listUrl} did not become ready`)
  process.exit(2)
}
console.log('CDP targets:')
for (const target of targets) {
  console.log(JSON.stringify({ type: target.type, title: target.title, url: target.url, id: target.id }))
}
const page = targets.find(target => target.type === 'page' && target.url.startsWith('dsh-app://'))
  ?? targets.find(target => target.type === 'page')
if (!page) {
  console.error('No page target found')
  process.exit(3)
}

const socket = new WebSocket(page.webSocketDebuggerUrl)
await new Promise((resolve, reject) => {
  socket.addEventListener('open', resolve, { once: true })
  socket.addEventListener('error', () => reject(new Error('CDP WebSocket failed to open')), { once: true })
})
let nextId = 1
const pending = new Map()
socket.addEventListener('message', event => {
  const message = JSON.parse(event.data)
  if (message.id && pending.has(message.id)) {
    const entry = pending.get(message.id)
    pending.delete(message.id)
    if (message.error) entry.reject(new Error(JSON.stringify(message.error)))
    else entry.resolve(message.result)
  }
})
function send(method, params = {}) {
  const id = nextId++
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject })
    socket.send(JSON.stringify({ id, method, params }))
  })
}

let pageState
for (let attempt = 0; attempt < 120; attempt++) {
  const evaluated = await send('Runtime.evaluate', {
    expression: `JSON.stringify({ title: document.title, href: location.href, readyState: document.readyState, text: document.body ? document.body.innerText.slice(0, 1000) : '' })`,
    returnByValue: true,
  })
  pageState = JSON.parse(evaluated.result.value)
  if (attempt % 5 === 0) console.log(`waiting (${attempt}s)`, JSON.stringify({ title: pageState.title, text: pageState.text.slice(0, 120) }))
  // The shell first paints a loading screen. Wait until its plugin loader hands off to the real page.
  if (pageState.readyState === 'complete' && pageState.text.length > 0 && !pageState.text.includes('Loading plugins')) break
  await sleep(1000)
}
console.log('PAGE_STATE', JSON.stringify(pageState))
if (screenshot) {
  if (pageState?.title === 'DeepSeek Harness' || pageState?.text) {
    await send('Page.enable')
    const result = await send('Page.captureScreenshot', { format: 'png' })
    await writeFile(screenshot, Buffer.from(result.data, 'base64'))
    console.log(`SCREENSHOT ${screenshot}`)
  } else {
    console.error('Page not ready; no screenshot captured')
    process.exitCode = 1
  }
}
socket.close()
await sleep(200)
// undici keep-alive sockets and a closing WebSocket must not keep this one-shot script alive.
process.exit(process.exitCode ?? 0)
