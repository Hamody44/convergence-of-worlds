import type { Audio } from '../engine/audio'
import type { I18n } from '../engine/i18n'
import type { Input } from '../engine/input'
import type { SaveData, SaveStore } from '../engine/save'
import type { Compass, Hint } from '../game/game'
import { PATHS, type PathId, type RunState } from '../game/rules'

export type Screen = 'boot' | 'title' | 'paths' | 'hud' | 'pause' | 'settings' | 'results'
export type UiActions = {
  play(): void
  choosePath(path: PathId): void
  resume(): void
  restart(): void
  quit(): void
  settings(patch: Partial<SaveData>): void
}

const PATH_ORDER: PathId[] = ['martial', 'cultivation', 'magic', 'knighthood']
const PATH_LABELS: Record<PathId, string> = {
  martial: 'الفنون القتالية', cultivation: 'الزراعة الروحية', magic: 'السحر', knighthood: 'الفروسية',
}
const SKILL_NAMES: Record<PathId, string[]> = {
  martial: ['نبضة الحياة', 'دوران العاصفة', 'قبضة التنين'],
  cultivation: ['تنفس الجوهر', 'خطوة البرق', 'رمح النجوم'],
  magic: ['صاعقة أثيرية', 'انفجار ناري', 'درع النجوم'],
  knighthood: ['ضربة الحارس', 'اندفاع الفارس', 'قسم الحماية'],
}

export class Ui {
  screen: Screen = 'boot'
  private readonly root: HTMLElement
  private hintKey: Hint | null = null
  private hudCache = new Map<string, string>()

  constructor(private readonly i18n: I18n, private readonly save: SaveStore, private readonly audio: Audio, private readonly input: Input, private readonly actions: UiActions) {
    this.root = document.getElementById('ui')!
    this.root.innerHTML = this.template()
    this.root.addEventListener('click', event => this.onClick(event))
    this.root.addEventListener('input', event => this.onInput(event))
    window.addEventListener('keydown', event => this.onKey(event))
    i18n.onChange(() => this.translate())
    this.translate()
    this.refreshSettings()
  }

  show(screen: Screen): void {
    this.screen = screen
    for (const element of this.root.querySelectorAll<HTMLElement>('[data-screen]')) {
      const active = element.dataset.screen === screen
      element.classList.toggle('is-active', active)
      element.setAttribute('aria-hidden', String(!active))
    }
    this.root.dataset.activeScreen = screen
    requestAnimationFrame(() => this.navItems()[0]?.focus({ preventScroll: true }))
  }

  setBootProgress(progress: number): void { this.q<HTMLElement>('.boot-bar i').style.transform = `scaleX(${Math.max(0.04, Math.min(1, progress))})` }

  updateHud(run: RunState, compass: Compass | null): void {
    const path = run.path ? PATHS[run.path] : null
    this.set('path', path ? `${path.title} · المرحلة ${run.stage}` : 'اختر مسارك')
    this.set('level', `المستوى ${run.level}`)
    this.set('kills', `الهزائم ${run.kills}`)
    this.q<HTMLElement>('.health-fill').style.transform = `scaleX(${Math.max(0, run.health / run.maxHealth)})`
    this.q<HTMLElement>('.energy-fill').style.transform = `scaleX(${Math.max(0, run.energy / run.maxEnergy)})`
    this.q<HTMLElement>('.xp-fill').style.transform = `scaleX(${Math.max(0, run.xp / Math.max(1, run.xpNext))})`
    this.set('health', `${Math.ceil(run.health)} / ${run.maxHealth}`)
    this.set('energy', `${Math.ceil(run.energy)} / ${run.maxEnergy}`)
    this.set('xp', `${run.xp} / ${run.xpNext} XP`)
    this.set('message', run.message)
    const boss = this.q<HTMLElement>('.boss-panel')
    boss.classList.toggle('is-hidden', run.bossDefeated)
    this.q<HTMLElement>('.boss-fill').style.transform = `scaleX(${Math.max(0, run.bossHealth / Math.max(1, run.bossMaxHealth))})`
    this.set('boss', `${Math.ceil(run.bossHealth)} / ${Math.ceil(run.bossMaxHealth)}`)
    for (const [index, button] of this.qa<HTMLButtonElement>('.skill').entries()) {
      button.querySelector('.skill-name')?.replaceChildren(document.createTextNode(path ? SKILL_NAMES[run.path!][index] : '—'))
      const cooldown = run.skillCooldowns[index]
      button.querySelector('.skill-cd')?.replaceChildren(document.createTextNode(cooldown > 0 ? `${cooldown.toFixed(1)}s` : `${[12, 18, 28][index]} طاقة`))
      button.disabled = cooldown > 0 || !path
    }
    const compassEl = this.q<HTMLElement>('.compass')
    compassEl.classList.toggle('is-hidden', !compass)
    if (compass) this.q<HTMLElement>('.compass-arrow').style.transform = `rotate(${-compass.angle}rad)`
  }

