import { beforeEach, afterEach, describe, expect, it, vi } from 'vitest'
import { nextTick } from 'vue'

/**
 * renderer.ts 跑在 bubble overlay 窗口里，负责泡泡生命周期与悬停穿透。
 *
 * 这组用例盯的是「窗口常驻复用」引入的回归面：
 * 1. 泡泡清空后必须把穿透还回去（否则整屏透明窗口一直吞点击）
 * 2. 自调度轮询必须能真正停下来，stop() 之后不能再装定时器
 * 3. 并发上限要把在途 spawn 算进去，且不能往 bubbles 里塞占位对象
 */

const invokeMock = vi.fn()
/** spawn 监听回调：跨 resetModules 复用，用来手动投递泡泡 */
let spawnListener: ((e: { payload: unknown }) => void) | null = null
let windowFail = false

vi.mock('@tauri-apps/api/core', () => ({
  invoke: (...args: unknown[]) => invokeMock(...args),
}))

vi.mock('@tauri-apps/api/event', () => ({
  listen: vi.fn(async (_name: string, cb: (e: { payload: unknown }) => void) => {
    spawnListener = cb
    return () => {}
  }),
}))

vi.mock('@tauri-apps/api/window', () => ({
  getCurrentWindow: () => ({
    outerPosition: async () => ({ x: 0, y: 0 }),
    outerSize: async () => {
      if (windowFail) throw new Error('window command unavailable')
      return { width: 1920, height: 1080 }
    },
    scaleFactor: async () => 1,
  }),
}))

const ISLAND_METRICS = {
  island_x: 780,
  island_y: 0,
  island_width: 360,
  island_height: 42,
}

/** 让 invoke 按命令名返回不同结果；drain 只给第一批，之后走事件 */
function primeInvoke(opts: { drain?: unknown[]; metrics?: unknown; cursor?: [number, number] } = {}) {
  const { drain = [], metrics = ISLAND_METRICS, cursor = [0, 0] } = opts
  invokeMock.mockImplementation(async (cmd: string) => {
    if (cmd === 'drain_bubbles') return drain
    if (cmd === 'get_panel_transition_metrics') return metrics
    if (cmd === 'get_cursor_position') return cursor
    return undefined
  })
}

function callsOf(cmd: string): unknown[][] {
  return invokeMock.mock.calls.filter((c) => c[0] === cmd)
}

function ignoreArgs(): boolean[] {
  return callsOf('set_click_through').map((a) => (a[1] as { ignore: boolean }).ignore)
}

/** 每个用例拿一份全新的模块实例（renderer 内有单例状态） */
async function freshRenderer() {
  spawnListener = null
  vi.resetModules()
  const mod = await import('../renderer')
  return mod.useBubbleRenderer()
}

describe('renderer · 悬停穿透', () => {
  beforeEach(() => {
    invokeMock.mockReset()
    vi.useFakeTimers()
    document.body.innerHTML = ''
  })

  afterEach(() => {
    vi.useRealTimers()
    vi.restoreAllMocks()
  })

  it('泡泡清空后把穿透还回去（常驻窗口不能留着可点态）', async () => {
    // happy-dom 不算布局：桩掉命中矩形，让光标确实压在泡泡上
    vi.spyOn(Element.prototype, 'getBoundingClientRect').mockReturnValue({
      left: 0, top: 0, right: 500, bottom: 500, width: 500, height: 500, x: 0, y: 0,
      toJSON: () => ({}),
    } as DOMRect)

    primeInvoke({ drain: [{ kind: 'test', text: 'hi' }], cursor: [10, 10] })
    const r = await freshRenderer()
    await r.start()
    await vi.advanceTimersByTimeAsync(0)
    expect(r.bubbles.value.length).toBe(1)

    // 渲染泡泡节点的是 BubbleApp.vue，本用例只测 renderer，手动放一个节点充当命中目标
    const node = document.createElement('div')
    node.setAttribute('data-bubble-id', String(r.bubbles.value[0].id))
    document.body.appendChild(node)
    await nextTick()

    // 轮询一轮：命中 → 可点（ignore:false）
    await vi.advanceTimersByTimeAsync(200)
    expect(ignoreArgs()).toContain(false)

    // 泡泡飘完 + 隐藏宽限期后，必须复位成穿透（ignore:true）
    await vi.advanceTimersByTimeAsync(20000)
    expect(ignoreArgs().at(-1)).toBe(true)
  })

  it('stop() 之后轮询不再自己装定时器', async () => {
    primeInvoke({ drain: [{ kind: 'test', text: 'a' }] })
    const r = await freshRenderer()
    await r.start()
    await vi.advanceTimersByTimeAsync(0)

    r.stop()
    const before = callsOf('get_cursor_position').length
    await vi.advanceTimersByTimeAsync(5000)
    expect(callsOf('get_cursor_position').length).toBe(before)
  })
})

