import * as THREE from 'three'
import type { Audio } from '../engine/audio'
import type { Input } from '../engine/input'
import { Physics, RAPIER } from '../engine/physics'
import type { Renderer } from '../engine/renderer'
import type { Quality } from '../engine/save'
import { FollowCamera } from './camera'
import { CombatArena, type CombatUnit } from './combat'
import { CONFIG } from './config'
import { Effects } from './fx'
import { Player, type PlayerEvent } from './player'
import { choosePath, createRun, damage, gainXp, PATHS, tick, type PathId, type RunState } from './rules'
import { tuning } from './tuning'
import { World } from './world'

export type Mode = 'attract' | 'playing' | 'paused' | 'ended'
export type Hint = 'move' | 'look' | 'jump' | 'dash' | 'cores'
export type Compass = { angle: number; distance: number; rise: number }

export type GameHooks = {
  popup(text: string, screen: { x: number; y: number }, kind: 'score' | 'hurt'): void
  hurt(): void
  hint(hint: Hint | null): void
  tutorialDone(): void
  end(run: RunState): void
}

const SKILL_COSTS = [12, 18, 28]
const SKILL_COOLDOWNS = [3.2, 4.8, 7.5]

/** The browser adaptation of the repository's Ascension Action RPG phase loop. */
export class Game {
  mode: Mode = 'attract'
  run: RunState
  reducedMotion = false
  private readonly physics: Physics
  private readonly world: World
  private readonly player: Player
  private readonly cam: FollowCamera
  private readonly arena: CombatArena
  private readonly fx = new Effects()
  private simTime = 0
  private time = 0
  private tutorial: Hint | null = null
  private tutorialLook = 0
  private tutorialStart = new THREE.Vector3()
  private skillCooldowns = [0, 0, 0]
  private defeatedUnits = new Set<CombatUnit>()
  private readonly down = new RAPIER.Ray({ x: 0, y: 0, z: 0 }, { x: 0, y: -1, z: 0 })

  constructor(
    private readonly renderer: Renderer,
    private readonly input: Input,
    private readonly audio: Audio,
    private readonly hooks: GameHooks,
    playerModel?: THREE.Object3D,
  ) {
    this.physics = new Physics(CONFIG.player.gravity)
    this.world = new World(this.physics, renderer.shadowMapSize)
    this.player = new Player(this.physics, this.world.spawn, this.world.movers, playerModel)
    this.cam = new FollowCamera(this.physics, this.player.collider)
    this.arena = new CombatArena(this.world)
    this.world.scene.add(this.player.root, this.player.shadowMesh, this.fx.mesh)
    this.run = createRun(0)
    this.cam.reset(this.world.spawn, 0.6)
  }

  get camera(): THREE.PerspectiveCamera { return this.cam.camera }

  start(tutorial: boolean, path: PathId = 'martial'): void {
    tuning.activate('run')
    this.simTime = 0
    this.skillCooldowns = [0, 0, 0]
    this.world.setStage(1)
    this.arena.reset(1)
    this.defeatedUnits.clear()
    this.player.teleport(this.world.spawn)
    this.player.facing = 0
    this.cam.pitch = 0.42
    this.cam.reset(this.world.spawn, 0)
    this.run = choosePath(createRun(0), path)
    this.run.message = `اخترت ${PATHS[path].title}`
    this.player.setPathColor(PATHS[path].color)
    this.mode = 'playing'
    this.input.endFrame()
    this.input.takeLook()
    this.tutorial = tutorial ? 'move' : null
    this.tutorialStart.copy(this.world.spawn)
    this.hooks.hint(this.tutorial)
  }

  pause(): void { if (this.mode === 'playing') this.mode = 'paused' }

  resume(): void {
    if (this.mode !== 'paused') return
    this.mode = 'playing'
    this.input.endFrame()
    this.input.takeLook()
  }

  toTitle(): void {
    this.mode = 'attract'
    this.hooks.hint(null)
  }

  setQuality(quality: Quality): void {
    this.renderer.applyQuality(quality)
    const size = this.renderer.shadowMapSize
    const shadow = this.world.sun.shadow
    shadow.map?.dispose()
    shadow.map = null
    shadow.mapSize.set(size, size)
    this.world.scene.traverse(obj => {
      const material = (obj as THREE.Mesh).material
      for (const m of Array.isArray(material) ? material : material ? [material] : []) m.needsUpdate = true
    })
  }