  popup(text: string, at: { x: number; y: number }, kind: 'score' | 'hurt'): void {
    const element = document.createElement('div')
    element.className = `popup popup-${kind}`
    element.textContent = text
    element.style.left = `${at.x}px`; element.style.top = `${at.y}px`
    this.q('.popups').append(element)
    window.setTimeout(() => element.remove(), 900)
  }

  hurt(): void { const element = this.q('.hurt-vignette'); element.classList.remove('flash'); void element.offsetWidth; element.classList.add('flash') }
  hint(hint: Hint | null): void { this.hintKey = hint; this.renderHint() }
  showResults(run: RunState): void {
    this.set('result-title', run.phase === 'won' ? 'انتصار — بلغت ذروة الصعود' : 'سقطت في دروب الصعود')
    this.set('result-score', `${run.score}`); this.set('result-level', `المستوى ${run.level}`); this.set('result-kills', `${run.kills}`); this.set('result-loot', `${run.loot.length}`)
    this.show('results')
  }
  refreshSettings(): void {
    for (const input of this.qa<HTMLInputElement>('input[type="range"]')) input.value = String(this.save.data[input.name as keyof SaveData] ?? input.value)
  }
  frame(_frameSeconds = 0): void {
    if (this.input.method !== 'gamepad') return
    if (this.input.move.y < -0.6) this.moveFocus(1)
    if (this.input.consume('confirm')) (document.activeElement as HTMLElement | null)?.click()
  }

  private onClick(event: MouseEvent): void {
    const target = (event.target as HTMLElement).closest<HTMLElement>('[data-action], [data-path]')
    if (!target) return
    this.audio.unlock()
    if (target.dataset.path) { this.actions.choosePath(target.dataset.path as PathId); return }
    switch (target.dataset.action) {
      case 'play': this.actions.play(); break
      case 'resume': this.actions.resume(); break
      case 'restart': this.actions.restart(); break
      case 'quit': this.actions.quit(); break
      case 'settings': this.show('settings'); break
      case 'pause': window.dispatchEvent(new CustomEvent('game:pause')); break
      case 'back': this.show('title'); break
    }
  }

  private onInput(event: Event): void {
    const element = event.target as HTMLInputElement
    if (element.type === 'range') this.actions.settings({ [element.name]: Number(element.value) } as Partial<SaveData>)
  }
  private onKey(event: KeyboardEvent): void {
    if (event.code === 'Escape' && this.screen === 'hud') { event.preventDefault(); window.dispatchEvent(new CustomEvent('game:pause')); return }
    if (event.code === 'Escape' && this.screen === 'paths') this.show('title')
    if (event.code === 'Escape' && this.screen === 'settings') { this.input.consume('pause'); this.show('pause') }
    if (event.code === 'ArrowDown' || event.code === 'ArrowUp') this.moveFocus(event.code === 'ArrowDown' ? 1 : -1)
  }
  private moveFocus(direction: 1 | -1): void { const items = this.navItems(); const current = Math.max(0, items.indexOf(document.activeElement as HTMLElement)); items[(current + direction + items.length) % items.length]?.focus() }
  private navItems(): HTMLElement[] { return [...this.root.querySelectorAll<HTMLElement>(`[data-screen="${this.screen}"] [data-nav]`)].filter(el => el.offsetParent !== null) }
  private renderHint(): void { const element = this.q('.hint'); element.textContent = this.hintKey ? `تلميح: ${this.hintKey}` : ''; element.classList.toggle('is-active', Boolean(this.hintKey)) }
  private translate(): void { for (const element of this.root.querySelectorAll<HTMLElement>('[data-i18n]')) element.textContent = this.i18n.t(element.dataset.i18n!); document.documentElement.dir = 'rtl'; document.title = 'محقق الجزيرة المنقسمة' }
  private set(slot: string, value: string): void { if (this.hudCache.get(slot) === value) return; this.hudCache.set(slot, value); const element = this.root.querySelector<HTMLElement>(`[data-slot="${slot}"]`); if (element) element.textContent = value }
  private q<T extends HTMLElement = HTMLElement>(selector: string): T { return this.root.querySelector<T>(selector)! }
  private qa<T extends HTMLElement = HTMLElement>(selector: string): T[] { return [...this.root.querySelectorAll<T>(selector)] }

