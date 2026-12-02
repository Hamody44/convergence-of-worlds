import * as THREE from 'three'
import type { Physics } from '../engine/physics'

export type MovingPlatform = {
  body: { translation(): { x: number; y: number; z: number } }
  delta: THREE.Vector3
  half: THREE.Vector3
}

export type ArenaPalette = { bg: string; floor: string; accent: string; fog: string }
export type DroneRoute = { center: THREE.Vector3; radius: number; phase: number; dir: 1 | -1 }
export type IslandPlan = { top: number }
export const ISLANDS: IslandPlan[] = [{ top: 0 }, { top: 1.1 }, { top: 2.2 }, { top: 3.3 }]
export function planStones(a: IslandPlan, b: IslandPlan): IslandPlan[] {
  const distance = b.top - a.top
  const count = Math.max(0, Math.ceil(Math.abs(distance) / 1.4) - 1)
  return Array.from({ length: count }, (_, index) => ({ top: a.top + (distance * (index + 1)) / (count + 1) }))
}
export function rng(seed: number): () => number {
  let value = seed >>> 0
  return () => { value = (value * 1664525 + 1013904223) >>> 0; return value / 0x100000000 }
}

export const STAGE_PALETTES: ArenaPalette[] = [
  { bg: '#090d21', floor: '#182347', accent: '#8b5cf6', fog: '#111a3d' },
  { bg: '#160d24', floor: '#3b1f4a', accent: '#f97316', fog: '#291538' },
  { bg: '#071f2c', floor: '#123c50', accent: '#22d3ee', fog: '#0a2b3c' },
]

/** A compact combat arena inspired by the repository's phase-based Ascension RPG. */
export class World {
  readonly scene = new THREE.Scene()
  readonly sun: THREE.DirectionalLight
  readonly spawn = new THREE.Vector3(0, 1.15, 10)
  readonly movers: MovingPlatform[] = []
  readonly enemySpawns = [new THREE.Vector3(-8, 1.05, -3), new THREE.Vector3(8, 1.05, -3), new THREE.Vector3(-9, 1.05, 6), new THREE.Vector3(9, 1.05, 6)]
  readonly bossSpawn = new THREE.Vector3(0, 1.05, -9)
  readonly chestSpots = [new THREE.Vector3(-12, 0.55, 8), new THREE.Vector3(12, 0.55, 8), new THREE.Vector3(0, 0.55, 2)]
  readonly portalPosition = new THREE.Vector3(0, 0, -13)
  private readonly arenaPieces: THREE.Object3D[] = []
  private readonly stageLabel: THREE.Sprite
  private portalAccent = new THREE.Color(STAGE_PALETTES[0].accent)

  constructor(private readonly physics: Physics, shadowMapSize: number) {
    this.scene.background = new THREE.Color(STAGE_PALETTES[0].bg)
    this.scene.fog = new THREE.Fog(STAGE_PALETTES[0].fog, 18, 52)
    this.scene.add(new THREE.HemisphereLight('#a7b5ff', '#080b18', 1.3))
    this.sun = new THREE.DirectionalLight('#fff4d6', 2.1)
    this.sun.position.set(10, 22, 8)
    this.sun.castShadow = true
    this.sun.shadow.mapSize.set(shadowMapSize, shadowMapSize)
    this.sun.shadow.camera.left = -24
    this.sun.shadow.camera.right = 24
    this.sun.shadow.camera.top = 24
    this.sun.shadow.camera.bottom = -24
    this.sun.shadow.camera.near = 1
    this.sun.shadow.camera.far = 55
    this.sun.shadow.bias = -0.0004
    this.sun.shadow.normalBias = 0.03
    this.scene.add(this.sun, this.sun.target)
    this.buildArena()
    this.stageLabel = makeLabel('ASCENSION / STAGE 01', '#e9d5ff', 2.2)
    this.stageLabel.position.set(0, 8.8, -14)
    this.scene.add(this.stageLabel)
  }

  setStage(stage: number): void {
    const palette = STAGE_PALETTES[(stage - 1) % STAGE_PALETTES.length]
    this.scene.background = new THREE.Color(palette.bg)
    ;(this.scene.fog as THREE.Fog).color.set(palette.fog)
    this.portalAccent.set(palette.accent)
    this.stageLabel.material.color.set(stage > 9 ? '#fde68a' : '#e9d5ff')
    this.stageLabel.material.map && (this.stageLabel.material.map.needsUpdate = true)
    updateArenaMaterials(this.arenaPieces, palette)
    this.stageLabel.userData.text = `ASCENSION / STAGE ${String(stage).padStart(2, '0')}`
  }

  get accent(): THREE.Color {
    return this.portalAccent
  }

  update(dt: number, focus: THREE.Vector3): void {
    this.sun.position.set(focus.x + 14, focus.y + 22, focus.z + 10)
    this.sun.target.position.copy(focus)
    for (const piece of this.arenaPieces) {
      if (piece.userData.spin) piece.rotation.y += dt * Number(piece.userData.spin)
      if (piece.userData.pulse) piece.scale.y = 1 + Math.sin(performance.now() * 0.002 + Number(piece.userData.phase ?? 0)) * 0.06
    }
  }