  step(dt: number): void {
    this.simTime += dt
    const jumpPressed = this.input.consume('jump')
    const dashPressed = this.input.consume('dash')
    const attackPressed = this.input.consume('attack')
    const skillPressed = [this.input.consume('skill1'), this.input.consume('skill2'), this.input.consume('skill3')]
    const interactPressed = this.input.consume('interact')
    const playing = this.mode === 'playing'

    this.world.stepMovers(this.simTime)
    const events: PlayerEvent[] = []
    if (playing) {
      this.player.step(dt, {
        moveX: this.input.move.x,
        moveY: this.input.move.y,
        sprint: this.input.held('sprint'),
        jumpPressed,
        jumpHeld: this.input.held('jump'),
        dashPressed,
      }, this.cam.yaw, events)
    }
    this.physics.step(dt)
    if (!playing) return

    this.run = tick(this.run, dt)
    this.skillCooldowns = this.skillCooldowns.map(value => Math.max(0, value - dt))
    this.run = { ...this.run, skillCooldowns: [...this.skillCooldowns] as [number, number, number] }
    const pos = this.player.position
    for (const event of events) this.onPlayerEvent(event, pos)

    this.arena.update(dt, pos, {
      playerHit: (amount, from) => this.onPlayerHit(amount, from),
      defeated: unit => this.onUnitDefeated(unit),
    })
    for (const unit of this.arena.enemies) {
      if (!unit.alive && !this.defeatedUnits.has(unit)) {
        this.defeatedUnits.add(unit)
        this.onUnitDefeated(unit)
      } else if (unit.alive) {
        this.defeatedUnits.delete(unit)
      }
    }
    if (attackPressed) this.basicAttack()
    skillPressed.forEach((pressed, index) => { if (pressed) this.useSkill(index) })
    if (interactPressed) this.interact()

    if (pos.y < CONFIG.run.killY) {
      this.run = damage(this.run, true).state
      this.onHurt(pos)
      if (this.run.phase === 'playing') this.player.teleport(this.player.safe)
    }
    if (this.run.phase !== 'playing') this.finishRun()
    this.updateTutorial(pos)
  }

  render(alpha: number, frameSeconds: number): void {
    this.time += frameSeconds
    this.physics.sync(alpha)
    const target = this.player.root.position
    if (this.mode === 'attract') {
      const t = this.time * 0.18
      const cam = this.cam.camera
      cam.position.set(Math.sin(t) * 26, 13 + Math.sin(this.time * 0.3) * 1.5, Math.cos(t) * 26)
      cam.lookAt(0, 2.5, -2)
    } else {
      const look = this.mode === 'playing' ? this.input.takeLook() : { x: 0, y: 0 }
      if (this.mode === 'playing' && this.tutorial === 'look') {
        const magnitude = Math.hypot(look.x, look.y)
        if (magnitude > 0.0005) {
          this.tutorialLook = (this.tutorialLook ?? 0) + magnitude
          if (magnitude > 0.05 || this.tutorialLook > 0.08) this.advanceTutorial('jump')
        }
      }
      this.cam.update(target, look, frameSeconds, false, this.reducedMotion)
    }
    this.player.animate(frameSeconds, this.time, this.run.invulnerable > 0 && this.mode === 'playing', this.groundBelow(target))
    this.fx.update(frameSeconds)
    this.world.update(frameSeconds, target)
    this.renderer.render(this.world.scene, this.cam.camera)
  }

  compass(): Compass | null {
    const pos = this.player.root.position
    const target = this.arena.isPortalOpen ? this.arena.portalPosition() : this.world.bossSpawn
    const delta = target.clone().sub(pos)
    return { angle: Math.atan2(-delta.x, -delta.z) - this.cam.yaw, distance: delta.length(), rise: delta.y }
  }

