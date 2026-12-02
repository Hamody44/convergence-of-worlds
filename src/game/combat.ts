import * as THREE from 'three'
import { CONFIG } from './config'
import type { World } from './world'

export type CombatUnit = {
  group: THREE.Group
  health: number
  maxHealth: number
  speed: number
  damage: number
  attackTimer: number
  radius: number
  boss: boolean
  alive: boolean
  respawnAt: number
  fill: THREE.Mesh
}

type Chest = { group: THREE.Group; position: THREE.Vector3; opened: boolean }

export type CombatCallbacks = {
  playerHit(amount: number, from: THREE.Vector3): void
  defeated(unit: CombatUnit): void
}

export class CombatArena {
  readonly group = new THREE.Group()
  readonly enemies: CombatUnit[] = []
  readonly chests: Chest[] = []
  readonly portal = new THREE.Group()
  private boss!: CombatUnit
  private stage = 1
  private portalOpen = false
  private portalCore!: THREE.Mesh

  constructor(private readonly world: World) {
    this.world.scene.add(this.group)
  }

  get bossHealth(): number { return this.boss?.health ?? 0 }
  get bossMaxHealth(): number { return this.boss?.maxHealth ?? 1 }
  get isBossDefeated(): boolean { return Boolean(this.boss && !this.boss.alive) }
  get isPortalOpen(): boolean { return this.portalOpen }

  reset(stage: number): void {
    this.stage = stage
    this.portalOpen = false
    this.enemies.length = 0
    this.chests.length = 0
    this.group.clear()
    this.createEnemies()
    this.createBoss()
    this.createChests()
    this.createPortal()
  }

  update(dt: number, playerPosition: THREE.Vector3, callbacks: CombatCallbacks): void {
    for (const unit of this.enemies) {
      if (!unit.alive) {
        unit.respawnAt -= dt
        if (unit.respawnAt <= 0) this.revive(unit)
        continue
      }
      const dx = playerPosition.x - unit.group.position.x
      const dz = playerPosition.z - unit.group.position.z
      const distance = Math.hypot(dx, dz)
      unit.attackTimer = Math.max(0, unit.attackTimer - dt)
      if (distance < 14) {
        if (distance > (unit.boss ? 3.4 : 1.75)) {
          const dir = new THREE.Vector3(dx, 0, dz).normalize()
          unit.group.position.addScaledVector(dir, unit.speed * dt)
          unit.group.rotation.y = Math.atan2(dir.x, dir.z)
        } else if (unit.attackTimer <= 0) {
          unit.attackTimer = unit.boss ? 1.65 : 1.35
          callbacks.playerHit(unit.damage, unit.group.position)
          flash(unit.group, '#ef4444')
        }
      } else {
        unit.group.rotation.y += Math.sin(performance.now() * 0.001 + unit.group.position.x) * dt * 0.35
      }
      updateHealthBar(unit)
    }
    for (const chest of this.chests) chest.group.rotation.y += dt * 0.45
    if (this.portalOpen) {
      this.portal.rotation.y += dt * 0.5
      this.portalCore.scale.setScalar(1 + Math.sin(performance.now() * 0.004) * 0.08)
    }
  }

  hitInFront(origin: THREE.Vector3, facing: THREE.Vector3, range: number, damage: number, arc = 0.72): CombatUnit[] {
    const hit: CombatUnit[] = []
    for (const unit of this.enemies) {
      if (!unit.alive) continue
      const delta = unit.group.position.clone().sub(origin).setY(0)
      const distance = delta.length()
      if (distance > range || distance < 0.001) continue
      if (delta.normalize().dot(facing) < arc) continue
      this.applyDamage(unit, damage)
      hit.push(unit)
    }
    return hit
  }

  hitRadius(origin: THREE.Vector3, radius: number, damage: number): CombatUnit[] {
    const hit: CombatUnit[] = []
    for (const unit of this.enemies) {
      if (!unit.alive || unit.group.position.distanceTo(origin) > radius + unit.radius) continue
      this.applyDamage(unit, damage)
      hit.push(unit)
    }
    return hit
  }

  interact(position: THREE.Vector3): 'chest' | 'portal' | null {
    if (this.portalOpen && position.distanceTo(this.portal.position) < 3.2) return 'portal'
    const chest = this.chests.find(item => !item.opened && position.distanceTo(item.position) < 2.2)
    return chest ? 'chest' : null
  }

