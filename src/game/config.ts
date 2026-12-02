/**
 * All gameplay tuning in one place. The values mirror the compact Ascension Action RPG loop.
 */
export const DEFAULT_CONFIG = {
  run: {
    seconds: 240,
    lives: 3,
    invulnerable: 1.2,
    killY: -12,
  },
  score: {
    core: 100,
    comboWindow: 3.5,
    comboMax: 5,
    timeBonus: 25,
    lifeBonus: 500,
  },
  player: {
    radius: 0.42,
    halfHeight: 0.5,
    walkSpeed: 7,
    sprintSpeed: 10,
    acceleration: 52,
    airControl: 0.45,
    jumpSpeed: 10.5,
    gravity: -30,
    lowJumpGravity: -58,
    maxFall: -40,
    coyoteTime: 0.12,
    jumpBuffer: 0.14,
    dashSpeed: 22,
    dashTime: 0.16,
    dashCooldown: 0.9,
    turnSpeed: 14,
  },
  camera: {
    distance: 6.8,
    height: 2.6,
    minPitch: -0.35,
    maxPitch: 1.1,
    follow: 10,
    fov: 62,
  },
  drones: {
    speed: 3.2,
    radius: 0.7,
    rageSpeed: 5,
    rageAt: 45,
  },
  combat: {
    maxHealth: 100,
    maxEnergy: 60,
    energyRegen: 7,
    attackDamage: 24,
    attackRange: 2.8,
    skillCooldown: 2.8,
    enemyHealth: 72,
    enemyDamage: 9,
    enemySpeed: 1.65,
    bossHealth: 360,
    bossDamage: 18,
    bossSpeed: 1.1,
  },
} as const

// Gameplay always reads active values here. Source defaults remain immutable for Tweak Reset.
type MutableConfig<T> = { -readonly [K in keyof T]: T[K] extends number ? number : T[K] extends object ? MutableConfig<T[K]> : T[K] }
export const CONFIG: MutableConfig<typeof DEFAULT_CONFIG> = structuredClone(DEFAULT_CONFIG)
