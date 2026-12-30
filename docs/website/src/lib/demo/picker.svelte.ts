// State and keyboard behaviour of the demo picker, following src/picker/picker.odin and events.odin.
import { emoji, groupNames, withTone } from '../emoji/sprite';
import { listGroup, search, type Usage } from './search';

export const COLUMNS = 9;
export const ROWS = 6;
export const TRAY_MAX = 16;
/** The dots of the skin tone row: default, then light to dark. */
export const TONE_COLORS = ['#ffcf33', '#f8dfc9', '#efc9a0', '#cf9f78', '#a87450', '#6d4735'];

export type Theme = 'graphite' | 'porcelain';

export interface KeyInput {
	key: string;
	shift?: boolean;
	ctrl?: boolean;
}

/** What happened after an input: nothing, an internal change, a close, or an insert. */
export type Outcome = { type: 'ignored' } | { type: 'handled' } | { type: 'closed' } | { type: 'insert'; ids: number[] };

const IGNORED: Outcome = { type: 'ignored' };
const HANDLED: Outcome = { type: 'handled' };

export class Picker {
	readonly theme: Theme;
	open = $state(false);
	query = $state('');
	group = $state(1);
	selected = $state(0);
	tray = $state<number[]>([]);
	/** The one skin tone of the whole popup, from 0 (default) to 5 (dark). */
	tone = $state(0);
	choosingTone = $state(false);
	#previousTone = 0;
	#usage = $state.raw<Usage>({});

	/** Base emoji of the current list; the grid shows them in the current tone. */
	results = $derived(
		this.query.trim() ? search(this.query, this.#usage) : listGroup(this.group, this.#usage, COLUMNS * ROWS)
	);
	name = $derived(emoji[this.results[this.selected]]?.name ?? '');

	/** `usage` is the history of earlier runs; it fills Recent and breaks search ties. */
	constructor(usage: Usage = {}, theme: Theme = 'graphite') {
		this.#usage = usage;
		this.theme = theme;
		this.#resetGroup();
	}

	setQuery(query: string) {
		this.query = query;
		this.selected = 0;
	}

	/** Starts a fresh run, as launching the app again would: only the history and the tone survive. */
	reopen() {
		this.open = true;
		this.tray = [];
		this.choosingTone = false;
		this.#resetGroup();
		this.setQuery('');
	}

	handleKey(input: KeyInput): Outcome {
		if (this.choosingTone) {
			const outcome = this.#handleToneKey(input);
			if (outcome) return outcome;
			// Any other key keeps the tone, closes the row and then does its normal job.
			this.choosingTone = false;
		}
		switch (input.key) {
			case 'Escape':
				return this.#escape();
			case 'Tab':
				this.#setGroup(this.group + (input.shift ? -1 : 1));
				return HANDLED;
			case 'Backspace':
				if (this.query || !this.tray.length) return IGNORED;
				this.tray.pop();
				return HANDLED;
			case 'Enter':
				if (input.ctrl) return this.#collect();
				if (input.shift) {
					this.#previousTone = this.tone;
					this.choosingTone = true;
					return HANDLED;
				}
				return this.#activate();
			default:
				return this.#move(input.key);
		}
	}

	#resetGroup() {
		this.group = Object.keys(this.#usage).length ? 0 : 1;
	}

	#setGroup(group: number) {
		this.group = (group + groupNames.length) % groupNames.length;
		this.setQuery('');
	}

	/** The selected emoji in the current tone. */
	#current(): number | undefined {
		const id = this.results[this.selected];
		return id === undefined ? undefined : withTone(id, this.tone);
	}

	/** Inserts the tray, or the selected emoji when the tray is empty. */
	#activate(): Outcome {
		if (this.tray.length) return this.#insert([...this.tray]);
		const id = this.#current();
		return id === undefined ? IGNORED : this.#insert([id]);
	}

	#collect(): Outcome {
		const id = this.#current();
		if (id === undefined) return IGNORED;
		if (this.tray.length < TRAY_MAX) this.tray.push(id);
		return HANDLED;
	}

	/** Handles the keys of the open tone row; returns nothing for a key the row does not use. */
	#handleToneKey({ key, shift, ctrl }: KeyInput): Outcome | undefined {
		const count = TONE_COLORS.length;
		if (key === 'ArrowLeft') this.tone = (this.tone + count - 1) % count;
		else if (key === 'ArrowRight') this.tone = (this.tone + 1) % count;
		else if (key === 'Escape') {
			this.tone = this.#previousTone;
			this.choosingTone = false;
		} else if (key === 'Enter') {
			this.choosingTone = false;
			if (shift) return HANDLED;
			if (ctrl) return this.#collect();
			if (this.tray.length) this.#collect();
			return this.#activate();
		} else return undefined;
		return HANDLED;
	}

	#move(key: string): Outcome {
		const last = this.results.length - 1;
		const row = (index: number) => Math.floor(index / COLUMNS);
		let next: number;
		if (key === 'ArrowLeft') next = this.selected - 1;
		else if (key === 'ArrowRight') next = this.selected + 1;
		else if (key === 'ArrowUp') next = this.selected < COLUMNS ? this.selected : this.selected - COLUMNS;
		else if (key === 'ArrowDown') next = row(this.selected) >= row(last) ? this.selected : this.selected + COLUMNS;
		else if (key === 'Home') next = 0;
		else if (key === 'End') next = last;
		else return IGNORED;
		this.selected = Math.max(0, Math.min(next, last));
		return HANDLED;
	}

	#escape(): Outcome {
		if (this.query) this.setQuery('');
		else if (this.tray.length) this.tray = [];
		else {
			this.open = false;
			return { type: 'closed' };
		}
		return HANDLED;
	}

	/** Usage is counted per base emoji, so a tone change never fills Recent with duplicates. */
	#insert(ids: number[]): Outcome {
		const usage = { ...this.#usage };
		for (const id of ids) usage[emoji[id].base] = (usage[emoji[id].base] ?? 0) + 1;
		this.#usage = usage;
		this.tray = [];
		this.open = false;
		return { type: 'insert', ids };
	}
}