  private basicAttack(): void {
    if (this.run.path === null) return
    const direction = this.forward()
    const hits = this.arena.hitInFront(this.player.position, direction, CONFIG.combat.attackRange, CONFIG.combat.attackDamage + this.run.level * 2)
    this.audio.play('pickup')
    this.fx.burst(this.player.position.clone().add(direction.multiplyScalar(1.2)).setY(this.player.position.y + 0.8), PATHS[this.run.path].color, hits.length ? 24 : 10, 4)
    if (hits.length) this.hooks.popup(`-${Math.round(CONFIG.combat.attackDamage + this.run.level * 2)}`, this.project(this.player.position.clone().setY(this.player.position.y + 1.5)), 'score')
  }

  private useSkill(slot: number): void {
    const path = this.run.path
    if (path === null || this.skillCooldowns[slot] > 0) return
    const cost = SKILL_COSTS[slot]
    if (this.run.energy < cost) {
      this.run.message = 'طاقة المسار غير كافية'
      return
    }
    this.run = { ...this.run, energy: this.run.energy - cost }
    this.skillCooldowns[slot] = SKILL_COOLDOWNS[slot]
    this.run = { ...this.run, skillCooldowns: [...this.skillCooldowns] as [number, number, number] }
    const damageScale = 1 + this.run.level * 0.12
    const facing = this.forward()
    const origin = this.player.position
    let hits: CombatUnit[] = []
    if (path === 'martial') {
      if (slot === 0) this.run = { ...this.run, health: Math.min(this.run.maxHealth, this.run.health + 18) }
      if (slot === 1) hits = this.arena.hitRadius(origin, 4.1, 38 * damageScale)
      if (slot === 2) hits = this.arena.hitInFront(origin, facing, 4.8, 76 * damageScale, 0.42)
    } else if (path === 'cultivation') {
      if (slot === 0) this.run = { ...this.run, energy: Math.min(this.run.maxEnergy, this.run.energy + 26) }
      if (slot === 1) this.player.teleport(origin.clone().addScaledVector(facing, 4.6))
      if (slot === 2) hits = this.arena.hitInFront(origin, facing, 10, 58 * damageScale, 0.12)
    } else if (path === 'magic') {
      if (slot === 0) hits = this.arena.hitInFront(origin, facing, 12, 48 * damageScale, 0.2)
      if (slot === 1) hits = this.arena.hitRadius(origin, 5.2, 44 * damageScale)
      if (slot === 2) this.run = { ...this.run, invulnerable: 4.5, health: Math.min(this.run.maxHealth, this.run.health + 24) }
    } else {
      if (slot === 0) hits = this.arena.hitInFront(origin, facing, 4.5, 52 * damageScale, 0.38)
      if (slot === 1) {
        this.player.teleport(origin.clone().addScaledVector(facing, 5.4))
        hits = this.arena.hitRadius(this.player.position, 3, 66 * damageScale)
      }
      if (slot === 2) this.run = { ...this.run, health: Math.min(this.run.maxHealth, this.run.health + 35), invulnerable: 2.2 }
    }
    this.audio.play('dash')
    this.fx.burst(this.player.position.clone().add(Vector3Up), PATHS[path].color, 36 + hits.length * 8, 7)
    this.run.message = PATHS[path].skills[slot]
  }

  private interact(): void {
    const action = this.arena.interact(this.player.position)
    if (action === 'chest') {
      const loot = this.arena.openChest(this.player.position)
      if (!loot) return
      const gained = gainXp(this.run, 32)
      this.run = { ...gained.state, loot: [...gained.state.loot, loot], score: gained.state.score + 250, message: `غنيمة: ${loot}` }
      this.hooks.popup('+250', this.project(this.player.position.clone().setY(this.player.position.y + 1)), 'score')
      this.audio.play('pickup')
    } else if (action === 'portal') {
      this.advanceStage()
    }
  }

  private onPlayerHit(amount: number, from: THREE.Vector3): void {
    if (this.run.invulnerable > 0) return
    this.run = { ...this.run, health: Math.max(0, this.run.health - amount) }
    if (this.run.health <= 0) {
      this.run = damage(this.run).state
      this.onHurt(from)
    } else {
      this.hooks.popup(`-${Math.round(amount)}`, this.project(this.player.position.clone().setY(this.player.position.y + 1.4)), 'hurt')
      this.onHurt(from)
    }
  }

