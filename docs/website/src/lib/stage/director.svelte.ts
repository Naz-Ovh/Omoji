// Runs the scenes: compiles them into timed beats and plays the beats on one pausable timer.
import { Picker, type KeyInput } from '../demo/picker.svelte';
import { scenes, seedUsage, type Scene, type Step } from './scenes';

/** One change to the stage, applied `wait` ms after the previous one. */
interface Beat {
	wait: number;
	run: () => void;
}

export interface Chord {
	caps: string[];
	label: string;
}

// How long a keycap shows before it goes down: `lead` to appear, then `hold` to be read.
const STEADY = { lead: 450, hold: 320 };
const QUICK = { lead: 120, hold: 220 };
const RHYTHM = [150, 115, 175, 130, 195, 120, 160];
const openChord: Chord = { caps: ['Super', 'E'], label: 'Open the picker' };

export class Director {
	picker = $state.raw(new Picker(seedUsage(), scenes[0].theme));
	message = $state(scenes[0].message);
	inserted = $state<number[]>([]);
	chord = $state.raw<Chord>(openChord);
	pressed = $state(false);
	/** The message field has moved up, so the popup has room to appear the moment its shortcut goes down. */
	raised = $state(false);
	/** True while one scene fades out before the next one loads. */
	leaving = $state(false);

	#beats: Beat[] = [];
	#next = 0;
	#remaining = 0;
	#startedAt = 0;
	#timer: ReturnType<typeof setTimeout> | undefined;

	/** Starts on the poster frame: scene one with the picker just opened. */
	constructor() {
		for (const scene of scenes) this.#compile(scene);
		// A scene starts with load, then show, press and release of Super+E.
		const poster = 4;
		for (const beat of this.#beats.slice(0, poster)) beat.run();
		this.#next = poster;
		// The first visitor needs a moment to read the poster before it moves.
		this.#remaining = 1200;
	}

	play() {
		if (this.#timer !== undefined) return;
		this.#startedAt = performance.now();
		this.#timer = setTimeout(this.#advance, this.#remaining);
	}

	pause() {
		if (this.#timer === undefined) return;
		clearTimeout(this.#timer);
		this.#timer = undefined;
		this.#remaining = Math.max(0, this.#remaining - (performance.now() - this.#startedAt));
	}

	#advance = () => {
		this.#timer = undefined;
		this.#beats[this.#next].run();
		this.#next = (this.#next + 1) % this.#beats.length;
		this.#remaining = this.#beats[this.#next].wait;
		this.play();
	};

	#beat(wait: number, run: () => void) {
		this.#beats.push({ wait, run });
	}

	#compile(scene: Scene) {
		this.#beat(380, () => this.#load(scene));
		for (const step of scene.steps) this.#compileStep(step);
		this.#beat(1300, () => (this.leaving = true));
	}

	#compileStep(step: Step) {
		if (step.kind === 'type') {
			[...step.text].forEach((letter, i) => {
				this.#beat(i ? RHYTHM[i % RHYTHM.length] - 70 : 520, () => {
					this.chord = { caps: [letter.toUpperCase()], label: 'Search' };
					this.pressed = true;
					this.picker.setQuery(step.text.slice(0, i + 1));
				});
				this.#beat(70, () => (this.pressed = false));
			});
			return;
		}
		const chord = step.kind === 'open' ? openChord : { caps: step.caps, label: step.label };
		const pace = step.kind === 'open' ? { lead: 150, hold: 450 } : step.quick ? QUICK : STEADY;
		this.#beat(pace.lead, () => {
			this.chord = chord;
			if (step.kind === 'open') this.raised = true;
		});
		const press = () => {
			this.pressed = true;
			if (step.kind === 'open') this.picker.reopen();
			else this.#send(step.input);
		};
		this.#beat(pace.hold, press);
		this.#beat(170, () => (this.pressed = false));
	}

	#send(input: KeyInput) {
		const outcome = this.picker.handleKey(input);
		if (outcome.type !== 'insert') return;
		this.inserted.push(...outcome.ids);
		this.raised = false;
	}

	#load(scene: Scene) {
		this.picker = new Picker(seedUsage(), scene.theme);
		this.message = scene.message;
		this.inserted = [];
		this.chord = openChord;
		this.pressed = false;
		this.raised = false;
		this.leaving = false;
	}
}