  openChest(position: THREE.Vector3): string | null {
    const chest = this.chests.find(item => !item.opened && position.distanceTo(item.position) < 2.2)
    if (!chest) return null
    chest.opened = true
    chest.group.visible = false
    const loot = ['Soul Shard', 'Voidsteel Bracer', 'Astral Elixir'][Math.floor(Math.random() * 3)]
    return loot
  }

  openPortal(): void {
    this.portalOpen = true
    this.portal.visible = true
    this.portalCore.material = new THREE.MeshStandardMaterial({ color: this.world.accent, emissive: this.world.accent, emissiveIntensity: 3.5, roughness: 0.24 })
  }

  portalPosition(): THREE.Vector3 { return this.portal.position }

  private applyDamage(unit: CombatUnit, amount: number): void {
    if (!unit.alive) return
    unit.health = Math.max(0, unit.health - Math.max(0, amount))
    flash(unit.group, unit.boss ? '#fde047' : '#fbbf24')
    updateHealthBar(unit)
    if (unit.health <= 0) {
      unit.alive = false
      unit.respawnAt = unit.boss ? 999999 : 8
      unit.group.visible = false
    }
  }

  private revive(unit: CombatUnit): void {
    unit.health = unit.maxHealth
    unit.alive = true
    unit.group.visible = true
    updateHealthBar(unit)
  }

  private createEnemies(): void {
    const multiplier = 1 + (this.stage - 1) * 0.22
    this.world.enemySpawns.forEach((spawn, index) => {
      const unit = createUnit(false, this.world.accent, `VOID HUNTER ${index + 1}`)
      unit.group.position.copy(spawn)
      unit.maxHealth = CONFIG.combat.enemyHealth * multiplier
      unit.health = unit.maxHealth
      unit.damage = CONFIG.combat.enemyDamage * multiplier
      unit.speed = CONFIG.combat.enemySpeed + (this.stage - 1) * 0.12
      this.enemies.push(unit)
      this.group.add(unit.group)
    })
  }

  private createBoss(): void {
    const multiplier = 1 + (this.stage - 1) * 0.35
    this.boss = createUnit(true, '#ef4444', 'ABYSSAL DEVOURER')
    this.boss.group.position.copy(this.world.bossSpawn)
    this.boss.maxHealth = CONFIG.combat.bossHealth * multiplier
    this.boss.health = this.boss.maxHealth
    this.boss.damage = CONFIG.combat.bossDamage * multiplier
    this.boss.speed = CONFIG.combat.bossSpeed + (this.stage - 1) * 0.08
    this.boss.radius = 1.35
    this.enemies.push(this.boss)
    this.group.add(this.boss.group)
  }

  private createChests(): void {
    this.world.chestSpots.forEach((position, index) => {
      const group = new THREE.Group()
      group.position.copy(position)
      const base = new THREE.Mesh(new THREE.BoxGeometry(1.35, 0.75, 0.9), new THREE.MeshStandardMaterial({ color: '#7c2d12', roughness: 0.55, metalness: 0.35 }))
      base.position.y = 0.38
      base.castShadow = true
      const lid = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.2, 0.95), new THREE.MeshStandardMaterial({ color: '#f59e0b', emissive: '#f59e0b', emissiveIntensity: 0.45, roughness: 0.36 }))
      lid.position.y = 0.84
      group.add(base, lid)
      const chest: Chest = { group, position: position.clone(), opened: false }
      this.chests.push(chest)
      this.group.add(group)
      group.userData.index = index
    })
  }

  private createPortal(): void {
    this.portal.position.copy(this.world.portalPosition)
    this.portal.visible = false
    const arch = new THREE.Mesh(new THREE.TorusGeometry(2.2, 0.24, 12, 40), new THREE.MeshStandardMaterial({ color: '#6d28d9', emissive: '#6d28d9', emissiveIntensity: 1.8, roughness: 0.28 }))
    arch.rotation.x = Math.PI / 2
    arch.position.y = 2.5
    this.portalCore = new THREE.Mesh(new THREE.CylinderGeometry(1.75, 1.75, 0.08, 32), new THREE.MeshStandardMaterial({ color: '#16112e', emissive: '#4c1d95', emissiveIntensity: 0.6, roughness: 0.3, transparent: true, opacity: 0.8 }))
    this.portalCore.position.y = 2.5
    this.portalCore.rotation.x = Math.PI / 2
    const label = createSpriteLabel('PORTAL / E', '#fef3c7')
    label.position.y = 5.3
    this.portal.add(arch, this.portalCore, label)
    this.group.add(this.portal)
  }
}

