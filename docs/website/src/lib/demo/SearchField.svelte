<script lang="ts">
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();

	let input = $state<HTMLInputElement>();

	export function focus() {
		input?.focus({ preventScroll: true });
	}
</script>

<input
	bind:this={input}
	type="text"
	name="emoji-search"
	role="combobox"
	aria-label="Search emoji"
	aria-controls="demo-grid"
	aria-expanded="true"
	aria-autocomplete="list"
	aria-activedescendant={picker.results.length ? `demo-cell-${picker.selected}` : undefined}
	aria-describedby="demo-keys"
	placeholder="Search emoji…"
	autocomplete="off"
	autocapitalize="off"
	spellcheck="false"
	enterkeyhint="enter"
	maxlength="128"
	value={picker.query}
	oninput={(event) => picker.setQuery(event.currentTarget.value)}
/>
<span id="demo-keys" class="visually-hidden">
	Arrow keys move. Enter inserts. Tab switches category. Escape clears the search, then the pack, then closes the picker.
</span>

<style>
	input {
		display: block;
		width: calc(100% - 20px);
		height: 38px;
		margin: 0 10px 8px;
		padding: 0 10px;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
		color: var(--text);
		caret-color: var(--accent);
		font: 15px var(--font);
		outline: none;
		user-select: text;
	}

	input::placeholder {
		color: var(--text-muted);
	}

	input:focus-visible {
		border-color: var(--accent);
	}

	/* 16px keeps iOS from zooming the page on focus. */
	@media (pointer: coarse) {
		input {
			font-size: 16px;
		}
	}
</style>
