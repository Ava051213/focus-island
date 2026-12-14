import { ref } from 'vue'
import { invoke } from '@tauri-apps/api/core'
import { listen, type UnlistenFn } from '@tauri-apps/api/event'
import { getCurrentWindow } from '@tauri-apps/api/window'
import { computeSpawnPoint } from './spawn'

/**
 * 泡泡的渲染端（跑在 bubble overlay 窗口）：
 * 接收 spawn 事件 / 启动时 drain 待发队列，管理泡泡生命周期、
 * 悬停命中检测（整面穿透，光标压到泡泡才可点）。
 * 泡泡清空后窗口只隐藏、常驻复用（不再 destroy）。
 * 决策（闸门/文案/频率）全在 main 的 spawner，这里只管画。
 */

export interface FloatingBubble {
  id: number
  kind: string
  text: string
  /** 出生点与漂移参数（overlay 内逻辑像素） */
  x: number
  y: number
  /** 1 = 向上飘（岛贴底），-1 = 向下飘（岛贴顶） */
  dir: 1 | -1
  riseTo: number
  driftMs: number
  arcX: number
  arcEase: string
  variant: number
  tintH: number
}

const MAX_CONCURRENT = 3
const DRIFT_MS = 9500
const REMOVE_SLACK_MS = 150
const HIDE_GRACE_MS = 3000
const HOVER_POLL_MS = 180

const bubbles = ref<FloatingBubble[]>([])
let seq = 0
let hideTimer: number | null = null
let hoverTimer: number | null = null
/** 轮询是否应该继续跑：自调度循环靠它收口，不能只看 hoverTimer */
let hoverPollActive = false
let clickThroughActive: boolean | null = null
let unlistenSpawn: UnlistenFn | null = null
/** spawnLocal 在 await 期间占住的并发名额（不往 bubbles 里塞占位对象，避免渲染出空泡泡） */
let pendingSpawns = 0

function clearHideTimer() {
  if (hideTimer !== null) {
    window.clearTimeout(hideTimer)
    hideTimer = null
  }
}

function stopHoverPoll() {
  hoverPollActive = false
  if (hoverTimer !== null) {
    window.clearTimeout(hoverTimer)
    hoverTimer = null
  }
  // 窗口常驻复用、不再 destroy，所以必须显式把穿透还回去：
  // 泡泡消失时若正处在可点态，整屏透明窗口会一直吞掉点击。
  if (clickThroughActive === true) {
    void invoke('set_click_through', { ignore: true }).catch(() => {})
  }
  clickThroughActive = null
}

/** 悬停轮询：光标压在某个泡泡上才让 overlay 可点，其余区域保持穿透 */
function startHoverPoll() {
  if (hoverPollActive) return
  hoverPollActive = true
  // 自调度而非 setInterval：每轮串 3 次 IPC，慢的时候 setInterval 会让多轮并发堆叠。
  // 跑完再排下一次，和 useIslandHover 的轮询写法保持一致。
  const poll = async () => {
    if (!hoverPollActive) return
    if (bubbles.value.length > 0) {
      try {
        const win = getCurrentWindow()
        const [cx, cy] = await invoke<[number, number]>('get_cursor_position')
        const origin = await win.outerPosition()
        const scale = await win.scaleFactor()
        const lx = (cx - origin.x) / scale
        const ly = (cy - origin.y) / scale
        let hit = false
        for (const el of document.querySelectorAll<HTMLElement>('[data-bubble-id]')) {
          const r = el.getBoundingClientRect()
          if (lx >= r.left && lx <= r.right && ly >= r.top && ly <= r.bottom) {
            hit = true
            break
          }
        }
        if (hit !== clickThroughActive) {
          clickThroughActive = hit
          await invoke('set_click_through', { ignore: !hit })
        }
      } catch {
        // 命令不可用时保持现状
      }
    }
    // await 期间可能已经被 stopHoverPoll 收口，这里再确认一次，
    // 否则会在 stop() 之后重新装上一个没人管的定时器。
    if (!hoverPollActive) return
    hoverTimer = window.setTimeout(() => void poll(), HOVER_POLL_MS)
  }
  void poll()
}

/** 出生点：几何计算在 spawn.ts（纯函数），这里只负责取数 */
async function spawnPoint(): Promise<{ x: number; y: number; dir: 1 | -1 } | null> {
  try {
    const metrics = await invoke<{
      island_x: number
      island_y: number
      island_width: number
      island_height: number
    } | null>('get_panel_transition_metrics')
    if (!metrics) return null
    const win = getCurrentWindow()
    const origin = await win.outerPosition()
    const scale = await win.scaleFactor()
    return computeSpawnPoint(metrics, { x: origin.x, y: origin.y }, scale)
  } catch {
    return null
  }
}