  private template(): string {
    const paths = PATH_ORDER.map(path => `<button class="path-card" data-nav data-path="${path}" style="--path:${PATHS[path].color}"><b>${PATH_LABELS[path]}</b><small>${PATHS[path].subtitle}</small><span>${PATHS[path].skills.join(' · ')}</span></button>`).join('')
    return `<section class="screen boot is-active" data-screen="boot"><h1>محقق الجزيرة المنقسمة</h1><div class="boot-bar"><i></i></div><p>جارٍ تجهيز ساحة الصعود…</p></section>
<section class="screen title" data-screen="title"><div class="title-orbit"></div><p class="eyebrow">ASCENSION ACTION RPG</p><h1>محقق الجزيرة المنقسمة</h1><p>اختر إرادتك، قاتل حارس المرحلة، وافتح البوابة إلى القمة.</p><button class="btn primary" data-nav data-action="play">ابدأ الصعود</button></section>
<section class="screen paths" data-screen="paths"><p class="eyebrow">المرحلة الأولى · بوابة الاختيار</p><h2>اختر مسار الصعود</h2><div class="path-grid">${paths}</div><button class="btn ghost" data-action="back">رجوع</button></section>
<section class="screen hud" data-screen="hud"><div class="hud-top"><div><b data-slot="path"></b><small data-slot="level"></small><small data-slot="kills"></small></div><button class="pause-btn" data-action="pause">إيقاف</button></div><div class="boss-panel"><b>حارس المرحلة</b><div class="bar boss"><i class="boss-fill"></i></div><small data-slot="boss"></small></div><div class="hud-center"><div class="compass"><span class="compass-arrow">◆</span></div><div class="message" data-slot="message"></div></div><div class="stats"><label>الصحة <b data-slot="health"></b><span class="bar health"><i class="health-fill"></i></span></label><label>الطاقة <b data-slot="energy"></b><span class="bar energy"><i class="energy-fill"></i></span></label><label>الخبرة <b data-slot="xp"></b><span class="bar xp"><i class="xp-fill"></i></span></label></div><div class="skills"><button class="skill" data-touch="skill1"><kbd>1</kbd><span class="skill-name">—</span><small class="skill-cd"></small></button><button class="skill" data-touch="skill2"><kbd>2</kbd><span class="skill-name">—</span><small class="skill-cd"></small></button><button class="skill" data-touch="skill3"><kbd>3</kbd><span class="skill-name">—</span><small class="skill-cd"></small></button><button class="skill attack" data-touch="attack"><kbd>J</kbd><span>هجوم</span><small>قريب</small></button></div><div class="touch"><div class="touch-stick"><i></i></div><button class="touch-btn touch-dash" data-touch="dash">اندفاع</button><button class="touch-btn touch-jump" data-touch="jump">قفز</button></div><div class="popups"></div><div class="hurt-vignette"></div><div class="hint"><span></span></div></section>
<section class="screen modal" data-screen="pause"><div class="panel"><h2>متوقف مؤقتًا</h2><button class="btn primary" data-nav data-action="resume">متابعة</button><button class="btn" data-nav data-action="restart">إعادة البدء</button><button class="btn" data-nav data-action="settings">الإعدادات</button><button class="btn" data-nav data-action="quit">القائمة الرئيسية</button></div></section>
<section class="screen modal" data-screen="settings"><div class="panel"><h2>الإعدادات</h2><label>حساسية الكاميرا <input data-nav type="range" name="sensitivity" min="0.2" max="3" step="0.1"></label><button class="btn" data-action="back">رجوع</button></div></section>
<section class="screen modal results" data-screen="results"><div class="panel"><h2 data-slot="result-title"></h2><p>النتيجة <b data-slot="result-score"></b></p><p>المستوى <b data-slot="result-level"></b> · الهزائم <b data-slot="result-kills"></b> · الغنائم <b data-slot="result-loot"></b></p><button class="btn primary" data-action="restart">محاولة أخرى</button><button class="btn" data-action="quit">القائمة الرئيسية</button></div></section>`
  }
}