describe('renderer · 并发上限', () => {
  beforeEach(() => {
    invokeMock.mockReset()
    vi.useFakeTimers()
    document.body.innerHTML = ''
  })

  afterEach(() => {
    vi.useRealTimers()
    vi.restoreAllMocks()
  })

  it('同时来 5 个 spawn 最多只渲染 3 个（在途也算名额）', async () => {
    primeInvoke({
      drain: [
        { kind: 'test', text: 'a' },
        { kind: 'test', text: 'b' },
        { kind: 'test', text: 'c' },
        { kind: 'test', text: 'd' },
        { kind: 'test', text: 'e' },
      ],
    })
    const r = await freshRenderer()
    await r.start()
    await vi.advanceTimersByTimeAsync(0)

    expect(r.bubbles.value.length).toBe(3)
  })

  it('占位不会进 bubbles（不会渲染出坐标 0,0 的空泡泡）', async () => {
    primeInvoke({ drain: [{ kind: 'test', text: 'a' }] })
    const r = await freshRenderer()
    await r.start()

    // await 链还没跑完时 bubbles 必须是空的：占位只记数
    expect(r.bubbles.value.length).toBe(0)

    await vi.advanceTimersByTimeAsync(0)
    expect(r.bubbles.value.length).toBe(1)
    // 拿到的是真实出生点，不是占位的 0,0
    expect(r.bubbles.value[0].y).toBeGreaterThan(0)
  })

  it('取不到几何时释放名额，不会把并发永久占死', async () => {
    primeInvoke({ metrics: null })
    const r = await freshRenderer()
    await r.start()
    await vi.advanceTimersByTimeAsync(0)
    expect(r.bubbles.value.length).toBe(0)

    // 名额应已释放：之后连推 3 个仍应全部进来（若泄漏，会少于 3）
    primeInvoke()
    expect(spawnListener).not.toBeNull()
    for (let i = 0; i < 3; i++) spawnListener!({ payload: { kind: 'test', text: `t${i}` } })
    await vi.advanceTimersByTimeAsync(0)

    expect(r.bubbles.value.length).toBe(3)
  })

  it('overlayHeight 抛错时也释放名额，不会把并发永久占死', async () => {
    primeInvoke({ metrics: ISLAND_METRICS })
    windowFail = true
    try {
      const r = await freshRenderer()
      await r.start()
      for (let i = 0; i < 5; i++) spawnListener!({ payload: { kind: 'test', text: `bad${i}` } })
      await vi.advanceTimersByTimeAsync(0)
      expect(r.bubbles.value.length).toBe(0)

      // 恢复正常后连推 3 个，若名额泄漏会少于 3
      windowFail = false
      primeInvoke()
      for (let i = 0; i < 3; i++) spawnListener!({ payload: { kind: 'test', text: `ok${i}` } })
      await vi.advanceTimersByTimeAsync(0)
      expect(r.bubbles.value.length).toBe(3)
    } finally {
      windowFail = false
    }
  })
})