async function overlayHeight(): Promise<number> {
  const win = getCurrentWindow()
  const size = await win.outerSize()
  const scale = await win.scaleFactor()
  return size.height / scale
}

/** 渲染一个泡泡并安排它的移除；空了就安排隐藏 */
function spawnLocal(kind: string, text: string) {
  // 占位只记数，不往 bubbles 里塞假对象：BubbleApp 是直接 v-for 渲染的，
  // 塞进去会闪出一个位于左上角、零时长动画的空泡泡。
  // 但必须把在途名额算进上限，否则 await 期间多个并发会一起通过检查、超量生成。
  if (bubbles.value.length + pendingSpawns >= MAX_CONCURRENT) return
  pendingSpawns += 1
  void (async () => {
    // 在途名额必须在所有路径上归还，包括异常：IPC 失败也不能把并发永久占死
    let slotHeld = true
    const releaseSlot = () => {
      if (!slotHeld) return
      slotHeld = false
      pendingSpawns -= 1
    }
    try {
      clearHideTimer()
      const point = await spawnPoint()
      if (!point) {
        releaseSlot()
        if (bubbles.value.length === 0) void scheduleHideAndClose()
        return
      }
      const driftMs = DRIFT_MS + Math.random() * 2500
      const height = await overlayHeight()
      const riseTo = point.dir === 1
        ? Math.max(120, point.y - 40)
        : Math.max(120, height - point.y - 40)
      const bubble: FloatingBubble = {
        id: ++seq,
        kind,
        text,
        x: point.x,
        y: point.y,
        dir: point.dir,
        riseTo,
        driftMs,
        arcX: (Math.random() * 2 - 1) * 170,
        arcEase: ['ease-out', 'ease-in', 'ease-in-out'][Math.floor(Math.random() * 3)],
        variant: Math.floor(Math.random() * 3),
        tintH: [150, 25, 265, 205][Math.floor(Math.random() * 4)],
      }
      releaseSlot()
      bubbles.value.push(bubble)
      startHoverPoll()
      window.setTimeout(() => {
        bubbles.value = bubbles.value.filter(bb => bb.id !== bubble.id)
        if (bubbles.value.length === 0) void scheduleHideAndClose()
      }, driftMs + REMOVE_SLACK_MS)
    } catch {
      releaseSlot()
      if (bubbles.value.length === 0) void scheduleHideAndClose()
    }
  })()
}

async function scheduleHideAndClose() {
  if (hideTimer !== null) window.clearTimeout(hideTimer)
  hideTimer = window.setTimeout(() => {
    hideTimer = null
    if (bubbles.value.length > 0) return
    stopHoverPoll()
    // 窗口常驻复用：只隐藏，不再 destroy（destroy 曾在 bubble 自身 IPC 栈里
    // 同步销毁自己，失败被吞掉后留下死窗口，是挂起高危来源）。
    void invoke('hide_bubble_overlay').catch(() => {})
  }, HIDE_GRACE_MS)
}

export function useBubbleRenderer() {
  async function start() {
    if (unlistenSpawn) return
    // 先挂监听再 drain：drain 会告诉 Rust「渲染端已就绪」，之后 push 直接 emit_to。
    // 顺序反过来会在「drain 已完成、监听还没挂上」的窗口期丢事件。
    unlistenSpawn = await listen<{ kind?: string; text?: string }>('bubble-spawn', ({ payload }) => {
      if (payload?.kind && payload.text) spawnLocal(payload.kind, payload.text)
    })
    // 启动时取走 Rust 侧的待发泡泡（懒创建场景的第一批）
    try {
      const pending = await invoke<Array<{ kind: string; text: string }>>('drain_bubbles')
      for (const p of pending) spawnLocal(p.kind, p.text)
    } catch {
      // 忽略
    }
  }

  function stop() {
    unlistenSpawn?.()
    unlistenSpawn = null
    clearHideTimer()
    stopHoverPoll()
    bubbles.value = []
  }

  async function onBubbleClick() {
    try {
      await invoke('toggle_panel')
    } catch {
      // 忽略
    }
  }

  return {
    bubbles,
    start,
    stop,
    onBubbleClick,
  }
}