function createUnit(boss: boolean, color: THREE.Color | string, label: string): CombatUnit {
  const group = new THREE.Group()
  const bodyMaterial = new THREE.MeshStandardMaterial({ color, roughness: 0.58, metalness: boss ? 0.35 : 0.1, emissive: boss ? '#3f0b20' : '#160d2e', emissiveIntensity: boss ? 0.7 : 0.35 })
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(boss ? 1.0 : 0.58, boss ? 1.45 : 1.25, 6, 12), bodyMaterial)
  body.position.y = boss ? 1.5 : 1.1
  body.castShadow = true
  const head = new THREE.Mesh(new THREE.SphereGeometry(boss ? 0.78 : 0.48, 16, 10), bodyMaterial)
  head.position.y = boss ? 2.9 : 2.25
  head.castShadow = true
  group.add(body, head)
  for (const x of [-0.16, 0.16]) {
    const eye = new THREE.Mesh(new THREE.SphereGeometry(boss ? 0.12 : 0.08, 8, 6), new THREE.MeshStandardMaterial({ color: '#fef08a', emissive: '#fef08a', emissiveIntensity: 4 }))
    eye.position.set(x * (boss ? 1.5 : 1), boss ? 3.0 : 2.32, boss ? -0.68 : -0.4)
    group.add(eye)
  }
  const fill = new THREE.Mesh(new THREE.BoxGeometry(boss ? 3.2 : 1.8, 0.12, 0.04), new THREE.MeshBasicMaterial({ color: '#22c55e' }))
  const bar = new THREE.Group()
  const back = new THREE.Mesh(new THREE.BoxGeometry(boss ? 3.25 : 1.85, 0.16, 0.04), new THREE.MeshBasicMaterial({ color: '#170f25', transparent: true, opacity: 0.86 }))
  bar.add(back, fill)
  fill.position.z = -0.03
  bar.position.y = boss ? 4.15 : 3.45
  group.add(bar)
  const labelSprite = createSpriteLabel(label, boss ? '#fecaca' : '#c4b5fd')
  labelSprite.position.y = boss ? 4.65 : 3.85
  labelSprite.scale.set(boss ? 4.7 : 3.4, 0.45, 1)
  group.add(labelSprite)
  return { group, health: 1, maxHealth: 1, speed: 1, damage: 1, attackTimer: 0, radius: boss ? 1.35 : 0.72, boss, alive: true, respawnAt: 0, fill }
}

function updateHealthBar(unit: CombatUnit): void {
  const ratio = THREE.MathUtils.clamp(unit.health / Math.max(unit.maxHealth, 1), 0, 1)
  unit.fill.scale.x = ratio
  unit.fill.position.x = (1 - ratio) * (unit.boss ? -1.6 : -0.9)
  ;(unit.fill.material as THREE.MeshBasicMaterial).color.set(unit.boss ? '#ef4444' : ratio < 0.35 ? '#f97316' : '#22c55e')
}

function flash(group: THREE.Group, color: string): void {
  group.traverse(child => {
    if (!(child instanceof THREE.Mesh)) return
    const material = child.material as THREE.MeshStandardMaterial
    if (!material.emissive) return
    material.emissive.set(color)
    material.emissiveIntensity = 1.5
    window.setTimeout(() => { material.emissiveIntensity = 0.35 }, 110)
  })
}

function createSpriteLabel(text: string, color: string): THREE.Sprite {
  const canvas = document.createElement('canvas')
  canvas.width = 768
  canvas.height = 128
  const ctx = canvas.getContext('2d')!
  ctx.font = '700 40px ManusCC0, sans-serif'
  ctx.fillStyle = color
  ctx.textAlign = 'center'
  ctx.fillText(text, canvas.width / 2, 78)
  const texture = new THREE.CanvasTexture(canvas)
  texture.colorSpace = THREE.SRGBColorSpace
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: texture, transparent: true }))
  sprite.scale.set(3.5, 0.58, 1)
  return sprite
}