  private onUnitDefeated(unit: CombatUnit): void {
    const xp = unit.boss ? 180 : 38
    const gained = gainXp(this.run, xp)
    this.run = { ...gained.state, kills: gained.state.kills + (unit.boss ? 0 : 1), score: gained.state.score + (unit.boss ? 1400 : 120) }
    if (unit.boss) {
      this.run = { ...this.run, bossDefeated: true, bossHealth: 0, portalOpen: true, message: 'هُزم حارس المرحلة — البوابة مفتوحة' }
      this.arena.openPortal()
      this.hooks.popup('BOSS DEFEATED', this.project(unit.group.position.clone().setY(4.5)), 'score')
    }
  }

  private advanceStage(): void {
    const nextStage = this.run.stage + 1
    if (nextStage > 3) {
      this.run = { ...this.run, phase: 'won', message: 'بلغت ذروة الصعود' }
      this.finishRun()
      return
    }
    this.run = { ...this.run, stage: nextStage, health: this.run.maxHealth, energy: this.run.maxEnergy, bossHealth: CONFIG.combat.bossHealth * (1 + (nextStage - 1) * 0.35), bossMaxHealth: CONFIG.combat.bossHealth * (1 + (nextStage - 1) * 0.35), bossDefeated: false, portalOpen: false, message: `المرحلة ${nextStage}` }
    this.world.setStage(nextStage)
    this.arena.reset(nextStage)
    this.defeatedUnits.clear()
    this.player.teleport(this.world.spawn)
    this.fx.burst(this.world.spawn, this.world.accent, 48, 8)
  }

  private finishRun(): void {
    if (this.mode === 'ended') return
    this.mode = 'ended'
    this.hooks.hint(null)
    this.audio.play(this.run.phase === 'won' ? 'win' : 'lose')
    if (this.run.phase === 'won') this.fx.burst(this.player.position.clone().setY(this.player.position.y + 1), '#facc15', 70, 12)
    this.hooks.end(this.run)
  }

  private onPlayerEvent(event: PlayerEvent, position: THREE.Vector3): void {
    const feet = position.clone().setY(position.y - CONFIG.player.halfHeight - CONFIG.player.radius)
    if (event.type === 'jump') { this.audio.play('jump'); this.fx.puff(feet, 0.3); if (this.tutorial === 'jump') this.advanceTutorial('dash') }
    else if (event.type === 'land') { this.audio.play('land'); this.fx.puff(feet, event.impact) }
    else if (event.type === 'dash') { this.audio.play('dash'); this.fx.burst(position, '#22d3ee', 16, 4); if (this.tutorial === 'dash') this.advanceTutorial('cores') }
  }

  private onHurt(position: THREE.Vector3): void {
    this.audio.play('hurt')
    this.cam.addShake(0.65)
    this.fx.burst(position, '#ef4444', 26, 8)
    this.hooks.hurt()
  }

  private updateTutorial(position: THREE.Vector3): void {
    if (this.tutorial === 'move' && position.distanceTo(this.tutorialStart) > 2.5) this.advanceTutorial(this.input.method === 'touch' ? 'jump' : 'look')
  }

  private advanceTutorial(next: Hint | null): void {
    this.tutorial = next
    this.tutorialLook = 0
    this.hooks.hint(next)
    if (!next) this.hooks.tutorialDone()
  }

  private forward(): THREE.Vector3 { return new THREE.Vector3(-Math.sin(this.player.facing), 0, -Math.cos(this.player.facing)).normalize() }

  private groundBelow(position: THREE.Vector3): number | null {
    this.down.origin = { x: position.x, y: position.y, z: position.z }
    const hit = this.physics.world.castRay(this.down, 30, true, undefined, undefined, this.player.collider)
    return hit ? position.y - hit.timeOfImpact : null
  }

  project(world: THREE.Vector3): { x: number; y: number } {
    const v = world.clone().project(this.cam.camera)
    const canvas = this.renderer.canvas
    return { x: ((v.x + 1) / 2) * canvas.clientWidth, y: ((1 - v.y) / 2) * canvas.clientHeight }
  }
}

const Vector3Up = new THREE.Vector3(0, 1, 0)
