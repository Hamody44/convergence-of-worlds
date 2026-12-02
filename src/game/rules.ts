import { CONFIG } from './config'

export type RunPhase = 'playing' | 'won' | 'lost'
export type LoseReason = 'time' | 'lives'
export type PathId = 'martial' | 'cultivation' | 'magic' | 'knighthood'

export type PathDefinition = {
  id: PathId
  title: string
  subtitle: string
  energy: string
  color: string
  skills: readonly [string, string, string]
}

export const PATHS: Record<PathId, PathDefinition> = {
  martial: { id: 'martial', title: 'Martial Arts', subtitle: 'قبضات صلبة وضربات قريبة', energy: 'Will Energy', color: '#f59e0b', skills: ['Iron Body', 'Soul Palm', 'Will Breaker'] },
  cultivation: { id: 'cultivation', title: 'Cultivation', subtitle: 'تدفق تشي واندفاع خاطف', energy: 'Inner Qi', color: '#22d3ee', skills: ['Qi Gathering', 'Spirit Step', 'Immortal Sword Qi'] },
  magic: { id: 'magic', title: 'Magic', subtitle: 'مقذوفات وحواجز أركانية', energy: 'Mana', color: '#a78bfa', skills: ['Mana Bolt', 'Second Circle', 'Arcane Shield'] },
  knighthood: { id: 'knighthood', title: 'Knighthood', subtitle: 'هجمة فارس وهالة ذهبية', energy: 'Aura', color: '#facc15', skills: ['Aura Slash', 'Knight Dash', 'Golden Aura'] },
}

export type RunState = {
  unranked: boolean
  phase: RunPhase
  loseReason?: LoseReason
  score: number
  lives: number
  timeLeft: number
  elapsed: number
  collected: number
  total: number
  combo: number
  comboTimer: number
  invulnerable: number
  timeBonus: number
  lifeBonus: number
  path: PathId | null
  stage: number
  health: number
  maxHealth: number
  energy: number
  maxEnergy: number
  level: number
  xp: number
  xpNext: number
  kills: number
  bossHealth: number
  bossMaxHealth: number
  bossDefeated: boolean
  portalOpen: boolean
  loot: string[]
  skillCooldowns: [number, number, number]
  message: string
}

export function createRun(totalCores: number, rules = CONFIG): RunState {
  return {
    unranked: false,
    phase: 'playing',
    score: 0,
    lives: rules.run.lives,
    timeLeft: rules.run.seconds,
    elapsed: 0,
    collected: 0,
    total: totalCores,
    combo: 0,
    comboTimer: 0,
    invulnerable: 0,
    timeBonus: 0,
    lifeBonus: 0,
    path: null,
    stage: 1,
    health: rules.combat.maxHealth,
    maxHealth: rules.combat.maxHealth,
    energy: rules.combat.maxEnergy,
    maxEnergy: rules.combat.maxEnergy,
    level: 1,
    xp: 0,
    xpNext: 100,
    kills: 0,
    bossHealth: rules.combat.bossHealth,
    bossMaxHealth: rules.combat.bossHealth,
    bossDefeated: false,
    portalOpen: false,
    loot: [],
    skillCooldowns: [0, 0, 0],
    message: '',
  }
}

export function choosePath(s: RunState, path: PathId): RunState {
  const definition = PATHS[path]
  return { ...s, path, energy: s.maxEnergy, message: `${definition.title} selected` }
}

export function gainXp(s: RunState, amount: number): { state: RunState; levels: number } {
  let next = { ...s, xp: s.xp + Math.max(0, Math.floor(amount)) }
  let levels = 0
  while (next.xp >= next.xpNext) {
    next = {
      ...next,
      xp: next.xp - next.xpNext,
      level: next.level + 1,
      xpNext: Math.round(next.xpNext * 1.28),
      maxHealth: next.maxHealth + 12,
      health: next.maxHealth + 12,
      maxEnergy: next.maxEnergy + 7,
      energy: next.maxEnergy + 7,
    }
    levels += 1
  }
  return { state: next, levels }
}

export function tick(s: RunState, dt: number): RunState {
  if (s.phase !== 'playing') return s
  const timeLeft = Math.max(0, s.timeLeft - dt)
  const comboTimer = Math.max(0, s.comboTimer - dt)
  const next: RunState = {
    ...s,
    timeLeft,
    elapsed: s.elapsed + dt,
    comboTimer,
    combo: comboTimer > 0 ? s.combo : 0,
    invulnerable: Math.max(0, s.invulnerable - dt),
    energy: Math.min(s.maxEnergy, s.energy + CONFIG.combat.energyRegen * dt),
  }
  if (timeLeft <= 0) return { ...next, phase: 'lost', loseReason: 'time' }
  return next
}

/** Legacy core pickup rule kept for the starter's pure rule coverage and score screen. */
export function collect(s: RunState, rules = CONFIG): { state: RunState; points: number } {
  if (s.phase !== 'playing') return { state: s, points: 0 }
  const combo = Math.min(rules.score.comboMax, s.comboTimer > 0 ? s.combo + 1 : 1)
  const points = rules.score.core * combo
  const collected = s.collected + 1
  let next: RunState = { ...s, score: s.score + points, combo, comboTimer: rules.score.comboWindow, collected }
  if (collected >= s.total) {
    const timeBonus = Math.ceil(next.timeLeft) * rules.score.timeBonus
    const lifeBonus = next.lives * rules.score.lifeBonus
    next = { ...next, phase: 'won', timeBonus, lifeBonus, score: next.score + timeBonus + lifeBonus }
  }
  return { state: next, points }
}

export function damage(s: RunState, fell = false, rules = CONFIG): { state: RunState; hurt: boolean } {
  if (s.phase !== 'playing') return { state: s, hurt: false }
  if (!fell && s.invulnerable > 0) return { state: s, hurt: false }
  const lives = s.lives - 1
  const next: RunState = { ...s, lives, combo: 0, comboTimer: 0, invulnerable: rules.run.invulnerable, health: Math.max(0, s.health - s.maxHealth * 0.35) }
  if (lives <= 0) return { state: { ...next, lives: 0, phase: 'lost', loseReason: 'lives' }, hurt: true }
  return { state: { ...next, health: next.maxHealth }, hurt: true }
}

export function stars(s: RunState, rules = CONFIG): number {
  if (s.phase !== 'won') return 0
  let n = 1
  if (s.timeLeft >= rules.run.seconds / 2) n += 1
  if (s.lives === rules.run.lives) n += 1
  return n
}

export function formatClock(seconds: number): string {
  const whole = Math.max(0, Math.ceil(seconds))
  return `${Math.floor(whole / 60)}:${String(whole % 60).padStart(2, '0')}`
}