  stepMovers(_elapsed: number): void {
    // The original starter exposes moving platforms. Ascension uses a grounded arena, so none are needed.
  }

  private buildArena(): void {
    const floor = mesh(new THREE.BoxGeometry(34, 0.8, 34), '#182347')
    floor.position.set(0, -0.4, 0)
    floor.receiveShadow = true
    this.scene.add(floor)
    this.arenaPieces.push(floor)
    this.physics.addStaticBox(floor.position, new THREE.Vector3(34, 0.8, 34))

    const walls = [
      { pos: new THREE.Vector3(0, 1.5, -17), size: new THREE.Vector3(34, 3, 1) },
      { pos: new THREE.Vector3(0, 1.5, 17), size: new THREE.Vector3(34, 3, 1) },
      { pos: new THREE.Vector3(-17, 1.5, 0), size: new THREE.Vector3(1, 3, 34) },
      { pos: new THREE.Vector3(17, 1.5, 0), size: new THREE.Vector3(1, 3, 34) },
    ]
    for (const wall of walls) {
      const item = mesh(new THREE.BoxGeometry(wall.size.x, wall.size.y, wall.size.z), '#222b52')
      item.position.copy(wall.pos)
      item.castShadow = true
      item.receiveShadow = true
      this.scene.add(item)
      this.arenaPieces.push(item)
      this.physics.addStaticBox(wall.pos, wall.size)
    }

    for (const [i, position] of [new THREE.Vector3(-5, 0, -7), new THREE.Vector3(5, 0, -7), new THREE.Vector3(-7, 0, 2), new THREE.Vector3(7, 0, 2)].entries()) {
      const pillar = new THREE.Group()
      pillar.position.copy(position)
      const column = mesh(new THREE.CylinderGeometry(0.65, 0.9, 3.4, 8), '#3b315f')
      column.position.y = 1.7
      column.castShadow = true
      pillar.add(column)
      const rune = mesh(new THREE.TorusGeometry(0.9, 0.06, 8, 24), '#8b5cf6', true)
      rune.position.y = 2.9
      rune.rotation.x = Math.PI / 2
      rune.userData.spin = i % 2 === 0 ? 0.8 : -0.8
      pillar.add(rune)
      this.scene.add(pillar)
      this.arenaPieces.push(pillar)
      this.physics.addStaticCylinder(new THREE.Vector3(position.x, 1.7, position.z), 0.78, 3.4)
    }

    const altar = mesh(new THREE.CylinderGeometry(2.6, 3.1, 0.7, 12), '#2f2751')
    altar.position.set(0, 0.35, -9)
    altar.castShadow = true
    this.scene.add(altar)
    this.arenaPieces.push(altar)
    this.physics.addStaticCylinder(altar.position, 2.7, 0.7)

    for (const p of [new THREE.Vector3(-14, 0, -13), new THREE.Vector3(14, 0, -13), new THREE.Vector3(-14, 0, 13), new THREE.Vector3(14, 0, 13)]) {
      const crystal = mesh(new THREE.OctahedronGeometry(0.6, 0), '#8b5cf6', true)
      crystal.position.set(p.x, 0.7, p.z)
      crystal.scale.y = 1.8
      crystal.userData.pulse = true
      crystal.userData.phase = p.x + p.z
      this.scene.add(crystal)
      this.arenaPieces.push(crystal)
    }
  }
}

function mesh(geometry: THREE.BufferGeometry, color: string, emissive = false): THREE.Mesh {
  const material = new THREE.MeshStandardMaterial({ color, roughness: 0.76, metalness: 0.12, emissive: emissive ? color : '#000000', emissiveIntensity: emissive ? 1.8 : 0 })
  return new THREE.Mesh(geometry, material)
}

function updateArenaMaterials(pieces: THREE.Object3D[], palette: ArenaPalette): void {
  for (const piece of pieces) {
    piece.traverse(child => {
      if (!(child instanceof THREE.Mesh)) return
      const material = child.material as THREE.MeshStandardMaterial
      if (!material?.color) return
      if (material.emissiveIntensity > 0) material.color.set(palette.accent), material.emissive.set(palette.accent)
      else if (material.color.getHexString() === '182347') material.color.set(palette.floor)
    })
  }
}

function makeLabel(text: string, color: string, opacity: number): THREE.Sprite {
  const canvas = document.createElement('canvas')
  canvas.width = 1024
  canvas.height = 160
  const ctx = canvas.getContext('2d')!
  ctx.clearRect(0, 0, canvas.width, canvas.height)
  ctx.font = '700 54px ManusCC0, sans-serif'
  ctx.fillStyle = color
  ctx.textAlign = 'center'
  ctx.fillText(text, canvas.width / 2, 94)
  const texture = new THREE.CanvasTexture(canvas)
  texture.colorSpace = THREE.SRGBColorSpace
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: texture, transparent: true, opacity }))
  sprite.scale.set(10, 1.55, 1)
  sprite.userData.text = text
  return sprite
}
