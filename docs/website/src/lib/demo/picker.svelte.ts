// State and keyboard behaviour of the demo picker, following src/picker/picker.odin.
import { emoji, tabNames } from '../emoji/sprite';
import { filterTab, search, type Usage } from './search';

export const COLUMNS = 8;
export const ROWS = 5;
export const PACK_MAX = 16;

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
	open = $state(false);
	query = $state('');
	tab = $state(1);
	selected = $state(0);
	pack = $state<number[]>([]);
	/** Open skin-tone popup: the cell it belongs to and the highlighted variant. */
	tones = $state<{ ids: number[]; anchor: number; selected: number } | null>(null);
	#usage = $state.raw<Usage>({});

	results = $derived(this.query.trim() ? search(this.query, this.#usage) : filterTab(this.tab, this.#usage));

	status = $derived.by(() => {
		if (this.pack.length) return { title: '', hint: 'Enter insert · Bksp pop' };
		const id = this.results[this.selected];
		if (id === undefined) return { title: 'No matching emoji', hint: 'Esc close' };
		const hint = emoji[id].tones.length ? 'Enter insert · Shift+Enter tone' : 'Enter insert · Ctrl+Enter pack';
		return { title: emoji[id].name, hint };
	});

	/** `usage` is the history of earlier runs; it fills the Frequent tab and breaks search ties. */
	constructor(usage: Usage = {}) {
		this.#usage = usage;
		this.#resetTab();
	}

	setQuery(query: string) {
		this.query = query;
		this.selected = 0;
		this.tones = null;
	}

	/** Starts a fresh run, as launching the app again would: only usage history survives. */
	reopen() {
		this.open = true;
		this.pack = [];
		this.#resetTab();
		this.setQuery('');
	}

	handleKey(input: KeyInput): Outcome {
		if (this.tones) return this.#handleToneKey(input);
		switch (input.key) {
			case 'Escape':
				return this.#escape();
			case 'Tab':
				this.#setTab(this.tab + (input.shift ? -1 : 1));
				return HANDLED;
			case 'Backspace':
				if (this.query || !this.pack.length) return IGNORED;
				this.pack.pop();
				return HANDLED;
			case 'Enter':
				if (input.ctrl) return this.#stage();
				if (input.shift) {
					this.#openTones();
					return HANDLED;
				}
				return this.#activate();
			default:
				return this.#move(input.key);
		}
	}

	#resetTab() {
		this.tab = Object.keys(this.#usage).length ? 0 : 1;
	}

	#setTab(tab: number) {
		this.tab = (tab + tabNames.length) % tabNames.length;
		this.setQuery('');
	}

	/** Inserts the staged pack, or the selected emoji when nothing is staged. */
	#activate(): Outcome {
		if (this.pack.length) return this.#insert([...this.pack]);
		const id = this.results[this.selected];
		return id === undefined ? IGNORED : this.#insert([id]);
	}

	#stage(): Outcome {
		const id = this.results[this.selected];
		if (id === undefined) return IGNORED;
		this.#push(id);
		return HANDLED;
	}

	#openTones() {
		const ids = emoji[this.results[this.selected]]?.tones;
		if (!ids?.length) return;
		this.tones = { ids, anchor: this.selected, selected: Math.max(0, ids.indexOf(this.results[this.selected])) };
	}

	#pickTone(stage: boolean): Outcome {
		const id = this.tones?.ids[this.tones.selected];
		this.tones = null;
		if (id === undefined) return IGNORED;
		if (stage) {
			this.#push(id);
			return HANDLED;
		}
		if (!this.pack.length) return this.#insert([id]);
		this.#push(id);
		return this.#insert([...this.pack]);
	}

	#move(key: string): Outcome {
		const last = this.results.length - 1;
		const row = (index: number) => Math.floor(index / COLUMNS);
		let next: number;
		if (key === 'ArrowLeft') next = this.selected - 1;
		else if (key === 'ArrowRight') next = this.selected + 1;
		else if (key === 'ArrowUp') next = this.selected < COLUMNS ? this.selected : this.selected - COLUMNS;
		else if (key === 'ArrowDown') next = row(this.selected) >= row(last) ? this.selected : this.selected + COLUMNS;
		else if (key === 'PageUp') next = this.selected - ROWS * COLUMNS;
		else if (key === 'PageDown') next = this.selected + ROWS * COLUMNS;
		else if (key === 'Home') next = 0;
		else if (key === 'End') next = last;
		else return IGNORED;
		this.selected = Math.max(0, Math.min(next, last));
		return HANDLED;
	}

	#handleToneKey({ key, ctrl = false }: KeyInput): Outcome {
		const tones = this.tones!;
		const last = tones.ids.length - 1;
		if (key === 'Escape') this.tones = null;
		else if (key === 'ArrowLeft') tones.selected = Math.max(0, tones.selected - 1);
		else if (key === 'ArrowRight') tones.selected = Math.min(last, tones.selected + 1);
		else if (key === 'Home') tones.selected = 0;
		else if (key === 'End') tones.selected = last;
		else if (key === 'Enter') return this.#pickTone(ctrl);
		else if (key !== 'Tab') return IGNORED;
		return HANDLED;
	}

	#escape(): Outcome {
		if (this.query) this.setQuery('');
		else if (this.pack.length) this.pack = [];
		else {
			this.open = false;
			return { type: 'closed' };
		}
		return HANDLED;
	}

	#push(id: number) {
		if (this.pack.length < PACK_MAX) this.pack.push(id);
	}

	#insert(ids: number[]): Outcome {
		const usage = { ...this.#usage };
		for (const id of ids) usage[id] = (usage[id] ?? 0) + 1;
		this.#usage = usage;
		this.pack = [];
		this.open = false;
		return { type: 'insert', ids };
	}
}
